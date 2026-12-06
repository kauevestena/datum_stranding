-- M4a.3 route probe, global side: tells the surveyor's route script what
-- each ant is doing and whether one was hurt (a hurt ant means a tool was
-- used, and the route is no longer a no-kill one).
local world = require('openmw.world')
local I = require('openmw.interfaces')

local function player() return world.players[1] end

-- Which patrol each ant walks, once a second.
local clock = 0
local function onUpdate(dt)
  clock = clock - dt
  local p = player()
  if clock > 0 or not p or not I.DatumEncounter then return end
  clock = 1
  local ids = {}
  for id, ant in pairs(I.DatumEncounter.ants()) do
    if ant:isValid() then ids[ant.id] = id end
  end
  p:sendEvent('DatumRouteIds', { ids = ids })
end

return {
  engineHandlers = { onUpdate = onUpdate },
  eventHandlers = {
    DatumCreatureMode = function(e)
      local p = player()
      if p then p:sendEvent('DatumRouteAnt', { id = e.id, mode = e.mode, object = e.object }) end
    end,
    DatumCreatureHurt = function(e)
      local p = player()
      if p then p:sendEvent('DatumRouteHurt', { id = e.id }) end
    end,
  },
}
