-- Test-only (tools/omw_probe.sh --dodge): stands the Surveyor where
-- scripts/dodge.lua asks, on the ground. Never ships.
local util = require('openmw.util')
local world = require('openmw.world')
local ENU = require('scripts.datum.enu')

return { eventHandlers = { DatumDodgeStand = function(e)
  local cx, cy = ENU.cellOf({ e.x, e.y, e.z })
  world.players[1]:teleport(world.getExteriorCell(cx, cy), util.vector3(e.x, e.y, e.z),
    { onGround = true, rotation = util.transform.rotateZ(e.yaw) })
end } }
