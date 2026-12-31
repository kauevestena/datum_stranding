-- Test-only player probe (M0a): third person, localization and ENU
-- calibration. Prints DATUM_* markers to the log. Never ships.
local camera = require('openmw.camera')
local storage = require('openmw.storage')
local core = require('openmw.core')
local input = require('openmw.input')
local interfaces = require('openmw.interfaces')
local self = require('openmw.self')
local anim = require('openmw.animation')
local ui = require('openmw.ui')
local types = require('openmw.types')
local util = require('openmw.util')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local HUD_CELLS = require('domain.hud').HUNCH_CELLS
local def = require('domain.fixtures.relay_01')
-- The valley's ants' numbers at a level (specs/bestiary.md).
local function antStat(level, key) return require('domain.perils').stat(def, level, 'mutant-ant', key) end

local U = ENU.UNITS_PER_METRE
local t, frames = 0, 0
local step, stepStart = 1, 0
local origin, mark, samples = nil, nil, {}

local function pos() local p = self.position return { p.x, p.y, p.z } end
local function teleportTo(p, onGround, yaw)
  core.sendGlobalEvent('DatumTeleport', { x = p[1], y = p[2], z = p[3], onGround = onGround, yaw = yaw })
end
local function teleport(dx, dy, dz, onGround, yaw)
  teleportTo({ origin[1] + dx, origin[2] + dy, origin[3] + dz }, onGround, yaw)
