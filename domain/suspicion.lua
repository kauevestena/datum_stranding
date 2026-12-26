-- The old line of mission 8 (specs/boundary.md#the-flea-behind-the-ear): the
-- Surveyor's suspicion grows at each site past the wall, and once the job
-- they were sent for is done they cannot go home without measuring where the
-- line used to be. The definition's `suspicion` section holds the two extra
-- marks, the old line's stations and the land it was moved in over. Pure
-- data and rules; domain/mission.lua calls these. The suspicion is
-- knowledge: a restore and a load keep it, while the marks measured since
-- the checkpoint are lost as any others.
local S = require("domain.survey")
local U = require("domain.util")

local Su = {}

function Su.new(def)
  if not def.suspicion then return nil end
  return { thoughts = 0, raised = false, answered = false }
end

-- The marks of a job before and after the suspicion: the definition's own,
-- then with the old line's. One list each, kept, for it is asked every frame.
local withOld = setmetatable({}, { __mode = "k" })
function Su.points(def, su)
  if not (def.suspicion and su and su.raised) then return def.points end
  local list = withOld[def]
  if not list then
    list = {}
    for _, p in ipairs(def.points) do list[#list + 1] = p end
    for _, p in ipairs(def.suspicion.points) do list[#list + 1] = p end
    withOld[def] = list
  end
  return list
end

-- Whether every point of `list` has been accepted.
local function all(list, observations)
  for _, p in ipairs(list) do if not observations[p.id] then return false end end
  return true
end

-- One update, or a point just accepted: a thought after each site seen, the
-- flea once the job is done and every site seen, the answer once the old
-- line is measured. Each once.
function Su.update(def, su, truths, observations, events)
  if not su then return end
  local kind = def.suspicion.kind
  while su.thoughts < truths.count do
    su.thoughts = su.thoughts + 1
    events[#events + 1] = { type = "SUSPICION_GREW", suspicion = kind, n = su.thoughts }
  end
  if not su.raised and truths.count == #def.truths.sites and all(def.points, observations) then
    su.raised = true
    events[#events + 1] = { type = "SUSPICION_JOB_DONE", suspicion = kind }
    events[#events + 1] = { type = "SUSPICION_ITCHED", suspicion = kind }
    events[#events + 1] = { type = "SUSPICION_RAISED", suspicion = kind }
  end
  if su.raised and not su.answered and all(def.suspicion.points, observations) then
    su.answered = true
    events[#events + 1] = { type = "SUSPICION_ANSWERED", suspicion = kind }
  end
end

-- Whether only the old line is missing: the report then waits for it, in the
-- Surveyor's words.
function Su.waits(def, su, observations)
  return su ~= nil and su.raised and all(def.points, observations) and not all(def.suspicion.points, observations)
end

-- The old line's length through its stations, and the land between it and
-- the wall (m2).
function Su.figures(def)
  local su = def.suspicion
  local length = 0
  for i = 2, #su.lineM do length = length + S.distH(su.lineM[i - 1], su.lineM[i]) end
  local twice, n = 0, #su.landEN
  for i, a in ipairs(su.landEN) do
    local b = su.landEN[i % n + 1]
    twice = twice + a[1] * b[2] - b[1] * a[2]
  end
  return length, math.abs(twice) / 2
end

-- What the debrief says of it, apart from what is filed; nil without one, or
-- when the old line was not measured (a save from before C6.7).
function Su.summary(def, su, observations)
  if not (su and su.raised and all(def.suspicion.points, observations)) then return nil end
  local sec = def.suspicion
  local out = { kind = sec.kind, observations = {}, houses = sec.houses, wells = sec.wells }
  for _, p in ipairs(sec.points) do out.observations[#out.observations + 1] = U.deepcopy(observations[p.id]) end
  out.lengthM, out.landM2 = Su.figures(def)
  return out
end

return Su
