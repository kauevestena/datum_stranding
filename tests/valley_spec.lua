-- Relay Valley placement (M0a.2): anchors and the engine origin.
package.path = "./content/?.lua;" .. package.path
local V = require("scripts.datum.valley")
local E = require("scripts.datum.enu")
local def = require("domain.fixtures.relay_01")

describe("Relay Valley placement", function()
  it("puts B01 at the valley origin, inside exterior cell (0, 0) and above the water", function()
    local b = V.toEngine(def.base.markM)
    assert.are.same(E.VALLEY_ORIGIN, b)
    local cx, cy = E.cellOf(b)
    assert.are.same({ 0, 0 }, { cx, cy })
    assert.is_true(b[3] > 0)
  end)

  it("lists every mark, clue, landmark and node the terrain must honour, once", function()
    local seen, n = {}, 0
    for _, a in ipairs(V.anchors(def)) do
      assert.is_nil(seen[a.id], a.id)
      seen[a.id] = a.enu
      n = n + 1
    end
    for _, id in ipairs({ 'spawn', 'checkpointSpawn', 'B01', 'P01', 'P02', 'P03', 'P04', 'P05', 'A01',
      'repeater', 'K01', 'K02', 'K03', 'K04', 'rock', 'mast', 'pumpHouse', 'BR01', 'T01', 'T08',
      'C1.1', 'C4.3', 'spawnNode4', 'retreat3', 'roadM.1', 'repeaterPathM.3' }) do
      assert.is_not_nil(seen[id], id)
    end
    assert.are.same({ 120, 90, 8 }, seen.P04)
    assert.is_nil(seen.beyondRange)
    assert.are.equal(73, n)
  end)

  it("keeps the playable anchors within the generated cells", function()
    for _, a in ipairs(V.anchors(def)) do
      local cx, cy = E.cellOf(V.toEngine(a.enu))
      assert.is_true(cx >= -2 and cx <= 3 and cy >= -2 and cy <= 3, a.id)
    end
  end)

  it("faces the clearing from the spawn", function()
    local yaw = V.yawTowards(def.spawnM, def.clearing.centerM)
    assert.is_true(math.abs(math.deg(yaw) - E.bearing(90, 40)) < 1e-9)
  end)
end)

describe("home field placement (mission 1)", function()
  local home = require("domain.fixtures.tutorial_01")

  it("puts B00 at the home origin, in exterior cell (20, 0), far from the valley's cells", function()
    local b = V.toEngine(home.base.markM, home)
    assert.are.same(E.HOME_ORIGIN, b)
    assert.are.same({ 20, 0 }, { E.cellOf(b) })
    assert.are.same(E.VALLEY_ORIGIN, V.origin(def))
    assert.are.same(E.VALLEY_ORIGIN, V.origin(nil))
    local back = V.toEnu(V.toEngine({ 30, -20, 0 }, home), home)
    for k = 1, 3 do assert.is_true(math.abs(back[k] - ({ 30, -20, 0 })[k]) < 1e-9) end
  end)

  it("lists the mission 1 anchors the generator pads (tools/gen_home.py), within its cells", function()
    local seen, n = {}, 0
    for _, a in ipairs(V.anchors(home)) do
      assert.is_nil(seen[a.id], a.id)
      seen[a.id] = true
      n = n + 1
      local cx, cy = E.cellOf(V.toEngine(a.enu, home))
      assert.is_true(cx >= 18 and cx <= 23 and cy >= -2 and cy <= 3, a.id)
      assert.are.equal(0, a.enu[3], a.id .. " is at height 0")
    end
    for _, id in ipairs({ 'spawn', 'checkpointSpawn', 'B00', 'E01', 'E02', 'E03', 'W1.1', 'W2.3',
      'spawnNode2', 'retreat2', 'pathM.3' }) do
      assert.is_true(seen[id], id)
    end
    assert.are.equal(20, n)
  end)
end)
