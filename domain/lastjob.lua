-- The uncle's last job (specs/sawmill.md): his tripod, his hat and his pouch
-- stand on the mark he measured, and the first reading of whichever mark wakes
-- what came down the haul road for him. Pure data and rules; domain/mission.lua
-- calls these from its update and as each reading is accepted.
-- Whether his things are still there belongs to the checkpoint, as the
-- bullets of the pouch do: a restore gives both back. What the Surveyor said
-- is said: his two lines at the mark come once.
local S = require("domain.survey")

local Lj = {}

-- The state of a definition with a `lastjob` section, else nil.
-- taken: his things are in the pack; seen, said: the lines spoken.
function Lj.new(def)
  if not def.lastjob then return nil end
  return { taken = false, seen = false, said = false }
end

local function add(events, def, kind, more)
  local e = { type = kind, lastjob = def.lastjob.kind }
  for k, v in pairs(more or {}) do e[k] = v end
  events[#events + 1] = e
end

-- Each update: the tripod seen from near, once.
function Lj.update(def, lj, X, events)
  local j = def.lastjob
  if lj.seen or lj.taken then return end
  if S.distH(X, S.findPoint(def, j.pointId).markM) > j.seenRadiusM then return end
  lj.seen = true
  add(events, def, "TRIPOD_SEEN")
end

-- A reading accepted at X, the n-th of the mission. ammo: the rounds the
-- Surveyor has. Returns the rounds they have now.
function Lj.accepted(def, lj, pointId, n, X, ammo, events)
  local j = def.lastjob
  if pointId == j.pointId and not lj.taken then
    lj.taken, lj.seen = true, true
    ammo = (ammo or 0) + j.rounds
    -- Two lines, one after the other: what his number was, and that his things come along.
    add(events, def, "KEEPSAKE_TAKEN", { found = j.rounds, rounds = ammo, again = lj.said or nil })
    add(events, def, "KEEPSAKE_KEPT", { again = lj.said or nil })
    lj.said = true
  end
  if n == 1 then add(events, def, "SLEEPER_CALLED", { at = { X[1], X[2], X[3] or 0 } }) end
  return ammo
end

-- What a checkpoint keeps, and its restore.
function Lj.snapshot(lj) return lj and { taken = lj.taken } or nil end

function Lj.restore(lj, snap)
  if lj then lj.taken = snap ~= nil and snap.taken == true end
end

-- The report's part: the bullets the pouch puts in the pack at the start of
-- every later mission, and the lore entry of the closed line.
function Lj.summary(def, lj)
  if not lj then return nil end
  return { kind = def.lastjob.kind, edgeRounds = def.lastjob.edgeRounds, loreId = def.lastjob.loreId }
end

return Lj
