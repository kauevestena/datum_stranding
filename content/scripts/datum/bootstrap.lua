-- Global bootstrap (M0a.2). A new game starts on the exposed service road at
-- Relay Valley's entry spawn, facing the clearing. The time is a fixed late
-- afternoon with no day cycle (field mission, space and art).
--
-- C1.3b: each mission has its own time and weather. Mission 1's home field
-- is a clear late morning (specs/measurement-tutorial.md). A new mission
-- (DatumMissionSet) puts the player at its spawn facing its refuge, and sets
-- its time and weather.
local core = require('openmw.core')
local world = require('openmw.world')
local util = require('openmw.util')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local Current = require('scripts.datum.current')
local def = Current.default()

-- Per mission: the hour, the region whose weather is set, that weather.
local SETTING = {
  ['relay-01'] = { hour = 17.5, region = 'relay_valley', weather = 'foggy' },
  ['tutorial-01'] = { hour = 10.5, region = 'home_field', weather = 'clear' },
  ['quarry-03'] = { hour = 13.0, region = 'old_quarry', weather = 'cloudy' },
  ['flats-04'] = { hour = 10.5, region = 'reed_flats', weather = 'foggy' },
  ['watchpost-05'] = { hour = 16.5, region = 'watchpost_ridge', weather = 'overcast' },
  ['orchard-06'] = { hour = 9.0, region = 'far_orchard', weather = 'cloudy' },
  ['station-07'] = { hour = 14.0, region = 'monitor_station', weather = 'clear' },
  ['boundary-08'] = { hour = 12.0, region = 'old_boundary', weather = 'overcast' },
  ['breach-09'] = { hour = 22.0, region = 'lower_quarter', weather = 'clear' },
  ['divide-10'] = { hour = 7.5, region = 'the_divide', weather = 'clear' },
  ['sawmill-11'] = { hour = 17.0, region = 'old_sawmill', weather = 'overcast' },
}
local placed = false

-- The valley's palette: a cold, grey-green haze with a weak, low sun. Every
-- weather the region can draw looks alike, so weather only changes how
-- thick the fog is (field mission, space and art). The home field draws
-- only clear weather, which keeps the engine's daylight palette.
local PALETTE = {
  fog = util.color.rgb(0.30, 0.33, 0.32),
  sky = util.color.rgb(0.36, 0.38, 0.39),
  ambient = util.color.rgb(0.30, 0.32, 0.33),
  sun = util.color.rgb(0.52, 0.46, 0.38),
}
-- The divide's dawn, the one clear sunrise in the game: Kauê comes up with the
-- sun behind him, and in the engine's own shade (0.18, 0.26, 0.38) he was a
-- black shape with no face (C6.2).
local DAWN_AMBIENT = util.color.rgb(0.54, 0.51, 0.53)
-- Kauê's close-up (C6.3) has a film's fill light: the same shade, stronger,
-- while only his face and the sky are in the picture.
local FILL_AMBIENT = util.color.rgb(0.95, 0.88, 0.86)
local FOG_DEPTH = { foggy = 1.7, overcast = 1.3, cloudy = 1.0 }

local function dawn(filled)
  local clear = core.weather.records['clear']
  if clear then clear.ambientColor['sunrise'] = filled and FILL_AMBIENT or DAWN_AMBIENT end
end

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
  dawn(false)
end

-- A new game starts at the template's 8:00. Advancing the clock to the
-- mission's hour, like waiting does, also applies the pending weather change
-- at once; otherwise a weather transition takes about a minute of real time
-- and the valley would open in clear weather (M0a.2c finding). Setting the
-- GameHour variable from Lua does not move the clock. The clock only moves
-- forward: a later mission at an earlier hour starts the next day.
local function startSetting()
  local s = SETTING[def.missionId] or SETTING['relay-01']
  local w = core.weather.records[s.weather]
  if w then core.weather.changeWeather(s.region, w) end
  local hour = (world.getGameTime() / 3600) % 24
  local ahead = (s.hour - hour) % 24
  -- Advancing by 0 applies no pending weather: a full day does.
  world.advanceTime(ahead > 0.001 and ahead or 24)
end

local function placeAtSpawn(player)
  local p = V.toEngine(def.spawnM, def)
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
        startSetting()
      end
      world.setGameTimeScale(0)
    end,
    onSave = function() return { placed = placed, missionId = def.missionId, baseId = def.chosenBaseId } end,
    onLoad = function(data)
      placed = data ~= nil and data.placed == true
      def = Current.fromSave(data)
    end,
  },
  eventHandlers = {
    DatumFillLight = function(e) dawn(e.on == true) end,
    -- A new mission: its spawn, its hour and its weather.
    DatumMissionSet = function(e)
      local nextDef = Current.load(e.missionId, e.baseId)
      local player = world.players[1]
      if not nextDef or not player then return end
      def = nextDef
      placed = true
      placeAtSpawn(player)
      startSetting()
      local s = SETTING[def.missionId] or SETTING['relay-01']
      print(('DATUM_BOOT mission=%s hour=%.1f weather=%s'):format(def.missionId, s.hour, s.weather))
    end,
  },
}
