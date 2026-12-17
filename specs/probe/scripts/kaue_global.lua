-- Spawns Kauê's bust (tools/gen_kaue.py) 2.5 m ahead of the player, its face
-- toward the player, for the video capture (tools/omw_probe.sh --kaue).
local world = require('openmw.world')
local util = require('openmw.util')
local U = 69.99125109
return { eventHandlers = {
  KaueSpawn = function(e)
    local p = e.player
    local fwd = p.rotation:apply(util.vector3(0, 1, 0))
    fwd = util.vector3(fwd.x, fwd.y, 0):normalize()
    local right = util.vector3(fwd.y, -fwd.x, 0)
    local at = p.position + fwd * (2.5 * U)
    local yaw = p.rotation:getYaw()
    local bust = world.createObject('ds_kaue_bust')
    bust:teleport(p.cell, at, util.transform.rotateZ(yaw + math.pi))
    print(('DATUM_KAUE spawned yaw=%.3f'):format(yaw))
    p:sendEvent('KaueSpawned', { at = at, fwd = fwd, right = right, yaw = yaw })
  end,
} }
