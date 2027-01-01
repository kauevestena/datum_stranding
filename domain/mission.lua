-- Mission rules (specs/field-mission.md, specs/survey-model.md).
-- The mission owns the objective ledger. State is a plain table that
-- serializes with onSave. Functions return codes and numbers, never text.
local Sky = require("domain.sky")
local S = require("domain.survey")
local Su = require("domain.suspicion")
local T = require("domain.timer")
local P = require("domain.perils")
local U = require("domain.util")
local St = require("domain.story")
local Tr = require("domain.truths")
local Ou = require("domain.outsider")
local Lj = require("domain.lastjob")
local At = require("domain.attack")
local Du = require("domain.duel")
local Sp = require("domain.spoof")
local Sy = require("domain.supply")

local M = {}

M.SAVE_VERSION = 1
-- The two protagonists, by the grammatical gender of Portuguese text (L07).
M.PROTAGONISTS = { masc = true, fem = true }

local ACCEPTED_PHASES = { SURVEY = true, RETURN = true }

-- Trap selection helpers, defined with the other trap rules below.
local selectTraps, clearTraps

local function requiredCount(def) return #def.points end
-- The marks of the job now: the definition's, and mission 8's old line once
-- the Surveyor cannot leave it alone (domain/suspicion.lua).
local function pointsOf(state, def) return Su.points(def, state.suspicion) end

-- Bases as plain records for the survey rules.
local function baseRecords(state, def)
  local list = {
    { id = def.base.id, markM = def.base.markM, registeredM = def.base.registeredM,
      rangeM = def.base.rangeM, active = state.base.state == "ACTIVE" },
  }
  for _, b in ipairs(state.extraBases) do
    list[#list + 1] = { id = b.id, markM = b.markM, registeredM = b.registeredM,
                        rangeM = b.rangeM, active = b.active }
  end
  return list
end

local function findBase(state, def, id)
  for _, b in ipairs(baseRecords(state, def)) do
    if b.id == id then return b end
  end
  return nil
end

function M.isProtected(def, X)
  return S.distH(X, def.clearing.centerM) <= def.clearing.radiusM
end

-- Whether the refuge holds for this mission now: not while the breach's
-- attack has its lamps out (domain/attack.lua).
function M.protects(state, def, X)
  return not At.dark(state.attack) and M.isProtected(def, X)
end

-- Whether the refuge's light heals the Surveyor at X now: where it protects
-- them, but not while Kauê stands with his shield whole (domain/duel.lua).
function M.heals(state, def, X)
  return M.protects(state, def, X) and Du.heals(state.duel)
end

-- Checkpoint snapshot: equipment, health, brush, ammunition, base and ledger
-- together, the bags emptied (domain/supply.lua), whether the uncle's things
-- are in the pack (domain/lastjob.lua) and an attack's people
-- (domain/attack.lua). Clues and the difficulty are deliberately outside it.
local function snapshot(state, def, spawn)
  return {
    phase = state.phase,
    base = U.deepcopy(state.base),
    observations = U.deepcopy(state.observations),
    observationCount = state.observationCount,
    ammo = state.player.ammo,
    brushCleared = U.deepcopy(state.player.brushCleared),
    supplies = Sy.snapshot(state.supplies),
    lastjob = Lj.snapshot(state.lastjob),
    spawnM = U.deepcopy(spawn),
    attack = At.snapshot(state.attack),
    duel = Du.snapshot(state.duel),
  }
end

