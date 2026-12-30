-- The attack of the breach mission (specs/breach.md#the-attack, mission 9):
-- the fence falls once given points are accepted and the lamps go out with
-- it; creatures pour over the bridge for three minutes while the quarter's
-- people run for the hall; then a beacon is lit, soldiers clear the quarter
-- and it is over. Pure data and rules; domain/mission.lua calls these from
-- its commands and its update.
--
-- Everyone here is simulated, near the Surveyor or not: the engine moves an
-- actor only within about 100 m of the player, and the quarter is larger. The
-- engine draws whoever is near (scripts/datum/attack.lua) and reports where
-- they really are; those positions stand. The rest walk here.
--
-- A child is never hurt: no creature ever goes for one (the owner's rule).
local S = require("domain.survey")
local P = require("domain.perils")
local C = require("domain.creature")
local U = require("domain.util")

local At = {}

-- People walk along the lane when they reach it within this of its line.
At.ON_LANE_M = 3.0
At.LANE_AHEAD_M = 6.0
-- Once lit, whoever is still on the way after this is taken as arrived.
At.LAST_SECONDS = 75
-- The soldiers come down the street for at least this long, whatever is left.
At.SWEEP_SECONDS = 14
-- New creatures come this much sooner or later than every everySeconds, in turn.
local JITTER = { 0.8, 1.2, 1.0, 0.7, 1.3 }

-- ------------------------------------------------------------ the definition

-- Everyone in the definition, in order: { id, groupId, houseId, adult, lane }.
-- lane: how far off the lane's middle they run, so that they do not bunch.
local PEOPLE = setmetatable({}, { __mode = "k" })
function At.people(def)
  if PEOPLE[def.attack] then return PEOPLE[def.attack] end
  local out = {}
  for _, g in ipairs(def.attack.groups) do
    for k = 1, g.adults + g.children do
      out[#out + 1] = { id = ("%s.%d"):format(g.id, k), groupId = g.id, houseId = g.houseId, adult = k <= g.adults,
                        toGap = g.toGap == true, lane = ((#out * 2) % 5 - 2) * 0.7, n = #out + 1 }
    end
  end
  PEOPLE[def.attack] = out
  return out
end

local function byId(list, id)
  for _, x in ipairs(list) do if x.id == id then return x end end
  return nil
end

function At.levelOf(def, level) return def.attack.levels[level] end

-- The kind of the n-th creature of a level's stream over the bridge, the late
-- ones aside: the stream's, round and round.
function At.species(def, level, n)
  local stream = def.attack.levels[level].stream
  return stream[(n - 1) % #stream + 1]
end

-- The late one due by now (specs/breach.md#the-numbers), or nil.
function At.lateDue(def, at, level)
  local late = def.attack.levels[level].late[(at.late or 0) + 1]
  return late and at.clock >= late.afterSeconds and late.species or nil
end

-- The attack's state of a definition with an `attack` section, else nil.
--   people:    person ID -> { s = "OUT" | "SAVED" | "KILLED", X, held }; none yet: indoors
--   creatures: the living, ID -> { X, n, species, strike = { id, t }, feed }
--   made, late: how many have come over the bridge, and how many of them were late ones
function At.new(def)
  if not def.attack then return nil end
  return { started = false, clock = 0, charged = false, lit = false, litFor = 0, soldiers = false, ended = false,
           people = {}, creatures = {}, made = 0, late = 0, nextIn = 0, shotIn = 0, lighting = nil, kits = {}, seen = 0, said = {},
           sighted = false, checkpoints = {} }
end

-- Whether the hall's lamps are out, and with them the refuge.
function At.dark(at) return at ~= nil and at.started and not at.ended end

-- The definition as a creature of the attack sees it: no refuge anywhere.
function At.darkDef(def)
  local out = {}
  for k, v in pairs(def) do out[k] = v end
  out.clearing = { centerM = def.clearing.centerM, radiusM = -1, penumbraRadiusM = -1, sunLevel = def.clearing.sunLevel,
                   penumbraSunLevel = def.clearing.penumbraSunLevel }
  return out
end

-- ------------------------------------------------------------ ways

local function towards(X, goal, d)
  local dx, dy = goal[1] - X[1], goal[2] - X[2]
  local len = math.sqrt(dx * dx + dy * dy)
  if len <= d or len < 1e-9 then return { goal[1], goal[2], goal[3] or X[3] or 0 } end
  local k = d / len
  return { X[1] + dx * k, X[2] + dy * k, (X[3] or 0) + ((goal[3] or 0) - (X[3] or 0)) * k }
end

-- The lane's nearest point to X: its leg, the share along it, the distance.
local function onLane(def, X)
  local lane = def.layout.laneM
  local leg, share, best = 1, 0, math.huge
  for i = 1, #lane - 1 do
    local a, b = lane[i], lane[i + 1]
    local ex, ey = b[1] - a[1], b[2] - a[2]
    local t = math.max(0, math.min(1, ((X[1] - a[1]) * ex + (X[2] - a[2]) * ey) / (ex * ex + ey * ey)))
    local d = math.sqrt((a[1] + ex * t - X[1]) ^ 2 + (a[2] + ey * t - X[2]) ^ 2)
    if d < best then leg, share, best = i, t, d end
  end
  return leg, share, best
end

-- The point `ahead` metres along the lane from (leg, share), towards the
-- fence for dir 1 and the hall for dir -1, `side` metres off its middle.
local function along(def, leg, share, ahead, dir, side)
  local lane = def.layout.laneM
  while true do
    local a, b = lane[leg], lane[leg + 1]
    local len = S.distH(a, b)
    local left = dir > 0 and (1 - share) * len or share * len
    if ahead <= left or (dir > 0 and leg == #lane - 1) or (dir < 0 and leg == 1) then
      local t = share + dir * math.min(ahead, left) / len
      local ux, uy = (b[1] - a[1]) / len, (b[2] - a[2]) / len
      return { a[1] + (b[1] - a[1]) * t - uy * side, a[2] + (b[2] - a[2]) * t + ux * side, a[3] + (b[3] - a[3]) * t }
    end
    ahead = ahead - left
    leg, share = leg + dir, dir > 0 and 0 or 1
  end
end

-- Where someone at X runs next on their way to the hall: to the lane, along
-- it, then across the yard and in at the door.
function At.wayHome(def, X, side)
  local hall, r = def.attack.hall, def.clearing.radiusM
  if S.distH(X, hall.doorM) <= 1.5 or (math.abs(X[1] - hall.doorM[1]) < 1.5 and X[2] >= hall.doorM[2] - 0.5) then
    return hall.insideM
  end
  if S.distH(X, def.clearing.centerM) <= r + 4 then return hall.doorM end
  local leg, share, off = onLane(def, X)
  if off > At.ON_LANE_M then
    -- To the lane, slanting towards the hall.
    return along(def, leg, share, math.min(off * 0.6, 14), -1, side or 0)
  end
  return along(def, leg, share, At.LANE_AHEAD_M, -1, side or 0)
end

-- ------------------------------------------------------------ the fall

-- Once every point of afterPointIds is accepted, the fence falls and the
-- lamps go out: true when they did now.
function At.afterObservation(def, at, observations, events)
  if at.started then return false end
  for _, id in ipairs(def.attack.afterPointIds) do
    if not observations[id] then return false end
  end
  at.started, at.clock = true, 0
  at.made, at.late, at.nextIn = 0, 0, 0
  events[#events + 1] = { type = "ATTACK_STARTED", attack = def.attack.kind }
  return true
end

-- ------------------------------------------------------------ the count

function At.count(def, at)
  local saved, killed, total = 0, 0, 0
  for _, p in ipairs(At.people(def)) do
    total = total + 1
    local s = at.people[p.id]
    if s and s.s == "SAVED" then saved = saved + 1 elseif s and s.s == "KILLED" then killed = killed + 1 end
  end
  return saved, killed, total
end

function At.outside(at)
  local n = 0
  for _, p in pairs(at.people) do if p.s == "OUT" then n = n + 1 end end
  return n
end

function At.alive(at) return U.count(at.creatures) end

-- ------------------------------------------------------------ the creatures

-- How a creature chooses, without a random number: IDs in their order.
local function creatureIds(at)
  local ids = {}
  for id in pairs(at.creatures) do ids[#ids + 1] = id end
  table.sort(ids, function(a, b) return at.creatures[a].n < at.creatures[b].n end)
  return ids
end

-- Whom a creature at X goes for: the nearest adult outside, or nil for the
-- Surveyor when nobody is nearer. Someone already in another's jaws is
-- nobody's any more.
function At.prey(def, at, X, surveyorX, me)
  local taken = {}
  for id, c in pairs(at.creatures) do if c.strike and id ~= me then taken[c.strike.id] = true end end
  local best, bestD = nil, surveyorX and S.distH(X, surveyorX) or math.huge
  for _, p in ipairs(At.people(def)) do
    local s = at.people[p.id]
    if p.adult and s and s.s == "OUT" and not taken[p.id] then
      local d = S.distH(X, s.X)
      if d < bestD then best, bestD = p.id, d end
    end
  end
  return best
end

local function letGo(at, c, events)
  if not c.strike then return end
  local p = at.people[c.strike.id]
  if p and p.s == "OUT" then
    p.held = nil
    events[#events + 1] = { type = "PERSON_FREED", personId = c.strike.id }
  end
  c.strike = nil
end

-- The engine reports a creature brought down by the Surveyor.
function At.defeat(def, at, id, events)
  local c = at.creatures[id]
  if not c then return false, "NO_TARGET" end
  letGo(at, c, events)
  at.creatures[id] = nil
  events[#events + 1] = { type = "CREATURE_DEFEATED", creatureId = id }
  return true
end

-- ------------------------------------------------------------ the beacon

-- E by the beacon: ok, reason. Charged, it takes lightSeconds beside it.
function At.light(def, at, X, events)
  if not at.started or at.lit or S.dist3(X, def.attack.beacon.positionM) > def.rover.targetRadiusM then
    return false, "NO_TARGET"
  end
  if not at.charged then return false, "BEACON_CHARGING" end
  if at.lighting then return true end
  at.lighting = 0
  events[#events + 1] = { type = "BEACON_LIGHTING" }
  return true
end

function At.beaconAt(def, at, X)
  return at.started and not at.lit and S.dist3(X, def.attack.beacon.positionM) <= def.rover.targetRadiusM
end

-- ------------------------------------------------------------ the boxes

-- The ammunition box E would open from X: the nearest within reach, or nil.
function At.boxAt(def, X)
  local best, bestD = nil, nil
  for _, b in ipairs(def.attack.boxes) do
    local d = S.dist3(X, b.positionM)
    if d <= def.rover.targetRadiusM and (not bestD or d < bestD) then best, bestD = b.id, d end
  end
  return best
end

-- E at a box: the pack filled, and at a first-aid kit some health, again
-- only after a while.
function At.open(def, at, id, X, events)
  local b = byId(def.attack.boxes, id)
  if not b or S.dist3(X, b.positionM) > def.rover.targetRadiusM then return false, "NO_TARGET" end
  local health = nil
  if b.kit and (at.kits[id] or 0) <= 0 then
    health = def.attack.kit.health
    at.kits[id] = def.attack.kit.againSeconds
  end
  events[#events + 1] = { type = "BOX_OPENED", boxId = id, rounds = def.attack.packRounds, health = health }
  return true
end

-- ------------------------------------------------------------ the update

local function release(def, at, level, events)
  local L = def.attack.levels[level]
  local late = At.lateDue(def, at, level)
  at.made, at.late = at.made + 1, (at.late or 0) + (late and 1 or 0)
  local id, species = ("C%03d"):format(at.made), late or At.species(def, level, at.made - at.late)
  at.creatures[id] = { X = U.deepcopy(def.attack.bridgeM[1]), n = at.made, species = species }
  -- The first ones come in a rush; then one every everySeconds or so.
  local rush = (at.burst or 0) > 1
  at.burst = math.max(0, (at.burst or 0) - 1)
  at.nextIn = rush and 1.0 or L.everySeconds * JITTER[at.made % #JITTER + 1]
  events[#events + 1] = { type = "CREATURE_RELEASED", creatureId = id, species = species, fromM = def.attack.bridgeM[1] }
end

local function kill(def, at, p, creatureId, surveyorX, events)
  local s = at.people[p.id]
  s.s, s.held = "KILLED", nil
  local inSight = surveyorX ~= nil and S.distH(surveyorX, s.X) <= def.attack.people.witnessM
  events[#events + 1] = { type = "PERSON_KILLED", personId = p.id, creatureId = creatureId, atM = U.deepcopy(s.X), inSight = inSight }
  if not inSight then return end
  at.seen = at.seen + 1
  for n, count in ipairs(def.attack.rageAt) do
    if at.seen >= count and not at.said[n] then
      at.said[n] = true
      events[#events + 1] = { type = "RAGE", attack = def.attack.kind, n = n }
    end
  end
end

local function save(at, id, events)
  local s = at.people[id]
  s.s, s.held = "SAVED", nil
  events[#events + 1] = { type = "PERSON_SAVED", personId = id }
end

local function movePeople(def, at, everyone, dt, positions, events)
  local cfg, hall = def.attack.people, def.attack.hall
  for _, p in ipairs(everyone) do
    local s = at.people[p.id]
    if s and s.s == "OUT" then
      if positions[p.id] then s.X = U.deepcopy(positions[p.id]) end
      -- Those who came out to see turn and run once a creature is near.
      if s.look then
        for _, c in pairs(at.creatures) do if S.distH(c.X, s.X) <= cfg.fleeM then s.look = nil break end end
      end
      s.goal = s.look and { cfg.lookM[1] + p.lane, cfg.lookM[2] + p.lane * 2, cfg.lookM[3] } or At.wayHome(def, s.X, p.lane)
      if not s.held and not positions[p.id] and not (s.look and S.distH(s.X, s.goal) < 0.5) then
        s.X = towards(s.X, s.goal, (s.look and cfg.lookMps or cfg.runMps) * dt)
      end
      if S.distH(s.X, hall.insideM) <= hall.reachM then save(at, p.id, events) end
    end
  end
end

local function moveCreatures(def, at, level, everyone, dt, X, positions, drawn, events)
  local cfg = def.attack.creatures
  for _, id in ipairs(creatureIds(at)) do
    local c = at.creatures[id]
    if positions[id] then c.X = U.deepcopy(positions[id]) end
    if drawn[id] then
      -- After the Surveyor: whoever it held gets away.
      letGo(at, c, events)
      c.feed = nil
      -- Someone nearer than they are, whom it may turn back to (domain/creature.lua).
      c.target = not at.lit and At.prey(def, at, c.X, X, id) or nil
    elseif c.strike then
      local s = at.people[c.strike.id]
      c.target = nil
      c.strike.t = c.strike.t + dt
      if at.lit or not s or s.s ~= "OUT" then
        letGo(at, c, events)
      elseif c.strike.t >= cfg.strikeSeconds then
        local p = byId(everyone, c.strike.id)
        c.strike, c.feed = nil, cfg.feedSeconds
        kill(def, at, p, id, X, events)
        if c.species == "bee" then
          -- It stings once, and dies of it.
          at.creatures[id] = nil
          events[#events + 1] = { type = "CREATURE_SPENT", creatureId = id }
        end
      end
    elseif c.feed then
      c.target = nil
      c.feed = c.feed - dt
      if c.feed <= 0 then c.feed = nil end
    else
      local prey = not at.lit and At.prey(def, at, c.X, X, id) or nil
      c.target = prey
      local goal = prey and at.people[prey].X or X
      if prey and S.distH(c.X, goal) <= cfg.catchM then
        c.strike = { id = prey, t = 0 }
        c.target = nil
        at.people[prey].held = true
        events[#events + 1] = { type = "PERSON_CAUGHT", personId = prey, creatureId = id }
      elseif goal and not positions[id] then
        local mps = C.raidMps(def, level, c.species) * (at.lit and cfg.slowed or 1)
        if prey or S.distH(c.X, goal) > cfg.catchM then c.X = towards(c.X, C.breachWay(def, c.X, goal), mps * dt) end
      end
    end
  end
end

-- Once lit: the soldiers come down the lane and shoot what they reach.
function At.soldierFront(def, at)
  local s = def.attack.soldiers
  local t = at.litFor - s.afterSeconds
  if t < 0 then return nil end
  local leg, share = onLane(def, s.fromM)
  local last = def.layout.laneM[#def.layout.laneM]
  local ahead = math.min(s.mps * t, S.distH(s.fromM, last) - 8)
  return along(def, leg, share, ahead, 1, 0)
end

-- Where soldier k (1 to count) stands in the line at the front, and after
-- the end at the gap.
function At.soldierAt(def, at, k)
  local f = At.soldierFront(def, at)
  if not f then return nil end
  local n = def.attack.soldiers.count
  local side = (k - (n + 1) / 2) * 1.9
  local back = (k % 2) * 1.6
  return { f[1] - back, f[2] + side, f[3] }
end

local function soldiers(def, at, dt, events)
  local s = def.attack.soldiers
  local front = At.soldierFront(def, at)
  if not front then return end
  if not at.soldiers then
    at.soldiers, at.shotIn = true, 1.0
    events[#events + 1] = { type = "SOLDIERS_CAME", attack = def.attack.kind, count = s.count }
  end
  at.shotIn = at.shotIn - dt
  local late = at.litFor >= s.afterSeconds + s.clearSeconds
  if at.shotIn > 0 and not late then return end
  local best, bestD = nil, late and math.huge or s.rangeM
  for _, id in ipairs(creatureIds(at)) do
    local d = S.distH(at.creatures[id].X, front)
    if d <= bestD then best, bestD = id, d end
  end
  if best then
    letGo(at, at.creatures[best], events)
    local X = at.creatures[best].X
    at.creatures[best] = nil
    at.shots = (at.shots or 0) + 1
    at.shotIn = late and 0.3 or s.shotSeconds
    events[#events + 1] = { type = "SOLDIER_SHOT", creatureId = best, soldier = at.shots % s.count + 1, atM = U.deepcopy(X) }
  end
end

local function finish(def, at, everyone, events)
  for _, p in ipairs(everyone) do
    local s = at.people[p.id]
    if not s then
      -- Their door stayed shut to the end.
      at.people[p.id] = { s = "SAVED" }
    elseif s.s == "OUT" then
      save(at, p.id, events)
    end
  end
  at.ended = true
  local saved, killed, total = At.count(def, at)
  events[#events + 1] = { type = "ATTACK_ENDED", attack = def.attack.kind, saved = saved, killed = killed, total = total }
end

-- One update at X, dt seconds on, on a level. input: { people, creatures
-- (id -> the engine's positions for those it draws), drawn (creature id ->
-- true: after the Surveyor), hurt (the Surveyor was hit this update) }.
function At.update(def, at, level, dt, X, input, events)
  local cfg = def.attack
  input = input or {}
  if at.ended and not at.sighted and S.distH(X, cfg.fallenPostM) <= cfg.sightRadiusM then
    at.sighted = true
    events[#events + 1] = { type = "BREACH_SIGHTED", attack = cfg.kind }
  end
  if not at.started or at.ended then return end
  for id, t in pairs(at.kits) do at.kits[id] = t > dt and t - dt or nil end
  at.clock = at.clock + dt
  local L = cfg.levels[level]
  local everyone = At.people(def)

  if not at.charged and at.clock >= cfg.surviveSeconds then
    at.charged = true
    events[#events + 1] = { type = "BEACON_CHARGED", attack = cfg.kind }
  end

  if at.lighting then
    local cause = nil
    if input.hurt then cause = "DAMAGE"
    elseif S.dist3(X, cfg.beacon.positionM) > def.rover.targetRadiusM then cause = "LEFT_REACH" end
    if cause then
      at.lighting = nil
      events[#events + 1] = { type = "BEACON_INTERRUPTED", cause = cause }
    else
      at.lighting = at.lighting + dt
      if at.lighting >= cfg.beacon.lightSeconds - def.timing.completionEpsilonSeconds then
        at.lighting, at.lit, at.litFor = nil, true, 0
        events[#events + 1] = { type = "BEACON_LIT", attack = cfg.kind }
      end
    end
  end

  if not at.lit then
    -- The doors open, group by group, while there is room outside.
    for _, g in ipairs(cfg.groups) do
      local first = at.people[g.id .. ".1"]
      if not first and at.clock >= g.outSeconds and At.outside(at) + g.adults + g.children <= cfg.people.maxOutside then
        local door = byId(cfg.houses, g.houseId).doorM
        -- On the lane's side of the door: a house stands behind it.
        local leg, share = onLane(def, door)
        local l = along(def, leg, share, 0, 1, 0)
        local d = math.max(1e-6, S.distH(l, door))
        local ox, oy = (l[1] - door[1]) / d, (l[2] - door[2]) / d
        for _, p in ipairs(everyone) do
          if p.groupId == g.id then
            local k = tonumber(p.id:match("%.(%d+)$"))
            local side, out = (k % 3 - 1) * 0.8, 0.8 + math.floor(k / 3) * 0.9
            at.people[p.id] = { s = "OUT", X = { door[1] + ox * out - oy * side, door[2] + oy * out + ox * side, door[3] },
                                look = g.toGap or nil }
          end
        end
        events[#events + 1] = { type = "GROUP_OUT", groupId = g.id, houseId = g.houseId }
      end
    end
    if at.made == 0 or at.fresh then at.burst, at.nextIn, at.fresh = L.first, at.made == 0 and 0 or 2, nil end
    at.nextIn = at.nextIn - dt
    if at.nextIn <= 0 and At.alive(at) < L.maxAlive then release(def, at, level, events) end
  else
    at.litFor = at.litFor + dt
  end

  movePeople(def, at, everyone, dt, input.people or {}, events)
  moveCreatures(def, at, level, everyone, dt, X, input.creatures or {}, input.drawn or {}, events)

  if at.lit then
    soldiers(def, at, dt, events)
    if at.litFor >= cfg.soldiers.afterSeconds + At.SWEEP_SECONDS and At.alive(at) == 0 and (At.outside(at) == 0 or at.litFor >= At.LAST_SECONDS) then
      finish(def, at, everyone, events)
    end
  end
end

-- Whether a survey point waits for the attack's end: one of the gap's.
function At.waits(def, at, pointId)
  return not at.ended and U.indexOf(def.attack.gapPointIds, pointId) ~= nil
end

-- The checkpoints due now and not yet made, in definition order:
-- afterPointIds once the fence has fallen, charged once the beacon is.
function At.dueCheckpoints(def, at)
  local due = {}
  if not at.started or at.ended then return due end
  for _, cp in ipairs(def.attack.checkpoints) do
    if not at.checkpoints[cp.id] and (cp.afterPointIds or at.charged) then due[#due + 1] = cp.id end
  end
  return due
end

-- What a checkpoint keeps: the clock and everyone where they were, without
-- the creatures.
function At.snapshot(at)
  if not at then return nil end
  local people = U.deepcopy(at.people)
  for _, p in pairs(people) do p.held = nil end
  return { started = at.started, clock = at.clock, charged = at.charged, people = people, seen = at.seen }
end

-- A checkpoint's restore. Until the end it goes back to what was kept and
-- the creatures come again over the bridge. After it, the result stands. The
-- lines said, the post sighted and the checkpoints made are kept.
function At.restore(def, at, snap, events)
  if not at or at.ended then return end
  snap = snap or {}
  local back = creatureIds(at)
  at.started, at.clock, at.charged = snap.started == true, snap.clock or 0, snap.charged == true
  at.people, at.seen = U.deepcopy(snap.people or {}), snap.seen or 0
  -- Numbered on, so that no new creature takes the name of one withdrawn.
  at.creatures, at.fresh = {}, true
  at.lit, at.litFor, at.soldiers, at.lighting, at.kits = false, 0, false, nil, {}
  events[#events + 1] = { type = "ATTACK_RESET", creatureIds = back }
end

-- The seconds left until the beacon is charged.
function At.left(def, at) return math.max(0, def.attack.surviveSeconds - at.clock) end

-- The report's summary.
function At.summary(def, at)
  if not at then return nil end
  local saved, killed, total = At.count(def, at)
  return { saved = saved, killed = killed, total = total, ended = at.ended, loreId = def.attack.loreId }
end

-- The level's numbers, for tests and the validation.
At.LEVELS = P.LEVELS

return At
