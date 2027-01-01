-- Test-only (tools/omw_probe.sh --leap): a cricket and a mantis in Relay
-- Valley's clearing, put in their places and told to leap, round after round.
-- Each lane runs east: the cricket faces where it leaps, as it does when it has
-- gathered itself; the mantis, which dances facing the Surveyor, looks there,
-- aside or away. In some rounds a frame of the leap is held up. Never ships.
local core = require('openmw.core')
local util = require('openmw.util')
local world = require('openmw.world')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')

local LANE = { cricket = -8, mantis = -13 }
local LENGTH = { cricket = { 2.5, 5.5, 8 }, mantis = { 4, 9, 14 } }

local rounds = {}
for _, turned in ipairs({ 0, 90, 180 }) do
  for k = 1, 3 do rounds[#rounds + 1] = { length = k, turned = turned } end
end
for _, at in ipairs({ 0, 0.25, 0.45, 0.55, 0.6 }) do
  for k = 2, 3 do rounds[#rounds + 1] = { length = k, turned = 0, stutter = at } end
end

local bodies, at, ended, wait = nil, 0, 0, 0

local function place(kind)
  local r = rounds[at]
  local half, n = LENGTH[kind][r.length] / 2, LANE[kind]
  local turned = math.rad(kind == 'mantis' and r.turned or 0)
  local yaw = math.rad(90) + turned
  local p = V.toEngine({ -half, n, 0 })
  local cell = world.getExteriorCell(ENU.cellOf(p))
  local z = core.land.getHeightAt(util.vector3(p[1], p[2], 0), cell)
  bodies[kind]:teleport(cell, util.vector3(p[1], p[2], z + 10), { onGround = true, rotation = util.transform.rotateZ(yaw) })
  return { round = at, to = { half, n, 0 }, face = { -half + 10 * math.sin(yaw), n + 10 * math.cos(yaw), 0 },
    stutter = kind == 'cricket' and r.stutter or nil }
end

local orders
local function nextRound()
  at, ended, wait = at + 1, 0, 0
  if at > #rounds then
    at = 0
    world.players[1]:sendEvent('DatumLeapsDone')
    return
  end
  orders = { cricket = place('cricket'), mantis = place('mantis') }
end

return {
  engineHandlers = {
    onUpdate = function(dt)
      if not orders then return end
      wait = wait + dt
      if wait < 0.3 then return end
      for kind, order in pairs(orders) do bodies[kind]:sendEvent('DatumLeapGo', order) end
      orders = nil
    end,
  },
  eventHandlers = {
    DatumLeapsBegin = function()
      bodies = {}
      for kind in pairs(LANE) do
        bodies[kind] = world.createObject('ds_' .. kind)
        bodies[kind]:addScript('scripts/leap_one.lua', { kind = kind })
      end
      nextRound()
    end,
    DatumLeapEnded = function(e)
      local r = rounds[e.round]
      e.turned, e.stutter = e.kind == 'mantis' and r.turned or 0, r.stutter
      world.players[1]:sendEvent('DatumLeapEnded', e)
      ended = ended + 1
      if ended == 2 then nextRound() end
    end,
  },
}
