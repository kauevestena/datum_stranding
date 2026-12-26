-- The outsider the Surveyor may meet (specs/orchard.md#the-outsider,
-- mission 6): she calls once as the Surveyor comes near, E by her opens her
-- talk, and once it is over and the Surveyor has gone she leaves. Pure data
-- and rules; domain/mission.lua calls these from its update and commands.
-- What she has said is knowledge, like a truth: no restore takes it back,
-- and it never blocks a survey action or the report.
local S = require("domain.survey")

local Ou = {}

-- The state of a definition with an `outsider` section, else nil.
-- called: she has called; open: her talk is on; talked: it was finished;
-- gone: she has left.
function Ou.new(def)
  if not def.outsider then return nil end
  return { called = false, open = false, talked = false, gone = false }
end

local function add(events, def, kind)
  events[#events + 1] = { type = kind, outsiderId = def.outsider.id }
end

-- Each update: her call, once, within its radius; she leaves once the talk
-- is over and the Surveyor is far enough.
function Ou.update(def, ou, X, events)
  local o = def.outsider
  if ou.gone then return end
  local d = S.distH(X, o.positionM)
  if not ou.called and d <= o.callRadiusM then
    ou.called = true
    add(events, def, "OUTSIDER_CALLED")
  end
  if ou.talked and d > o.leavesBeyondM then
    ou.gone = true
    add(events, def, "OUTSIDER_LEFT")
  end
end

-- Whether E at X is hers.
function Ou.at(def, ou, X)
  return not ou.gone and S.dist3(X, def.outsider.positionM) <= def.outsider.reachM
end

-- E by her: her talk, from its first page; a warning while a creature is
-- after the Surveyor; one short line once the talk is over.
function Ou.talk(def, ou, X, pursued, events)
  if not Ou.at(def, ou, X) then return false, "NO_TARGET" end
  ou.called = true
  if pursued then
    add(events, def, "OUTSIDER_WARNED")
  elseif ou.talked then
    add(events, def, "OUTSIDER_AGAIN")
  else
    ou.open = true
    add(events, def, "TALK_STARTED")
  end
  return true
end

-- The engine reports her window closed: after its last page, or left before.
function Ou.close(def, ou, finished, events)
  if not ou.open then return false, "NOT_OPEN" end
  ou.open = false
  if finished then ou.talked = true end
  add(events, def, finished and "OUTSIDER_TALKED" or "TALK_LEFT")
  return true
end

-- A restore: an open talk ends; what was said is kept.
function Ou.restore(ou)
  if ou then ou.open = false end
end

-- The talk's pages, as text keys.
function Ou.pageKeys(def)
  local out = {}
  for k = 1, def.outsider.pages do out[k] = ("story.outsider.%s.%d"):format(def.outsider.id, k) end
  return out
end

-- The report's part: whether they spoke, and the lore it gives.
function Ou.summary(def, ou)
  if not ou then return nil end
  return { id = def.outsider.id, talked = ou.talked, loreId = def.outsider.loreId }
end

return Ou
