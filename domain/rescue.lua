-- The rescue of the breach mission (specs/breach.md, mission 9): the fence
-- falls once given points are accepted, the creatures of the breach come over
-- the bridge on their release times, each for its household, and the
-- Surveyor brings the households out to the hall. Pure data and rules;
-- domain/mission.lua calls these from its commands and its update. The
-- engine reports where the live creatures of the breach are (by id), and
-- their defeats.
local S = require("domain.survey")
local P = require("domain.perils")

local Rs = {}

-- The breach's creatures on a level: those whose lowest level is at or below
-- it, in definition order.
function Rs.creatures(def, level)
  local out = {}
  local rank = P.levelRank(level)
  for _, c in ipairs(def.rescue and type(def.rescue.creatures) == "table" and def.rescue.creatures or {}) do
    local r = P.levelRank(c.minDifficulty)
    if r and rank and r <= rank then out[#out + 1] = c end
  end
  return out
end

-- The rescue state of a definition with a `rescue` section, else nil.
-- households: household ID -> "SAVED" or "LOST" once resolved.
-- released / defeated: creature ID -> true.
function Rs.new(def)
  if not def.rescue then return nil end
  return { started = false, ended = false, clock = 0, households = {}, saved = 0, lost = 0, people = 0,
           released = {}, defeated = {}, sighted = false, checkpoints = {} }
end

local function household(def, id)
  for _, h in ipairs(def.rescue.households) do
    if h.id == id then return h end
  end
  return nil
end

local function creature(def, id)
  for _, c in ipairs(def.rescue.creatures) do
    if c.id == id then return c end
  end
  return nil
end

-- How many households may be lost before the rescue fails.
function Rs.allowedLosses(def) return #def.rescue.households - def.rescue.saveAtLeast end

-- The live creatures of the breach: released and not defeated, with the
-- engine's positions for them (positions: id -> X). Unknown ids are ignored.
local function live(rs, positions)
  local out = {}
  for id, X in pairs(positions or {}) do
    if rs.released[id] and not rs.defeated[id] then out[#out + 1] = { id = id, X = X } end
  end
  table.sort(out, function(a, b) return a.id < b.id end)
  return out
end

-- Once every point of afterPointIds is accepted, the fence falls: true when
-- it fell now. observations: the mission's accepted observations by ID.
function Rs.afterObservation(def, rs, observations, events)
  if rs.started then return false end
  for _, id in ipairs(def.rescue.afterPointIds) do
    if not observations[id] then return false end
  end
  rs.started = true
  rs.clock = 0
  events[#events + 1] = { type = "BREACH_STARTED", rescue = def.rescue.kind }
  return true
end

-- The creatures still alive, which the rescue's end withdraws back over the bridge.
function Rs.survivors(def, rs)
  local out = {}
  for _, c in ipairs(def.rescue.creatures) do
    if rs.released[c.id] and not rs.defeated[c.id] then out[#out + 1] = c.id end
  end
  return out
end

-- The rescue's end, once every household is saved or lost.
local function checkEnd(def, rs, events)
  if rs.ended or rs.saved + rs.lost < #def.rescue.households then return end
  rs.ended = true
  events[#events + 1] = { type = "RESCUE_ENDED", rescue = def.rescue.kind, saved = rs.saved, lost = rs.lost,
                          people = rs.people, total = #def.rescue.households, creatureIds = Rs.survivors(def, rs) }
end

-- Whether the rescue has failed: more households lost than it allows.
function Rs.failed(def, rs) return rs.started and not rs.ended and rs.lost > Rs.allowedLosses(def) end

-- One update at X, dt seconds on, on a level, with the engine's positions of
-- the live creatures of the breach. Releases the creatures due, sights the
-- fallen post, and loses the households a creature has reached. Returns
-- "FAILED" when the rescue fails now, else nil.
function Rs.update(def, rs, level, dt, X, positions, events)
  local r = def.rescue
  if rs.started and not rs.sighted and S.distH(X, r.fallenPostM) <= r.sightRadiusM then
    rs.sighted = true
    events[#events + 1] = { type = "BREACH_SIGHTED", rescue = r.kind }
  end
  if not rs.started or rs.ended then return nil end
  rs.clock = rs.clock + dt
  for _, c in ipairs(Rs.creatures(def, level)) do
    if not rs.released[c.id] and not rs.defeated[c.id] and rs.clock >= c.releaseSeconds then
      rs.released[c.id] = true
      events[#events + 1] = { type = "CREATURE_RELEASED", creatureId = c.id, householdId = c.houseId,
                              fromM = r.bridgeM[1], species = r.species }
    end
  end
  for _, h in ipairs(r.households) do
    if not rs.households[h.id] then
      for _, c in ipairs(live(rs, positions)) do
        if S.distH(c.X, h.doorM) <= r.reachM then
          rs.households[h.id] = "LOST"
          rs.lost = rs.lost + 1
          events[#events + 1] = { type = "HOUSEHOLD_LOST", rescue = r.kind, householdId = h.id, creatureId = c.id,
                                  lost = rs.lost }
          break
        end
      end
    end
  end
  if Rs.failed(def, rs) then
    events[#events + 1] = { type = "RESCUE_FAILED", rescue = r.kind, lost = rs.lost }
    return "FAILED"
  end
  checkEnd(def, rs, events)
  return nil
end

-- E at a household's door (id) from X, with the engine's positions of the
-- live creatures. Returns ok, reason.
function Rs.save(def, rs, id, X, positions, events)
  local h = household(def, id)
  if not h or not rs.started or rs.ended or S.dist3(X, h.doorM) > def.rover.targetRadiusM then
    return false, "NO_TARGET"
  end
  if rs.households[h.id] then return false, "ALREADY_RECORDED" end
  for _, c in ipairs(live(rs, positions)) do
    if S.distH(c.X, h.doorM) <= def.rescue.doorClearM then return false, "CREATURE_AT_DOOR" end
  end
  rs.households[h.id] = "SAVED"
  rs.saved = rs.saved + 1
  rs.people = rs.people + h.people
  events[#events + 1] = { type = "HOUSEHOLD_SAVED", rescue = def.rescue.kind, householdId = h.id, people = h.people, saved = rs.saved }
  checkEnd(def, rs, events)
  return true
end

-- The door E would act on from X (C5.4): a household still inside, during the
-- rescue, whose door is within the rover's target radius; the nearest, or nil.
function Rs.doorAt(def, rs, X)
  if not rs or not rs.started or rs.ended then return nil end
  local best, bestD = nil, nil
  for _, h in ipairs(def.rescue.households) do
    local d = S.dist3(X, h.doorM)
    if not rs.households[h.id] and d <= def.rover.targetRadiusM and (not bestD or d < bestD) then
      best, bestD = h.id, d
    end
  end
  return best
end

-- The engine reports a creature of the breach defeated.
function Rs.defeat(def, rs, id, events)
  local c = creature(def, id)
  if not c or not rs.released[id] or rs.defeated[id] then return false, "NO_TARGET" end
  rs.defeated[id] = true
  events[#events + 1] = { type = "CREATURE_DEFEATED", creatureId = id }
  return true
end

-- Where a live creature of the breach heads from X: its own household's
-- door while that household is inside, else the nearest door still inside,
-- else nil (it hunts the Surveyor). After the rescue's end, nil.
function Rs.target(def, rs, id, X)
  local c = creature(def, id)
  if not c or rs.ended then return nil end
  if not rs.households[c.houseId] then return household(def, c.houseId).doorM end
  local best, bestD = nil, nil
  for _, h in ipairs(def.rescue.households) do
    if not rs.households[h.id] then
      local d = S.distH(X, h.doorM)
      if not bestD or d < bestD then best, bestD = h.doorM, d end
    end
  end
  return best
end

-- Whether a survey point waits for the rescue's end: one of the gap's.
function Rs.waits(def, rs, pointId)
  if rs.ended then return false end
  for _, id in ipairs(def.rescue.gapPointIds or {}) do
    if id == pointId then return true end
  end
  return false
end

-- The rescue checkpoints due now and not yet made, in definition order:
-- afterPointIds once the fence has fallen and every one is accepted,
-- afterRescued once that many households are saved.
function Rs.dueCheckpoints(def, rs, observations)
  local due = {}
  if not rs.started or rs.ended then return due end
  for _, cp in ipairs(def.rescue.checkpoints or {}) do
    if not rs.checkpoints[cp.id] then
      local ready
      if cp.afterRescued then
        ready = rs.saved >= cp.afterRescued
      else
        ready = true
        for _, id in ipairs(cp.afterPointIds) do
          if not observations[id] then ready = false end
        end
      end
      if ready then due[#due + 1] = cp.id end
    end
  end
  return due
end

-- What a checkpoint keeps of the rescue: the fall, the households saved or
-- lost and the creatures defeated by then.
function Rs.snapshot(rs)
  if not rs then return nil end
  local function copy(t)
    local out = {}
    for k, v in pairs(t) do out[k] = v end
    return out
  end
  return { started = rs.started, households = copy(rs.households), saved = rs.saved, lost = rs.lost,
           people = rs.people, defeated = copy(rs.defeated) }
end

-- A checkpoint's restore. Until the rescue's end, it goes back to what the
-- checkpoint kept, and the creatures not yet defeated go back over the
-- bridge, released again on their times counted from the restore. After the
-- end, the rescue's result stands. The checkpoints made, and the post
-- sighted, are kept.
function Rs.restore(def, rs, snap, events)
  if not rs or rs.ended then return end
  snap = snap or {}
  local back = {}
  for id in pairs(rs.released) do
    if not (snap.defeated or {})[id] then back[#back + 1] = id end
  end
  table.sort(back)
  rs.started = snap.started == true
  rs.households, rs.defeated = {}, {}
  for k, v in pairs(snap.households or {}) do rs.households[k] = v end
  for k, v in pairs(snap.defeated or {}) do rs.defeated[k] = v end
  rs.saved, rs.lost, rs.people = snap.saved or 0, snap.lost or 0, snap.people or 0
  rs.released = {}
  rs.clock = 0
  if #back > 0 then events[#events + 1] = { type = "CREATURES_WITHDRAWN", creatureIds = back } end
end

-- The report's rescue summary.
function Rs.summary(def, rs)
  if not rs then return nil end
  local people = 0
  for _, h in ipairs(def.rescue.households) do people = people + h.people end
  return { saved = rs.saved, lost = rs.lost, total = #def.rescue.households, people = rs.people,
           totalPeople = people, ended = rs.ended, loreId = def.rescue.loreId }
end

return Rs
