-- Mission rules (specs/field-mission.md, specs/survey-model.md).
-- The mission owns the objective ledger. State is a plain table that
-- serializes with onSave. Functions return codes and numbers, never text.
local S = require("domain.survey")
local T = require("domain.timer")
local P = require("domain.perils")
local U = require("domain.util")

local M = {}

M.SAVE_VERSION = 1

local ACCEPTED_PHASES = { SURVEY = true, RETURN = true }

local function requiredCount(def) return #def.points end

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

-- Checkpoint snapshot: equipment, health, brush, ammunition, base and ledger
-- together. Clues and the difficulty are deliberately outside it.
local function snapshot(state, def, spawn)
  return {
    phase = state.phase,
    base = U.deepcopy(state.base),
    observations = U.deepcopy(state.observations),
    observationCount = state.observationCount,
    ammo = state.player.ammo,
    brushCleared = U.deepcopy(state.player.brushCleared),
    spawnM = U.deepcopy(spawn),
  }
end

-- opts.difficulty: initial level (default from the fixture).
-- opts.extraBases: additional bases {id, markM, registeredM, rangeM, active}
-- for multi-base missions (F12).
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
    player = { health = def.encounter.player.health, ammo = def.encounter.pistol.rounds, brushCleared = {} },
    history = { patchRejection = false, outOfRange = false },
    progression = false,
    report = nil,
  }
  if def.base.permanent then
    state.base.state = "ACTIVE"
    state.phase = "SURVEY"
  end
  if level == "survival" then
    state.armedTraps = P.selectTraps(def, state.epoch, def.encounter.difficulties.survival.traps)
  end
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

local function notePatchRejection(state, def, X, pointId)
  if def.obstructedPatch and pointId == def.obstructedPatch.pointId and S.inPatch(def, X) then
    state.history.patchRejection = true
  end
end

local function commitObservation(state, def, events)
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
  if state.observationCount == requiredCount(def) then
    state.phase = "RETURN"
    event(events, { type = "RETURN_PROMPT" })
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

-- Restore the latest checkpoint (after incapacitation). Health returns to
-- maximum, the epoch increases, clues and difficulty persist.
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
  state.player.brushCleared = U.deepcopy(cp.brushCleared)
  state.epoch = state.epoch + 1
  state.retries = state.retries + 1
  if state.difficulty == "survival" then
    state.armedTraps = P.selectTraps(def, state.epoch, def.encounter.difficulties.survival.traps)
  else
    state.armedTraps = {}
  end
  event(events, { type = "CHECKPOINT_RESTORED", checkpoint = state.checkpointName,
                  spawnM = U.deepcopy(cp.spawnM), lost = lost })
  return events
end

-- One simulation update. input:
--   dt, paused, X (player position), running, dodging, weaponDrawn,
--   damaged (a hostile hit landed this update), incapacitated.
-- Order: incapacity, protection, interruptions, then time completions.
-- Returns events and the passive coverage reading at X.
function M.update(state, def, input)
  local events = {}
  if input.paused or state.phase == "REPORT" then return events, nil end
  local dt = T.clampStep(input.dt or 0, def.timing.maxStepSeconds)
  local X = input.X
  state.elapsedActive = state.elapsedActive + dt
  state.difficultyTimeline[state.difficulty] = state.difficultyTimeline[state.difficulty] + dt

  if input.incapacitated then
    abortDwell(state, events, "INCAPACITATED")
    state.incapacitations = state.incapacitations + 1
    M.restoreCheckpoint(state, def, events)
    return events, nil
  end

  local protected = M.isProtected(def, X)
  local damaged = input.damaged and not protected

  -- Passive coverage for the HUD, in every live phase.
  local coverage = S.grade(baseRecords(state, def), X, S.regionCover(def, X), def.quality)
  if coverage.status == "OUT_OF_RANGE" and ACCEPTED_PHASES[state.phase] then
    state.history.outOfRange = true
  end

  -- Occupation: interruptions first, then the sample, then completion.
  if state.dwell then
    local dw = state.dwell
    local p = S.findPoint(def, dw.pointId)
    local cause = nil
    if damaged then cause = "DAMAGE"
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
        if T.isComplete(dw.elapsed, def.rover.dwellSeconds, def.timing.completionEpsilonSeconds) then
          commitObservation(state, def, events)
        end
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

-- The nearest required point within the target radius, or nil.
local function targetPoint(def, X)
  local best, bestD = nil, nil
  for _, p in ipairs(def.points) do
    local d = S.dist3(X, p.markM)
    if d <= def.rover.targetRadiusM and (bestD == nil or d < bestD) then best, bestD = p, d end
  end
  return best
end

-- Observation reasons, first that applies (specs/survey-model.md).
function M.observeReason(state, def, ctx)
  if ctx.incapacitated then return "INCAPACITATED" end
  if not ACCEPTED_PHASES[state.phase] then return "WRONG_PHASE" end
  local p = targetPoint(def, ctx.X)
  if not p then return "NO_TARGET" end
  if state.observations[p.id] then return "ALREADY_RECORDED", p end
  if ctx.weaponDrawn then return "HANDS_BUSY", p end
  if ctx.running or ctx.dodging then return "RUNNING", p end
  if S.dist3(ctx.X, p.markM) > def.rover.occupyRadiusM then return "OUTSIDE_TOLERANCE", p end
  local sample = S.grade(baseRecords(state, def), ctx.X, S.coverAt(def, ctx.X, p.id), def.quality)
  if not S.isAccepted(sample.status) then return sample.status, p, sample end
  return nil, p, sample
end

local function missingIds(state, def)
  local missing = {}
  for _, p in ipairs(def.points) do
    if not state.observations[p.id] then missing[#missing + 1] = p.id end
  end
  return missing
end

local CONSEQUENCE_ORDER = { "PATCH_OBSTRUCTION", "OUT_OF_RANGE_FOOTPRINT", "LONGEST_BASELINE" }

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
    fenceLine = S.fenceLine(def, state.observations),
    planning = S.planning(def, def.planningAlternative, ids),
    consequences = { primary, "REFERENCE_BIAS" },
  }
end

-- Execute one command. cmd: {missionId, epoch, id, action, targetId}.
-- ctx: {X, weaponDrawn, running, dodging, incapacitated}.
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
      local p = targetPoint(def, X)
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
    if not ACCEPTED_PHASES[state.phase] then return { ok = false, reason = "WRONG_PHASE", events = events } end
    if S.dist3(X, def.base.markM) > def.base.submitRadiusM then
      return { ok = false, reason = "SUBMIT_WRONG_PLACE", events = events }
    end
    local missing = missingIds(state, def)
    if #missing > 0 then return { ok = false, reason = "MISSING_POINTS", missing = missing, events = events } end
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
    state.armedTraps = P.selectTraps(def, state.epoch, def.encounter.difficulties.survival.traps)
  elseif level ~= "survival" then
    state.armedTraps = {}
  end
  return true, change
end

-- Manual saves are accepted only while protected.
function M.canSave(def, X)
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
  local events = {}
  if state.dwell then
    event(events, { type = "DWELL_INTERRUPTED", pointId = state.dwell.pointId, cause = "LOAD" })
    state.dwell = nil
  end
  state.epoch = state.epoch + 1
  return state, events
end

return M
