-- Test-only global probe: runs the pure domain inside OpenMW and performs
-- teleports requested by the player probe. Never ships.
local world = require('openmw.world')
local util = require('openmw.util')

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
  -- A scripted nominal run: install, setup at 60 Hz, five dwells, submit.
  local state = M.new(def)
  local id = 0
  local function cmd(action)
    id = id + 1
    return { missionId = state.missionId, epoch = state.epoch, id = 'e' .. id, action = action }
  end
  M.command(state, def, cmd('INSTALL'), { X = def.base.markM })
  for _ = 1, def.base.setupSeconds * 60 do M.update(state, def, { dt = 1 / 60, X = def.base.markM }) end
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

local function onUpdate()
  if ran then return end
  ran = true
  local ok, checks, failures = pcall(domainSelfTest)
  if not ok then
    print('DATUM_DOMAIN ok=false error=' .. tostring(checks))
    return
  end
  print(('DATUM_DOMAIN ok=%s checks=%d failures=%d lua=%s jit=%s %s'):format(
    tostring(#failures == 0), checks, #failures, tostring(_VERSION), tostring(type(jit) == 'table'),
    table.concat(failures, ';')))
end

local function teleportPlayer(e)
  local player = world.players[1]
  local opts = { onGround = e.onGround or false }
  if e.yaw then opts.rotation = util.transform.rotateZ(e.yaw) end
  player:teleport(player.cell, util.vector3(e.x, e.y, e.z), opts)
end

return {
  engineHandlers = { onUpdate = onUpdate },
  eventHandlers = { DatumTeleport = teleportPlayer },
}
