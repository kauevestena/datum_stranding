-- Test-only player probe (M0a): third person, localization and ENU
-- calibration. Prints DATUM_* markers to the log. Never ships.
local camera = require('openmw.camera')
local core = require('openmw.core')
local interfaces = require('openmw.interfaces')
local self = require('openmw.self')
local ui = require('openmw.ui')
local ENU = require('scripts.datum.enu')

local U = ENU.UNITS_PER_METRE
local t, frames = 0, 0
local step, stepStart = 1, 0
local origin, mark, samples = nil, nil, {}

local function pos() local p = self.position return { p.x, p.y, p.z } end
local function teleport(dx, dy, dz, onGround, yaw)
  core.sendGlobalEvent('DatumTeleport', { x = origin[1] + dx, y = origin[2] + dy, z = origin[3] + dz,
    onGround = onGround, yaw = yaw })
end
local function stop()
  self.controls.movement, self.controls.sideMovement, self.controls.run = 0, 0, false
end
local function fmt(v) return ('%.4f'):format(v) end

local function l10nReport()
  local l = core.l10n('DS')
  local probe = core.l10n('DSProbe')
  local lines = {
    'languages=' .. l('menu.language.en') .. ' / ' .. l('menu.language.pt_BR'),
    'difficulty=' .. l('difficulty.survival'),
    'title=' .. l('game.title'),
    'closingFem=' .. l('story.closing', { gender = 'fem', length = 110.04 }),
    'fenceLine=' .. l('report.fenceLine', { length = 110.04, worstH = 33.54 }),
    'greetingMasc=' .. l('story.briefing.greeting', { gender = 'masc' }),
    'greetingFem=' .. l('story.briefing.greeting', { gender = 'fem' }),
    'apostrophe=' .. l('hud.reason.OUTSIDE_TOLERANCE', { point = 'P04' }),
    'oneDecimal=' .. probe('oneDecimal', { x = 1110.04 }),
    'integer=' .. probe('integer', { x = 13.5 }),
    'plain=' .. probe('plain', { x = 13.5 }),
    'missing=' .. l('probe.notAKey'),
  }
  for _, s in ipairs(lines) do print('DATUM_L10N ' .. s) end
  ui.showMessage(probe('diacritics'))
end

-- Each step runs for `dur` seconds of simulation time.
local STEPS = {
  { dur = 1.0, start = function() camera.setMode(camera.MODE.ThirdPerson) end },
  { dur = 0.5, start = function()
      origin = pos()
      print(('DATUM_PROBE cell=%s thirdPerson=%s controls=%s combat=%s'):format(
        tostring(self.cell), tostring(camera.getMode() == camera.MODE.ThirdPerson),
        type(interfaces.Controls), type(interfaces.Combat)))
      l10nReport()
    end },
  -- Up: lift 20 m and record every frame of the fall. The first frame
  -- after the teleport gives the scale; a second difference gives gravity.
  { dur = 1.0, start = function() teleport(0, 0, 20 * U, false); samples.fall = {} end,
    tick = function() local p = pos() if p[3] > origin[3] + 10 * U then table.insert(samples.fall, { t, p[3] }) end end },
  -- East and north: 20 m along each axis, snapped to the ground.
  { dur = 0.5, start = function() teleport(20 * U, 0, 100, true) end },
  { dur = 0.5, start = function() samples.east = pos(); teleport(0, 20 * U, 100, true) end },
  { dur = 0.5, start = function() samples.north = pos(); teleport(0, 0, 100, true, 0) end },
  -- Facing north (yaw 0): walk forward, strafe right, run forward.
  { dur = 2.0, start = function() interfaces.Controls.overrideMovementControls(true); mark = pos(); self.controls.movement = 1 end },
  { dur = 2.0, start = function() stop(); samples.walk = { mark, pos() }; mark = pos(); self.controls.sideMovement = 1 end },
  { dur = 2.0, start = function() stop(); samples.strafe = { mark, pos() }; mark = pos(); self.controls.movement = 1; self.controls.run = true end },
  { dur = 0.5, start = function()
      stop(); samples.run = { mark, pos() }
      interfaces.Controls.overrideMovementControls(false)
      local f = samples.fall
      samples.up = { origin[1], origin[2], f[1][2] }
      local a0, a1, a2 = f[1], f[math.floor((#f + 1) / 2)], f[#f]
      local g = 2 * ((a2[2] - a1[2]) / (a2[1] - a1[1]) - (a1[2] - a0[2]) / (a1[1] - a0[1])) / (a2[1] - a0[1])
      local function axis(name, p, k)
        local e = ENU.toEnu(origin, p)
        print(('DATUM_CALIB axis=%s measured=%s m expected=20 m scaleError=%s%%'):format(
          name, fmt(e[k]), fmt(100 * (e[k] - 20) / 20)))
      end
      axis('up', samples.up, 3)
      axis('east', samples.east, 1)
      axis('north', samples.north, 2)
      print(('DATUM_CALIB gravity=%s m/s2 along +Z (negative = falls along -Z) samples=%d'):format(
        fmt(g / U), #f))
      for _, name in ipairs({ 'walk', 'strafe', 'run' }) do
        local a, b = samples[name][1], samples[name][2]
        local de, dn = (b[1] - a[1]) / U, (b[2] - a[2]) / U
        print(('DATUM_CALIB move=%s bearing=%s deg distance=%s m speed=%s m/s'):format(
          name, fmt(ENU.bearing(de, dn)), fmt(math.sqrt(de * de + dn * dn)), fmt(math.sqrt(de * de + dn * dn) / 2)))
      end
      print('DATUM_DONE')
    end },
}

local function onUpdate(dt)
  if dt <= 0 then return end
  t = t + dt
  frames = frames + 1
  local s = STEPS[step]
  if not s then return end
  if not s.started then
    s.started = true
    stepStart = t
    s.start()
  elseif t - stepStart >= s.dur then
    step = step + 1
  elseif s.tick then
    s.tick()
  end
end

return { engineHandlers = { onUpdate = onUpdate } }
