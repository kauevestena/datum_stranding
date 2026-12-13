-- Spawns the facial test heads (tools/gen_face_test.py) ahead of the player
-- and passes play requests to the rigged one (face_actor.lua).
local world = require('openmw.world')
local util = require('openmw.util')
local U = 69.99125109
local face
return { eventHandlers = {
  FaceSpawn = function(e)
    local p = e.player
    local fwd = p.rotation:apply(util.vector3(0, 1, 0))
    fwd = util.vector3(fwd.x, fwd.y, 0):normalize()
    local right = util.vector3(fwd.y, -fwd.x, 0)
    local at = p.position + fwd * (2.5 * U)
    local yaw = p.rotation:getYaw()
    face = world.createObject('ds_face_test')
    face:teleport(p.cell, at, util.transform.rotateZ(yaw + math.pi))
    face:addScript('scripts/face_actor.lua')
    local morph = world.createObject('ds_face_morph')
    morph:teleport(p.cell, at + right * (0.30 * U), util.transform.rotateZ(yaw + math.pi))
    local ma = world.createObject('ds_face_morph_actor')
    ma:teleport(p.cell, at - right * (0.30 * U), util.transform.rotateZ(yaw + math.pi))
    print(('DATUM_FACE spawned yaw=%.3f fwd=%.2f,%.2f'):format(yaw, fwd.x, fwd.y))
    p:sendEvent('FaceSpawned', { at = at, fwd = fwd, right = right, yaw = yaw })
  end,
  FacePlay = function(e) if face then face:sendEvent('FacePlay', e) end end,
} }
