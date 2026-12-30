-- The bags with bullets that lie off the way (specs/bestiary.md#the-bags): E
-- beside one takes its rounds, once. Pure data and rules; domain/mission.lua
-- calls these from its commands. Which bags are empty belongs to the
-- checkpoint, as the rounds in the pack do: a restore gives both back.
local S = require("domain.survey")
local U = require("domain.util")

local Sy = {}

-- The state of a definition with `supplies`: the empty bags as a set of
-- bag IDs. Nil without bags.
function Sy.new(def)
  if not def.supplies or #def.supplies == 0 then return nil end
  return { taken = {} }
end

-- The full bag E would search from X: the nearest within reach, or nil.
function Sy.at(def, sy, X)
  local best, bestD = nil, nil
  for _, b in ipairs(def.supplies) do
    local d = S.dist3(X, b.positionM)
    if not sy.taken[b.id] and d <= def.rover.targetRadiusM and (not bestD or d < bestD) then best, bestD = b, d end
  end
  return best and best.id or nil
end

-- E at a bag. `ammo`: the rounds the Surveyor has. Returns whether it was
-- searched, the refusal's reason, and the rounds they have now.
function Sy.take(def, sy, id, X, ammo, events)
  if not id or Sy.at(def, sy, X) ~= id then return false, "NO_TARGET" end
  for _, b in ipairs(def.supplies) do
    if b.id == id then
      sy.taken[id] = true
      local now = (ammo or 0) + b.rounds
      events[#events + 1] = { type = "SUPPLY_TAKEN", supplyId = id, found = b.rounds, rounds = now }
      return true, nil, now
    end
  end
end

-- What a checkpoint keeps, and its restore.
function Sy.snapshot(sy) return U.deepcopy(sy) end

function Sy.restore(def, snap)
  if snap then return U.deepcopy(snap) end
  return Sy.new(def)
end

return Sy
