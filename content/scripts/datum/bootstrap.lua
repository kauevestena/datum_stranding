-- Global bootstrap for the Relay Valley slice (M0a.2). A new game starts on
-- the exposed service road at the entry spawn, facing the clearing. The time
-- is a fixed late afternoon with no day cycle (field mission, space and art).
local world = require('openmw.world')
local util = require('openmw.util')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local def = require('domain.fixtures.relay_01')

local LATE_AFTERNOON_HOUR = 17.5
local placed = false

local function freezeTime(player)
  world.mwscript.getGlobalVariables(player).GameHour = LATE_AFTERNOON_HOUR
  world.setGameTimeScale(0)
end

local function placeAtSpawn(player)
  local p = V.toEngine(def.spawnM)
  local cx, cy = ENU.cellOf(p)
  player:teleport(world.getExteriorCell(cx, cy), util.vector3(p[1], p[2], p[3] + 100), {
    onGround = true,
    rotation = util.transform.rotateZ(V.yawTowards(def.spawnM, def.clearing.centerM)),
  })
end

return {
  engineHandlers = {
    onPlayerAdded = function(player)
      if not placed then
        placed = true
        placeAtSpawn(player)
      end
      freezeTime(player)
    end,
    onSave = function() return { placed = placed } end,
    onLoad = function(data) placed = data ~= nil and data.placed == true end,
  },
}
