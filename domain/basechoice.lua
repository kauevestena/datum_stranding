-- The choice of base mark (C2, specs/quarry.md#the-choice-of-base): from
-- mission 3 the register offers candidate base marks, and the player picks one
-- before setting out, comparing what each gives. Pure functions over a mission
-- definition: the candidates, their comparison and the definition as run from
-- the chosen one.
--
-- A definition without `baseCandidates` has one candidate, its own base.
local S = require("domain.survey")
local U = require("domain.util")

local BC = {}

-- The candidate base marks, in register order: { id, markM, registeredM, place }.
function BC.candidates(def)
  if def.baseCandidates and #def.baseCandidates > 0 then return def.baseCandidates end
  return { { id = def.base.id, markM = def.base.markM, registeredM = def.base.registeredM } }
end

function BC.find(def, id)
  for _, c in ipairs(BC.candidates(def)) do
    if c.id == id then return c end
  end
  return nil
end

-- Whether the definition offers a choice.
function BC.offersChoice(def) return #BC.candidates(def) > 1 end

-- What each candidate gives, in register order: every point graded from it
-- (S.planning), the points out of its range, whether its setup is protected
-- (inside the refuge) and the fence line's worst horizontal precision.
function BC.compare(def)
  local ids = {}
  for _, p in ipairs(def.points) do ids[#ids + 1] = p.id end
  local fence = {}
  for _, id in ipairs(def.boundaryLine.pointIds) do fence[id] = true end
  local out = {}
  for _, c in ipairs(BC.candidates(def)) do
    local plan = S.planning(def, c, ids)
    local usable, outOfRange, worstH = 0, {}, 0
    for _, row in ipairs(plan.points) do
      if row.class == "USABLE" then usable = usable + 1 end
      if row.baselineM > def.base.rangeM then outOfRange[#outOfRange + 1] = row.pointId end
      if fence[row.pointId] and row.H > worstH then worstH = row.H end
    end
    out[#out + 1] = {
      id = c.id, place = c.place, points = plan.points,
      goodCount = plan.goodCount, usableCount = usable, outOfRange = outOfRange,
      longestBaselineM = plan.longestBaselineM,
      protected = S.distH(c.markM, def.clearing.centerM) <= def.clearing.radiusM,
      fenceWorstHMm = worstH,
    }
  end
  return out
end

-- The candidate the debrief compares with the one chosen: of the others, the
-- one with the most GOOD points, then the better fence worst H, then the
-- first in register order (specs/reed-flats.md#the-choice-of-base). With two
-- candidates it is simply the other one.
function BC.unchosen(def, id)
  local best = nil
  for _, row in ipairs(BC.compare(def)) do
    if row.id ~= id then
      if not best or row.goodCount > best.goodCount
        or (row.goodCount == best.goodCount and row.fenceWorstHMm < best.fenceWorstHMm) then
        best = row
      end
    end
  end
  return best and BC.find(def, best.id) or nil
end

-- The definition as run from candidate `id`: its base mark and registered
-- coordinates take the base's place (the base keeps its radii, setup time
-- and range), and the debrief's planning comparison is the candidate not
-- chosen (BC.unchosen). Returns nil and a reason for an unknown candidate.
function BC.apply(def, id)
  local chosen = BC.find(def, id)
  if not chosen then return nil, "UNKNOWN_BASE" end
  local out = U.deepcopy(def)
  out.base.id, out.base.markM, out.base.registeredM = chosen.id, U.deepcopy(chosen.markM), U.deepcopy(chosen.registeredM)
  out.chosenBaseId = chosen.id
  if BC.offersChoice(def) then
    local c = BC.unchosen(def, chosen.id)
    out.planningAlternative = { id = c.id, markM = U.deepcopy(c.markM), status = "unchosen" }
  end
  return out
end

return BC