-- opts.difficulty: initial level (default from the fixture).
-- opts.extraBases: additional bases {id, markM, registeredM, rangeM, active}
-- for multi-base missions (F12). opts.extraRounds: bullets in the pack on top
-- of the mission's own (the uncle's pouch, domain/campaign.lua).
function M.new(def, opts)
  opts = opts or {}
  local level = opts.difficulty or def.encounter.defaultDifficulty
  local state = {
    saveVersion = M.SAVE_VERSION,
    missionId = def.missionId,
    phase = "APPROACH",
    epoch = 0,
    elapsedActive = 0,
    incapacitations = 0,
    retries = 0,
    base = { state = "CARRIED", setupElapsed = 0 },
    extraBases = U.deepcopy(opts.extraBases or {}),
    observations = {},
    observationCount = 0,
    dwell = nil,
    seenCommands = {},
    clues = {},
    difficulty = level,
    difficultyTimeline = { easy = 0, medium = 0, hard = 0, survival = 0 },
    armedTraps = {},
    traps = { lit = {}, spotted = {}, sprung = {}, shownId = nil, shownS = nil },
    disarm = nil,
    trapStats = { triggered = 0, disarmedByHand = 0, disarmedByShot = 0 },
    player = { health = def.encounter.player.health, ammo = def.encounter.pistol.rounds + (opts.extraRounds or 0), brushCleared = {} },
    history = { patchRejection = false, outOfRange = false },
    progression = false,
    report = nil,
    -- The protagonist ('masc' or 'fem'), chosen once at a new game
    -- (specs/world-and-story.md#characters, L07); nil until then.
    protagonist = nil,
    -- A special mission's story stage (domain/story.lua); nil without one.
    story = St.new(def),
    -- A truth mission's sites seen so far (domain/truths.lua); nil without them.
    truths = Tr.new(def),
    -- The outsider of mission 6 (domain/outsider.lua); nil without one.
    outsider = Ou.new(def),
    -- The suspicion of mission 8 (domain/suspicion.lua); nil without one.
    suspicion = Su.new(def),
    -- The breach mission's attack (domain/attack.lua); nil without one.
    attack = At.new(def),
    -- The final mission's duel (domain/duel.lua); nil without one.
    duel = Du.new(def),
    -- The spoof and the anti-spoofing filter of missions 5 and 10
    -- (domain/spoof.lua); nil without one.
    spoof = Sp.new(def),
    -- The bags with bullets off the way (domain/supply.lua); nil without them.
    supplies = Sy.new(def),
    -- The uncle's last job (domain/lastjob.lua); nil without one.
    lastjob = Lj.new(def),
  }
  if def.base.permanent then
    state.base.state = "ACTIVE"
    state.phase = "SURVEY"
  end
  if level == "survival" then selectTraps(state, def) end
  state.checkpoint = snapshot(state, def, def.spawnM)
  state.checkpointName = "ENTRY"
  return state
end

local function event(events, e) events[#events + 1] = e end

local function abortDwell(state, events, cause)
  if state.dwell then
    event(events, { type = "DWELL_INTERRUPTED", pointId = state.dwell.pointId, cause = cause })
    state.dwell = nil
  end
end

local function abortDisarm(state, events, cause)
  if state.disarm then
    event(events, { type = "DISARM_INTERRUPTED", trapId = state.disarm.trapId, cause = cause })
    state.disarm = nil
  end
end

local function notePatchRejection(state, def, X, pointId)
  if def.obstructedPatch and pointId == def.obstructedPatch.pointId and S.inPatch(def, X) then
    state.history.patchRejection = true
  end
end

local function commitObservation(state, def, X, events)
  local dw = state.dwell
  local p = S.findPoint(def, dw.pointId)
  local base = findBase(state, def, dw.baseId)
  local h = def.rover.antennaHeightM
  state.observations[p.id] = {
    missionId = def.missionId, pointId = p.id, baseId = base.id, frameId = def.frameId,
    groundM = S.reduce(p.markM, base.registeredM, base.markM, h),
    antennaHeightM = h,
    baselineM = dw.lastD,
    H = dw.worstH, V = dw.worstV,
    class = S.classify(dw.worstH, dw.worstV, def.quality),
    missionTime = state.elapsedActive,
  }
  state.observationCount = state.observationCount + 1
  state.dwell = nil
  event(events, { type = "OBSERVATION_ACCEPTED", pointId = p.id })
  Su.update(def, state.suspicion, state.truths, state.observations, events)
  if state.lastjob then
    state.player.ammo = Lj.accepted(def, state.lastjob, p.id, state.observationCount, X, state.player.ammo, events)
  end
  if state.observationCount == #pointsOf(state, def) then
    state.phase = "RETURN"
    event(events, { type = "RETURN_PROMPT", baseId = def.base.id })
  end
end

local function activateBase(state, def, events)
  state.base.state = "ACTIVE"
  state.phase = "SURVEY"
  state.checkpoint = snapshot(state, def, def.checkpointSpawnM)
  state.checkpointName = "ACTIVE_BASE"
  event(events, { type = "BASE_ACTIVE", baseId = def.base.id })
  event(events, { type = "CHECKPOINT_CREATED", checkpoint = "ACTIVE_BASE" })
end

-- A special mission's own checkpoints (domain/story.lua, domain/attack.lua,
-- domain/duel.lua),
-- each made once, the moment it falls due, back in the refuge with
-- everything so far.
local function storyCheckpoints(state, def, events)
  for _, part in ipairs({ { state.story, St }, { state.attack, At }, { state.duel, Du } }) do
    local own, rules = part[1], part[2]
    if own then
      for _, id in ipairs(rules.dueCheckpoints(def, own, state.observations)) do
        own.checkpoints[id] = true
        state.checkpoint = snapshot(state, def, def.checkpointSpawnM)
        state.checkpointName = id
        event(events, { type = "CHECKPOINT_CREATED", checkpoint = id })
      end
    end
  end
end

local function trapSite(def, id)
  for _, site in ipairs(def.layout.trapSites) do
    if site.id == id then return site end
  end
  return nil
end

local function isArmed(state, id)
  return U.indexOf(state.armedTraps, id) ~= nil
end

-- Select a fresh set for the current epoch; nothing is spotted. Each
-- selected site waits until the player cannot see it: only then is the trap
-- set there (specs/difficulty.md#difficulty-changes).
selectTraps = function(state, def)
  state.armedTraps = P.selectTraps(def, state.epoch, def.encounter.difficulties.survival.traps)
  local waiting = {}
  for _, id in ipairs(state.armedTraps) do waiting[id] = true end
  state.traps = { lit = {}, spotted = {}, waiting = waiting, sprung = {} }
end

clearTraps = function(state)
  state.armedTraps = {}
  state.traps = { lit = {}, spotted = {}, waiting = {}, sprung = {} }
  state.disarm = nil
end

-- The selected traps already set: the ones that can trigger and be sensed.
local function setTraps(state)
  local waiting = state.traps.waiting or {}
  local set = {}
  for _, id in ipairs(state.armedTraps) do
    if not waiting[id] then set[#set + 1] = id end
  end
  return set
end

-- A waiting trap is set on the first update its site is out of sight
-- (seen[id] not true); absent sight reports, every one is set at once.
local function placeTraps(state, seen, events)
  local waiting = state.traps.waiting
  if not waiting then return end
  for _, id in ipairs(state.armedTraps) do
    if waiting[id] and not (seen and seen[id]) then
      waiting[id] = nil
      event(events, { type = "TRAP_SET", trapId = id })
    end
  end
end

-- A triggered or disarmed trap is spent until the next selection, and lies
-- there sprung till then (domain/snares.lua).
local function spendTrap(state, id)
  local kept = {}
  for _, t in ipairs(state.armedTraps) do
    if t ~= id then kept[#kept + 1] = t end
  end
  state.armedTraps = kept
  state.traps.lit[id] = nil
  state.traps.spotted[id] = nil
  if state.traps.waiting then state.traps.waiting[id] = nil end
  state.traps.sprung = state.traps.sprung or {}
  state.traps.sprung[id] = true
end

-- The nearest spotted, armed trap within disarm reach of X (horizontal).
local function disarmTarget(state, def, X)
  local best, bestD = nil, nil
  for _, id in ipairs(state.armedTraps) do
    if state.traps.spotted[id] then
      local d = S.distH(X, trapSite(def, id).centerM)
      if d <= def.encounter.trap.disarmReachM and (bestD == nil or d < bestD) then best, bestD = id, d end
    end
  end
  return best
end

-- The field kit as the engine holds it: the pistol rounds in the pack and
-- the brush patches cleared (a set of patch IDs). The engine owns both; the
-- mission keeps a copy so each checkpoint stores them with the base and the
-- ledger, and a restore hands them back (CHECKPOINT_RESTORED).
function M.syncKit(state, ammo, brushCleared)
  state.player.ammo = ammo
  local copy = {}
  for id, v in pairs(brushCleared or {}) do
    if v then copy[id] = true end
  end
  state.player.brushCleared = copy
end

-- Restore the latest checkpoint (after incapacitation). Health returns to
-- maximum, the epoch increases, clues, the story so far (domain/story.lua),
-- the truths seen (domain/truths.lua) and difficulty persist. The attack
-- goes back to what the checkpoint kept, until it is over
-- (domain/attack.lua), and the duel to what it kept, until Kauê has fallen
-- (domain/duel.lua).
function M.restoreCheckpoint(state, def, events)
  events = events or {}
  local cp = state.checkpoint
  local lost = state.observationCount - cp.observationCount
  state.dwell = nil
  state.phase = cp.phase
  state.base = U.deepcopy(cp.base)
  state.observations = U.deepcopy(cp.observations)
  state.observationCount = cp.observationCount
  state.player.health = def.encounter.player.health
  state.player.ammo = cp.ammo
  state.supplies = Sy.restore(def, cp.supplies)
  Lj.restore(state.lastjob, cp.lastjob)
  state.player.brushCleared = U.deepcopy(cp.brushCleared)
  state.epoch = state.epoch + 1
  state.retries = state.retries + 1
  state.disarm = nil
  St.interrupt(def, state.story, events, "RESTORE")
  At.restore(def, state.attack, cp.attack, events)
  Du.restore(def, state.duel, cp.duel, events)
  Sp.restore(def, state.spoof, events)
  Ou.restore(state.outsider)
  if state.difficulty == "survival" then
    selectTraps(state, def)
  else
    clearTraps(state)
  end
  event(events, { type = "CHECKPOINT_RESTORED", checkpoint = state.checkpointName,
                  spawnM = U.deepcopy(cp.spawnM), lost = lost, ammo = cp.ammo,
                  brushCleared = U.deepcopy(cp.brushCleared) })
  return events
end

-- The passive cover at X: a mark's own cover on a mark, else the regions.
local function passiveCover(state, def, X)
  for _, p in ipairs(pointsOf(state, def)) do
    if S.dist3(X, p.markM) <= def.rover.occupyRadiusM then return S.coverAt(def, X, p.id) end
  end
  return S.coverAt(def, X)
end

-- One simulation update. input:
--   dt, paused, X (player position), running, dodging, weaponDrawn,
--   damaged (a hostile hit landed this update), incapacitated,
--   velocityEN (horizontal velocity, for the hunch), seenTraps (set of
--   trap site IDs the player can see now; a waiting trap there stays unset),
--   indoors (true while the player is still in an interior, such as the
--   basement before the stairs take them out: X then stands in for them at
--   the base mark, and nothing is sighted from there; C4.7b),
--   attack (who the engine draws in the breach's attack: { people,
--   creatures, drawn }, domain/attack.lua),
--   kaue (Kauê's position the engine holds, or nil; domain/duel.lua).
-- Order: incapacity, protection, interruptions, then time completions.
-- Returns events and the passive coverage reading at X.

function M.update(state, def, input)
  local events = {}
  if input.paused or state.phase == "REPORT" or state.phase == "FINALE" then return events, nil end
  local dt = T.clampStep(input.dt or 0, def.timing.maxStepSeconds)
  local X = input.X
  state.elapsedActive = state.elapsedActive + dt
  state.difficultyTimeline[state.difficulty] = state.difficultyTimeline[state.difficulty] + dt

  if input.incapacitated then
    abortDwell(state, events, "INCAPACITATED")
    abortDisarm(state, events, "INCAPACITATED")
    St.interrupt(def, state.story, events, "INCAPACITATED")
    state.incapacitations = state.incapacitations + 1
    M.restoreCheckpoint(state, def, events)
    return events, nil
  end

  local protected = M.protects(state, def, X)
  if not input.indoors then
    if state.story then St.sight(def, state.story, X, events) end
    if state.truths then Tr.sight(def, state.truths, X, events) end
    if state.suspicion then
      local had = state.suspicion.raised
      Su.update(def, state.suspicion, state.truths, state.observations, events)
      -- A save from before C6.7 with its job done: there is more to measure.
      if state.suspicion.raised and not had and state.phase == "RETURN" then state.phase = "SURVEY" end
    end
    if state.outsider then Ou.update(def, state.outsider, X, events) end
    if state.lastjob then Lj.update(def, state.lastjob, X, events) end
    if state.attack then
      local a = input.attack or {}
      At.update(def, state.attack, state.difficulty, dt, X,
        { people = a.people, creatures = a.creatures, drawn = a.drawn, hurt = input.damaged and not protected }, events)
      storyCheckpoints(state, def, events)
    end
  end
  -- The duel: the jam's lesson, Kauê's coming, his lines (domain/duel.lua).
  local jammed = false
  if state.duel then
    local had = state.duel.came
    jammed = Du.update(def, state.duel, dt, X, input.kaue, events)
    -- He comes a few seconds after the jam's lesson: the KAUE checkpoint.
    if state.duel.came and not had then storyCheckpoints(state, def, events) end
  end

  -- Traps: out-of-sight sites are set, a trigger is damage this update,
  -- the hunch spots traps.
  placeTraps(state, input.seenTraps, events)
  local trapDamage = false
  local live = setTraps(state)
  if #live > 0 then
    local hit = not protected and P.trapTriggered(def, X, live)
    if hit then
      spendTrap(state, hit)
      state.trapStats.triggered = state.trapStats.triggered + 1
      trapDamage = true
      event(events, { type = "TRAP_TRIGGERED", trapId = hit })
    end
    if hit then live = setTraps(state) end
    local fired, shownId, shownS = P.hunchUpdate(def, state.traps.lit, X, input.velocityEN or { 0, 0 }, live)
    for _, id in ipairs(fired) do
      state.traps.spotted[id] = true
      event(events, { type = "HUNCH", trapId = id })
    end
    state.traps.shownId, state.traps.shownS = shownId, shownS
  else
    state.traps.shownId, state.traps.shownS = nil, nil
  end

  local damaged = (input.damaged or trapDamage) and not protected

  -- Passive coverage for the HUD, in every live phase. On a mark it reads
  -- the mark's own cover, the obstructed patch included, so the panel and an
  -- observation there agree (M3.1); elsewhere the cover regions.
  local coverage = S.grade(baseRecords(state, def), X, passiveCover(state, def, X), def.quality)
  if coverage.status == "OUT_OF_RANGE" and ACCEPTED_PHASES[state.phase] then
    state.history.outOfRange = true
  end

  -- The spoof (domain/spoof.lua): mission 5's planted spoofer takes the fix
  -- within its reach; while it holds, the reported position drifts off, the
  -- panel keeping its class and H/V while its baseline follows the false
  -- position.
  local spoofed = false
  if state.spoof and not input.indoors then
    if ACCEPTED_PHASES[state.phase] then Sp.approach(def, state.spoof, X, coverage.status, events) end
    local v = input.velocityEN or { 0, 0 }
    spoofed = Sp.update(def, state.spoof, dt, math.sqrt(v[1] * v[1] + v[2] * v[2]), events)
    if spoofed and coverage.baseId then
      local base = findBase(state, def, coverage.baseId)
      coverage.d = S.dist3(Sp.reported(def, state.spoof, X), base.markM)
    end
  end

  -- Occupation: interruptions first, then the sample, then completion.
  if state.dwell then
    local dw = state.dwell
    local p = S.findPoint(def, dw.pointId)
    local cause = nil
    if damaged then cause = "DAMAGE"
    elseif jammed then cause = "JAMMED"
    elseif spoofed then cause = "SPOOFED"
    elseif input.running or input.dodging then cause = "RUNNING"
    elseif input.weaponDrawn then cause = "WEAPON"
    elseif S.dist3(X, p.markM) > def.rover.occupyRadiusM then cause = "LEFT_TOLERANCE"
    end
    if cause then
      abortDwell(state, events, cause)
    else
      local sample = S.gradeWithBase(findBase(state, def, dw.baseId), X, S.coverAt(def, X, p.id), def.quality)
      if not S.isAccepted(sample.status) then
        if sample.status == "LOW_QUALITY" then notePatchRejection(state, def, X, p.id) end
        if sample.status == "OUT_OF_RANGE" then state.history.outOfRange = true end
        abortDwell(state, events, sample.status)
      else
        if sample.H > dw.worstH then dw.worstH = sample.H end
        if sample.V > dw.worstV then dw.worstV = sample.V end
        dw.lastD = sample.d
        dw.elapsed = dw.elapsed + dt
        if T.isComplete(dw.elapsed, Sky.dwellSeconds(def, p.coverClass), def.timing.completionEpsilonSeconds) then
          commitObservation(state, def, X, events)
          if state.attack then At.afterObservation(def, state.attack, state.observations, events) end
          if state.duel and Du.afterObservation(def, state.duel, state.observations, events) then
            Sp.start(def, state.spoof, events)
          end
          storyCheckpoints(state, def, events)
        end
      end
    end
  end

  -- Hand disarm: interruptions first, then completion.
  if state.disarm then
    local dis = state.disarm
    local cause = nil
    if damaged then cause = "DAMAGE"
    elseif input.running or input.dodging then cause = "RUNNING"
    elseif input.weaponDrawn then cause = "WEAPON"
    elseif S.distH(X, trapSite(def, dis.trapId).centerM) > def.encounter.trap.disarmReachM then cause = "LEFT_REACH"
    end
    if cause then
      abortDisarm(state, events, cause)
    else
      dis.elapsed = dis.elapsed + dt
      if T.isComplete(dis.elapsed, def.encounter.trap.disarmSeconds, def.timing.completionEpsilonSeconds) then
        spendTrap(state, dis.trapId)
        state.disarm = nil
        state.trapStats.disarmedByHand = state.trapStats.disarmedByHand + 1
        event(events, { type = "TRAP_DISARMED", trapId = dis.trapId, method = "HAND" })
      end
    end
  end

  -- Base setup: exit resets, staying inside accumulates.
  local b = state.base
  if b.state == "DEPLOYED" or b.state == "INITIALIZING" then
    if S.dist3(X, def.base.markM) <= def.base.setupRadiusM then
      b.state = "INITIALIZING"
      b.setupElapsed = b.setupElapsed + dt
      if T.isComplete(b.setupElapsed, def.base.setupSeconds, def.timing.completionEpsilonSeconds) then
        activateBase(state, def, events)
      end
    elseif b.state == "INITIALIZING" or b.setupElapsed > 0 then
      b.state = "DEPLOYED"
      b.setupElapsed = 0
      event(events, { type = "SETUP_RESET" })
    end
  end

  return events, coverage
end

-- Whether Kauê's shield jams the RTK solution now (domain/duel.lua): from
-- the filter's lock until the shield breaks. The RTK panel reads JAMMED once
-- the satellites are down to none (domain/hud.lua H.rtkPanel).
function M.jammed(state)
  local du = state.duel
  return du ~= nil and du.jamStarted == true and not du.broken and not du.ended
end

-- The satellites the pack tracks while the jam holds, falling to none over
-- its lesson; nil when no jam holds (domain/duel.lua).
function M.satellites(state, def)
  if not M.jammed(state) then return nil end
  return Du.satellites(def, state.duel)
end

-- Whether a counterfeit holds the fix now (domain/spoof.lua).
function M.spoofed(state)
  return Sp.spoofed(state.spoof)
end

-- The position the fix reports for a Surveyor at X: X itself unless spoofed.
function M.reported(state, def, X)
  if not M.spoofed(state) then return { X[1], X[2], X[3] or 0 } end
  return Sp.reported(def, state.spoof, X)
end

-- The nearest required point within the target radius, or nil.
local function targetPoint(state, def, X)
  local best, bestD = nil, nil
  for _, p in ipairs(pointsOf(state, def)) do
    local d = S.dist3(X, p.markM)
    if d <= def.rover.targetRadiusM and (bestD == nil or d < bestD) then best, bestD = p, d end
  end
  return best
end

-- The survey action E means at X (specs/controls-and-hud.md#input-arbitration):
-- nil outside survey context, where E is the native activation; otherwise
-- the action and its target, at the nearer of B01 and a required point
-- within the target radius. At B01 it is Install while the base is carried
-- and Submit after; a command that cannot succeed there returns its reason,
-- never another action. After a valid submission the survey is over and E is
-- the native activation again.
function M.surveyAction(state, def, X, kaueX)
  if state.phase == "REPORT" or state.phase == "FINALE" then return nil end
  -- C5.6: once Kauê is down, E by him kneels (domain/duel.lua).
  if state.duel and Du.kneelAt(def, state.duel, X, kaueX) then return "KNEEL", "KAUE" end
  -- C5.10: once the filter has locked, E on mission 5's planted spoofer
  -- finds it (domain/spoof.lua).
  if state.spoof and Sp.spooferAt(def, state.spoof, X) then return "FIND_SPOOFER", def.story.spoofer.id end
  -- C6.5: E by the outsider is hers: she stands clear of every mark.
  if state.outsider and Ou.at(def, state.outsider, X) then return "TALK", def.outsider.id end
  -- C6.8: E at the breach's beacon, and at its ammunition boxes.
  if state.attack then
    if At.beaconAt(def, state.attack, X) then return "LIGHT_BEACON", "BEACON" end
    local box = At.boxAt(def, X)
    if box then return "OPEN_BOX", box end
  end
  -- C7.1b: E at a bag that still has its bullets: it lies clear of every mark.
  if state.supplies then
    local bag = Sy.at(def, state.supplies, X)
    if bag then return "SEARCH_BAG", bag end
  end
  -- M4b.2, C7.11: E by a spotted snare that is still set starts or cancels
  -- its disarming; snares lie clear of every mark, clue and bag.
  local trap = disarmTarget(state, def, X)
  if trap then return "DISARM", trap end
  local dB = S.dist3(X, def.base.markM)
  local p = targetPoint(state, def, X)
  local atBase = dB <= def.rover.targetRadiusM
  if p and (not atBase or S.dist3(X, p.markM) < dB) then return "OBSERVE", p.id end
  if not atBase then return nil end
  if state.base.state == "CARRIED" then return "INSTALL", def.base.id end
  -- The final mission files no report (specs/divide.md#the-rules-for-the-domain).
  if state.duel then return nil end
  return "SUBMIT", def.base.id
end

-- Observation reasons, first that applies (specs/survey-model.md).
function M.observeReason(state, def, ctx)
  if ctx.incapacitated then return "INCAPACITATED" end
  if not ACCEPTED_PHASES[state.phase] then return "WRONG_PHASE" end
  local p = targetPoint(state, def, ctx.X)
  if not p then return "NO_TARGET" end
  if state.observations[p.id] then return "ALREADY_RECORDED", p end
  -- The breach's gap waits for the attack's end (domain/attack.lua).
  if state.attack and At.waits(def, state.attack, p.id) then return "ATTACK_UNFINISHED", p end
  -- No observation while Kauê's shield jams the solution (domain/duel.lua).
  if M.jammed(state) then return "JAMMED", p end
  -- Nor while a counterfeit holds the fix (domain/spoof.lua).
  if M.spoofed(state) then return "SPOOFED", p end
  if ctx.weaponDrawn then return "HANDS_BUSY", p end
  if ctx.running or ctx.dodging then return "RUNNING", p end
  if S.dist3(ctx.X, p.markM) > def.rover.occupyRadiusM then return "OUTSIDE_TOLERANCE", p end
  local sample = S.grade(baseRecords(state, def), ctx.X, S.coverAt(def, ctx.X, p.id), def.quality)
  if not S.isAccepted(sample.status) then return sample.status, p, sample end
  return nil, p, sample
end

local function missingIds(state, def)
  local missing = {}
  for _, p in ipairs(pointsOf(state, def)) do
    if not state.observations[p.id] then missing[#missing + 1] = p.id end
  end
  return missing
end

local CONSEQUENCE_ORDER = { "PATCH_OBSTRUCTION", "OUT_OF_RANGE_FOOTPRINT", "LONGEST_BASELINE" }

-- The debrief's planning comparison: the run's points from the alternative
-- mark. `status` says what that mark was: a lost one (Relay Valley's A01) or
-- the candidate not chosen (C2.2), with the chosen mark beside it.
local function planningOf(def, ids)
  local alt = def.planningAlternative
  if not alt then return nil end
  local plan = S.planning(def, alt, ids)
  plan.status = alt.status or "lost"
  if plan.status == "unchosen" then plan.chosenBaseId = def.base.id end
  return plan
end

local function buildReport(state, def)
  local ids = {}
  for _, p in ipairs(def.points) do
    if state.observations[p.id] then ids[#ids + 1] = p.id end
  end
  local obs, worstH, worstV, longest, longestBase, good = {}, 0, 0, 0, nil, 0
  for _, id in ipairs(ids) do
    local o = state.observations[id]
    obs[#obs + 1] = U.deepcopy(o)
    if o.H > worstH then worstH = o.H end
    if o.V > worstV then worstV = o.V end
    if o.baselineM > longest then longest, longestBase = o.baselineM, o.baseId end
    if o.class == "GOOD" then good = good + 1 end
  end
  local patchFirst = state.history.patchRejection and state.observations[def.obstructedPatch.pointId] ~= nil
  local primary
  if patchFirst then primary = CONSEQUENCE_ORDER[1]
  elseif state.history.outOfRange then primary = CONSEQUENCE_ORDER[2]
  else primary = CONSEQUENCE_ORDER[3] end
  return {
    missionId = def.missionId,
    completionPct = 100 * #ids / requiredCount(def),
    observations = obs,
    worstHMm = worstH, worstVMm = worstV,
    longestBaselineM = longest, longestBaselineBaseId = longestBase,
    goodCount = good,
    activeSeconds = state.elapsedActive,
    incapacitations = state.incapacitations,
    difficultySeconds = U.deepcopy(state.difficultyTimeline),
    lowestDifficulty = P.lowestLevel(state.difficultyTimeline, state.difficulty),
    kit = { roverReturned = true, baseOperational = state.base.state == "ACTIVE" },
    cluesFound = U.count(state.clues), cluesTotal = #def.clues,
    traps = U.deepcopy(state.trapStats),
    fenceLine = S.fenceLine(def, state.observations),
    planning = planningOf(def, ids),
    consequences = { primary, "REFERENCE_BIAS" },
    protagonist = state.protagonist,
    story = St.summary(def, state.story),
    truths = Tr.summary(def, state.truths),
    outsider = Ou.summary(def, state.outsider),
    suspicion = Su.summary(def, state.suspicion, state.observations),
    attack = At.summary(def, state.attack),
    spoof = Sp.summary(def, state.spoof),
    lastjob = Lj.summary(def, state.lastjob),
  }
end

-- Execute one command. cmd: {missionId, epoch, id, action, targetId}, and
-- for FILTER_PRESS `at` (where the check's sweep was, 0 to 1) and `t` (the
-- check's own seconds, the game being paused while it is open).
-- ctx: {X, weaponDrawn, running, dodging, incapacitated, pursued} (pursued:
-- a creature is after the Surveyor; domain/outsider.lua).
-- Returns {ok, reason, ignored, events, ...}.
function M.command(state, def, cmd, ctx)
  local events = {}
  if cmd.missionId ~= state.missionId then return { ok = false, reason = "WRONG_MISSION", ignored = true, events = events } end
  if cmd.epoch ~= state.epoch then return { ok = false, reason = "STALE_EPOCH", ignored = true, events = events } end
  if state.seenCommands[cmd.id] then return { ok = false, reason = "DUPLICATE_COMMAND", ignored = true, events = events } end
  state.seenCommands[cmd.id] = true
  local X = ctx.X

  if cmd.action == "INSTALL" then
    if ctx.incapacitated then return { ok = false, reason = "INCAPACITATED", events = events } end
    if state.base.state ~= "CARRIED" then return { ok = false, reason = "ALREADY_INSTALLED", events = events } end
    if state.phase ~= "APPROACH" then return { ok = false, reason = "WRONG_PHASE", events = events } end
    if S.dist3(X, def.base.markM) > def.base.installRadiusM then
      return { ok = false, reason = "INSTALL_WRONG_PLACE", events = events }
    end
    state.base.state = "DEPLOYED"
    state.base.setupElapsed = 0
    state.phase = "COMMISSION"
    event(events, { type = "BASE_DEPLOYED", baseId = def.base.id })
    return { ok = true, events = events }

  elseif cmd.action == "OBSERVE" then
    if state.dwell then
      local p = targetPoint(state, def, X)
      if p and p.id == state.dwell.pointId then
        state.dwell = nil
        event(events, { type = "DWELL_CANCELLED", pointId = p.id })
        return { ok = true, cancelled = true, events = events }
      end
    end
    local reason, p, sample = M.observeReason(state, def, ctx)
    if reason then
      if reason == "LOW_QUALITY" then notePatchRejection(state, def, X, p.id) end
      if reason == "OUT_OF_RANGE" then state.history.outOfRange = true end
      return { ok = false, reason = reason, pointId = p and p.id, events = events }
    end
    state.dwell = { pointId = p.id, baseId = sample.baseId, elapsed = 0,
                    worstH = sample.H, worstV = sample.V, lastD = sample.d }
    event(events, { type = "DWELL_STARTED", pointId = p.id, baseId = sample.baseId })
    return { ok = true, events = events }

  elseif cmd.action == "SUBMIT" then
    if ctx.incapacitated then return { ok = false, reason = "INCAPACITATED", events = events } end
    if state.phase == "REPORT" then return { ok = false, reason = "ALREADY_SUBMITTED", events = events } end
    if state.duel then return { ok = false, reason = "NO_REPORT", events = events } end
    if not ACCEPTED_PHASES[state.phase] then return { ok = false, reason = "WRONG_PHASE", events = events } end
    if S.dist3(X, def.base.markM) > def.base.submitRadiusM then
      return { ok = false, reason = "SUBMIT_WRONG_PLACE", events = events }
    end
    -- The job done and the old line not: not yet (domain/suspicion.lua).
    if Su.waits(def, state.suspicion, state.observations) then
      return { ok = false, reason = "OLD_LINE_UNMEASURED", events = events }
    end
    local missing = missingIds(state, def)
    if #missing > 0 then return { ok = false, reason = "MISSING_POINTS", missing = missing, events = events } end
    -- A special mission's report waits for its story (specs/watchpost.md).
    if state.story and not state.story.watched then
      return { ok = false, reason = "STORY_UNFINISHED", events = events }
    end
    if state.attack and not state.attack.ended then
      return { ok = false, reason = "ATTACK_UNFINISHED", events = events }
    end
    state.dwell = nil
    state.report = buildReport(state, def)
    state.phase = "REPORT"
    state.progression = true
    event(events, { type = "REPORT_READY" })
    return { ok = true, events = events, report = state.report }

  elseif cmd.action == "COLLECT_CLUE" then
    local clue = nil
    for _, k in ipairs(def.clues) do
      if k.id == cmd.targetId then clue = k end
    end
    if not clue then return { ok = false, reason = "NO_TARGET", events = events } end
    if S.dist3(X, clue.positionM) > def.rover.targetRadiusM then return { ok = false, reason = "NO_TARGET", events = events } end
    if state.clues[clue.id] then return { ok = false, reason = "ALREADY_RECORDED", events = events } end
    state.clues[clue.id] = true
    event(events, { type = "CLUE_FOUND", clueId = clue.id })
    return { ok = true, events = events }

  elseif cmd.action == "FIND_BODY" or cmd.action == "PLAY_DRIVE" then
    if not state.story then return { ok = false, reason = "NO_TARGET", events = events } end
    if ctx.incapacitated then return { ok = false, reason = "INCAPACITATED", events = events } end
    local ok, reason
    if cmd.action == "FIND_BODY" then
      ok, reason = St.findBody(def, state.story, cmd.targetId, X, events)
      if ok then storyCheckpoints(state, def, events) end
    else
      ok, reason = St.play(def, state.story, X, events)
    end
    return { ok = ok, reason = reason, events = events }

  elseif cmd.action == "VIDEO_ENDED" then
    -- The engine reports the video's window closed after its last frame.
    if not state.story then return { ok = false, reason = "NO_TARGET", ignored = true, events = events } end
    local ok, reason = St.ended(def, state.story, events)
    return { ok = ok, reason = reason, ignored = not ok or nil, events = events }

  elseif cmd.action == "LIGHT_BEACON" or cmd.action == "OPEN_BOX" then
    -- E at the breach's beacon or at one of its boxes (domain/attack.lua).
    if not state.attack then return { ok = false, reason = "NO_TARGET", events = events } end
    if ctx.incapacitated then return { ok = false, reason = "INCAPACITATED", events = events } end
    local ok, reason
    if cmd.action == "OPEN_BOX" then
      ok, reason = At.open(def, state.attack, cmd.targetId, X, events)
      if ok then state.player.ammo = def.attack.packRounds end
    else
      ok, reason = At.light(def, state.attack, X, events)
    end
    return { ok = ok, reason = reason, events = events }

  elseif cmd.action == "SEARCH_BAG" then
    -- E at a bag with bullets (domain/supply.lua).
    if not state.supplies then return { ok = false, reason = "NO_TARGET", events = events } end
    if ctx.incapacitated then return { ok = false, reason = "INCAPACITATED", events = events } end
    local ok, reason, ammo = Sy.take(def, state.supplies, cmd.targetId, X, state.player.ammo, events)
    if ok then state.player.ammo = ammo end
    return { ok = ok, reason = reason, events = events }

  elseif cmd.action == "BREACH_DOWN" then
    -- The engine reports a creature of the attack brought down.
    if not state.attack then return { ok = false, reason = "NO_TARGET", ignored = true, events = events } end
    local ok, reason = At.defeat(def, state.attack, cmd.targetId, events)
    return { ok = ok, reason = reason, ignored = not ok or nil, events = events }

  elseif cmd.action == "KAUE_HIT" then
    -- The engine reports a hit on Kauê, with the tool as its target
    -- (domain/duel.lua).
    if not state.duel then return { ok = false, reason = "NO_TARGET", ignored = true, events = events } end
    local ok, reason = Du.hit(def, state.duel, state.difficulty, cmd.targetId, events)
    if ok then storyCheckpoints(state, def, events) end
    return { ok = ok, reason = reason, ignored = not ok or nil, events = events }

  elseif cmd.action == "KNEEL" then
    -- E by Kauê once he is down. ctx.kaue: his position.
    if not state.duel then return { ok = false, reason = "NO_TARGET", events = events } end
    if ctx.incapacitated then return { ok = false, reason = "INCAPACITATED", events = events } end
    local ok, reason = Du.kneel(def, state.duel, X, ctx.kaue, events)
    if ok then state.dwell = nil end
    return { ok = ok, reason = reason, events = events }

  elseif cmd.action == "ACCOUNT_ENDED" then
    -- The engine reports the account's last page closed: the game's end.
    if not state.duel then return { ok = false, reason = "NO_TARGET", ignored = true, events = events } end
    local ok, reason = Du.accountEnded(def, state.duel, events)
    if ok then
      state.dwell = nil
      state.phase = "FINALE"
      state.progression = true
      state.finale = { missionId = def.missionId, difficulty = state.difficulty, incapacitations = state.incapacitations,
                       activeSeconds = state.elapsedActive, observations = state.observationCount,
                       protagonist = state.protagonist, duel = Du.summary(def, state.duel) }
    end
    return { ok = ok, reason = reason, ignored = not ok or nil, events = events }

  elseif cmd.action == "FILTER_PRESS" then
    -- Space in the solution check (domain/spoof.lua). A lock in the
    -- divide starts the jam (domain/duel.lua).
    if not state.spoof then return { ok = false, reason = "NO_TARGET", ignored = true, events = events } end
    local ok, reason = Sp.press(def, state.spoof, state.difficulty, cmd.at, cmd.t, events)
    if ok and state.spoof.locked and state.duel then Du.filterLocked(def, state.duel, events) end
    return { ok = ok, reason = reason, ignored = not ok or nil, events = events }

  elseif cmd.action == "CHECK_CLOSED" then
    -- The engine reports the solution check closed with the spoof on.
    if not state.spoof then return { ok = false, reason = "NO_TARGET", ignored = true, events = events } end
    local ok, reason = Sp.close(def, state.spoof, events)
    return { ok = ok, reason = reason, ignored = not ok or nil, events = events }

  elseif cmd.action == "FIND_SPOOFER" then
    -- E on mission 5's planted spoofer, once the filter has locked.
    if not state.spoof then return { ok = false, reason = "NO_TARGET", events = events } end
    if ctx.incapacitated then return { ok = false, reason = "INCAPACITATED", events = events } end
    local ok, reason = Sp.find(def, state.spoof, cmd.targetId, X, events)
    return { ok = ok, reason = reason, events = events }

  elseif cmd.action == "TALK" then
    -- E by the outsider (domain/outsider.lua).
    if not state.outsider then return { ok = false, reason = "NO_TARGET", events = events } end
    if ctx.incapacitated then return { ok = false, reason = "INCAPACITATED", events = events } end
    local ok, reason = Ou.talk(def, state.outsider, X, ctx.pursued, events)
    return { ok = ok, reason = reason, events = events }

  elseif cmd.action == "TALK_ENDED" or cmd.action == "TALK_LEFT" then
    -- The engine reports her window closed, after its last page or before.
    if not state.outsider then return { ok = false, reason = "NO_TARGET", ignored = true, events = events } end
    local ok, reason = Ou.close(def, state.outsider, cmd.action == "TALK_ENDED", events)
    return { ok = ok, reason = reason, ignored = not ok or nil, events = events }

  elseif cmd.action == "SOLVE" then
    -- The journal: a truth mission's records put in order (domain/puzzle.lua).
    -- Knowledge: the report already filed learns it too.
    if not state.truths then return { ok = false, reason = "NOT_OFFERED", ignored = true, events = events } end
    local ok, reason = Tr.solve(def, state.truths, cmd.order, events)
    if ok and state.report and state.report.truths then state.report.truths.solved = true end
    return { ok = ok, reason = reason, ignored = not ok or nil, events = events }

  elseif cmd.action == "DISARM" then
    if ctx.incapacitated then return { ok = false, reason = "INCAPACITATED", events = events } end
    local id = disarmTarget(state, def, X)
    if state.disarm and id == state.disarm.trapId then
      state.disarm = nil
      event(events, { type = "DISARM_CANCELLED", trapId = id })
      return { ok = true, cancelled = true, events = events }
    end
    if not id then return { ok = false, reason = "NO_TARGET", events = events } end
    if ctx.weaponDrawn then return { ok = false, reason = "HANDS_BUSY", trapId = id, events = events } end
    if ctx.running or ctx.dodging then return { ok = false, reason = "RUNNING", trapId = id, events = events } end
    if state.dwell then return { ok = false, reason = "BUSY", trapId = id, events = events } end
    state.disarm = { trapId = id, elapsed = 0 }
    event(events, { type = "DISARM_STARTED", trapId = id })
    return { ok = true, events = events }

  elseif cmd.action == "TRAP_HIT" then
    -- A pistol round has hit a trap (domain/snares.lua). Only a spotted,
    -- armed trap reacts; anything else is ignored.
    local id = cmd.targetId
    if not (isArmed(state, id) and state.traps.spotted[id]) then
      return { ok = false, reason = "NO_TARGET", ignored = true, events = events }
    end
    spendTrap(state, id)
    if state.disarm and state.disarm.trapId == id then state.disarm = nil end
    state.trapStats.disarmedByShot = state.trapStats.disarmedByShot + 1
    event(events, { type = "TRAP_DISARMED", trapId = id, method = "SHOT" })
    return { ok = true, events = events }
  end

  if cmd.action == "CHOOSE_PROTAGONIST" then
    -- Once per game: a new game is the only way to change it.
    if state.protagonist then return { ok = false, reason = "ALREADY_CHOSEN", events = events } end
    if not M.PROTAGONISTS[cmd.targetId] then return { ok = false, reason = "NO_TARGET", events = events } end
    state.protagonist = cmd.targetId
    event(events, { type = "PROTAGONIST_CHOSEN", protagonist = cmd.targetId })
    return { ok = true, events = events }
  end
  return { ok = false, reason = "UNKNOWN_ACTION", events = events }
end

-- Difficulty is a setting, not checkpoint state.
function M.setDifficulty(state, def, level)
  if not P.isLevel(level) then return false, "UNKNOWN_DIFFICULTY" end
  local change = P.populationChange(def, state.difficulty, level)
  local wasSurvival = state.difficulty == "survival"
  state.difficulty = level
  if level == "survival" and not wasSurvival then
    selectTraps(state, def)
  elseif level ~= "survival" then
    clearTraps(state)
  end
  return true, change
end

-- Manual saves are accepted only while protected.
function M.canSave(def, X, state)
  if state then return M.protects(state, def, X) end
  return M.isProtected(def, X)
end

function M.save(state)
  local data = U.deepcopy(state)
  data.saveVersion = M.SAVE_VERSION
  return data
end

-- Load a save: unknown versions are refused and the data left untouched.
-- Any in-flight occupation is discarded and the epoch increases.
function M.load(def, data)
  if type(data) ~= "table" or data.saveVersion ~= M.SAVE_VERSION then
    return nil, "UNSUPPORTED_SAVE"
  end
  if data.missionId ~= def.missionId then return nil, "WRONG_MISSION" end
  local state = U.deepcopy(data)
  state.traps.waiting = state.traps.waiting or {}
  local events = {}
  if state.dwell then
    event(events, { type = "DWELL_INTERRUPTED", pointId = state.dwell.pointId, cause = "LOAD" })
    state.dwell = nil
  end
  if state.disarm then
    event(events, { type = "DISARM_INTERRUPTED", trapId = state.disarm.trapId, cause = "LOAD" })
    state.disarm = nil
  end
  St.interrupt(def, state.story, events, "LOAD")
  -- A save from before the outsider (C6.5): she has not been met.
  if state.outsider == nil then state.outsider = Ou.new(def) end
  Ou.restore(state.outsider)
  -- A save from before the bags (C7.1b): none has been searched.
  if state.supplies == nil then state.supplies = Sy.new(def) end
  -- A save from before the attack (C6.8): the rescue of before is not
  -- carried on. With the strip measured the fence falls again; with the
  -- gap's posts marked it is over.
  if def.attack and state.attack == nil then
    state.attack = At.new(def)
    local old = state.rescue
    if old and old.started then
      At.afterObservation(def, state.attack, state.observations, {})
      state.attack.checkpoints.BREACH = true
      if old.ended then state.attack.ended, state.attack.sighted = true, old.sighted == true end
    end
    state.checkpoint.attack = At.snapshot(state.attack)
    if state.checkpointName == "HALF" then state.checkpointName = "BREACH" end
    state.rescue, state.checkpoint.rescue = nil, nil
  end
  -- A save from before the old line (C6.7): the sites already seen have been
  -- thought about, and the next update raises it if the job is done.
  if state.suspicion == nil then
    state.suspicion = Su.new(def)
    if state.suspicion then state.suspicion.thoughts = state.truths.count end
  end
  -- A save from before the spoof (C5.10): mission 5's spoof is already beaten
  -- when a mark within the spoofer's reach is recorded; mission 10's once
  -- Kauê has come, and his jam is on.
  if state.spoof == nil then
    state.spoof = Sp.new(def)
    if state.spoof then
      for _, o in pairs(state.observations) do
        local p = S.findPoint(def, o.pointId)
        if p and Sp.withinReach(def, p.markM) then state.spoof.started, state.spoof.locked = true, true end
      end
    end
  end
  -- The check's window opens again from its first sweep: a miss before the
  -- save does not hold it.
  if state.spoof then state.spoof.missAt = nil end
  local du = state.duel
  if du and du.came and du.jamStarted == nil then
    du.spoofed, du.jamStarted, du.jamClock, du.jamSeen, du.revealClock = true, true, def.duel.jam.lessonSeconds, true, 0
    if state.spoof then state.spoof.started, state.spoof.locked = true, true end
  end
  if du then du.burstLeft, du.bursts = du.burstLeft or 0, du.bursts or 0 end   -- a save from before C6.9
  state.epoch = state.epoch + 1
  return state, events
end

return M