end
-- Rendered evidence: stand at a fixture viewpoint and announce it, so the
-- Xvfb runner captures the screen (tools/omw_probe.sh --display xvfb).
local function viewSteps(steps)
  local tour = {}
  table.insert(steps, { dur = 0.1, start = function() tour.t, tour.frames = t, frames end })
  -- C1.3a: then the home field of mission 1, in its own cells.
  -- C2.3a: then mission 3's old quarry; C2.7a: then mission 4's reed flats;
  -- C3.3a: then mission 5's watchpost; C4.3a: then mission 6's far orchard;
  -- C4.5a: then mission 7's monitor station; C4.7a: then mission 8's old boundary;
  -- C5.3: then mission 9's lower quarter; C5.7: then mission 10's divide;
  -- C7.7: then the open job's sawmill.
  local home = require('domain.fixtures.tutorial_01')
  local quarry = require('domain.fixtures.quarry_03')
  local flats = require('domain.fixtures.flats_04')
  local watchpost = require('domain.fixtures.watchpost_05')
  local orchard = require('domain.fixtures.orchard_06')
  local station = require('domain.fixtures.station_07')
  local boundary = require('domain.fixtures.boundary_08')
  local breach = require('domain.fixtures.breach_09')
  local divide = require('domain.fixtures.divide_10')
  local sawmill = require('domain.fixtures.sawmill_11')
  local views = {}
  for _, v in ipairs(V.views(def)) do views[#views + 1] = { v = v, def = def } end
  for _, v in ipairs(V.views(home)) do views[#views + 1] = { v = v, def = home } end
  for _, v in ipairs(V.views(quarry)) do views[#views + 1] = { v = v, def = quarry } end
  for _, v in ipairs(V.views(flats)) do views[#views + 1] = { v = v, def = flats } end
  for _, v in ipairs(V.views(watchpost)) do views[#views + 1] = { v = v, def = watchpost } end
  for _, v in ipairs(V.views(orchard)) do views[#views + 1] = { v = v, def = orchard } end
  for _, v in ipairs(V.views(station)) do views[#views + 1] = { v = v, def = station } end
  for _, v in ipairs(V.views(boundary)) do views[#views + 1] = { v = v, def = boundary } end
  for _, v in ipairs(V.views(breach)) do views[#views + 1] = { v = v, def = breach } end
  for _, v in ipairs(V.views(divide)) do views[#views + 1] = { v = v, def = divide } end
  for _, v in ipairs(V.views(sawmill)) do views[#views + 1] = { v = v, def = sawmill } end
  for _, item in ipairs(views) do
    local v = item.v
    local at = V.toEngine(v.at, item.def)
    table.insert(steps, { dur = 3.0, shot = false,
      start = function() teleportTo({ at[1], at[2], at[3] + 100 }, true, V.yawTowards(v.at, v.towards)) end,
      tick = function(s) if not s.shot and t - stepStart > 1.5 then s.shot = true print('DATUM_SHOT ' .. v.id)
        local w, n = core.weather.getCurrent(self.cell), core.weather.getNext(self.cell)
        print(('DATUM_WEATHER at=%s current=%s next=%s transition=%s'):format(v.id, w and w.recordId or 'none',
          n and n.recordId or 'none', tostring(core.weather.getTransition(self.cell))))
      end end })
  end
  table.insert(steps, { dur = 2.0, start = function()
    -- Not a benchmark (N03): software rendering, teleports and captures included.
    print(('DATUM_FPS views=%.1f frames=%d seconds=%.1f'):format((frames - tour.frames) / (t - tour.t),
      frames - tour.frames, t - tour.t))
    print('DATUM_VIEWS done')
  end })
  -- Every marker is out: leave instead of idling until the runner's timeout.
  table.insert(steps, { dur = 1.0, start = function() core.quit() end })
end
local function stop()
  self.controls.movement, self.controls.sideMovement, self.controls.run = 0, 0, false
end
local function lockInput(on)
  interfaces.Controls.overrideMovementControls(on)
  for _, k in ipairs({ 'Looking' }) do
    types.Player.setControlSwitch(self, types.Player.CONTROL_SWITCH[k], not on)
  end
end
-- The engine moves the player after the scripts of a frame, so the position
-- a script reads belongs to the clock of the frame before (samples.at), not to
-- `t`. Timed by `t`, one long frame at either end reads as a wrong speed.
local function beginMove(name)
  samples.moves = samples.moves or {}
  table.insert(samples.moves, { name = name, a = pos(), t0 = samples.at, yaw0 = self.rotation:getYaw() })
end
local function endMove()
  local m = samples.moves[#samples.moves]
  m.z, m.t1, m.yaw1 = pos(), samples.at, self.rotation:getYaw()
  m.engine = types.Actor.getCurrentSpeed(self)
end
local function fmt(v) return ('%.4f'):format(v) end

-- M2.1, M2.2: what the HUD shows, through its interface.
local function hud(label, cond)
  local v = interfaces.DatumHud.view()
  print(('DATUM_HUD %s ok=%s state=%s health=%.0f/%.0f message=%s progress=%s rtk=%s/%s/%s pending=%s weapon=%s/%s visible=%s'):format(
    label, tostring(cond(v) == true), v.state, v.health, v.healthBase, tostring(v.messageKey),
    tostring(v.progressText), tostring(v.rtkStatus), tostring(v.rtkText), tostring(v.rtkBase), v.pending,
    v.weapon, v.rounds, tostring(v.visible)))
end

local function l10nReport()
  local l = core.l10n('DS')
  local probe = core.l10n('DSProbe')
  local lines = {
    'languages=' .. l('menu.language.en') .. ' / ' .. l('menu.language.pt_BR'),
    'difficulty=' .. l('difficulty.survival'),
    'title=' .. l('game.title'),
    'closingFem=' .. l('story.closing', { gender = 'fem', length = 110.04 }),
    'fenceLine=' .. l('report.fenceLine', { length = 110.04, worstH = 1.34 }),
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
  -- No vanity camera: after 30 s without input it orbits the player and the
  -- evidence shots would look the wrong way (M0b.1 finding).
  { dur = 1.0, start = function()
      -- The game, not the probe, puts the camera in third person: checked in
      -- DATUM_PROBE below.
      types.Player.setControlSwitch(self, types.Player.CONTROL_SWITCH.VanityMode, false)
    end },
  -- M0a.2: a new game starts at the entry spawn (content/scripts/datum/bootstrap.lua).
  -- Calibration then runs from B01, in the flat clearing.
  { dur = 1.0, start = function()
      local e = ENU.toEnu(ENU.VALLEY_ORIGIN, pos())
      local s = def.spawnM
      local d = math.sqrt((e[1] - s[1]) ^ 2 + (e[2] - s[2]) ^ 2)
      print(('DATUM_SPAWN ok=%s enu=%s,%s,%s horizontal_error=%s m'):format(
        tostring(d < 0.5 and math.abs(e[3] - s[3]) < 0.5), fmt(e[1]), fmt(e[2]), fmt(e[3]), fmt(d)))
      local b = V.toEngine(def.base.markM)
      teleportTo({ b[1], b[2], b[3] + 100 }, true, 0)
    end },
  { dur = 0.5, start = function()
      origin = pos()
      local weather = core.weather.getCurrent(self.cell)
      print(('DATUM_PROBE cell=%s thirdPerson=%s shoulder=%s controls=%s combat=%s weather=%s hour=%.2f'):format(
        tostring(self.cell), tostring(camera.getMode() == camera.MODE.ThirdPerson),
        tostring(storage.playerSection('SettingsOMWCameraThirdPerson'):get('viewOverShoulder')),
        type(interfaces.Controls), type(interfaces.Combat), weather and weather.recordId or 'none',
        (core.getGameTime() / 3600) % 24))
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
  -- Walk in four headings, then strafe and run. Yaw is read back at both ends.
  -- Speed is measured after a settling time and compared with the engine's own
  -- speed in units/s, so UNITS_PER_METRE is not involved.
  { dur = 0.5, start = function() lockInput(true) end },
  { dur = 0.6, start = function() stop(); teleport(0, 0, 100, true, math.rad(0)) end },
  { dur = 0.6, start = function() self.controls.movement, self.controls.sideMovement, self.controls.run = 1, 0, false end },
  { dur = 1.2, start = function() beginMove('north') end },
  { dur = 0.1, start = function() endMove() end },
  { dur = 0.6, start = function() stop(); teleport(0, 0, 100, true, math.rad(90)) end },
  { dur = 0.6, start = function() self.controls.movement, self.controls.sideMovement, self.controls.run = 1, 0, false end },
  { dur = 1.2, start = function() beginMove('east') end },
  { dur = 0.1, start = function() endMove() end },
  { dur = 0.6, start = function() stop(); teleport(0, 0, 100, true, math.rad(180)) end },
  { dur = 0.6, start = function() self.controls.movement, self.controls.sideMovement, self.controls.run = 1, 0, false end },
  { dur = 1.2, start = function() beginMove('south') end },
  { dur = 0.1, start = function() endMove() end },
  { dur = 0.6, start = function() stop(); teleport(0, 0, 100, true, math.rad(270)) end },
  { dur = 0.6, start = function() self.controls.movement, self.controls.sideMovement, self.controls.run = 1, 0, false end },
  { dur = 1.2, start = function() beginMove('west') end },
  { dur = 0.1, start = function() endMove() end },
  { dur = 0.6, start = function() stop(); teleport(0, 0, 100, true, math.rad(0)) end },
  { dur = 0.6, start = function() self.controls.movement, self.controls.sideMovement, self.controls.run = 0, 1, false end },
  { dur = 1.2, start = function() beginMove('strafe') end },
  { dur = 0.1, start = function() endMove() end },
  { dur = 0.6, start = function() stop(); teleport(0, 0, 100, true, math.rad(0)) end },
  { dur = 0.6, start = function() self.controls.movement, self.controls.sideMovement, self.controls.run = 1, 0, true end },
  { dur = 1.2, start = function() beginMove('run') end },
  { dur = 0.1, start = function() endMove() end },
  { dur = 0.5, start = function()
      lockInput(false)
      local f = samples.fall
      samples.up = { origin[1], origin[2], f[1][2] }
      local a0, a1, a2 = f[1], f[math.floor((#f + 1) / 2)], f[#f]
      local g = 2 * ((a2[2] - a1[2]) / (a2[1] - a1[1]) - (a1[2] - a0[2]) / (a1[1] - a0[1])) / (a2[1] - a0[1])
      -- Teleport read-back: checks axes and the transform, NOT the scale.
      for _, a in ipairs({ { 'up', 3 }, { 'east', 1 }, { 'north', 2 } }) do
        local e = ENU.toEnu(origin, samples[a[1]])
        print(('DATUM_CALIB readback=%s enu=%s,%s,%s'):format(a[1], fmt(e[1]), fmt(e[2]), fmt(e[3])))
      end
      print(('DATUM_CALIB gravity=%s units/s2'):format(fmt(g)))
      local b = self:getBoundingBox().halfSize
      local h = types.Actor.getPathfindingAgentBounds(self).halfExtents
      print(('DATUM_CALIB size units: bbox=%s,%s,%s agent=%s,%s,%s'):format(
        fmt(b.x * 2), fmt(b.y * 2), fmt(b.z * 2), fmt(h.x * 2), fmt(h.y * 2), fmt(h.z * 2)))
      for _, m in ipairs(samples.moves or {}) do
        local a, z = m.a, m.z
        local dx, dy = z[1] - a[1], z[2] - a[2]
        print(('DATUM_CALIB move=%s yaw=%s..%s bearing=%s speed=%s engine=%s units/s'):format(
          m.name, fmt(math.deg(m.yaw0)), fmt(math.deg(m.yaw1)), fmt(ENU.bearing(dx, dy)),
          fmt(math.sqrt(dx * dx + dy * dy) / (m.t1 - m.t0)), fmt(m.engine)))
      end
      print('DATUM_DONE')
    end },
}
-- M0a.2b: walk into the rock and the pump-house wall, and through its doorway.
-- Each walk would carry the player past the obstacle if it had no collision.
-- Foliage and the refuge's stakes have none: the last two go through them.
local function collisionSteps(steps)
  local lay = def.layout
  local rock, house = lay.rockM.centerM, lay.pumpHouse.centerM
  local brush = lay.brushPatches[1]
  local cut = lay.weedCutPathM[2]  -- the weed-cut vertex before the brush
  local walks = {
    { id = 'rock', from = { rock[1] - 7, rock[2], rock[3] }, yaw = 90,
      pass = function(e) return e[1] < rock[1] - 1.5 end },
    { id = 'pump-house-wall', from = { house[1] - 8, house[2], house[3] }, yaw = 90,
      pass = function(e) return e[1] < house[1] - lay.pumpHouse.sizeM[1] / 2 end },
    { id = 'pump-house-door', from = { house[1], house[2] - 6, house[3] }, yaw = 0,
      pass = function(e) return e[2] > house[2] - lay.pumpHouse.sizeM[2] / 2 + 0.5 end },
    -- M0a.2c: BR01 blocks the weed cut until it is cleared (F06).
    { id = 'brush', from = cut, yaw = ENU.bearing(brush.centerM[1] - cut[1], brush.centerM[2] - cut[2]),
      pass = function(e)
        return math.sqrt((e[1] - brush.centerM[1]) ^ 2 + (e[2] - brush.centerM[2]) ^ 2) > brush.radiusM - 0.5
      end },
    { id = 'through-stake', from = { 0, 3 - def.clearing.radiusM, 0 }, yaw = 180,
      pass = function(e) return e[2] < -def.clearing.radiusM - 1 end },
    { id = 'through-shrub', from = { -99.5, -40.6, 4 }, yaw = 270,
      pass = function(e) return e[1] < -104 end },
  }
  table.insert(steps, { dur = 0.2, start = function() lockInput(true) end })
  for _, w in ipairs(walks) do
    local at = V.toEngine(w.from)
    table.insert(steps, { dur = 0.8, start = function() stop(); teleportTo({ at[1], at[2], at[3] + 50 }, true, math.rad(w.yaw)) end })
    table.insert(steps, { dur = 3.5, start = function() self.controls.movement, self.controls.run = 1, false end })
    table.insert(steps, { dur = 0.2, start = function()
      stop()
      local e = ENU.toEnu(ENU.VALLEY_ORIGIN, pos())
      print(('DATUM_COLLIDE %s ok=%s end=%s,%s'):format(w.id, tostring(w.pass(e)), fmt(e[1]), fmt(e[2])))
    end })
  end
  table.insert(steps, { dur = 0.2, start = function() lockInput(false) end })
end
-- M0a.2d: speeds come from the addon's game settings, and jump is off.
local function locomotionSteps(steps)
  local P = def.encounter.player
  local JUMPING = types.Player.CONTROL_SWITCH.Jumping
  local jump = {}
  table.insert(steps, { dur = 0.1, start = function()
    local speed = {}
    for _, m in ipairs(samples.moves or {}) do
      local dx, dy = m.z[1] - m.a[1], m.z[2] - m.a[2]
      speed[m.name] = math.sqrt(dx * dx + dy * dy) / (m.t1 - m.t0) / U
    end
    local walk, run = speed.north or 0, speed.run or 0
    print(('DATUM_LOCOMOTION walk=%.3f run=%.3f target=%.3f,%.3f m/s ok=%s'):format(walk, run, P.walkMps, P.runMps,
      tostring(math.abs(walk / P.walkMps - 1) < 0.03 and math.abs(run / P.runMps - 1) < 0.03)))
    jump.initial = types.Player.getControlSwitch(self, JUMPING)
  end })
  -- Press Jump through the input layer, as a player would, once with the
  -- switch forced on (a control that the press works) and once as shipped.
  local function attempt(name, switch)
    table.insert(steps, { dur = 0.8, start = function()
        stop(); teleport(0, 0, 100, true, 0)
        types.Player.setControlSwitch(self, JUMPING, switch())
      end })
    table.insert(steps, { dur = 1.2,
      start = function() jump[name] = { z0 = pos()[3], top = pos()[3] } end,
      tick = function()
        if t - stepStart < 0.3 then input.activateTrigger('Jump') end
        jump[name].top = math.max(jump[name].top, pos()[3])
      end })
  end
  attempt('control', function() return true end)
  attempt('shipped', function() return jump.initial end)
  table.insert(steps, { dur = 0.1, start = function()
    types.Player.setControlSwitch(self, JUMPING, P.jumpEnabled == true)
    local c = (jump.control.top - jump.control.z0) / U
    local r = (jump.shipped.top - jump.shipped.z0) / U
    print(('DATUM_JUMP initial=%s control_rise=%.2f rise=%.2f m ok=%s'):format(tostring(jump.initial), c, r,
      tostring(jump.initial == (P.jumpEnabled == true) and c > 0.3 and r < 0.05)))
  end })
end
-- L09: the shipped UI font with every pt-BR letter, at the refuge.
local function fontSteps(steps)
  local c = def.clearing.centerM
  local at = V.toEngine({ c[1], c[2] - 4, c[3] })
  table.insert(steps, { dur = 3.0, shot = false,
    start = function()
      teleportTo({ at[1], at[2], at[3] + 100 }, true, 0)
      ui.showMessage(core.l10n('DSProbe')('diacritics') .. '\n'
        .. core.l10n('DS')('hud.reason.OUTSIDE_TOLERANCE', { point = 'P04' }))
    end,
    tick = function(s) if not s.shot and t - stepStart > 1.5 then s.shot = true print('DATUM_SHOT ui-font') end end })
end
-- M0a.2e: the mutant ant on the road ahead of the entry spawn, in each animation.
local antState = {}
local function antSteps(steps)
  local s, c = def.spawnM, def.clearing.centerM
  local dx, dy = c[1] - s[1], c[2] - s[2]
  local n = math.sqrt(dx * dx + dy * dy)
  dx, dy = dx / n, dy / n
  local at = { s[1] + 6 * dx - 2.2 * dy, s[2] + 6 * dy + 2.2 * dx, s[3] }   -- ahead, a little left
  local to = { at[1] + 12 * dy, at[2] - 12 * dx, at[3] }   -- across the view, to the right
  local antE, toE, stand = V.toEngine(at), V.toEngine(to), V.toEngine(s)
  local health = types.Actor.stats.dynamic.health(self)
  local function cmd(name, extra)
    local e = extra or {}
    e.cmd = name
    core.sendGlobalEvent('DatumAnt', e)
  end
  local function shotAfter(name, delay, cond)
    return function(st)
      if not st.shot and t - stepStart > delay and (not cond or cond()) then
        st.shot = true
        print('DATUM_SHOT ' .. name)
      end
    end
  end
  table.insert(steps, { dur = 1.0, start = function()
      health.current = 5000   -- survive the attack phase
      teleportTo({ stand[1], stand[2], stand[3] + 100 }, true, V.yawTowards(s, c))
      cmd('spawn', { x = antE[1], y = antE[2], z = antE[3] + 50, yaw = V.yawTowards(at, s) })
    end })
  table.insert(steps, { dur = 3.0, tick = shotAfter('ant-idle', 2.0), start = function() end })
  table.insert(steps, { dur = 0.1, start = function() cmd('report') end })
  -- Close up, from the ant's left, looking a little past it so the player does not hide it.
  local fx, fy = s[1] - at[1], s[2] - at[2]
  local fn = math.sqrt(fx * fx + fy * fy)
  fx, fy = fx / fn, fy / fn                       -- the ant faces the spawn
  -- In front of the ant and a little to its left, turned 22 degrees left of it.
  local near = { at[1] + 3.4 * fx - 1.2 * fy, at[2] + 3.4 * fy + 1.2 * fx, at[3] }
  local nearE = V.toEngine(near)
  table.insert(steps, { dur = 3.0, tick = shotAfter('ant-close', 2.0), start = function()
      teleportTo({ nearE[1], nearE[2], nearE[3] + 100 }, true, V.yawTowards(near, at) - math.rad(22))
    end })
  table.insert(steps, { dur = 0.5, start = function()
      teleportTo({ stand[1], stand[2], stand[3] + 100 }, true, V.yawTowards(s, c))
    end })
  table.insert(steps, { dur = 6.5, tick = shotAfter('ant-walk', 2.5),
    start = function() cmd('walk', { x = toE[1], y = toE[2], z = toE[3] }) end })
  table.insert(steps, { dur = 0.1, start = function() cmd('report') end })
  table.insert(steps, { dur = 7.0, tick = shotAfter('ant-attack', 0.0,
      function() return antState.attack1 and t - antState.attack1 > 0.45 end),
    start = function() antState = {}; cmd('attack') end })
  table.insert(steps, { dur = 0.1, start = function() cmd('report') end })
  table.insert(steps, { dur = 3.5, tick = shotAfter('ant-death', 2.8), start = function() cmd('die') end })
  table.insert(steps, { dur = 0.1, start = function() cmd('report') end })
  table.insert(steps, { dur = 0.5, start = function()
      cmd('remove')
      health.current = health.base
    end })
end
-- C2.4: the crooked-winged mutant at the same spot: its groups with the
-- rattle, a close look, and the rattle played over a walk (probe_ant.lua:
-- DATUM_WINGED). It walks only the quarry, but the model is the same here.
local function wingedSteps(steps)
  local s, c = def.spawnM, def.clearing.centerM
  local dx, dy = c[1] - s[1], c[2] - s[2]
  local n = math.sqrt(dx * dx + dy * dy)
  dx, dy = dx / n, dy / n
  local at = { s[1] + 6 * dx - 2.2 * dy, s[2] + 6 * dy + 2.2 * dx, s[3] }
  local to = { at[1] + 12 * dy, at[2] - 12 * dx, at[3] }
  local antE, toE, stand = V.toEngine(at), V.toEngine(to), V.toEngine(s)
  local function cmd(name, extra)
    local e = extra or {}
    e.cmd = name
    core.sendGlobalEvent('DatumAnt', e)
  end
  local function shotAfter(name, delay)
    return function(st)
      if not st.shot and t - stepStart > delay then st.shot = true print('DATUM_SHOT ' .. name) end
    end
  end
  table.insert(steps, { dur = 1.0, start = function()
      teleportTo({ stand[1], stand[2], stand[3] + 100 }, true, V.yawTowards(s, c))
      cmd('spawn', { x = antE[1], y = antE[2], z = antE[3] + 50, yaw = V.yawTowards(at, s),
                     record = 'ds_winged_mutant', tag = 'WINGED' })
    end })
  table.insert(steps, { dur = 3.0, tick = shotAfter('winged-idle', 2.0), start = function() end })
  local fx, fy = s[1] - at[1], s[2] - at[2]
  local fn = math.sqrt(fx * fx + fy * fy)
  fx, fy = fx / fn, fy / fn
  local near = { at[1] + 3.4 * fx - 1.2 * fy, at[2] + 3.4 * fy + 1.2 * fx, at[3] }
  local nearE = V.toEngine(near)
  table.insert(steps, { dur = 3.0, tick = shotAfter('winged-close', 2.0), start = function()
      teleportTo({ nearE[1], nearE[2], nearE[3] + 100 }, true, V.yawTowards(near, at) - math.rad(22))
    end })
  -- The rattle close up, standing: the wings at their height. At a quarter
  -- speed, as each screenshot lands half a second or more after its
  -- DATUM_SHOT, later than one 0.8 s rattle lasts.
  table.insert(steps, { dur = 3.0, tick = shotAfter('winged-rattle-close', 0.3),
    start = function() cmd('rattle', { speed = 0.25 }) end })
  table.insert(steps, { dur = 0.5, start = function()
      teleportTo({ stand[1], stand[2], stand[3] + 100 }, true, V.yawTowards(s, c))
    end })
  table.insert(steps, { dur = 6.0,
    tick = function(st)
      if not st.rattled and t - stepStart > 2.0 then st.rattled = true cmd('rattle', { speed = 0.25 }) end
      if not st.shot and t - stepStart > 2.3 then st.shot = true print('DATUM_SHOT winged-rattle') end
    end,
    start = function() cmd('walk', { x = toE[1], y = toE[2], z = toE[3] }) end })
  table.insert(steps, { dur = 0.1, start = function() cmd('report') end })
  table.insert(steps, { dur = 0.5, start = function() cmd('remove') end })
end
-- C5.8a: Kauê's figure on the divide, east of B101: with his shield, idle,
-- close up, walking, backing away facing the Surveyor, talking over a walk,
-- the bash and the flinch; then without it, its halves on the ground,
-- pleading and fallen (probe_kaue.lua: DATUM_KAUE_FIG).
local function kaueSteps(steps)
  local dv = require('domain.fixtures.divide_10')
  local b = dv.base.markM
  local stand = { b[1] - 1.0, b[2], b[3] }
  local at = { b[1] + 4.5, b[2] + 1.6, b[3] }
  local side = { at[1] + 1.0, at[2] + 7.0, at[3] }
  local standE, atE, sideE = V.toEngine(stand, dv), V.toEngine(at, dv), V.toEngine(side, dv)
  local near = { at[1] - 3.0, at[2] - 0.8, at[3] }
  local nearE = V.toEngine(near, dv)
  local function cmd(name, extra)
    local e = extra or {}
    e.cmd = name
    core.sendGlobalEvent('DatumAnt', e)
  end
  local function shotAfter(name, delay)
    return function(st)
      if not st.shot and t - stepStart > delay then st.shot = true print('DATUM_SHOT ' .. name) end
    end
  end
  local function home() teleportTo({ standE[1], standE[2], standE[3] + 100 }, true, V.yawTowards(stand, at)) end
  local function spawn(record)
    cmd('spawn', { x = atE[1], y = atE[2], z = atE[3] + 50, yaw = V.yawTowards(at, stand), record = record,
                   script = 'scripts/probe_kaue.lua' })
  end
  table.insert(steps, { dur = 1.5, start = function() home() spawn('ds_kaue') end })
  table.insert(steps, { dur = 3.0, tick = shotAfter('kaue-guard', 2.0), start = function() cmd('idle') end })
  table.insert(steps, { dur = 3.0, tick = shotAfter('kaue-close', 2.0), start = function()
      teleportTo({ nearE[1], nearE[2], nearE[3] + 100 }, true, V.yawTowards(near, at) - math.rad(18))
    end })
  table.insert(steps, { dur = 0.5, start = function() cmd('report') home() end })
  table.insert(steps, { dur = 6.0, tick = shotAfter('kaue-walk', 2.5),
    start = function() cmd('walk', { x = sideE[1], y = sideE[2], z = sideE[3] }) end })
  table.insert(steps, { dur = 0.1, start = function() cmd('report') end })
  table.insert(steps, { dur = 3.5, start = function() cmd('back') end })
  table.insert(steps, { dur = 0.1, start = function() cmd('report') end })
  table.insert(steps, { dur = 3.5, tick = shotAfter('kaue-talk', 1.2), start = function() cmd('talk', { speed = 0.6 }) end })
  table.insert(steps, { dur = 0.1, start = function() cmd('report') end })
  -- The bash and the flinch at a quarter speed: each screenshot lands half a
  -- second or more after its DATUM_SHOT (C2.4).
  table.insert(steps, { dur = 4.6, tick = shotAfter('kaue-bash', 1.7), start = function() cmd('bash', { speed = 0.25 }) end })
  table.insert(steps, { dur = 0.1, start = function() cmd('report') end })
  table.insert(steps, { dur = 2.6, tick = shotAfter('kaue-flinch', 0.1), start = function() cmd('hit', { speed = 0.25 }) end })
  table.insert(steps, { dur = 0.1, start = function() cmd('report') end })
  -- The shield broken: the bare figure in his place, its halves at his feet.
  table.insert(steps, { dur = 1.5, start = function()
      cmd('remove')
      home()
      spawn('ds_kaue_bare')
      local h = V.toEngine({ at[1] - 1.2, at[2] - 0.9, at[3] }, dv)
      cmd('prop', { record = 'ds_dv_shield_broken', x = h[1], y = h[2], z = h[3] + 20, yaw = 0.4 })
    end })
  table.insert(steps, { dur = 3.0, tick = shotAfter('kaue-bare', 2.0), start = function() cmd('idle') end })
  table.insert(steps, { dur = 3.5, tick = shotAfter('kaue-plead', 1.2), start = function() cmd('talk', { speed = 0.6 }) end })
  table.insert(steps, { dur = 0.1, start = function() cmd('report') end })
  table.insert(steps, { dur = 4.0, tick = shotAfter('kaue-fallen', 3.0), start = function() cmd('die') end })
  table.insert(steps, { dur = 0.1, start = function() cmd('report') end })
  table.insert(steps, { dur = 0.5, start = function() cmd('remove') end })
end
-- M0b.1: the encounter. Runtime population across levels, then C1 on
-- Medium: pursuit at the raised speed and a strike, a retreat when the player
-- reaches the refuge, a stop at the tolerance edge, and the refuge's damage
-- veto across repeated crossings. probe_global.lua prints the DATUM_ENC lines.
local encMode, encCount = {}, {}
-- What blows have taken since the last reset, counted as health falls from
-- one frame to the next: the refuge heals between them (C6.9).
local wounds = { last = nil, lost = 0 }
local function countWounds()
  local h = types.Actor.stats.dynamic.health(self).current
  if wounds.last and h < wounds.last then wounds.lost = wounds.lost + wounds.last - h end
  wounds.last = h
end
local function unhurt(h)
  types.Actor.stats.dynamic.health(self).current = h
  wounds.last, wounds.lost = h, 0
end
local function encounterSteps(steps)
  local health = types.Actor.stats.dynamic.health(self)
  local saved = {}
  local function enc(cmd, e)
    e = e or {}
    e.cmd = cmd
    core.sendGlobalEvent('DatumEnc', e)
  end
  -- Turned a little left of `towards`, so the player model does not hide the ant.
  local function stand(at, towards, turn)
    local p = V.toEngine(at)
    teleportTo({ p[1], p[2], p[3] + 100 }, true, V.yawTowards(at, towards) - math.rad(turn or 0))
  end
  local function shotAfter(name, delay)
    return function(st)
      if not st.shot and t - stepStart > delay then st.shot = true print('DATUM_SHOT ' .. name)
      end
    end
  end
  local function everyone(level)
    local ids = require('domain.perils').population(def, level)
    table.sort(ids)
    return table.concat(ids, ',')
  end
  local ON_MEDIUM, ON_HARD = everyone('medium'), everyone('hard')
  local c = def.clearing.centerM
  -- Population: Medium has the packs of C1 and C2, Hard adds C3 and C4's pack
  -- (C7.1c), back to Medium.
  table.insert(steps, { dur = 1.0, start = function()
      saved.base, saved.current = health.base, health.current
      stand(c, { 0, 10, 0 })
      enc('level', { level = 'medium' })
    end })
  for _, l in ipairs({ { 'medium', ON_MEDIUM }, { 'hard', ON_HARD }, { 'medium', ON_MEDIUM } }) do
    table.insert(steps, { dur = 1.0, start = function() enc('level', { level = l[1] }) end })
    table.insert(steps, { dur = 0.1, start = function() enc('population', { expect = l[2] }) end })
  end
  -- C1 placed at A0 facing the player, and placed again each second until it
  -- pursues: sent back to patrol, it may turn towards its next node before it
  -- sees the player (it walks there now; once the engine's Travel limit kept
  -- it standing, 128 m from the node).
  local function holdC1(at, towards)
    return function()
      if not encMode.pursue and t - stepStart >= 0.5 and (t - stepStart) % 1.0 < 0.1 then
        enc('place', { id = 'C1', at = at, towards = towards, node = 1 })
      end
    end
  end
  -- Pursuit: the player stands 28 m from the centre, C1 21 m beyond, facing
  -- them (clear of the boulder before retreat node 2, at -38.9, 30.0).
  local P0, A0 = { -22, 18, 0 }, { -35, 34, 0 }
  table.insert(steps, { dur = 1.0, start = function()
      health.base = 100
      unhurt(100)
      stand(P0, A0, 25)
      encMode, encCount = {}, {}
    end })
  table.insert(steps, { dur = 10.0, tick = function(st) holdC1(A0, P0)() shotAfter('enc-pursuit', 3.2)(st) end,
    start = function() enc('place', { id = 'C1', at = A0, towards = P0, node = 1 }) end,
    done = function() return health.current < 100 or (encMode.attack and t - encMode.attack > 3.0) end })
  table.insert(steps, { dur = 0.1, start = function()
      enc('pursue')
      enc('strike', { expect = 100 - antStat('medium', 'hitDamage') })
    end })
  -- Retreat: C1 recovers and attacks again; during that windup the player
  -- steps into the refuge. The attack in progress lands nothing and C1 leaves
  -- for a retreat node hidden from the player.
  local P1 = { -10, 8, 0 }
  table.insert(steps, { dur = 6.0, start = function() end,
    done = function() return (encCount.attack or 0) >= 2 end })
  table.insert(steps, { dur = 40.0, tick = shotAfter('enc-retreat', 4.0),
    start = function() encMode = {} stand(P1, A0, 25) end,
    done = function() return encMode.search ~= nil end })
  table.insert(steps, { dur = 0.1, start = function()
      enc('retreat', { lost = wounds.lost, damage = antStat('medium', 'hitDamage'), attacks = encCount.attack or 0 })
    end })
  -- Edge: pursued again, the player stops in the bright ring, which a Medium
  -- ant does not endure: it stops at the edge and searches. On the far side of
  -- the refuge from C1's nodes: the engine can keep the heading of an ant's
  -- walk when it sets it down elsewhere, and there it looks the player's way
  -- with that heading too (at A0 it looked past them, up to 15 s of placings).
  local PS, A1 = { -20, -20, 0 }, { -34, -34, 0 }
  table.insert(steps, { dur = 1.0, start = function()
      unhurt(100)
      stand(PS, A1, 25)
      encMode = {}
    end })
  local P2 = { -13.6, -13.6, 0 }   -- 19.2 m from the centre: the bright ring
  table.insert(steps, { dur = 15.0, tick = function(st)
      holdC1(A1, PS)()
      -- Into the ring two seconds into the chase, still in the ant's sight.
      if encMode.pursue and t - encMode.pursue > 2.0 and not st.moved then st.moved = true stand(P2, A1, 25) end
      shotAfter('enc-edge', 6.0)(st)
    end,
    start = function() enc('place', { id = 'C1', at = A1, towards = PS, node = 1 }) end,
    done = function() return encMode.search ~= nil and t - encMode.search > 1.0 end })
  table.insert(steps, { dur = 0.1, start = function() enc('edge', { lost = wounds.lost, damage = 0 }) end })
  -- The veto across repeated crossings: hits from C1 at 17.6 m (inside) do
  -- nothing, at 18.4 m (outside, in the ring) they land.
  local inside, outside = { 0, -17.6, 0 }, { 0, -18.4, 0 }
  table.insert(steps, { dur = 0.5, start = function() unhurt(100) end })
  for _ = 1, 4 do
    table.insert(steps, { dur = 0.4, start = function() stand(inside, c) end })
    table.insert(steps, { dur = 0.3, start = function() enc('hit', { id = 'C1', damage = 5 }) end })
    table.insert(steps, { dur = 0.4, start = function() stand(outside, c) end })
    table.insert(steps, { dur = 0.3, start = function() enc('hit', { id = 'C1', damage = 5 }) end })
  end
  table.insert(steps, { dur = 0.1, start = function() enc('health', { label = 'veto', lost = wounds.lost, damage = 20 }) end })
  -- M4b.1: Hard. C1 takes the Hard stats at once. It sees the player at
  -- 32 m (beyond Medium's 25 m) and pursues at 4.5 m/s, and its blow takes
  -- 34. Its sunlight tolerance of 6 lets it into the bright ring, so it
  -- follows the player in there and strikes again; inside the refuge it
  -- retreats from the 18 m edge.
  -- 32 m from P0, with P0 on its way to its next patrol node, so the ant
  -- still faces the player when it turns to walk on.
  local N1 = def.layout.patrols[1].nodesM[1]
  local nx, ny = N1[1] - P0[1], N1[2] - P0[2]
  local nl = math.sqrt(nx * nx + ny * ny)
  local far = { P0[1] - nx / nl * 32, P0[2] - ny / nl * 32, 0 }
  table.insert(steps, { dur = 1.0, start = function()
      enc('level', { level = 'hard' })
      unhurt(100)
      stand(P0, far, 25)
      encMode, encCount = {}, {}
    end })
  table.insert(steps, { dur = 0.1, start = function() enc('population', { expect = ON_HARD }) end })
  table.insert(steps, { dur = 12.0, tick = shotAfter('enc-hard-pursuit', 4.5),
    start = function() enc('place', { id = 'C1', at = far, towards = P0, node = 1 }) end,
    done = function() return health.current < 100 or (encMode.attack and t - encMode.attack > 3.0) end })
  table.insert(steps, { dur = 0.1, start = function()
      enc('pursue')
      enc('strike', { expect = 100 - antStat('hard', 'hitDamage') })
      enc('seen', { from = 32 })
    end })
  -- Chased again from A1; two seconds in, the player steps into the ring,
  -- still in the ant's sight, and it follows.
  table.insert(steps, { dur = 1.0, start = function() stand(PS, A1, 25) encMode = {} end })
  table.insert(steps, { dur = 15.0, tick = function(st)
      holdC1(A1, PS)()
      if encMode.pursue and t - encMode.pursue > 2.0 and not st.moved then st.moved = true stand(P2, A1, 25) end
      shotAfter('enc-hard-ring', 5.0)(st)
    end,
    start = function() enc('place', { id = 'C1', at = A1, towards = PS, node = 1 }) end,
    done = function() return health.current <= 100 - 2 * antStat('hard', 'hitDamage') + 0.01 end })
  table.insert(steps, { dur = 0.1, start = function() enc('ring', { health = 100 - 2 * antStat('hard', 'hitDamage') }) end })
  table.insert(steps, { dur = 40.0, start = function() encMode = {} stand(P1, A0, 25) end,
    done = function() return encMode.search ~= nil end })
  table.insert(steps, { dur = 0.1, start = function()
      enc('retreat', { lost = wounds.lost, damage = 2 * antStat('hard', 'hitDamage'), attacks = 2 })
    end })
  -- M6.8 (F02): on Hard, at the boundary itself and one step outside it,
  -- on two sides of the refuge: blows at 17.98 m (the boundary included)
  -- land nothing, blows 0.6 m beyond the 18 m edge land.
  local R = def.clearing.radiusM
  table.insert(steps, { dur = 0.5, start = function() unhurt(100) end })
  for _, b in ipairs({ { 0, -1 }, { math.sqrt(0.5), math.sqrt(0.5) } }) do
    local at = { c[1] + b[1] * (R - 0.02), c[2] + b[2] * (R - 0.02), 0 }
    local out = { c[1] + b[1] * (R + 0.6), c[2] + b[2] * (R + 0.6), 0 }
    table.insert(steps, { dur = 0.4, start = function() stand(at, c) end })
    table.insert(steps, { dur = 0.3, start = function() enc('hit', { id = 'C1', damage = 5 }) end })
    table.insert(steps, { dur = 0.4, start = function() stand(out, c) end })
    table.insert(steps, { dur = 0.3, start = function() enc('hit', { id = 'C1', damage = 5 }) end })
  end
  table.insert(steps, { dur = 0.1, start = function() enc('health', { label = 'boundary-hard', lost = wounds.lost, damage = 10 }) end })
  -- Easy to Hard and back: the ants spawn out of sight, then all leave.
  table.insert(steps, { dur = 1.0, start = function() health.current = 100 enc('level', { level = 'easy' }) end })
  table.insert(steps, { dur = 0.5, start = function() enc('population', { expect = '' }) end })
  table.insert(steps, { dur = 2.0, start = function() enc('level', { level = 'hard' }) end })
  table.insert(steps, { dur = 0.1, start = function() enc('population', { expect = ON_HARD }) end })
  -- Easy: every ant removed at runtime.
  table.insert(steps, { dur = 1.0, start = function() enc('level', { level = 'easy' }) end })
  table.insert(steps, { dur = 0.5, start = function()
      enc('population', { expect = '' })
      health.base, health.current = saved.base, saved.current
    end })
end
-- M0b.2: the field tools. The surveyor starts with the facão, the pistol
-- and its rounds. Each tool hits C1 once for exactly its damage; the shot
-- spends one round and is heard 45 m away; with no rounds the pistol does
-- nothing; a facão cut clears BR01 and the weed cut opens.
local function toolSteps(steps)
  local Actor = types.Actor
  local SLOT = Actor.EQUIPMENT_SLOT
  local health = Actor.stats.dynamic.health(self)
  local saved = {}
  local function tools(cmd, e) e = e or {} e.cmd = cmd core.sendGlobalEvent('DatumTools', e) end
  local function enc(cmd, e) e = e or {} e.cmd = cmd core.sendGlobalEvent('DatumEnc', e) end
  local function stand(at, towards)
    local p = V.toEngine(at)
    teleportTo({ p[1], p[2], p[3] + 100 }, true, V.yawTowards(at, towards))
  end
  local function wield(id, ammo)
    local inv = Actor.inventory(self)
    local eq = { [SLOT.CarriedRight] = inv:find(id) }
    if ammo then eq[SLOT.Ammunition] = inv:find(ammo) end
    Actor.setEquipment(self, eq)
    Actor.setStance(self, Actor.STANCE.Weapon)
  end
  local function swing(st)
    -- Hold Use for a moment, then release: one attack.
    local held = t - stepStart
    self.controls.use = (held > 0.1 and held < 0.45) and 1 or 0
  end
  local function shotAt(name, delay)
    return function(st)
      if not st.shot and t - stepStart > delay then st.shot = true print('DATUM_SHOT ' .. name) end
    end
  end
  local P, A = { -22, 18, 0 }, { -38, 30, 0 }
  local dx, dy = A[1] - P[1], A[2] - P[2]
  local n = math.sqrt(dx * dx + dy * dy)
  local function ahead(m) return { P[1] + dx / n * m, P[2] + dy / n * m, 0 } end
  -- A static camera in front of the player and to its right, looking at the
  -- right hand, to show how the tool is held.
  local function closeUp(name)
    return { dur = 1.6, tick = function(st)
        if not st.shot and t - stepStart > 1.0 then st.shot = true print('DATUM_SHOT ' .. name) end
      end,
      start = function()
        local p, yaw = self.position, self.rotation:getYaw()
        local fx, fy = math.sin(yaw), math.cos(yaw)
        local rx, ry = fy, -fx
        local cam = p + util.vector3((fx * 1.2 + rx * 0.8) * U, (fy * 1.2 + ry * 0.8) * U, 1.3 * U)
        local at = p + util.vector3(rx * 0.25 * U, ry * 0.25 * U, 1.05 * U)
        local d = at - cam
        camera.setMode(camera.MODE.Static)
        camera.setStaticPosition(cam)
        camera.setYaw(math.atan2(d.x, d.y))
        camera.setPitch(math.atan2(-d.z, math.sqrt(d.x * d.x + d.y * d.y)))
      end }
  end
  local function thirdPerson()
    return { dur = 0.3, start = function() camera.setMode(camera.MODE.ThirdPerson) end }
  end
  table.insert(steps, { dur = 1.0, start = function()
      saved.base, saved.current = health.base, health.current
      health.base, health.current = 1000, 1000
      interfaces.Controls.overrideCombatControls(true)
      tools('kit')
      enc('level', { level = 'medium' })
      stand(P, A)
    end })
  -- Facão: C1 1.3 m ahead, facing away.
  table.insert(steps, { dur = 1.8, start = function()
      enc('place', { id = 'C1', at = ahead(1.3), towards = ahead(10), node = 1 })
      wield('ds_facao')
    end })
  table.insert(steps, closeUp('tools-hand-facao'))
  table.insert(steps, thirdPerson())
  table.insert(steps, { dur = 1.6, tick = function(st) swing(st) shotAt('tools-facao', 0.32)(st) end,
    start = function()
      enc('place', { id = 'C1', at = ahead(1.3), towards = ahead(10), node = 1 })
      tools('arm')
    end })
  table.insert(steps, { dur = 0.1, start = function()
      self.controls.use = 0
      tools('hit', { label = 'facao', weapon = 'ds_facao', kills = false })
      hud('weapon-facao', function(v) return v.weaponKey == 'hud.weapon.facao' end)
    end })
  -- Pistol: C2 8 m ahead, and one round ends it (BE02); C1, wounded, behind.
  table.insert(steps, { dur = 2.2, start = function()
      local back = { P[1] - dx / n * 45, P[2] - dy / n * 45, 0 }
      enc('place', { id = 'C1', at = back, towards = { back[1] - dx, back[2] - dy, 0 }, node = 1 })
      enc('place', { id = 'C2', at = ahead(8), towards = ahead(20), node = 1 })
      wield('ds_pistol', 'ds_pistol_round')
    end })
  table.insert(steps, closeUp('tools-hand-pistol'))
  table.insert(steps, thirdPerson())
  -- C2 held on its spot until the shot: sent back to patrol, it walks off
  -- towards its next node (once the engine's Travel limit kept it standing,
  -- 128 m from it), out of the line of fire.
  table.insert(steps, { dur = 1.8, tick = function(st)
      if t - stepStart < 0.6 then enc('place', { id = 'C2', at = ahead(8), towards = ahead(20), node = 1 }) end
      swing(st)
      shotAt('tools-pistol', 0.5)(st)
    end,
    start = function()
      enc('place', { id = 'C2', at = ahead(8), towards = ahead(20), node = 1 })
      tools('arm', { id = 'C2' })
    end })
  table.insert(steps, { dur = 0.1, start = function()
      self.controls.use = 0
      tools('hit', { label = 'pistol', weapon = 'ds_pistol', kills = true, rounds = def.encounter.pistol.rounds - 1 })
      hud('weapon-pistol', function(v)
        return v.weaponKey == 'hud.weapon.pistol' and v.rounds:find(tostring(def.encounter.pistol.rounds - 1), 1, true) ~= nil
      end)
    end })
  -- Noise: C1 45 m behind the player, out of sight but within a shot's 60 m.
  table.insert(steps, { dur = 1.0, start = function()
      local back = { P[1] - dx / n * 45, P[2] - dy / n * 45, 0 }
      enc('place', { id = 'C1', at = back, towards = { back[1] - dx, back[2] - dy, 0 }, node = 1 })
    end })
  table.insert(steps, { dur = 2.0, tick = swing, start = function() end })
  table.insert(steps, { dur = 0.1, start = function() self.controls.use = 0 tools('noise') end })
  -- Empty: no rounds left, Use does nothing.
  table.insert(steps, { dur = 1.0, start = function()
      enc('level', { level = 'easy' })
      enc('level', { level = 'medium' })
      tools('strip')
    end })
  table.insert(steps, { dur = 1.0, start = function()
      enc('place', { id = 'C1', at = ahead(8), towards = ahead(20), node = 1 })
      wield('ds_pistol')
      tools('arm')
    end })
  table.insert(steps, { dur = 1.8, tick = swing, start = function() end })
  table.insert(steps, { dur = 0.1, start = function() self.controls.use = 0 tools('empty') end })
  -- Brush: 1 m south of BR01's edge, facing it; one facão cut, then walk in.
  -- Along the weed cut, as the player takes it (and as the collision check walks).
  local b = def.layout.brushPatches[1]
  local w = def.layout.weedCutPathM[2]
  local wx, wy = b.centerM[1] - w[1], b.centerM[2] - w[2]
  local wn = math.sqrt(wx * wx + wy * wy)
  local at = { b.centerM[1] - wx / wn * (b.radiusM + 1.0), b.centerM[2] - wy / wn * (b.radiusM + 1.0), b.centerM[3] }
  table.insert(steps, { dur = 2.0, start = function()
      enc('level', { level = 'easy' })
      stand(at, b.centerM)
      wield('ds_facao')
    end })
  table.insert(steps, { dur = 1.6, tick = swing, start = function() end })
  table.insert(steps, { dur = 0.5, start = function() self.controls.use = 0 tools('brush') end })
  table.insert(steps, { dur = 1.5, tick = shotAt('tools-brush', 1.0), start = function()
      Actor.setStance(self, Actor.STANCE.Nothing)
    end })
  local from
  -- While combat controls are overridden the engine does not walk the
  -- player (M0b.2 finding), so hand them back first.
  table.insert(steps, { dur = 0.2, start = function()
      interfaces.Controls.overrideCombatControls(false)
      lockInput(true)
    end })
  table.insert(steps, { dur = 0.8, start = function() stop() stand(at, b.centerM) end })
  table.insert(steps, { dur = 2.5, start = function()
      from = pos()
      self.controls.movement, self.controls.run = 1, false
    end })
  table.insert(steps, { dur = 0.5, start = function()
      stop()
      lockInput(false)
      local p = pos()
      local moved = math.sqrt((p[1] - from[1]) ^ 2 + (p[2] - from[2]) ^ 2) / U
      print(('DATUM_TOOLS brush-walk ok=%s moved=%.2f m'):format(tostring(moved > 3.0), moved))
      Actor.setEquipment(self, {})
      health.base, health.current = saved.base, saved.current
    end })
end
-- M0b.2: the dodge, on the Jump trigger as Space would fire it: forward,
-- backward from standing and to the left, the cooldown, the invulnerable
-- window against creature hits, and a dodge into the pump-house wall.
-- M4a.4: up and down the steepest slope near the clearing (41 degrees) and up
-- the sheltered path's steepest ramp.
local dodges = {}
local function dodgeSteps(steps)
  local health = types.Actor.stats.dynamic.health(self)
  local d = def.encounter.dodge
  local P, A = { -22, 18, 0 }, { -38, 30, 0 }
  -- With the Looking switch on the camera turns the player back to its own
  -- yaw after the teleport, so the probe holds input (and Looking) throughout.
  local function stand(at, yaw)
    stop()
    lockInput(true)
    local p = V.toEngine(at)
    teleportTo({ p[1], p[2], p[3] + 100 }, true, yaw)
  end
  -- Distance once the player has settled, from where the dodge started.
  local function report(name, check)
    local starts, last = 0, nil
    for _, e in ipairs(dodges) do
      if e.phase == 'start' then starts = starts + 1 end
      if e.phase == 'end' then last = e end
    end
    local moved, a, b = -1, nil, ENU.toEnu(ENU.VALLEY_ORIGIN, pos())
    if last then
      a = ENU.toEnu(ENU.VALLEY_ORIGIN, { last.from.x, last.from.y, last.from.z })
      moved = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
      last.moved, last.dz = moved, b[3] - a[3]
    end
    local ok = last ~= nil and check(last, starts)
    print(('DATUM_DODGE %s ok=%s direction=%s moved=%.2f m dz=%.2f m seconds=%.2f starts=%d frame=%.3f s from=%s to=%.1f,%.1f'):format(
      name, tostring(ok), last and last.direction or '-', moved, last and last.dz or 0, last and last.seconds or -1, starts,
      t / frames, a and ('%.1f,%.1f'):format(a[1], a[2]) or '-', b[1], b[2]))
  end
  -- Whether the Jump trigger lands before or after the player script's update
  -- in its frame moves the start by up to a frame, so a dodge's distance is
  -- good to one frame at its pace: about 0.45 m at the probe's 15 frames per
  -- second, 0.12 m at 60 (plus 0.15 m for the engine's own start and stop).
  local function normal(e, starts)
    local frame = t / frames
    local tol = 0.15 + d.distanceM / d.durationSeconds * frame
    return starts == 1 and math.abs(e.moved - d.distanceM) <= tol
      and math.abs(e.seconds - d.durationSeconds) <= frame
  end
  local function attempt(name, movement, side, check, at, towards)
    table.insert(steps, { dur = 0.8, start = function()
        stand(at or P, V.yawTowards(at or P, towards or A))
      end })
    table.insert(steps, { dur = 0.3, start = function()
        dodges = {}
        self.controls.movement, self.controls.sideMovement = movement, side
      end })
    table.insert(steps, { dur = 1.2, start = function() input.activateTrigger('Jump') end })
    table.insert(steps, { dur = 0.1, start = function() report(name, check or normal) end })
  end
  attempt('forward', 1, 0)
  attempt('back', 0, 0, function(e, n) return normal(e, n) and e.direction == 'back' end)
  attempt('left', 0, -1, function(e, n) return normal(e, n) and e.direction == 'left' end)
  -- On slopes the engine keeps the horizontal pace, so a dodge covers its
  -- 2.5 m across the ground and climbs or drops with it. The spots and their
  -- ground heights come from the generated land (tools/gen_valley.py).
  local function climbs(sign, least)
    return function(e, n) return normal(e, n) and sign * e.dz > (least or 1.0) end
  end
  local STEEP, FALL = { 56, -50, 4.31 }, { 0.73, -0.68 }   -- 41 degrees, east of the clearing; uphill
  attempt('slope-up', 1, 0, climbs(1), STEEP, { STEEP[1] + FALL[1], STEEP[2] + FALL[2], STEEP[3] })
  attempt('slope-down', 1, 0, climbs(-1), STEEP, { STEEP[1] - FALL[1], STEEP[2] - FALL[2], STEEP[3] })
  -- The sheltered path's steepest stretch: 0.97 m up over 2.5 m, about 21
  -- degrees (the paths climb from pad edge to pad edge, M4a.5).
  local RAMP = { 98.8, 116.1, 2.29 }
  attempt('slope-path', 1, 0, climbs(1, 0.8), RAMP, { RAMP[1] + 0.91, RAMP[2] - 0.41, RAMP[3] })
  -- Cooldown: a second press 0.5 s after the first does nothing.
  table.insert(steps, { dur = 0.8, start = function() stand(P, V.yawTowards(P, A)) end })
  table.insert(steps, { dur = 1.5, start = function() dodges = {} input.activateTrigger('Jump') end,
    tick = function(st)
      if not st.again and t - stepStart > 0.5 then st.again = true input.activateTrigger('Jump') end
    end })
  table.insert(steps, { dur = 0.1, start = function()
      report('cooldown', function(_, n) return n == 1 end)
    end })
  -- Invulnerable for the first 0.25 s: a hit 0.1 s in does nothing, one
  -- 0.3 s in lands (C1 the attacker, outside the refuge). A hit is on its way
  -- for two frames (the global script, then the player's), so on slow frames
  -- the early one leaves sooner: at the last frame from which it still
  -- arrives inside the window. At 0.09 s a frame, sent at 0.18 s, it arrived
  -- after the window and rightly landed.
  local saved
  table.insert(steps, { dur = 1.5, start = function()
      core.sendGlobalEvent('DatumEnc', { cmd = 'level', level = 'medium' })
      stand(P, V.yawTowards(P, A))
      saved = health.current
      health.current = 100
    end })
  table.insert(steps, { dur = 1.2, start = function() dodges = {} input.activateTrigger('Jump') end,
    tick = function(st, dt)
      local s = dodges[1] and dodges[1].phase == 'start' and dodges[1].t
      if s and not st.early and (t - s >= 0.1 or t - s + 3 * dt >= d.invulnerableSeconds) then
        st.early, st.earlyAt = true, t - s
        core.sendGlobalEvent('DatumEnc', { cmd = 'hit', id = 'C1', damage = 5 })
        st.afterEarly = nil
      end
      if s and not st.late and t - s >= 0.3 then
        st.late = true
        st.atLate = health.current
        core.sendGlobalEvent('DatumEnc', { cmd = 'hit', id = 'C1', damage = 5 })
      end
      if st.late and not st.checked and t - s >= 0.8 then
        st.checked = true
        print(('DATUM_DODGE invulnerable ok=%s early=%.1f late=%.1f sent=%.3f s frame=%.3f s'):format(
          tostring(st.atLate == 100 and health.current == 95), 100 - st.atLate, st.atLate - health.current, st.earlyAt, dt))
      end
    end })
  table.insert(steps, { dur = 0.5, start = function()
      core.sendGlobalEvent('DatumEnc', { cmd = 'level', level = 'easy' })
      health.current = saved
    end })
  -- Into a wall: 1 m west of the pump house's west wall, facing it.
  local h = def.layout.pumpHouse
  local W = { h.centerM[1] - h.sizeM[1] / 2 - 1.0, h.centerM[2], h.centerM[3] }
  table.insert(steps, { dur = 0.8, start = function() stand(W, math.rad(90)) end })
  table.insert(steps, { dur = 0.3, start = function()
      dodges = {}
      self.controls.movement = 1
    end })
  table.insert(steps, { dur = 1.2, start = function() input.activateTrigger('Jump') end })
  table.insert(steps, { dur = 0.1, start = function()
      stop()
      lockInput(false)
      report('wall', function(e, n) return n == 1 and e.moved < 1.2 end)
    end })
end
-- M0b.3: persistence. A quick save outside the refuge is refused; the base's
-- setup timer resets when the player leaves its radius; stats change during
-- a pursuit; a quick save in the refuge keeps the live ants, the timer and
-- the kit, and a quick load restores them. The keys are pressed in the game
-- window (DATUM_KEY, Xvfb only), so the probe resumes after the load at the
-- step its onSave named.
local saves, resumeStep, loaded, loadedAt = 0, nil, false, nil
local missionEv = {}
-- M3.3: the pack status (Tab), the map (M) and the pause menu (Esc) pause the
-- game, so steps stop while one is open. A visit presses the opening key;
-- onFrame then reports what the window shows, takes a capture and presses the
-- listed keys 1.2 s apart in real time, the last of which closes it. Back in
-- play, nothing may have fired: no dwell, no clue, no new message and no round
-- spent (F11).
local visit = nil
local function visitStep(steps, v)
  table.insert(steps, { dur = 30, start = function()
      missionEv = {}
      v.hudBefore = interfaces.DatumHud.view().messageKey
      v.rounds = types.Actor.inventory(self):countOf('ds_pistol_round')
      visit = v
      print('DATUM_KEY ' .. v.key)
    end, done = function() return v.closed end })
  table.insert(steps, { dur = 1.0, start = function() end })
  table.insert(steps, { dur = 0.1, start = function()
      local h = interfaces.DatumHud.view()
      local quiet = missionEv.DWELL_STARTED == nil and missionEv.CLUE_FOUND == nil
        and (h.messageKey == nil or h.messageKey == v.hudBefore)
        and types.Actor.inventory(self):countOf('ds_pistol_round') == v.rounds and interfaces.UI.getMode() == nil
      print(('DATUM_MENU %s-closed ok=%s keys=%s,%s message=%s dwell=%s rounds=%d'):format(v.label,
        tostring(v.opened ~= nil and v.closed == true and quiet), v.key, table.concat(v.keys, ','),
        tostring(h.messageKey), tostring(missionEv.DWELL_STARTED ~= nil),
        types.Actor.inventory(self):countOf('ds_pistol_round')))
      visit = nil
    end })
end
-- M4a.4: the slice has no rest. The rest key opens the engine's rest window,
-- which the player script closes at once: no hour passes and no rest
-- autosave is written, inside the refuge or out. The step ends once the
-- window has opened; it waits up to 10 s for the key, which the wrapper
-- presses after reading the log (CI: the window opened 2.2 s after the
-- request, past a 2 s step).
local restOpened = 0
local function restStep(steps, label)
  local before
  table.insert(steps, { dur = 10.0, start = function()
      before = { opened = restOpened, saves = saves, time = core.getGameTime() }
      print('DATUM_KEY t')
    end, done = function() return restOpened > before.opened and t - stepStart > 0.5 end })
  table.insert(steps, { dur = 0.1, start = function()
      local mode, hours = interfaces.UI.getMode(), (core.getGameTime() - before.time) / 3600
      local ok = restOpened == before.opened + 1 and mode == nil and saves == before.saves and hours == 0
      print(('DATUM_REST %s ok=%s opened=%d mode=%s saves=%d hours=%.3f'):format(label, tostring(ok),
        restOpened - before.opened, tostring(mode), saves - before.saves, hours))
    end })
end
local function visitFrame()
  if not visit or visit.closed then return end
  local now = core.getRealTime()
  local mode = interfaces.UI.getMode()
  local view = interfaces.DatumPlan.view()
  local open = visit.which == 'menu' and mode == 'MainMenu' or visit.which ~= 'menu' and view.showing == visit.which
  if not visit.opened then
    if open then
      visit.opened, visit.last, visit.i = now, now, 1
      local ok, detail = visit.check(view, mode)
      print(('DATUM_MENU %s ok=%s %s'):format(visit.label, tostring(ok), detail))
      if visit.shot then print('DATUM_SHOT ' .. visit.shot) end
    end
  elseif visit.i <= #visit.keys then
    if now - visit.last > 1.2 then
      print('DATUM_KEY ' .. visit.keys[visit.i])
      visit.i, visit.last = visit.i + 1, now
    end
  elseif mode == nil then
    visit.closed = true
  end
end
local function packDetail(v)
  local p = v.pack
  return ('base=%s corrections=%s baseline=%s rows=%d worst=%s'):format(p.base.key, p.corrections.status,
    p.baseline and ('%.2f'):format(p.baseline.args.d) or 'nil', #p.rows, p.worst.key)
end
local function mapDetail(v)
  return ('objectives=%s coverage=%s marks=%s'):format(table.concat(v.objectives, ','), tostring(v.coverageActive),
    table.concat(v.marks, ','))
end
local function allMarks(v, status)
  for _, m in ipairs(v.marks) do if not m:find('=' .. status, 1, true) then return false end end
  return #v.marks == #def.points
end
-- M4a.1: a failed excursion. On Medium, C1 strikes the exposed player until
-- the last hit incapacitates them; the mission restores the latest checkpoint.
-- opts: label, checkpoint, lost, at (where the player stands, exposed),
-- prepare (changes the kit after the checkpoint), rounds/brush (what the
-- restore must give back), after (the level to leave), shot.
local function recoverySteps(steps, opts)
  local health = types.Actor.stats.dynamic.health(self)
  local function enc(cmd, e) e = e or {} e.cmd = cmd core.sendGlobalEvent('DatumEnc', e) end
  local function rec(cmd, e) e = e or {} e.cmd = cmd core.sendGlobalEvent('DatumRecovery', e) end
  local hits = math.ceil(def.encounter.player.health / antStat('medium', 'hitDamage'))
  table.insert(steps, { dur = 1.5, start = function()
      lockInput(true)
      enc('level', { level = 'medium' })
    end })
  table.insert(steps, { dur = 1.0, start = function()
      local q = V.toEngine(opts.at)
      teleportTo({ q[1], q[2], q[3] + 100 }, true, V.yawTowards(opts.at, def.clearing.centerM))
      health.current = health.base
      if opts.prepare then opts.prepare(rec) end
      rec('mark')
      missionEv = {}
    end })
  for i = 1, hits do
    table.insert(steps, { dur = 0.3, start = function()
        enc('hit', { id = 'C1', damage = antStat('medium', 'hitDamage') })
      end, done = i == hits and function() return missionEv.CHECKPOINT_RESTORED ~= nil end or nil })
  end
  table.insert(steps, { dur = 2.0, start = function() end,
    done = function() return missionEv.CHECKPOINT_RESTORED ~= nil and t - stepStart > 1.0 end })
  table.insert(steps, { dur = 1.0, start = function()
      rec('check', { label = opts.label, checkpoint = opts.checkpoint, lost = opts.lost, rounds = opts.rounds,
        notRounds = opts.notRounds, brush = opts.brush })
      hud('recovery-' .. opts.label, function(v)
        return v.messageKey == 'hud.message.checkpointRestored.' .. opts.checkpoint and v.health == v.healthBase
      end)
      if opts.shot then print('DATUM_SHOT ' .. opts.shot) end
    end })
  table.insert(steps, { dur = 1.0, start = function()
      enc('level', { level = opts.after or 'easy' })
      lockInput(false)
    end })
end

-- M4a.2: the encounter in the field, with the levels set from the settings
-- page as a player would. Easy to Medium spawns C1's and C2's packs out of sight and
-- at least 40 m away; C1 sees the player along its patrol and pursues; the
-- pump house breaks its sight and it searches; a dodge makes its blow miss;
-- Medium to Easy during the pursuit turns every ant away at once, and they
-- are removed when out of sight.
local fieldGone = false   -- the global probe saw every dismissed ant removed
local function fieldEncounterSteps(steps)
  local health = types.Actor.stats.dynamic.health(self)
  local function enc(cmd, e) e = e or {} e.cmd = cmd core.sendGlobalEvent('DatumEnc', e) end
  local function field(cmd, e) e = e or {} e.cmd = cmd core.sendGlobalEvent('DatumEncField', e) end
  local function setLevel(l) interfaces.DatumSettings.setLevel(l) end
  local function stand(at, towards)
    stop()
    local q = V.toEngine(at)
    teleportTo({ q[1], q[2], q[3] + 100 }, true, V.yawTowards(at, towards))
  end
  local c1 = nil
  for _, pt in ipairs(def.layout.patrols) do if pt.id == 'C1' then c1 = pt.nodesM end end
  -- On C1's first leg, 18 m ahead of its first node.
  local a, b = c1[1], c1[2]
  local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
  local onPath = { a[1] + (b[1] - a[1]) / len * 18, a[2] + (b[2] - a[2]) / len * 18, a[3] }
  -- Behind the pump house as seen from there.
  local pump = def.layout.pumpHouse.centerM
  local ux, uy = pump[1] - onPath[1], pump[2] - onPath[2]
  local ul = math.sqrt(ux * ux + uy * uy)
  local behind = { pump[1] + ux / ul * 5.5, pump[2] + uy / ul * 5.5, pump[3] }
  local before = 0

  table.insert(steps, { dur = 0.8, start = function()
      lockInput(true)
      stand(def.clearing.centerM, c1[1])
      health.current = health.base
      setLevel('easy')
    end })
  table.insert(steps, { dur = 0.6, start = function() field('level', { label = 'settings-easy', level = 'easy', ants = 0 }) end })
  -- Spawn nodes are tried each second, with the player's last sight report.
  table.insert(steps, { dur = 4.0, start = function() setLevel('medium') end })
  table.insert(steps, { dur = 0.2, start = function()
      field('spawned', { label = 'spawn-medium', level = 'medium', ants = def.encounter.difficulties.medium.creatures })
    end })
  -- Detection along the patrol path.
  table.insert(steps, { dur = 5.0, start = function()
      encMode = {}
      enc('place', { id = 'C1', at = a, towards = b, node = 2 })
      stand(onPath, a)
    end, done = function() return encMode.pursue ~= nil end })
  table.insert(steps, { dur = 0.1, start = function()
      print(('DATUM_FIELD detect ok=%s'):format(tostring(encMode.pursue ~= nil)))
    end })
  -- Cover: out of its sight behind the pump house, it runs on to where it last
  -- saw the player and searches there.
  table.insert(steps, { dur = 12.0, start = function()
      before = health.current
      encMode = {}
      stand(behind, onPath)
    end, done = function() return encMode.search ~= nil end })
  table.insert(steps, { dur = 0.1, start = function()
      print(('DATUM_FIELD cover ok=%s search=%s pursue=%s attack=%s health=%.0f/%.0f'):format(
        tostring(encMode.search ~= nil and encMode.attack == nil and encMode.pursue == nil and health.current == before),
        tostring(encMode.search ~= nil), tostring(encMode.pursue ~= nil), tostring(encMode.attack ~= nil),
        health.current, before))
    end })
  -- A dodge as the blow winds up: it misses.
  local A = { 40, 60, 0 }
  local P = { 40, 66, 0 }
  table.insert(steps, { dur = 6.0, start = function()
      health.current = health.base
      before = health.current
      encMode = {}
      enc('place', { id = 'C1', at = A, towards = P, node = 1 })
      stand(P, A)
    end, tick = function(st)
      if encMode.attack and not st.dodged then
        st.dodged = true
        dodges = {}
        self.controls.movement, self.controls.sideMovement = 0, 0
        input.activateTrigger('Jump')
      end
    end, done = function(st) return st.dodged and t - encMode.attack > 1.4 end })
  table.insert(steps, { dur = 0.1, start = function()
      local starts = 0
      for _, e in ipairs(dodges) do if e.phase == 'start' then starts = starts + 1 end end
      print(('DATUM_FIELD dodge ok=%s attack=%s dodges=%d health=%.0f/%.0f'):format(
        tostring(encMode.attack ~= nil and starts == 1 and health.current == before),
        tostring(encMode.attack ~= nil), starts, health.current, before))
    end })
  -- Medium to Easy while C1, recovered from its blow, pursues: both ants
  -- turn away at once and none strikes.
  table.insert(steps, { dur = 3.0, start = function()
      before = health.current
      setLevel('easy')
    end, tick = function(st)
      if not st.shot and t - stepStart > 2.0 then st.shot = true print('DATUM_SHOT field-leaving') end
    end })
  table.insert(steps, { dur = 0.2, start = function()
      field('dismissed', { label = 'easy-pursuit', level = 'easy',
        extra = (' health=%.0f/%.0f'):format(health.current, before) })
      print(('DATUM_FIELD easy-harmless ok=%s health=%.0f/%.0f'):format(tostring(health.current == before),
        health.current, before))
    end })
  -- Out of their sight, they are removed.
  table.insert(steps, { dur = 25.0, start = function()
      fieldGone = false
      stand(def.spawnM, def.clearing.centerM)
    end, tick = function() field('poll') end, done = function() return fieldGone end })
  table.insert(steps, { dur = 0.2, start = function() field('gone', { label = 'easy-gone' }) end })
  -- M4b.1: Hard from the settings page: its ants spawn out of sight, at
  -- least 40 m away; back on Easy they leave again.
  table.insert(steps, { dur = 4.0, start = function() setLevel('hard') end })
  table.insert(steps, { dur = 0.2, start = function()
      field('spawned', { label = 'spawn-hard', level = 'hard', ants = def.encounter.difficulties.hard.creatures })
      setLevel('easy')
    end })
  table.insert(steps, { dur = 25.0, start = function() fieldGone = false end,
    tick = function() field('poll') end, done = function() return fieldGone end })
  table.insert(steps, { dur = 0.2, start = function()
      field('gone', { label = 'hard-gone' })
      health.current = health.base
      lockInput(false)
    end })
end

-- M4b.2: Survival traps in the field, set from the settings page as a player
-- would (the ants it adds are sent away at once: the encounter goes back to
-- Easy, the mission stays on Survival). The probe asks which traps the
-- mission will select, then: the first waits while its site is in view, even
-- as the player walks across it, and is set once out of sight; walked into,
-- it takes 40 health, holds the player still for 2 s (no dodge either),
-- makes its noise, shows SNARED and is spent; a second snare at 30 health
-- incapacitates, and the restore selects afresh for the new epoch; leaving
-- Survival clears every trap.
local trapState = nil
-- C7.1c: two ants set down on the Surveyor, one on either side. These places
-- and headings held them for good before the ants left room (C.ROOM_M); now
-- the Surveyor runs on as soon as they have backed off.
local SQUEEZED = { { 0.488, 147 }, { 0.480, -123 }, { 0.480, 147 }, { 0.450, 147 } }

local function squeezeSteps(steps)
  local health = types.Actor.stats.dynamic.health(self)
  local function enc(cmd, e) e = e or {} e.cmd = cmd core.sendGlobalEvent('DatumEnc', e) end
  local P, free, from = { -26, -26, 0 }, 0, nil
  local function moved()
    local z = pos()
    return math.sqrt((z[1] - from[1]) ^ 2 + (z[2] - from[2]) ^ 2) / U
  end
  for n, s in ipairs(SQUEEZED) do
    table.insert(steps, { dur = n == 1 and 1.5 or 0.7, start = function()
        if n == 1 then enc('level', { level = 'hard' }) end
        stop()
        lockInput(true)
        health.base, health.current = 1000, 1000
        local p = V.toEngine(P)
        teleportTo({ p[1], p[2], p[3] + 100 }, true, math.rad(s[2]))
      end })
    table.insert(steps, { dur = 0.4, start = function()
        enc('place', { id = 'C1', at = { P[1] + s[1], P[2] + 0.11, 0 }, towards = P, node = 1 })
        enc('place', { id = 'C2', at = { P[1] - s[1], P[2] + 0.23, 0 }, towards = P, node = 1 })
      end })
    table.insert(steps, { dur = 6.0, start = function()
        from = pos()
        self.controls.movement, self.controls.run = 1, true
      end, done = function() return moved() > 3 end })
    table.insert(steps, { dur = 0.3, start = function()
        local d = moved()
        free = free + (d > 3 and 1 or 0)
        print(('DATUM_ENC squeezed at=%.3f heading=%d moved=%.2f m'):format(s[1], s[2], d))
        stop()
      end })
  end
  table.insert(steps, { dur = 1.0, start = function()
      print(('DATUM_ENC squeezed-between-two ok=%s free=%d of %d'):format(tostring(free == #SQUEEZED), free, #SQUEEZED))
      enc('level', { level = 'easy' })
      health.base, health.current = 100, 100
      local p = V.toEngine({ 0, 0, 0 })
      teleportTo({ p[1], p[2], p[3] + 100 }, true, 0)
      lockInput(false)
    end })
end

local function trapSteps(steps)
  local health = types.Actor.stats.dynamic.health(self)
  local lay = def.layout
  local function trap(cmd, e) e = e or {} e.cmd = cmd core.sendGlobalEvent('DatumTrap', e) end
  local function enc(cmd, e) e = e or {} e.cmd = cmd core.sendGlobalEvent('DatumEnc', e) end
  local function setLevel(l) interfaces.DatumSettings.setLevel(l) end
  local function here() return ENU.toEnu(ENU.VALLEY_ORIGIN, pos()) end
  local function distH(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) end
  local function stand(at, towards)
    stop()
    local q = V.toEngine(at)
    teleportTo({ q[1], q[2], q[3] + 100 }, true, V.yawTowards(at, towards))
  end
  local function site(id)
    for _, s in ipairs(lay.trapSites) do if s.id == id then return s.centerM end end
  end
  -- Along the path segment nearest a site: d metres on (or back, d < 0).
  local PATHS = { lay.roadM, lay.shelteredPathM, lay.weedCutPathM, lay.finalLegM, lay.repeaterPathM }
  local function along(c, d)
    local best, u = nil, nil
    for _, pl in ipairs(PATHS) do
      for i = 2, #pl do
        local a, b = pl[i - 1], pl[i]
        local dx, dy = b[1] - a[1], b[2] - a[2]
        local l2 = dx * dx + dy * dy
        local k = math.max(0, math.min(1, ((c[1] - a[1]) * dx + (c[2] - a[2]) * dy) / l2))
        local e = distH(c, { a[1] + k * dx, a[2] + k * dy })
        if not best or e < best then best, u = e, { dx / math.sqrt(l2), dy / math.sqrt(l2) } end
      end
    end
    return { c[1] + u[1] * d, c[2] + u[2] * d, c[3] }
  end
  local A, B, predicted = nil, nil, nil
  local snare = {}

  table.insert(steps, { dur = 1.0, start = function()
      lockInput(true)
      health.current = health.base
      trapState = nil
      trap('predict')
    end })
  -- Facing the first trap's site from 6 m back along its path, then Survival.
  table.insert(steps, { dur = 1.0, start = function()
      predicted = trapState
      A, B = site(predicted.armed[1]), site(predicted.armed[2])
      print(('DATUM_TRAP predict epoch=%d traps=%s'):format(predicted.epoch, table.concat(predicted.armed, ',')))
      stand(along(A, -6), A)
    end })
  table.insert(steps, { dur = 1.0, start = function() missionEv = {} setLevel('survival') end })
  table.insert(steps, { dur = 0.5, start = function() enc('level', { level = 'easy' }) end })
  table.insert(steps, { dur = 0.1, start = function()
      trap('check', { label = 'waits-in-view', expect = { level = 'survival', selection = true,
        armed = table.concat(predicted.armed, ','), waiting = { [predicted.armed[1]] = true } } })
    end })
  -- Across the site while it is in view: nothing is set, nothing fires.
  table.insert(steps, { dur = 5.6, start = function(st)
      st.closest = 99
      self.controls.movement = 1
    end, tick = function(st) st.closest = math.min(st.closest, distH(here(), A)) snare.closest = st.closest end })
  table.insert(steps, { dur = 0.1, start = function()
      stop()
      trap('check', { label = 'crossed-in-view', expect = { waiting = { [predicted.armed[1]] = true }, triggered = 0 },
        extra = (' closest=%.2f'):format(snare.closest) })
      print(('DATUM_TRAP crossed ok=%s closest=%.2f'):format(tostring(snare.closest < def.encounter.trap.triggerRadiusM),
        snare.closest))
    end })
  -- Out of sight, beyond it and facing away: it is set.
  table.insert(steps, { dur = 1.0, start = function() stand(along(A, 7), along(A, 20)) end })
  table.insert(steps, { dur = 0.1, start = function()
      trap('check', { label = 'set-out-of-sight', expect = { waiting = { [predicted.armed[1]] = false }, triggered = 0 },
        extra = (' event=%s'):format(tostring(missionEv.TRAP_SET ~= nil)) })
    end })
  -- Walked into: snared.
  table.insert(steps, { dur = 0.6, start = function() stand(along(A, 4), A) end })
  table.insert(steps, { dur = 6.0, start = function()
      missionEv = {}
      health.current = health.base
      self.controls.movement = 1
    end, done = function() return missionEv.TRAP_TRIGGERED ~= nil end })
  table.insert(steps, { dur = def.encounter.trap.immobiliseSeconds + 1.0, start = function()
      snare.t0, snare.at0 = missionEv.TRAP_TRIGGERED or t, here()
      dodges = {}
      input.activateTrigger('Jump')
      hud('trap-snared', function(v) return v.messageKey == 'hud.state.SNARED' end)
    end, tick = function(st)
      if not st.held and t - snare.t0 >= def.encounter.trap.immobiliseSeconds - 0.2 then
        st.held = true
        snare.held = distH(here(), snare.at0)
      end
    end, done = function(st) return st.held and t - snare.t0 >= def.encounter.trap.immobiliseSeconds + 0.3 end })
  table.insert(steps, { dur = 0.1, start = function()
      local expect = health.base - def.encounter.trap.damage
      print(('DATUM_TRAP snared ok=%s health=%.0f expected=%.0f held=%.2f dodges=%d'):format(
        tostring(math.abs(health.current - expect) < 0.01 and snare.held < 0.3 and #dodges == 0),
        health.current, expect, snare.held, #dodges))
      trap('check', { label = 'spent', expect = { triggered = 1, noises = 1,
        armed = table.concat({ predicted.armed[2], predicted.armed[3], predicted.armed[4] }, ',') } })
    end })
  -- Released: the player walks on, over the spent snare.
  table.insert(steps, { dur = 1.2, start = function()
      lockInput(true)
      snare.at1 = here()
      self.controls.movement = 1
    end })
  table.insert(steps, { dur = 0.1, start = function()
      stop()
      local moved = distH(here(), snare.at1)
      print(('DATUM_TRAP released ok=%s moved=%.2f'):format(tostring(moved > 0.8), moved))
      trap('check', { label = 'spent-twice', expect = { triggered = 1 } })
    end })
  -- A second snare with 30 health left: down, and the restore selects afresh.
  table.insert(steps, { dur = 1.0, start = function() stand(along(B, 7), along(B, 20)) end })
  table.insert(steps, { dur = 0.1, start = function()
      trap('check', { label = 'second-set', expect = { waiting = { [predicted.armed[2]] = false } } })
    end })
  table.insert(steps, { dur = 0.6, start = function() stand(along(B, 4), B) end })
  table.insert(steps, { dur = 8.0, start = function()
      missionEv = {}
      health.current = 30
      self.controls.movement = 1
    end, done = function() return missionEv.CHECKPOINT_RESTORED ~= nil and t - missionEv.CHECKPOINT_RESTORED > 1.5 end })
  table.insert(steps, { dur = 0.1, start = function()
      trap('check', { label = 'reselected', expect = { level = 'survival', selection = true, triggered = 2, noises = 2,
        epoch = predicted.epoch + 1 }, extra = (' health=%.0f/%.0f restored=%s'):format(health.current, health.base,
        tostring(missionEv.CHECKPOINT_RESTORED ~= nil)) })
    end })
  -- Leaving Survival clears every trap.
  table.insert(steps, { dur = 1.0, start = function() lockInput(true) setLevel('easy') end })
  table.insert(steps, { dur = 0.1, start = function()
      trap('check', { label = 'left', expect = { level = 'easy', armed = '' } })
    end })
  -- And entered again: a fresh selection for the current epoch.
  table.insert(steps, { dur = 1.0, start = function() setLevel('survival') end })
  table.insert(steps, { dur = 0.5, start = function() enc('level', { level = 'easy' }) end })
  table.insert(steps, { dur = 0.1, start = function()
      trap('check', { label = 'reentered', expect = { level = 'survival', selection = true } })
    end })
  -- M4b.3: the hunch, muted (the probe runs without sound) and read from its
  -- shapes alone: walking and then running straight at a set trap, it lights
  -- 1.6 m and 5.0 m from the trigger edge, pointing ahead, and stopping 0.5 s
  -- later avoids the snare; turned 90 degrees right it points left; backing
  -- off beyond 3 m re-arms it.
  local hunchTrap, H, warn, frameMax = nil, nil, nil, 0
  local r = def.encounter.trap.triggerRadiusM
  local function sNow() return distH(here(), H) - r end
  local function hunchLine(label, ok, extra)
    local v = interfaces.DatumHud.view()
    print(('DATUM_HUNCH %s ok=%s trap=%s shown=%s cell=%s chevrons=%s bearing=%s cues=%d%s'):format(label,
      tostring(ok == true), hunchTrap, tostring(v.hunchId), tostring(v.hunchCell), tostring(v.hunchChevrons),
      v.hunchBearing and ('%.0f'):format(math.deg(v.hunchBearing)) or '-', v.hunchCues or 0, extra or ''))
  end
  local function approach(label, run)
    -- Straight at the trap until the hunch lights, on for 0.5 s, then stop.
    table.insert(steps, { dur = 8.0, start = function(st)
        missionEv = {}
        warn, st.cues, frameMax = nil, interfaces.DatumHud.view().hunchCues or 0, 0
        self.controls.movement, self.controls.run = 1, run
      end, tick = function(st, dt)
        if not warn then frameMax = math.max(frameMax, dt or 0) end
        local v = interfaces.DatumHud.view()
        if not warn and v.hunchId == hunchTrap then
          warn = { t = t, s = sNow(), cell = v.hunchCell, chevrons = v.hunchChevrons, bearing = v.hunchBearing,
            cues = (v.hunchCues or 0) - st.cues, fired = v.hunchFiredS }
          print('DATUM_SHOT hunch-' .. label)
        end
        if warn and t - warn.t >= 0.5 then stop() end
      end, done = function() return warn ~= nil and t - warn.t >= 2.0 end })
    table.insert(steps, { dur = 0.1, start = function()
        stop()
        local s = sNow()
        -- The domain fires on the first update within the warning distance
        -- (specs/difficulty.md: 1.6 m walking, 5.0 m running), so up to one
        -- frame of travel inside it; the HUD shows it a frame later.
        local want = run and 5.0 or 1.6
        local frame = want * frameMax + 0.1
        local fired = warn and warn.fired
        local ahead = warn and (warn.cell == 0 or warn.cell == 1 or warn.cell == HUD_CELLS - 1)
        local ok = warn ~= nil and fired ~= nil and fired <= want + 0.1 and fired >= want - frame and ahead
          and warn.chevrons == (warn.s > 2 and 1 or 2) and warn.cues == 1 and s > 0 and missionEv.TRAP_TRIGGERED == nil
        hunchLine(label, ok, (' fired=%s frame=%.3f warned=%s chevronsAt=%s cellAt=%s cueAt=%s stopped=%.2f triggered=%s'):format(
          fired and ('%.2f'):format(fired) or 'never', frameMax,
          warn and ('%.2f'):format(warn.s) or 'never', warn and tostring(warn.chevrons) or '-',
          warn and tostring(warn.cell) or '-', warn and tostring(warn.cues) or '-', s,
          tostring(missionEv.TRAP_TRIGGERED ~= nil)))
      end })
  end
  -- Set out of sight, from beyond it facing away.
  table.insert(steps, { dur = 1.0, start = function()
      hunchTrap = trapState.armed[1]
      H = site(hunchTrap)
      stand(along(H, 7), along(H, 20))
    end })
  table.insert(steps, { dur = 0.1, start = function()
      trap('check', { label = 'hunch-set', expect = { waiting = { [hunchTrap] = false } } })
    end })
  table.insert(steps, { dur = 1.0, start = function() stand(along(H, -8), H) end })
  table.insert(steps, { dur = 0.1, start = function()
      local v = interfaces.DatumHud.view()
      hunchLine('dark', v.hunchId == nil, (' s=%.2f'):format(sNow()))
    end })
  approach('walk', false)
  -- Turned 90 degrees right where it stopped: the arc points left.
  table.insert(steps, { dur = 1.0, start = function()
      local X = here()
      stop()
      teleportTo(pos(), false, V.yawTowards(X, H) + math.pi / 2)
    end, tick = function(st)
      if not st.shot and t - stepStart > 0.6 then st.shot = true print('DATUM_SHOT hunch-left') end
    end })
  table.insert(steps, { dur = 0.1, start = function()
      local v = interfaces.DatumHud.view()
      local s = sNow()
      hunchLine('left', v.hunchId == hunchTrap and v.hunchCell ~= nil and math.abs(v.hunchCell - HUD_CELLS * 3 / 4) <= 1
        and v.hunchChevrons == (s >= 1 and 2 or 3), (' s=%.2f'):format(s))
    end })
  -- Backed off 12 m: re-armed, nothing shown; then a running approach.
  table.insert(steps, { dur = 1.0, start = function() stand(along(H, -12), H) end })
  table.insert(steps, { dur = 0.1, start = function()
      hunchLine('rearmed', interfaces.DatumHud.view().hunchId == nil, (' s=%.2f'):format(sNow()))
    end })
  approach('run', true)
  table.insert(steps, { dur = 0.1, start = function()
      trap('check', { label = 'hunch-avoided', expect = { level = 'survival', triggered = 2,
        waiting = { [hunchTrap] = false } } })
    end })
  table.insert(steps, { dur = 1.0, start = function() setLevel('easy') end })
  table.insert(steps, { dur = 0.1, start = function()
      trap('check', { label = 'left-again', expect = { level = 'easy', armed = '' } })
      health.current = health.base
      lockInput(false)
    end })
end

-- C7.6, BE16: crouching. Its pace in the refuge; then C1 set down again and
-- again within Medium's 25 m of the player: from 19.8 m it sees one who
-- stands and not one who crouches, from 12.7 m a crouched one too, and with a
-- wall a little over a metre high before them only one who stands.
local function crouchSteps(steps)
  local health = types.Actor.stats.dynamic.health(self)
  local function enc(cmd, e) e = e or {} e.cmd = cmd core.sendGlobalEvent('DatumEnc', e) end
  local PC, FAR, NEAR = { -20, -20, 0 }, { -34, -34, 0 }, { -29, -29, 0 }
  local function low(on) self.controls.sneak = on end
  local function stand(at, towards)
    stop()
    lockInput(true)
    local p = V.toEngine(at)
    teleportTo({ p[1], p[2], p[3] + 100 }, true, V.yawTowards(at, towards) - math.rad(25))
  end
  local m = {}
  -- The body from its side, by a camera that stands still.
  local function fromAside(name, weapon)
    local Actor = types.Actor
    if weapon then
      table.insert(steps, { dur = 1.8, start = function()
          interfaces.Controls.overrideCombatControls(true)
          Actor.setEquipment(self, { [Actor.EQUIPMENT_SLOT.CarriedRight] = Actor.inventory(self):find(weapon) })
          Actor.setStance(self, Actor.STANCE.Weapon)
        end })
    end
    table.insert(steps, { dur = 1.4, start = function()
        local p, yaw = self.position, self.rotation:getYaw() + math.rad(70)
        local cam = p + util.vector3(math.sin(yaw) * 2.6 * U, math.cos(yaw) * 2.6 * U, 0.9 * U)
        local d = p + util.vector3(0, 0, 0.6 * U) - cam
        camera.setMode(camera.MODE.Static)
        camera.setStaticPosition(cam)
        camera.setYaw(math.atan2(d.x, d.y))
        camera.setPitch(math.atan2(-d.z, math.sqrt(d.x * d.x + d.y * d.y)))
      end, tick = function(st)
        if not st.shot and t - stepStart > 0.8 then st.shot = true print('DATUM_SHOT ' .. name) end
      end })
    table.insert(steps, { dur = 0.3, start = function()
        camera.setMode(camera.MODE.ThirdPerson)
        if weapon then
          Actor.setStance(self, Actor.STANCE.Nothing)
          interfaces.Controls.overrideCombatControls(false)
        end
      end })
  end
  table.insert(steps, { dur = 1.5, start = function() stand({ 2, -12, 0 }, { 2, 0, 0 }) low(true) end })
  table.insert(steps, { dur = 0.8, start = function() print('DATUM_SHOT crouch-idle') end })
  fromAside('crouch-side')
  fromAside('crouch-side-facao', 'ds_facao')
  table.insert(steps, { dur = 0.6, start = function() self.controls.movement = 1 end })
  table.insert(steps, { dur = 3.0, start = function() m.a, m.t0 = pos(), samples.at end,
    tick = function(st) if not st.shot and t - stepStart > 1.2 then st.shot = true print('DATUM_SHOT crouch-walk') end end })
  table.insert(steps, { dur = 0.6, start = function()
      local z = pos()
      local pace = math.sqrt((z[1] - m.a[1]) ^ 2 + (z[2] - m.a[2]) ^ 2) / (samples.at - m.t0) / U
      local want = require('domain.field').CROUCH.walkMps
      print(('DATUM_CROUCH pace ok=%s pace=%.3f target=%.3f m/s'):format(tostring(math.abs(pace / want - 1) < 0.05), pace, want))
      stop()
    end })
  local function hold(name, at, crouched, seen, opts)
    opts = opts or {}
    table.insert(steps, { dur = 1.0, start = function()
        health.base = 100
        unhurt(100)
        stand(PC, at)
        low(crouched)
        if opts.wall then
          local w = V.toEngine({ PC[1] - 0.64, PC[2] - 0.64, 0 })
          core.sendGlobalEvent('DatumAnt', { cmd = 'prop', record = 'ds_bd_wall', x = w[1], y = w[2], z = w[3], yaw = math.rad(-45) })
        end
        enc('place', { id = 'C1', at = at, towards = { -60, -60, 0 }, node = 1 })
      end })
    table.insert(steps, { dur = seen and 8.0 or 3.6, start = function()
        encMode = {}
        enc('place', { id = 'C1', at = at, towards = PC, node = 1 })
      end,
      tick = function(st)
        if not encMode.pursue and (t - stepStart) % 0.8 < 0.1 then enc('place', { id = 'C1', at = at, towards = PC, node = 1 }) end
        if not st.shot and t - stepStart > 0.5 then st.shot = true print('DATUM_SHOT crouch-' .. name) end
      end,
      done = function() return encMode.pursue ~= nil end })
    table.insert(steps, { dur = 0.1, start = function()
        print(('DATUM_CROUCH %s ok=%s crouched=%s seen=%s'):format(name, tostring((encMode.pursue ~= nil) == seen), tostring(crouched), tostring(encMode.pursue ~= nil)))
      end })
  end
  table.insert(steps, { dur = 1.0, start = function() stand(PC, FAR) enc('level', { level = 'medium' }) end })
  hold('far-low', FAR, true, false)
  hold('far-upright', FAR, false, true)
  hold('near-low', NEAR, true, true)
  hold('wall-low', NEAR, true, false, { wall = true })
  hold('wall-upright', NEAR, false, true)
  table.insert(steps, { dur = 1.0, start = function()
      core.sendGlobalEvent('DatumAnt', { cmd = 'remove' })
      stand({ 0, 0, 0 }, { 0, 10, 0 })
      low(false)
      enc('level', { level = 'easy' })
      unhurt(100)
      lockInput(false)
    end })
end

-- C7.6: Relay Valley's shelter (domain/hide.lua), in by one gap and out by the
-- other, at a walk. What follows a Surveyor to one is quarry.lua's scene.
local function shelterSteps(steps)
  local Hide = require('domain.hide')
  local hide = def.layout.hides[1]
  local way, seen
  local function here() return V.enuOf(self, def) end
  local function apart(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) end
  local function walk()
    local goal = way[1]
    if not goal then return true end
    if apart(here(), goal) < 0.25 then
      table.remove(way, 1)
      if #way == 0 then stop() end
      return #way == 0
    end
    local d = (V.yawTowards(here(), goal) - self.rotation:getYaw() + math.pi) % (2 * math.pi) - math.pi
    self.controls.yawChange = math.max(-0.3, math.min(0.3, d))
    self.controls.movement, self.controls.run = math.abs(d) < 0.3 and 1 or 0, false
    return false
  end
  table.insert(steps, { dur = 2.5, start = function()
      stop()
      lockInput(true)
      local p = V.toEngine(Hide.gap(hide, 1, 2.5))
      teleportTo({ p[1], p[2], p[3] + 100 }, true, V.yawTowards(Hide.gap(hide, 1, 2.5), Hide.gap(hide, 1)))
    end })
  table.insert(steps, { dur = 12.0, start = function()
      way = { Hide.gap(hide, 1, 0.8), Hide.gap(hide, 1, -0.9), { hide.positionM[1], hide.positionM[2] } }
    end, done = walk })
  table.insert(steps, { dur = 1.2, start = function() stop() seen = Hide.inside(hide, here()) print('DATUM_SHOT shelter') end })
  table.insert(steps, { dur = 12.0, start = function()
      way = { Hide.gap(hide, 2, -0.9), Hide.gap(hide, 2, 0.8), Hide.gap(hide, 2, 2.5) }
    end, done = walk })
  table.insert(steps, { dur = 1.0, start = function()
      local X = here()
      print(('DATUM_CROUCH shelter-through ok=%s inside=%s out=%.2f m from the middle'):format(
        tostring(seen and #way == 0), tostring(seen), apart(X, hide.positionM)))
      stop()
      local p = V.toEngine({ 0, 0, 0 })
      teleportTo({ p[1], p[2], p[3] + 100 }, true, 0)
      lockInput(false)
    end })
end
-- Before the base is installed the entry checkpoint is the latest: a round
-- spent and BR01 cut after it come back as they were, the base in the pack.
local function entryRecoverySteps(steps)
  recoverySteps(steps, { label = 'entry', checkpoint = 'ENTRY', lost = 0, at = { -60, -30, 0 },
    rounds = def.encounter.pistol.rounds, brush = false,
    prepare = function(rec)
      rec('spend')
      core.sendGlobalEvent('DatumCutBrush', { id = 'BR01' })
    end })
end

local function persistSteps(steps)
  local health = types.Actor.stats.dynamic.health(self)
  local function persist(cmd, e) e = e or {} e.cmd = cmd core.sendGlobalEvent('DatumPersist', e) end
  local function enc(cmd, e) e = e or {} e.cmd = cmd core.sendGlobalEvent('DatumEnc', e) end
  local function here() return ENU.toEnu(ENU.VALLEY_ORIGIN, pos()) end
  local function stand(at, towards)
    stop()
    lockInput(true)
    local p = V.toEngine(at)
    teleportTo({ p[1], p[2], p[3] + 100 }, true, V.yawTowards(at, towards))
  end
  local function shotAfter(name, delay)
    return function(st)
      if not st.shot and t - stepStart > delay then st.shot = true print('DATUM_SHOT ' .. name) end
    end
  end
  local P0, A0 = { -20, -20, 0 }, { -34, -34, 0 }   -- as in the encounter steps, where C1 looks the player's way
  local FAR = { 255, 20, 0 }   -- beyond B01's 250 m range
  local B, OUT = { 0.7, 0, 0 }, { 5, 0, 0 }   -- within B01's 1 m install radius, clear of the station's column, and 5 m away: outside its 3 m setup radius
  local before
  local function press() input.activateTrigger('Activate') end
  table.insert(steps, { dur = 1.5, start = function()
      health.base, health.current = 100, 100
      enc('level', { level = 'medium' })
      encMode = {}
      stand(P0, A0)
    end })
  -- The refusal line shows for 3 s from the key press, which lands a moment
  -- after the marker: the check runs once the line is up (after the capture).
  table.insert(steps, { dur = 3.0, tick = shotAfter('save-refused', 0.8),
    start = function() before = saves print('DATUM_KEY F5') end,
    done = function(st)
      return st.shot and interfaces.DatumHud.view().messageKey == 'hud.message.saveRefused'
    end })
  table.insert(steps, { dur = 0.1, start = function()
      persist('gate', { label = 'exposed' })
      print(('DATUM_SAVE refused ok=%s saves=%d'):format(tostring(saves == before), saves - before))
      hud('refused', function(v) return v.state == 'EXPOSED' and v.messageKey == 'hud.message.saveRefused' end)
    end })
  -- M4a.4: no rest outside the refuge, and the pause menu lists no Save.
  restStep(steps, 'exposed')
  visitStep(steps, { label = 'pause-exposed', key = 'Escape', which = 'menu', keys = { 'Escape' }, shot = 'menu-exposed',
    check = function(_, mode) return mode == 'MainMenu', 'mode=' .. tostring(mode) end })
  -- Stats changed during a pursuit: Medium to Hard while C1 chases.
  -- C1 held on its spot, facing the player, until it pursues: sent back to
  -- patrol it may turn towards its next node first.
  table.insert(steps, { dur = 10.0, start = function() enc('place', { id = 'C1', at = A0, towards = P0, node = 1 }) end,
    tick = function()
      if not encMode.pursue and t - stepStart >= 0.5 and (t - stepStart) % 1.0 < 0.1 then
        enc('place', { id = 'C1', at = A0, towards = P0, node = 1 })
      end
    end,
    done = function() return encMode.pursue ~= nil end })
  table.insert(steps, { dur = 1.0, start = function() enc('level', { level = 'hard' }) end })
  table.insert(steps, { dur = 0.1, start = function() persist('live', { id = 'C1' }) end })
  -- F01: Observe on the approach, at P01's mark, gives WRONG_PHASE.
  table.insert(steps, { dur = 1.0, start = function() stand(def.points[1].markM, B) end })
  table.insert(steps, { dur = 1.0, start = press })
  table.insert(steps, { dur = 0.1, start = function()
      hud('observe-approach', function(v) return v.messageKey == 'hud.reason.WRONG_PHASE' end)
    end })
  -- Into the refuge at B01; the base goes down and its setup timer runs.
  table.insert(steps, { dur = 1.0, start = function() missionEv = {} stand(B, OUT) end })
  -- E at B01 with the base in the pack installs it: the base stands on B01.
  table.insert(steps, { dur = 3.0, start = function()
      persist('station', { label = 'carried', out = false })
      hud('rtk-nobase', function(v) return v.rtkStatus == 'NO_BASE' and v.pending:find('P05', 1, true) ~= nil end)
      press()
    end,
    done = function() return missionEv.BASE_DEPLOYED ~= nil end })
  table.insert(steps, { dur = 0.5, start = function() persist('station', { label = 'placed', out = true }) end })
  -- E again before activation is Submit, refused with its reason; the setup bar counts.
  table.insert(steps, { dur = 1.0, start = press })
  table.insert(steps, { dur = 3.5, start = function()
      hud('wrong-phase', function(v) return v.messageKey == 'hud.reason.WRONG_PHASE' end)
      hud('setup', function(v) return v.state == 'PROTECTED' and v.progressKind == 'setup' end)
    end })
  -- Leaving the setup radius resets the timer.
  table.insert(steps, { dur = 2.0, start = function() stand(OUT, B) end,
    done = function() return missionEv.SETUP_RESET ~= nil end })
  table.insert(steps, { dur = 0.1, start = function()
      print(('DATUM_TIMER reset ok=%s'):format(tostring(missionEv.SETUP_RESET ~= nil)))
      hud('reset', function(v) return v.messageKey == 'hud.message.setupReset' and v.progressKind == nil end)
    end })
  -- Back in: a quick save in the refuge at about 29 s of setup (F03's load
  -- at 29 s), done as soon as the save is written, before the activation.
  -- M4a.4: a dodge inside the setup radius keeps the timer running. From
  -- 1.3 m west of B01 and 1.2 m north, facing west, a dodge from standing goes
  -- back, east, past the station and ends about 1.8 m from the mark.
  local IN, WEST = { -1.3, 1.2, 0 }, { -6, 1.2, 0 }
  local dodgeAt
  table.insert(steps, { dur = 3.0, start = function() stand(B, OUT) end })
  table.insert(steps, { dur = 0.8, start = function() missionEv = {} stand(IN, WEST) end })
  table.insert(steps, { dur = 1.5, start = function() dodges = {} dodgeAt = here() input.activateTrigger('Jump') end })
  table.insert(steps, { dur = 0.1, start = function()
      local X, v = here(), interfaces.DatumHud.view()
      local started = dodges[1] ~= nil and dodges[1].phase == 'start'
      local fromB = math.sqrt(X[1] ^ 2 + X[2] ^ 2)
      local ok = started and missionEv.SETUP_RESET == nil and v.progressKind == 'setup' and fromB < def.base.setupRadiusM
        and X[1] - dodgeAt[1] > 2.0
      print(('DATUM_DODGE setup-radius ok=%s moved=%.2f m from-B01=%.2f m reset=%s progress=%s'):format(tostring(ok),
        X[1] - dodgeAt[1], fromB, tostring(missionEv.SETUP_RESET ~= nil), tostring(v.progressKind)))
    end })
  -- M4b.2: the mission on Survival for the save (the encounter's Hard has
  -- the same ants), so the load must bring its traps back.
  table.insert(steps, { dur = 22.6, tick = shotAfter('hud-setup', 14.3), start = function()
      stand(B, OUT)
      core.sendGlobalEvent('DatumSetDifficulty', { level = 'survival' })
    end })
  table.insert(steps, { dur = 1.5, start = function() before = saves persist('gate', { label = 'refuge' }) print('DATUM_KEY F5') end,
    done = function() return saves > before end })
  table.insert(steps, { dur = 0.1, start = function()
      print(('DATUM_SAVE refuge ok=%s saves=%d'):format(tostring(saves == before + 1), saves - before))
    end })
  -- The world moves on (the player leaves and the setup resets), then a quick
  -- load rolls it back. F9 loads the newest save of any kind, so the probe
  -- leaves before the activation's checkpoint autosave would be newer.
  table.insert(steps, { dur = 2.0, start = function() missionEv = {} stand(OUT, B) end,
    done = function() return missionEv.SETUP_RESET ~= nil end })
  table.insert(steps, { dur = 0.1, start = function()
      print(('DATUM_TIMER before-load reset=%s'):format(tostring(missionEv.SETUP_RESET ~= nil)))
    end })
  table.insert(steps, { dur = 10.0, start = function() print('DATUM_KEY F9') end })
  resumeStep = #steps + 1
  table.insert(steps, { dur = 0.5, start = function() lockInput(true) missionEv = {} end })   -- the ants report
  table.insert(steps, { dur = 0.1, start = function() persist('restored', { since = loadedAt and t - loadedAt or 0 }) end })
  -- Without a load (offscreen) the probe is still outside: back to B01, where
  -- setup starts over. After a load it is there already.
  table.insert(steps, { dur = 32.0, tick = shotAfter('load-restored', 0.5),
    start = function() before = saves if not loaded then stand(B, OUT) end end,
    done = function() return missionEv.BASE_ACTIVE ~= nil end })
  table.insert(steps, { dur = 0.1, start = function()
      local after = missionEv.BASE_ACTIVE and loadedAt and missionEv.BASE_ACTIVE - loadedAt or -1
      print(('DATUM_TIMER activated ok=%s loaded=%s after=%.2f s'):format(
        tostring(loaded and missionEv.BASE_ACTIVE ~= nil), tostring(loaded), after))
    end })
  -- F03: one activation, one checkpoint, written as an autosave.
  table.insert(steps, { dur = 3.0, start = function() end, done = function() return saves > before end })
  table.insert(steps, { dur = 0.1, start = function()
      print(('DATUM_CHECKPOINT saved ok=%s saves=%d'):format(tostring(saves == before + 1), saves - before))
    end })
  -- With the base active, the panel shows the fix and the baseline; E at B01
  -- submits: refused, naming the missing points.
  table.insert(steps, { dur = 1.0, start = function()
      hud('rtk-fix', function(v) return v.rtkStatus == 'GOOD' and v.rtkBase:find('B01', 1, true) ~= nil end)
      press()
    end })
  table.insert(steps, { dur = 2.0, tick = shotAfter('hud-missing', 0.3), start = function()
      hud('missing', function(v)
        return v.messageKey == 'hud.message.submitMissing' and v.message:find('P01', 1, true) ~= nil
      end)
    end })
  -- F11 hides the slice's HUD and shows it again; the engine's stays hidden (Xvfb only).
  table.insert(steps, { dur = 1.5, start = function() print('DATUM_KEY F11') end })
  table.insert(steps, { dur = 1.5, start = function()
      hud('toggle-off', function(v) return v.visible == false and not interfaces.UI.isHudVisible() end)
      print('DATUM_KEY F11')
    end })
  table.insert(steps, { dur = 0.1, start = function()
      hud('toggle-on', function(v) return v.visible == true and not interfaces.UI.isHudVisible() end)
    end })
  -- Beyond the base's 250 m range the panel says so and clears H/V.
  table.insert(steps, { dur = 1.5, tick = shotAfter('hud-range', 1.0), start = function() stand(FAR, B) end })
  table.insert(steps, { dur = 0.1, start = function()
      hud('rtk-range', function(v)
        return v.rtkStatus == 'OUT_OF_RANGE' and not v.rtkText:find('mm', 1, true)
      end)
    end })
  table.insert(steps, { dur = 1.0, start = function()
      core.sendGlobalEvent('DatumSetDifficulty', { level = 'easy' })
      health.current = health.base
      lockInput(false)
    end })
end
-- M3.1: the five marks, observed with E after the base is active: each
-- recorded observation against the fixture's golden case, and on the way the
-- reasons a player meets at a mark, a cancelled and an interrupted dwell,
-- the obstructed stance at P04 and the return objective. English runs the
-- fixture order and Brazilian Portuguese the reverse, so CI covers two orders.
local function surveySteps(steps)
  local Actor = types.Actor
  local L = core.l10n('DS')
  local reverse = L('hud.pending.none') ~= 'All points recorded'
  local order = {}
  for i, p in ipairs(def.points) do order[reverse and (#def.points + 1 - i) or i] = p end
  local function press() input.activateTrigger('Activate') end
  local function survey(cmd, e) e = e or {} e.cmd = cmd core.sendGlobalEvent('DatumSurvey', e) end
  local function stand(at, towards)
    stop()
    local q = V.toEngine(at)
    teleportTo({ q[1], q[2], q[3] + 100 }, true, V.yawTowards(at, towards))
  end
  local function draw()
    Actor.setEquipment(self, { [Actor.EQUIPMENT_SLOT.CarriedRight] = Actor.inventory(self):find('ds_facao') })
    Actor.setStance(self, Actor.STANCE.Weapon)
  end
  -- A stow asked for while the draw animation still plays is ignored, so it
  -- is asked again every frame of the step until the weapon is away.
  local function stow() Actor.setStance(self, Actor.STANCE.Nothing) end
  local function stowStep()
    table.insert(steps, { dur = 3.0, start = stow, tick = function()
        if Actor.getStance(self) ~= Actor.STANCE.Nothing then stow() end
      end,
      done = function() return t - stepStart > 0.5 and Actor.getStance(self) == Actor.STANCE.Nothing end })
  end
  local function off(m, dx, dy) return { m[1] + dx, m[2] + dy, m[3] } end
  local function shotAfter(name, delay)
    return function(st)
      if not st.shot and t - stepStart > delay then st.shot = true print('DATUM_SHOT ' .. name) end
    end
  end
  -- Press E and wait for the dwell to start, then for its end.
  -- After the last point the return objective replaces the accepted line.
  -- M6.8 (F13): the levels a dwell is switched through, both ways, a
  -- quarter of a second apart; the dwell must run on and accept the point
  -- (its figures are DATUM_OBS's, the same at every level).
  local CYCLE = { 'medium', 'hard', 'survival', 'hard', 'medium', 'easy' }
  local function observe(id, shot, last, cycle)
    if cycle then
      table.insert(steps, { dur = 1.0, start = function() interfaces.DatumSettings.setLevel('easy') end })
    end
    table.insert(steps, { dur = 1.0, start = function()
        missionEv = {}
        press()
        if cycle then core.sendGlobalEvent('DatumDwellLevels', { cmd = 'start' }) end
      end,
      done = function() return missionEv.DWELL_STARTED ~= nil end })
    table.insert(steps, { dur = 4.0, start = function() end,
      tick = function(st)
        if shot then shotAfter(shot, 0.8)(st) end
        if cycle then
          local k = math.floor((t - stepStart) / 0.25)
          if k >= 1 and k <= #CYCLE and (st.switched or 0) < k then
            st.switched = k
            interfaces.DatumSettings.setLevel(CYCLE[k])
          end
        end
      end,
      done = function() return missionEv.OBSERVATION_ACCEPTED ~= nil or missionEv.DWELL_INTERRUPTED ~= nil
        or missionEv.DWELL_CANCELLED ~= nil end })
    table.insert(steps, { dur = 0.6, start = function()
        if cycle then
          core.sendGlobalEvent('DatumDwellLevels', { cmd = 'check', label = 'dwell-levels',
            want = 'easy,' .. table.concat(CYCLE, ','), accepted = missionEv.OBSERVATION_ACCEPTED ~= nil,
            interrupted = missionEv.DWELL_INTERRUPTED ~= nil or missionEv.DWELL_CANCELLED ~= nil })
        end
        survey('obs', { id = id })
        if last then
          hud('return', function(v)
            return v.messageKey == 'hud.message.returnPrompt' and v.pending == L('hud.pending.none')
          end)
        else
          hud('accepted-' .. id, function(v)
            return v.messageKey == 'hud.state.ACCEPTED' and not v.pending:find(id, 1, true)
          end)
        end
      end })
  end
  local special = {
    -- Hands busy, then off the mark: both refused with their reasons.
    P01 = function(p)
      table.insert(steps, { dur = 0.8, start = draw })
      table.insert(steps, { dur = 1.0, start = press })
      table.insert(steps, { dur = 0.5, start = function()
          hud('hands-busy', function(v) return v.messageKey == 'hud.reason.HANDS_BUSY' end)
        end })
      stowStep()
      table.insert(steps, { dur = 0.2, start = function() stand(off(p.markM, -1.5, 0), p.markM) end })
      table.insert(steps, { dur = 1.0, start = function() end })
      table.insert(steps, { dur = 1.0, start = press })
      table.insert(steps, { dur = 0.5, start = function()
          hud('outside-tolerance', function(v) return v.messageKey == 'hud.reason.OUTSIDE_TOLERANCE' end)
          stand(p.markM, def.base.markM)
        end })
      table.insert(steps, { dur = 1.0, start = function() end })
    end,
    -- E during the dwell cancels it; the point stays pending.
    P02 = function(p)
      table.insert(steps, { dur = 1.0, start = function() missionEv = {} press() end,
        done = function() return missionEv.DWELL_STARTED ~= nil end })
      table.insert(steps, { dur = 0.6, start = function()
          hud('observing', function(v) return v.progressKind == 'dwell' end)
        end })
      table.insert(steps, { dur = 1.0, start = press, done = function() return missionEv.DWELL_CANCELLED ~= nil end })
      table.insert(steps, { dur = 0.5, start = function()
          hud('cancelled', function(v)
            return v.messageKey == 'hud.message.dwellCancelled' and v.pending:find(p.id, 1, true) ~= nil
              and v.progressKind == nil
          end)
        end })
    end,
    -- Drawing the facão interrupts the dwell, with its cause.
    P03 = function(p)
      table.insert(steps, { dur = 1.0, start = function() missionEv = {} press() end,
        done = function() return missionEv.DWELL_STARTED ~= nil end })
      table.insert(steps, { dur = 0.5, start = function() end })
      table.insert(steps, { dur = 1.5, start = draw, done = function() return missionEv.DWELL_INTERRUPTED ~= nil end })
      table.insert(steps, { dur = 0.3, start = function()
          hud('interrupted', function(v)
            return v.messageKey == 'hud.message.dwellInterrupted' and v.pending:find(p.id, 1, true) ~= nil
          end)
        end })
      stowStep()
    end,
    -- On the obstructed patch the reading is LOW_QUALITY; the mark itself,
    -- half a metre west, is clear.
    P04 = function(p)
      local patch = def.obstructedPatch.centerM
      table.insert(steps, { dur = 1.0, tick = shotAfter('survey-obstructed', 0.7),
        start = function() stand(patch, off(patch, -5, 0)) end })
      table.insert(steps, { dur = 1.0, start = press })
      table.insert(steps, { dur = 0.5, start = function()
          hud('obstructed', function(v) return v.messageKey == 'hud.reason.LOW_QUALITY' and v.rtkStatus == 'LOW_QUALITY' end)
          stand(p.markM, off(p.markM, -5, 0))
        end })
      table.insert(steps, { dur = 1.0, start = function() end })
    end,
  }
  table.insert(steps, { dur = 0.5, start = function()
      lockInput(true)
      print('DATUM_SURVEY start order=' .. (reverse and 'reverse' or 'fixture'))
    end })
  for i, p in ipairs(order) do
    table.insert(steps, { dur = 1.2, start = function() stand(p.markM, def.base.markM) end })
    if i == 1 then
      -- M3.3, on the first mark with the base online: the pack status and the
      -- map, then the pause menu. E pressed while the pack shows starts no
      -- observation, and the key that closes each fires nothing.
      local d = math.sqrt((p.markM[1] - def.base.markM[1]) ^ 2 + (p.markM[2] - def.base.markM[2]) ^ 2
        + (p.markM[3] - def.base.markM[3]) ^ 2)
      visitStep(steps, { label = 'pack-survey', key = 'Tab', which = 'pack', keys = { 'e', 'Tab' }, shot = 'plan-pack',
        check = function(v)
          local k = v.pack
          return k.base.key == 'plan.base.ACTIVE' and k.corrections.status == 'YES' and k.baseline ~= nil
            and math.abs(k.baseline.args.d - d) < 0.5 and #k.rows == 0
            and k.worst.key == 'hud.status.noObservations', packDetail(v) .. (' expected=%.2f'):format(d)
        end })
      visitStep(steps, { label = 'map-survey', key = 'm', which = 'map', keys = { 'Escape' }, shot = 'plan-map',
        check = function(v)
          return table.concat(v.objectives, ',') == 'DONE,CURRENT,PENDING' and v.coverageActive
            and allMarks(v, 'PENDING'), mapDetail(v)
        end })
      -- A right click opens every window the interface mode allows: the
      -- engine's inventory and spell windows are replaced (L03), so the map
      -- shows alone, as M opens it. The capture shows nothing over it.
      visitStep(steps, { label = 'map-rclick', key = 'Button3', which = 'map', keys = { 'Escape' }, shot = 'plan-rclick',
        check = function(v, mode)
          return mode == 'Interface' and table.concat(v.objectives, ',') == 'DONE,CURRENT,PENDING',
            'mode=' .. tostring(mode) .. ' ' .. mapDetail(v)
        end })
      visitStep(steps, { label = 'pause', key = 'Escape', which = 'menu', keys = { 'Escape' },
        check = function(_, mode) return mode == 'MainMenu', 'mode=' .. tostring(mode) end })
    end
    if special[p.id] then special[p.id](p) end
    observe(p.id, i == 1 and 'survey-observing' or nil, i == #order, p.id == 'P05')
    if i == 2 then
      -- M4a.1: incapacitated after two points, the player is back in the
      -- clearing with none: the active-base checkpoint's ledger is empty. Its
      -- rounds come back too, and BR01 stays cut, as it was at activation.
      recoverySteps(steps, { label = 'after-two', checkpoint = 'ACTIVE_BASE', lost = 2,
        at = off(p.markM, 0, 3), brush = true,
        prepare = function(rec) rec('give', { n = 2 }) end })
      table.insert(steps, { dur = 0.2, start = function() lockInput(true) end })
      for j = 1, 2 do
        table.insert(steps, { dur = 1.2, start = function() stand(order[j].markM, def.base.markM) end })
        observe(order[j].id, nil, false)
      end
    end
  end
  table.insert(steps, { dur = 1.2, tick = shotAfter('survey-return', 0.2), start = function()
      survey('done', { order = reverse and 'reverse' or 'fixture' })
    end })
  -- A recorded point is refused with its reason.
  table.insert(steps, { dur = 1.0, start = press })
  table.insert(steps, { dur = 0.2, start = function()
      hud('already-recorded', function(v) return v.messageKey == 'hud.reason.ALREADY_RECORDED' end)
      lockInput(false)
    end })
end
-- M3.2: the sheltered path and the weed cut walked end to end, then the
-- final leg and the repeater path, at a run; the four clues read with the
-- engine's activation, each found once; and a save in the refuge after the
-- survey, then a clue, then a load: the load restores the ledger and the
-- clues of the save. The journal pauses the game, so probe onFrame closes it.
local journalShots = {}
local function fieldSteps(steps)
  local function survey(cmd, e) e = e or {} e.cmd = cmd core.sendGlobalEvent('DatumSurvey', e) end
  local function here() return ENU.toEnu(ENU.VALLEY_ORIGIN, pos()) end
  local function distH(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) end
  local function stand(at, towards)
    stop()
    local q = V.toEngine(at)
    teleportTo({ q[1], q[2], q[3] + 100 }, true, V.yawTowards(at, towards))
  end
  -- Run a polyline: each leg turns in place toward its vertex, runs, and
  -- re-aims every 1.5 s, until within 1.5 m of the vertex or past it within
  -- 2.5 m of the line. A leg that times out is captured where it stopped.
  local function along(a, b, p)
    local dx, dy = b[1] - a[1], b[2] - a[2]
    local len = math.sqrt(dx * dx + dy * dy)
    local u = ((p[1] - a[1]) * dx + (p[2] - a[2]) * dy) / len
    local side = math.abs((p[1] - a[1]) * dy - (p[2] - a[2]) * dx) / len
    return u, side, len
  end
  local function walk(name, path)
    local res = {}
    table.insert(steps, { dur = 1.2, start = function() lockInput(true) stand(path[1], path[2]) end })
    for i = 2, #path do
      local from, target = path[i - 1], path[i]
      local function arrived()
        local e = here()
        local u, side, len = along(from, target, e)
        return distH(e, target) < 1.5 or (u >= len and side < 2.5)
      end
      local function aim()
        local q = pos()
        teleportTo({ q[1], q[2], q[3] + 10 }, true, V.yawTowards(here(), target))
        self.controls.movement, self.controls.run = 1, true
      end
      table.insert(steps, { dur = distH(from, target) / 4 + 3, start = function(st)
          if i == 2 then res.t0 = t end
          st.aimed = t
          aim()
        end,
        tick = function(st) if t - st.aimed > 1.5 then st.aimed = t aim() end end,
        -- Record the arrival here: a re-aim teleport still in flight can set the
        -- player back a few decimetres on the next frame.
        done = function() if arrived() then res[i] = true end return res[i] end })
      table.insert(steps, { dur = 0.05, start = function()
          if not res[i] and not res.fail then
            local e = here()
            res.fail = ('leg%d@%s,%s,%s'):format(i - 1, fmt(e[1]), fmt(e[2]), fmt(e[3]))
            stop()
            print('DATUM_SHOT path-stuck-' .. name)
          end
        end })
    end
    table.insert(steps, { dur = 0.3, start = function()
        stop()
        print(('DATUM_PATH %s ok=%s time=%.1f s legs=%d fail=%s'):format(name, tostring(res.fail == nil),
          t - (res.t0 or t), #path - 1, tostring(res.fail)))
      end })
  end
  -- Read a clue: stand beside it and activate its prop as E would.
  local function read(id, from, label, want)
    table.insert(steps, { dur = 1.2, start = function()
        local c
        for _, k in ipairs(def.clues) do if k.id == id then c = k end end
        stand(from, c.positionM)
      end })
    table.insert(steps, { dur = 2.0, start = function() missionEv = {} survey('activate', { id = id }) end,
      done = function() return t - stepStart > 1.0 end })
    table.insert(steps, { dur = 0.2, start = function()
        survey('clues', { label = label, want = want })
        local j = interfaces.DatumJournal.view()
        print(('DATUM_JOURNAL %s ok=%s entries=%s selected=%s'):format(label,
          tostring(#j.entries == #want + 2 and j.selected == id), table.concat(j.entries, ','), j.selected))
      end })
  end
  local L = def.layout
  local B, OUT = { 0.7, 0, 0 }, { 5, 0, 0 }
  walk('sheltered', L.shelteredPathM)
  walk('weed-cut', L.weedCutPathM)
  local pump = L.pumpHouse.centerM
  read('K01', { pump[1] - 1.5, pump[2], pump[3] }, 'K01', { 'K01' })
  table.insert(steps, { dur = 0.2, start = function()
      hud('clue-found', function(v) return v.messageKey == 'hud.state.CLUE_FOUND' end)
    end })
  -- Read again: no second entry, and no message.
  read('K01', { pump[1] - 1.5, pump[2], pump[3] }, 'K01-again', { 'K01' })
  walk('final-leg', L.finalLegM)
  walk('repeater', L.repeaterPathM)
  -- M3.3 at the end of the repeater path, past the base's range (F04): the
  -- pack says corrections no longer reach, with the baseline beyond 250 m, and
  -- the map shows the five points recorded and the return. With the pistol
  -- drawn, E while the map shows and the M that closes it fire nothing.
  local Actor = types.Actor
  table.insert(steps, { dur = 0.8, start = function()
      local inv = Actor.inventory(self)
      Actor.setEquipment(self, { [Actor.EQUIPMENT_SLOT.CarriedRight] = inv:find('ds_pistol'),
        [Actor.EQUIPMENT_SLOT.Ammunition] = inv:find('ds_pistol_round') })
      Actor.setStance(self, Actor.STANCE.Weapon)
    end })
  visitStep(steps, { label = 'pack-range', key = 'Tab', which = 'pack', keys = { 'Tab' }, shot = 'plan-pack-range',
    check = function(v)
      local k = v.pack
      return k.corrections.status == 'OUT_OF_RANGE' and k.baseline ~= nil and k.baseline.args.d > def.base.rangeM
        and #k.rows == #def.points and k.worst.key == 'plan.worst', packDetail(v)
    end })
  visitStep(steps, { label = 'map-return', key = 'm', which = 'map', keys = { 'e', 'm' }, shot = 'plan-map-return',
    check = function(v)
      return table.concat(v.objectives, ',') == 'DONE,DONE,CURRENT' and allMarks(v, 'ACCEPTED'), mapDetail(v)
    end })
  table.insert(steps, { dur = 3.0, start = function() Actor.setStance(self, Actor.STANCE.Nothing) end,
    tick = function() if Actor.getStance(self) ~= Actor.STANCE.Nothing then Actor.setStance(self, Actor.STANCE.Nothing) end end,
    done = function() return t - stepStart > 0.5 and Actor.getStance(self) == Actor.STANCE.Nothing end })
  local rep = def.repeaterM
  read('K02', { rep[1] - 2, rep[2] - 2, rep[3] }, 'K02', { 'K01', 'K02' })
  local mast = L.brokenMastM
  read('K03', { mast[1] - 2, mast[2] - 2, mast[3] }, 'K03', { 'K01', 'K02', 'K03' })
  -- A save in the refuge after the survey and three clues, then the fourth.
  local before, resume = 0, {}
  table.insert(steps, { dur = 1.2, start = function() stand(B, OUT) end })
  -- M4a.4: no rest in the refuge either, and there the pause menu lists Save.
  restStep(steps, 'refuge')
  visitStep(steps, { label = 'pause-refuge', key = 'Escape', which = 'menu', keys = { 'Escape' }, shot = 'menu-refuge',
    check = function(_, mode) return mode == 'MainMenu', 'mode=' .. tostring(mode) end })
  table.insert(steps, { dur = 1.5, start = function()
      before = saves
      resumeStep = resume.step
      print('DATUM_KEY F5')
    end, done = function() return saves > before end })
  table.insert(steps, { dur = 0.1, start = function()
      print(('DATUM_SAVE after-survey ok=%s saves=%d'):format(tostring(saves == before + 1), saves - before))
    end })
  local k4 = nil
  for _, k in ipairs(def.clues) do if k.id == 'K04' then k4 = k.positionM end end
  read('K04', { k4[1] + 1.5, k4[2] - 1, k4[3] }, 'K04', { 'K01', 'K02', 'K03', 'K04' })
  table.insert(steps, { dur = 10.0, start = function() print('DATUM_KEY F9') end })
  resume.step = #steps + 1
  table.insert(steps, { dur = 1.0, start = function() lockInput(true) end })
  table.insert(steps, { dur = 0.2, start = function()
      survey('restored', { want = { 'K01', 'K02', 'K03' }, loaded = loaded })
      local j = interfaces.DatumJournal.view()
      -- The protagonist came back with the load, and the choice is not offered again (M5.2).
      local pv = interfaces.DatumProtagonist.view()
      print(('DATUM_JOURNAL restored ok=%s entries=%s gender=%s offered=%s'):format(
        tostring(#j.entries == 5 and loaded and pv.gender == 'fem' and not pv.open),
        table.concat(j.entries, ','), tostring(pv.gender), tostring(pv.open)))
      print(('DATUM_PROTAGONIST body-after-load ok=%s body=%s'):format(tostring(pv.body == 'ds_surveyor_b'),
        tostring(pv.body)))
      lockInput(false)
    end })
  -- M4a.2: after the load, C1's blows across the refuge boundary still land
  -- only outside it: two at 17.6 m (inside) do nothing, two at 18.4 m land.
  do
    local health = types.Actor.stats.dynamic.health(self)
    local function enc(cmd, e) e = e or {} e.cmd = cmd core.sendGlobalEvent('DatumEnc', e) end
    local c = def.clearing.centerM
    local inside, outside = { 0, -17.6, 0 }, { 0, -18.4, 0 }
    local function at(p) local q = V.toEngine(p) teleportTo({ q[1], q[2], q[3] + 100 }, true, V.yawTowards(p, c)) end
    table.insert(steps, { dur = 1.5, start = function()
        lockInput(true)
        enc('level', { level = 'medium' })
      end })
    table.insert(steps, { dur = 0.4, start = function() unhurt(health.base) end })
    for _ = 1, 2 do
      table.insert(steps, { dur = 0.4, start = function() at(inside) end })
      table.insert(steps, { dur = 0.3, start = function() enc('hit', { id = 'C1', damage = 5 }) end })
      table.insert(steps, { dur = 0.4, start = function() at(outside) end })
      table.insert(steps, { dur = 0.3, start = function() enc('hit', { id = 'C1', damage = 5 }) end })
    end
    table.insert(steps, { dur = 0.1, start = function()
        enc('health', { label = 'veto-after-load', lost = wounds.lost, damage = 10 })
        lockInput(false)
      end })
  end
  -- M4a.1: incapacitated with the five points before delivery, all five are
  -- lost; the clues found stay in the journal.
  recoverySteps(steps, { label = 'after-five', checkpoint = 'ACTIVE_BASE', lost = #def.points,
    at = { def.repeaterM[1] - 4, def.repeaterM[2] - 4, def.repeaterM[3] }, brush = true, shot = 'recovery-clearing' })
end
-- M0a.2e: the survey kit. The base station stands on B01 and the player wears
-- the chest-mounted rover pack with its self-leveling antenna.
local function kitSteps(steps)
  local b = V.toEngine(def.base.markM)
  local m = def.base.markM
  local stand = V.toEngine({ m[1] - 1.2, m[2] - 3.2, m[3] })
  table.insert(steps, { dur = 1.0, start = function()
      -- The rover pack is worn by scripts/datum/player.lua since M2.3.
      core.sendGlobalEvent('DatumKit', { cmd = 'place', x = b[1], y = b[2], z = b[3] })
      teleportTo({ stand[1], stand[2], stand[3] + 100 }, true, V.yawTowards({ m[1] - 1.2, m[2] - 3.2 }, { m[1] + 2.2, m[2] }))
    end })
  table.insert(steps, { dur = 2.5, shot = false, start = function()
      core.sendGlobalEvent('DatumKit', { cmd = 'check', x = b[1], y = b[2], z = b[3] })
    end,
    tick = function(st) if not st.shot and t - stepStart > 1.8 then st.shot = true print('DATUM_SHOT kit') end end })
  table.insert(steps, { dur = 0.3, start = function()
      core.sendGlobalEvent('DatumKit', { cmd = 'remove' })
    end })
end
collisionSteps(STEPS)
antSteps(STEPS)
wingedSteps(STEPS)
kaueSteps(STEPS)
kitSteps(STEPS)
encounterSteps(STEPS)
crouchSteps(STEPS)
shelterSteps(STEPS)
squeezeSteps(STEPS)
entryRecoverySteps(STEPS)
trapSteps(STEPS)
fieldEncounterSteps(STEPS)
toolSteps(STEPS)
dodgeSteps(STEPS)
persistSteps(STEPS)
surveySteps(STEPS)
fieldSteps(STEPS)
locomotionSteps(STEPS)
fontSteps(STEPS)
viewSteps(STEPS)

local function onUpdate(dt)
  if dt <= 0 then return end
  samples.at = t
  t = t + dt
  frames = frames + 1
  local s = STEPS[step]
  if not s then return end
  if not s.started then
    s.started = true
    stepStart = t
    s.start(s)
  elseif t - stepStart >= s.dur or (s.done and s.done(s)) then
    step = step + 1
  elseif s.tick then
    s.tick(s, dt)
  end
end

-- The journal pauses the game, so steps stop; onFrame still runs. It reports
-- each opening (the briefing at the spawn, a clue read with E), takes the
-- first capture of each entry, and closes the journal 1.5 s later.
local journalOpen = nil
-- M5.2: the protagonist choice opens at a new game, before the briefing. The
-- probe captures it and presses 2 (the second surveyor) in the game window;
-- with no window to press in (offscreen), it picks through the interface.
local offered = nil
local function protagonistFrame()
  local P = interfaces.DatumProtagonist
  local v = P and P.view()
  if not v then return end
  local now = core.getRealTime()
  if v.open and not offered then
    offered = { at = now }
    print(('DATUM_PROTAGONIST offered ok=%s journal=%s'):format(tostring(not interfaces.DatumJournal.view().open),
      tostring(interfaces.DatumJournal.view().open)))
    print('DATUM_SHOT protagonist')
  elseif v.open and offered and not offered.pressed and now - offered.at > 1.5 then
    offered.pressed = now
    print('DATUM_KEY 2')
  elseif v.open and offered and offered.pressed and not offered.forced and now - offered.pressed > 4 then
    offered.forced = true
    P.choose('fem')
  end
  if offered and not offered.reported and v.gender then
    offered.reported = true
    print(('DATUM_PROTAGONIST chosen ok=%s gender=%s key=%s'):format(tostring(v.gender == 'fem' and not v.open),
      v.gender, tostring(not offered.forced)))
  end
  -- A03: she wears her own body; captured from behind once the briefing is closed.
  if offered and offered.reported and not offered.body then
    offered.bodyWait = offered.bodyWait or now
    if v.body or now - offered.bodyWait > 30 then
      offered.body = now
      print(('DATUM_PROTAGONIST body ok=%s body=%s'):format(tostring(v.body == 'ds_surveyor_b'), tostring(v.body)))
    end
  elseif offered and offered.body and not offered.bodyShot then
    if interfaces.DatumJournal.view().open then
      offered.body = now
    elseif now - offered.body > 1.0 then
      offered.bodyShot = true
      print('DATUM_SHOT protagonist-body')
    end
  end
end

local function onFrame()
  countWounds()
  protagonistFrame()
  visitFrame()
  local J = interfaces.DatumJournal
  local v = J and J.view()
  if v and v.open then
    if not journalOpen then
      journalOpen = core.getRealTime()
      print(('DATUM_JOURNAL open selected=%s entries=%s'):format(v.selected, table.concat(v.entries, ',')))
      if v.selected == 'briefing' and not journalShots.briefing then
        journalShots.briefing = true
        -- The briefing and the field note; the greeting in the chosen form.
        local gender = interfaces.DatumProtagonist.gender()
        print(('DATUM_JOURNAL briefing ok=%s entries=%s gender=%s greeting=%s'):format(
          tostring(#v.entries == 2 and v.entries[2] == 'note' and gender == 'fem'), table.concat(v.entries, ','),
          gender, core.l10n('DS')('story.briefing.greeting', { gender = gender })))
        print('DATUM_SHOT journal-briefing')
      elseif v.selected == 'K01' and not journalShots.K01 then
        journalShots.K01 = true
        print('DATUM_SHOT journal-clue')
      end
    elseif core.getRealTime() - journalOpen > 1.5 then
      interfaces.UI.removeMode('Journal')
    end
  else
    journalOpen = nil
  end
end

return {
  engineHandlers = {
    onUpdate = onUpdate,
    onFrame = onFrame,
    -- A load resumes the probe at the step after the quick load.
    onSave = function()
      saves = saves + 1
      return { step = resumeStep or step, t = t, frames = frames, saves = saves, origin = origin, mark = mark, samples = samples }
    end,
    onLoad = function(data)
      if not data then return end
      step, t, frames, saves = data.step, data.t, data.frames, data.saves
      origin, mark, samples = data.origin, data.mark, data.samples or {}
      loaded, loadedAt = true, data.t
      print(('DATUM_LOAD resumed step=%d t=%.1f'):format(step, t))
    end,
  },
  eventHandlers = {
    DatumMissionEvents = function(e)
      for _, ev in ipairs(e.events) do missionEv[ev.type] = missionEv[ev.type] or t end
    end,
    DatumAntState = function(e) antState[e.group] = antState[e.group] or t end,
    DatumDodge = function(e) e.t = t dodges[#dodges + 1] = e end,
    DatumFieldGone = function() fieldGone = true end,
    DatumTrapState = function(e) trapState = e end,
    UiModeChanged = function(e) if e.newMode == 'Rest' then restOpened = restOpened + 1 end end,
    DatumEncMode = function(e)
      encMode[e.mode] = encMode[e.mode] or t
      encCount[e.mode] = (encCount[e.mode] or 0) + 1
    end,
  },
}
