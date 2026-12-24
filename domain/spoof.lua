-- The spoof and the anti-spoofing filter (specs/watchpost.md#the-planted-spoofer,
-- specs/divide.md#kauê-and-the-duel): a counterfeit takes the Surveyor's
-- fix, the reported position walks away from where they stand while the
-- panel keeps a valid class, every observation is refused, the Surveyor's
-- doubt shows, standing still opens the solution check, and Space in the
-- true peak's band locks the filter. Mission 5's planted spoofer starts it
-- within its reach and can then be found; mission 10's starts when Kauê's
-- points are accepted (domain/duel.lua). Pure data and rules;
-- domain/mission.lua calls these from its update and its commands.
local S = require("domain.survey")

local Sp = {}

-- The spoof's configuration of a definition, or nil:
--   kind      the story's or the duel's kind, for the texts
--   spoof     drift, hint and standing still (story.spoof or duel.spoof)
--   filter    the check's sweep, its true peak and each level's band
--   spoofer   mission 5's planted spoofer (story.spoofer), else nil
--   tutorial  the check names its steps (mission 5)
function Sp.config(def)
  if def.story and def.story.spoof then
    return { kind = def.story.kind, spoof = def.story.spoof, filter = def.story.filter,
             spoofer = def.story.spoofer, tutorial = true }
  end
  if def.duel and def.duel.spoof then
    return { kind = def.duel.kind, spoof = def.duel.spoof, filter = def.duel.filter, tutorial = false }
  end
  return nil
end

-- The spoof state of a definition with a spoof, else nil.
--   started   the counterfeit holds the fix (until the filter locks)
--   clock     seconds since it started
--   offsetM   how far the reported position is from the true one
--   hinted    the Surveyor's doubt has shown
--   still     seconds standing still since the hint, or since the check closed
--   checkOpen the solution check is open
--   checks    how many times it has opened
--   missAt    the check's time of the last miss, while it is open
--   locked    the filter is locked: the spoof is over for good
--   misses    presses outside the band
--   spooferFound  the planted spoofer found and switched off (mission 5)
function Sp.new(def)
  if not Sp.config(def) then return nil end
  return { started = false, clock = 0, offsetM = 0, hinted = false, still = 0, checkOpen = false, checks = 0,
           missAt = nil, locked = false, misses = 0, spooferFound = false }
end

-- Whether the counterfeit holds the fix now.
function Sp.spoofed(sp)
  return sp ~= nil and sp.started and not sp.locked
end

-- The counterfeit takes the fix, once, unless the filter is locked.
function Sp.start(def, sp, events)
  if not sp or sp.started or sp.locked then return false end
  local c = Sp.config(def)
  sp.started, sp.clock, sp.offsetM, sp.hinted, sp.still = true, 0, 0, false, 0
  events[#events + 1] = { type = "SPOOF_STARTED", spoof = c.kind }
  return true
end

-- Whether X is within the planted spoofer's reach (horizontal).
function Sp.withinReach(def, X)
  local c = Sp.config(def)
  return c ~= nil and c.spoofer ~= nil and S.distH(X, c.spoofer.positionM) <= c.spoofer.reachM
end

-- Mission 5: the first time the Surveyor is within the spoofer's reach
-- with a valid fix (status, the passive reading's class there), the spoof
-- starts.
function Sp.approach(def, sp, X, status, events)
  if not sp or sp.started or sp.locked or not Sp.withinReach(def, X) then return false end
  if not S.isAccepted(status) then return false end
  return Sp.start(def, sp, events)
end

-- The reported position's offset from the true one: offsetM towards the
-- spoof's bearing (degrees clockwise from north).
function Sp.offset(def, sp)
  if not Sp.spoofed(sp) then return { 0, 0, 0 } end
  local b = math.rad(Sp.config(def).spoof.bearingDeg)
  return { math.sin(b) * sp.offsetM, math.cos(b) * sp.offsetM, 0 }
end

-- The position the fix reports for a Surveyor at X.
function Sp.reported(def, sp, X)
  local o = Sp.offset(def, sp)
  return { X[1] + o[1], X[2] + o[2], (X[3] or 0) + o[3] }
end

-- One update, dt seconds on, the Surveyor moving at speedMps (horizontal).
-- The offset grows at driftMps up to maxOffsetM; after hintSeconds the doubt
-- shows (SPOOF_HINT, then how to check it, CHECK_HINT); after it, standing still (under stillMps) for
-- stillSeconds opens the check (CHECK_OPENED, with whether it is the first
-- time). Returns whether the fix is spoofed.
function Sp.update(def, sp, dt, speedMps, events)
  if not Sp.spoofed(sp) then return false end
  local c = Sp.config(def)
  local sf = c.spoof
  sp.clock = sp.clock + dt
  sp.offsetM = math.min(sf.maxOffsetM, sf.driftMps * sp.clock)
  if not sp.hinted then
    if sp.clock >= sf.hintSeconds - 1e-9 then
      sp.hinted, sp.still = true, 0
      events[#events + 1] = { type = "SPOOF_HINT", spoof = c.kind }
      events[#events + 1] = { type = "CHECK_HINT", spoof = c.kind }
    end
    return true
  end
  if sp.checkOpen then return true end
  if (speedMps or 0) < sf.stillMps then sp.still = sp.still + dt else sp.still = 0 end
  if sp.still >= sf.stillSeconds - 1e-9 then
    sp.checkOpen, sp.still, sp.missAt = true, 0, nil
    sp.checks = sp.checks + 1
    events[#events + 1] = { type = "CHECK_OPENED", spoof = c.kind, first = sp.checks == 1, tutorial = c.tutorial }
  end
  return true
end

-- The engine reports the check closed (Esc): the spoof goes on, and
-- standing still opens it again.
function Sp.close(def, sp, events)
  if not sp or not sp.checkOpen then return false, "NOT_OPEN" end
  sp.checkOpen, sp.still, sp.missAt = false, 0, nil
  events[#events + 1] = { type = "CHECK_CLOSED", spoof = Sp.config(def).kind }
  return true
end

-- The band around the true peak on a level, as a share of the sweep.
function Sp.band(def, level)
  local f = Sp.config(def).filter
  return f.band[level] or f.band.medium
end

-- The satellites tracked where the definition names no count.
Sp.SATELLITES = 9
-- How far along the scale the counterfeit's peak is from the true one, on
-- the side with room for it; and the peaks' width and the true one's height.
local PEAK_APART, PEAK_WIDTH, TRUE_HEIGHT = 0.28, 0.045, 0.55

-- Where the counterfeit's peak is on the check's scale (0 to 1).
function Sp.falsePeak(def)
  local at = Sp.config(def).filter.truePeak
  return at >= 0.5 and at - PEAK_APART or at + PEAK_APART
end

-- The correlation the check draws, at x on its scale (0 to 1): the
-- counterfeit's tall peak and the true signals' lower one.
function Sp.correlation(def, x)
  local function peak(at) return math.exp(-((x - at) / PEAK_WIDTH) ^ 2) end
  return math.max(peak(Sp.falsePeak(def)), TRUE_HEIGHT * peak(Sp.config(def).filter.truePeak))
end

-- Where the check's line is, `seconds` after its sweep started (0 to 1): it
-- crosses the scale in sweepSeconds and starts again.
function Sp.sweepAt(def, seconds)
  local s = Sp.config(def).filter.sweepSeconds
  return (seconds % s) / s
end

-- What the solution check's window draws (scripts/datum/check.lua) while it
-- is open, else nil.
function Sp.check(def, sp, level)
  if not sp or not sp.checkOpen then return nil end
  local c = Sp.config(def)
  return { kind = c.kind, tutorial = c.tutorial, offsetM = sp.offsetM, driftMps = c.spoof.driftMps,
           maxOffsetM = c.spoof.maxOffsetM, truePeak = c.filter.truePeak, band = Sp.band(def, level),
           retrySeconds = c.filter.retrySeconds,
           satellites = def.duel and def.duel.jam and def.duel.jam.satellites or Sp.SATELLITES }
end

-- A press of Space in the check, the sweep at `at` (0 to 1) and `t` seconds
-- after the check opened. Inside the level's band around the true peak the
-- filter locks: the spoof is over and the fix is the Surveyor's again.
-- Outside it, a miss: presses are refused for retrySeconds. Returns ok,
-- reason.
function Sp.press(def, sp, level, at, t, events)
  if not sp or not sp.checkOpen then return false, "NOT_OPEN" end
  if type(at) ~= "number" or at < 0 or at > 1 then return false, "NO_TARGET" end
  local c = Sp.config(def)
  local f = c.filter
  t = t or 0
  if sp.missAt and t < sp.missAt + f.retrySeconds - 1e-9 then return false, "RETRY" end
  if math.abs(at - f.truePeak) <= Sp.band(def, level) / 2 + 1e-9 then
    sp.locked, sp.checkOpen, sp.missAt = true, false, nil
    sp.offsetM = 0
    events[#events + 1] = { type = "FILTER_LOCKED", spoof = c.kind, misses = sp.misses }
    return true
  end
  sp.misses = sp.misses + 1
  sp.missAt = t
  events[#events + 1] = { type = "FILTER_MISSED", spoof = c.kind, misses = sp.misses }
  return true
end

-- Whether E at X finds the planted spoofer: the filter has locked, it is
-- not found yet, and it is within the rover's target radius.
function Sp.spooferAt(def, sp, X)
  local c = Sp.config(def)
  return sp ~= nil and c.spoofer ~= nil and sp.locked and not sp.spooferFound
    and S.dist3(X, c.spoofer.positionM) <= def.rover.targetRadiusM
end

-- What the pack page and the map need of it (domain/plan.lua): how far east
-- and north the reported position is off, and once the filter has locked the
-- planted spoofer, where the counterfeit comes from; nil without a spoof.
function Sp.fix(def, sp)
  if not sp then return nil end
  local o, c = Sp.offset(def, sp), Sp.config(def)
  return { offsetM = { o[1], o[2] },
           spoofer = c.spoofer and sp.locked and { id = c.spoofer.id, positionM = c.spoofer.positionM,
                                                   found = sp.spooferFound } or nil }
end

-- E on the planted spoofer. Before the filter locks it is hidden in the
-- scrub, and E on it does nothing. Returns ok, reason.
function Sp.find(def, sp, id, X, events)
  local c = sp and Sp.config(def)
  if not c or not c.spoofer or id ~= c.spoofer.id then return false, "NO_TARGET" end
  if not sp.locked then return false, "NOT_FOUND" end
  if sp.spooferFound then return false, "ALREADY_RECORDED" end
  if S.dist3(X, c.spoofer.positionM) > def.rover.targetRadiusM then return false, "NO_TARGET" end
  sp.spooferFound = true
  events[#events + 1] = { type = "SPOOFER_FOUND", spoof = c.kind, spooferId = c.spoofer.id,
                          loreId = c.spoofer.loreId }
  return true
end

-- A checkpoint's restore: a spoof the filter has not yet beaten is cleared,
-- and starts again the next time; the lock and the spoofer found are kept,
-- like the story's knowledge.
function Sp.restore(def, sp, events)
  if not sp or sp.locked or not sp.started then return end
  sp.started, sp.clock, sp.offsetM, sp.hinted, sp.still, sp.checkOpen, sp.missAt = false, 0, 0, false, 0, false, nil
  events[#events + 1] = { type = "SPOOF_RESET", spoof = Sp.config(def).kind }
end

-- What the report keeps: the lore entry the spoofer found adds
-- (domain/campaign.lua C.deliver).
function Sp.summary(def, sp)
  if not sp then return nil end
  local c = Sp.config(def)
  return { locked = sp.locked, misses = sp.misses, spooferFound = sp.spooferFound,
           spoofer = c.spoofer ~= nil, loreId = c.spoofer and c.spoofer.loreId or nil }
end

return Sp
