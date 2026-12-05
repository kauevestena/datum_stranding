-- Test-only global probe: runs the pure domain inside OpenMW and performs
-- teleports requested by the player probe. Never ships.
local core = require('openmw.core')
local world = require('openmw.world')
local util = require('openmw.util')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')

local ran = false

-- The same checks the headless suite makes, on the engine's Lua runtime.
local function domainSelfTest()
  local S = require('domain.survey')
  local P = require('domain.perils')
  local M = require('domain.mission')
  local V = require('domain.validate')
  local def = require('domain.fixtures.relay_01')
  local checks, failures = 0, {}
  local function check(ok, what)
    checks = checks + 1
    if not ok then failures[#failures + 1] = what end
  end
  check(V.validate(def) == true, 'validate')
  local base = { { id = 'B01', markM = def.base.markM, rangeM = def.base.rangeM, active = true } }
  for i, c in ipairs(def.goldenCases) do
    base[1].active = c.active
    local r = S.grade(base, c.offsetM, c.coverClass, def.quality)
    local ok = r.status == c.expected
    if ok and c.expectedMm then
      ok = math.abs(r.H - c.expectedMm[1]) <= 0.01 and math.abs(r.V - c.expectedMm[2]) <= 0.01
    end
    check(ok, 'golden ' .. i)
  end
  for _, c in ipairs(def.trapSelectionCases) do
    local got = table.concat(P.selectTraps(def, c.epoch, 4), ',')
    check(got == table.concat(c.expected, ','), 'traps epoch ' .. c.epoch)
  end
  -- A scripted nominal run: install, 30 s setup at 60 Hz, five dwells, submit.
  local state = M.new(def)
  local id = 0
  local function cmd(action)
    id = id + 1
    return { missionId = state.missionId, epoch = state.epoch, id = 'e' .. id, action = action }
  end
  M.command(state, def, cmd('INSTALL'), { X = def.base.markM })
  for _ = 1, 30 * 60 do M.update(state, def, { dt = 1 / 60, X = def.base.markM }) end
  check(state.phase == 'SURVEY', 'activation')
  for _, p in ipairs(def.points) do
    M.command(state, def, cmd('OBSERVE'), { X = p.markM })
    for _ = 1, 2 * 60 do M.update(state, def, { dt = 1 / 60, X = p.markM }) end
  end
  local r = M.command(state, def, cmd('SUBMIT'), { X = def.base.markM })
  check(r.ok and r.report.goodCount == 2, 'report')
  check(r.ok and math.abs(r.report.fenceLine.lengthM - 110) <= 0.001, 'fence line')
  check(r.ok and math.abs(r.report.longestBaselineM - 192.353841) <= 0.001, 'longest baseline')
  return checks, failures
end

-- M0a.2: the generated land honours every fixture anchor (world layout content checks).
local TERRAIN_TOLERANCE_M = 0.1
local function terrainCheck()
  local def = require('domain.fixtures.relay_01')
  local worst, worstId, bad, n = 0, '-', {}, 0
  for _, a in ipairs(V.anchors(def)) do
    local p = V.toEngine(a.enu)
    local cx, cy = ENU.cellOf(p)
    local h = core.land.getHeightAt(util.vector3(p[1], p[2], p[3]), world.getExteriorCell(cx, cy))
    local err = math.abs((h - p[3]) / ENU.UNITS_PER_METRE)
    n = n + 1
    if err > worst then worst, worstId = err, a.id end
    if err > TERRAIN_TOLERANCE_M then bad[#bad + 1] = a.id end
  end
  print(('DATUM_TERRAIN ok=%s anchors=%d worst=%.3f m at %s %s'):format(
    tostring(#bad == 0), n, worst, worstId, table.concat(bad, ',')))
end

local function onUpdate()
  if ran then return end
  ran = true
  local ok, checks, failures = pcall(domainSelfTest)
  if not ok then
    print('DATUM_DOMAIN ok=false error=' .. tostring(checks))
  else
    print(('DATUM_DOMAIN ok=%s checks=%d failures=%d lua=%s jit=%s %s'):format(
      tostring(#failures == 0), checks, #failures, tostring(_VERSION), tostring(type(jit) == 'table'),
      table.concat(failures, ';')))
  end
  local tok, terr = pcall(terrainCheck)
  if not tok then print('DATUM_TERRAIN ok=false error=' .. tostring(terr)) end
end

local function teleportPlayer(e)
  local player = world.players[1]
  local opts = { onGround = e.onGround or false }
  if e.yaw then opts.rotation = util.transform.rotateZ(e.yaw) end
  local cx, cy = ENU.cellOf({ e.x, e.y })
  player:teleport(world.getExteriorCell(cx, cy), util.vector3(e.x, e.y, e.z), opts)
end

-- M0a.2e: one mutant ant, spawned at runtime and driven by probe_ant.lua.
local ant = nil
local function antCommand(e)
  if e.cmd == 'spawn' then
    ant = world.createObject('ds_mutant_ant')
    ant:addScript('scripts/probe_ant.lua')
    local cx, cy = ENU.cellOf({ e.x, e.y })
    ant:teleport(world.getExteriorCell(cx, cy), util.vector3(e.x, e.y, e.z),
      { onGround = true, rotation = util.transform.rotateZ(e.yaw) })
  elseif e.cmd == 'remove' then
    if ant then ant:remove() end
    ant = nil
  elseif ant then
    e.target = world.players[1]
    ant:sendEvent('DatumAntCmd', e)
  end
end

-- M0a.2e: the base station on B01, placed at runtime as M2 will install it.
local station = nil
local function kitCommand(e)
  if e.cmd == 'place' then
    station = world.createObject('ds_base_station')
    local cx, cy = ENU.cellOf({ e.x, e.y })
    station:teleport(world.getExteriorCell(cx, cy), util.vector3(e.x, e.y, e.z))
  elseif e.cmd == 'check' and station then
    local p = station.position
    local d = math.sqrt((p.x - e.x) ^ 2 + (p.y - e.y) ^ 2 + (p.z - e.z) ^ 2) / ENU.UNITS_PER_METRE
    print(('DATUM_KIT base ok=%s offset=%.3f m model=%s'):format(tostring(d < 0.01), d,
      tostring(station.type.records[station.recordId].model)))
  elseif e.cmd == 'remove' and station then
    station:remove()
    station = nil
  end
end

return {
  engineHandlers = { onUpdate = onUpdate },
  eventHandlers = { DatumTeleport = teleportPlayer, DatumAnt = antCommand, DatumKit = kitCommand },
}
