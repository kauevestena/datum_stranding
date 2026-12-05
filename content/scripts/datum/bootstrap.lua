-- Global bootstrap for the Relay Valley slice (M0a.2). A new game starts on
-- the exposed service road at the entry spawn, facing the clearing. The time
-- is a fixed late afternoon with no day cycle (field mission, space and art).
local core = require('openmw.core')
local world = require('openmw.world')
local util = require('openmw.util')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local def = require('domain.fixtures.relay_01')

local LATE_AFTERNOON_HOUR = 17.5
local REGION = 'relay_valley'
local placed = false

-- The valley's palette: a cold, grey-green haze with a weak, low sun. Every
-- weather the region can draw looks alike, so weather only changes how
-- thick the fog is (field mission, space and art).
local PALETTE = {
  fog = util.color.rgb(0.30, 0.33, 0.32),
  sky = util.color.rgb(0.36, 0.38, 0.39),
  ambient = util.color.rgb(0.30, 0.32, 0.33),
  sun = util.color.rgb(0.52, 0.46, 0.38),
}
local FOG_DEPTH = { foggy = 1.7, overcast = 1.3, cloudy = 1.0 }

local function tuneWeather()
  for id, depth in pairs(FOG_DEPTH) do
    local w = core.weather.records[id]
    if w then
      for _, phase in ipairs({ 'sunrise', 'day', 'sunset' }) do
        w.fogColor[phase] = PALETTE.fog
        w.skyColor[phase] = PALETTE.sky
        w.ambientColor[phase] = PALETTE.ambient
        w.sunColor[phase] = PALETTE.sun
        w.landFogDepth[phase] = depth
      end
    end
  end
end

-- A new game starts at the template's 8:00. Advancing the clock to the late
-- afternoon, like waiting does, also applies the pending weather change at
-- once; otherwise a weather transition takes about a minute of real time and
-- the valley would open in clear weather (M0a.2c finding). Setting the
-- GameHour variable from Lua does not move the clock.
local function startLateAfternoonInFog()
  local foggy = core.weather.records.foggy
  if foggy then core.weather.changeWeather(REGION, foggy) end
  local hour = (world.getGameTime() / 3600) % 24
  world.advanceTime((LATE_AFTERNOON_HOUR - hour) % 24)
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
      local ok, err = pcall(tuneWeather)
      if not ok then print('DATUM_WEATHER untuned: ' .. tostring(err)) end
      if not placed then
        placed = true
        placeAtSpawn(player)
        startLateAfternoonInFog()
      end
      world.setGameTimeScale(0)
    end,
    onSave = function() return { placed = placed } end,
    onLoad = function(data) placed = data ~= nil and data.placed == true end,
  },
}
