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

describe("the basement and the new game (C1.5)", function()
  local home = require("domain.fixtures.tutorial_01")
  local B = require("scripts.datum.basement_layout")

  it("counts the Surveyor in the basement as at B00, and outside by position", function()
    local below = { cell = { isExterior = false }, position = { x = 1e6, y = -1e6, z = -500 } }
    assert.are.same(home.base.markM, V.enuOf(below, home))
    local at = V.toEngine({ 30, -20, 0 }, home)
    local above = { cell = { isExterior = true }, position = { x = at[1], y = at[2], z = at[3] } }
    local enu = V.enuOf(above, home)
    for k = 1, 3 do assert.is_true(math.abs(enu[k] - ({ 30, -20, 0 })[k]) < 1e-9) end
  end)

  it("puts the hatch in the home field's yard, inside its refuge", function()
    local d = math.sqrt(B.hatchM[1] ^ 2 + B.hatchM[2] ^ 2)
    assert.is_true(d > home.base.setupRadiusM and d < home.clearing.radiusM)
    assert.are.equal("ds_basement", B.cellId)
  end)

  it("starts a new game in mission 1, and reads an old save as Relay Valley's", function()
    local C = require("scripts.datum.current")
    assert.are.equal("tutorial-01", C.DEFAULT)
    assert.are.equal("tutorial-01", C.fromSave(nil).missionId)
    assert.are.equal("relay-01", C.fromSave({}).missionId)
    assert.are.equal("tutorial-01", C.fromSave({ missionId = "tutorial-01" }).missionId)
  end)

  it("puts the old quarry in its own frame, with both candidate marks among its anchors (C2.3a)", function()
    local quarry = require("domain.fixtures.quarry_03")
    local b = V.toEngine(quarry.base.markM, quarry)
    assert.are.same(E.QUARRY_ORIGIN, b)
    assert.are.same({ 32, 0 }, { E.cellOf(b) })
    local seen, n = {}, 0
    for _, a in ipairs(V.anchors(quarry)) do
      assert.is_nil(seen[a.id], a.id)
      seen[a.id] = a.enu
      n = n + 1
    end
    -- tools/gen_quarry.py anchors() lists the same 50.
    assert.are.equal(50, n)
    assert.are.same({ 95, 105, 20 }, seen.B32)
    assert.are.same({ 95, 105, 20 }, seen["rampM.4"])
    for _, id in ipairs({ "B31", "Q01", "Q04", "K31", "K33", "T35", "R1.1", "F1.1", "retreat2", "pathM.1" }) do
      assert.is_not_nil(seen[id], id)
    end
    -- Run from the rim, the yard mark is still placed, once.
    local C = require("scripts.datum.current")
    local count = 0
    for _ in ipairs(V.anchors(C.load("quarry-03", "B32"))) do count = count + 1 end
    assert.are.equal(50, count)
    assert.are.equal(4, #V.views(quarry))
  end)

  it("puts the reed flats in their own frame, just above the water plane, with the causeway among its anchors (C2.7a)", function()
    local flats = require("domain.fixtures.flats_04")
    local b = V.toEngine(flats.base.markM, flats)
    assert.are.same(E.FLATS_ORIGIN, b)
    assert.are.same({ 42, 0 }, { E.cellOf(b) })
    -- Low enough that the pools show the engine's water, high enough that
    -- every mark, clue and walked node stays dry.
    assert.is_true(E.FLATS_ORIGIN[3] > 0 and E.FLATS_ORIGIN[3] < 2 * E.UNITS_PER_METRE)
    local seen, n = {}, 0
    for _, a in ipairs(V.anchors(flats)) do
      assert.is_nil(seen[a.id], a.id)
      seen[a.id] = a.enu
      n = n + 1
      assert.is_true(V.toEngine(a.enu, flats)[3] > 0, a.id .. " above the water")
    end
    -- tools/gen_flats.py anchors() lists the same 66.
    assert.are.equal(66, n)
    assert.are.same({ 150, 128, 0.5 }, seen.B43)
    assert.are.same({ 150, 128, 0.5 }, seen["causewayM.5"])
    for _, id in ipairs({ "B41", "B42", "M01", "M04", "K41", "K43", "BR41", "BR42", "T48", "W1.1", "A2.3",
                          "retreat3", "pathM.1" }) do
      assert.is_not_nil(seen[id], id)
    end
    local C = require("scripts.datum.current")
    local count = 0
    for _ in ipairs(V.anchors(C.load("flats-04", "B43"))) do count = count + 1 end
    assert.are.equal(66, count)
    assert.are.equal(4, #V.views(flats))
  end)

  it("puts the watchpost in its own frame, with the crew, the hut and its terminal among its anchors (C3.3a)", function()
    local wp = require("domain.fixtures.watchpost_05")
    local b = V.toEngine(wp.base.markM, wp)
    assert.are.same(E.WATCHPOST_ORIGIN, b)
    assert.are.same({ 52, 0 }, { E.cellOf(b) })
    local seen, n = {}, 0
    for _, a in ipairs(V.anchors(wp)) do
      assert.is_nil(seen[a.id], a.id)
      seen[a.id] = a.enu
      n = n + 1
      assert.is_true(V.toEngine(a.enu, wp)[3] > 0, a.id .. " above the water")
    end
    -- tools/gen_watchpost.py anchors() lists the same 57 (C5.11b: the planted spoofer; C7.1c: a fourth retreat place;
    -- C7.4: the cockroach).
    assert.are.equal(57, n)
    for _, id in ipairs({ "B51", "S51", "W01", "W05", "D1", "D5", "hut", "terminal", "T58", "A51.1", "W52.3",
                          "spawnNode4", "retreat4", "pathM.3" }) do
      assert.is_not_nil(seen[id], id)
    end
    assert.are.same(wp.story.hutM, seen.hut)
    assert.are.equal(4, #V.views(wp))
  end)

  it("puts the far orchard in its own frame, with its candidates, truth sites and lane among its anchors (C4.3a)", function()
    local or6 = require("domain.fixtures.orchard_06")
    local b = V.toEngine(or6.base.markM, or6)
    assert.are.same(E.ORCHARD_ORIGIN, b)
    assert.are.same({ 62, 0 }, { E.cellOf(b) })
    local seen, n = {}, 0
    for _, a in ipairs(V.anchors(or6)) do
      assert.is_nil(seen[a.id], a.id)
      seen[a.id] = a.enu
      n = n + 1
      assert.is_true(V.toEngine(a.enu, or6)[3] > 0, a.id .. " above the water")
    end
    -- tools/gen_orchard.py anchors() lists the same 74.
    assert.are.equal(74, n)
    for _, id in ipairs({ "B61", "B62", "G01", "G05", "K61", "K62", "S61", "S63", "T68", "A61.1", "H64.3",
                          "spawnNode4", "retreat3", "pathM.3", "laneM.7" }) do
      assert.is_not_nil(seen[id], id)
    end
    assert.are.equal(4, #V.views(or6))
  end)

  it("puts the monitor station in its own frame, with its candidates, records and hill track among its anchors (C4.5a)", function()
    local st7 = require("domain.fixtures.station_07")
    local b = V.toEngine(st7.base.markM, st7)
    assert.are.same(E.STATION_ORIGIN, b)
    assert.are.same({ 72, 0 }, { E.cellOf(b) })
    local seen, n = {}, 0
    for _, a in ipairs(V.anchors(st7)) do
      assert.is_nil(seen[a.id], a.id)
      seen[a.id] = a.enu
      n = n + 1
      assert.is_true(V.toEngine(a.enu, st7)[3] > 0, a.id .. " above the water")
    end
    -- tools/gen_station.py anchors() lists the same 66 (C7.4: termites in the wasps' place, the cockroach; C7.7: K73).
    assert.are.equal(66, n)
    for _, id in ipairs({ "B71", "B72", "H01", "H05", "K71", "K72", "S71", "S73", "T78", "A71.1", "U72.3", "G71.4",
                          "spawnNode4", "retreat3", "pathM.3", "trackM.5" }) do
      assert.is_not_nil(seen[id], id)
    end
    assert.are.equal(4, #V.views(st7))
  end)

  it("puts the old boundary in its own frame, with its candidates, sites and lane among its anchors (C4.7a)", function()
    local bd8 = require("domain.fixtures.boundary_08")
    local b = V.toEngine(bd8.base.markM, bd8)
    assert.are.same(E.BOUNDARY_ORIGIN, b)
    assert.are.same({ 82, 0 }, { E.cellOf(b) })
    local seen, n = {}, 0
    for _, a in ipairs(V.anchors(bd8)) do
      assert.is_nil(seen[a.id], a.id)
      seen[a.id] = a.enu
      n = n + 1
      assert.is_true(V.toEngine(a.enu, bd8)[3] > 0, a.id .. " above the water")
    end
    -- tools/gen_boundary.py anchors() lists the same 71 (C7.4: termites and the cockroach).
    assert.are.equal(71, n)
    for _, id in ipairs({ "B81", "B82", "J01", "J05", "J06", "J07", "K81", "K82", "S81", "S83", "T88", "A81.1", "W82.3",
                          "spawnNode4", "retreat3", "pathM.3", "laneM.5" }) do
      assert.is_not_nil(seen[id], id)
    end
    assert.are.equal(4, #V.views(bd8))
  end)

  it("puts the lower quarter in its own frame, with its doors, the fallen post and the bridge among its anchors (C5.3)", function()
    local br9 = require("domain.fixtures.breach_09")
    local b = V.toEngine(br9.base.markM, br9)
    assert.are.same(E.BREACH_ORIGIN, b)
    assert.are.same({ 92, 0 }, { E.cellOf(b) })
    local seen, n = {}, 0
    for _, a in ipairs(V.anchors(br9)) do
      assert.is_nil(seen[a.id], a.id)
      seen[a.id] = a.enu
      n = n + 1
      assert.is_true(V.toEngine(a.enu, br9)[3] > 0, a.id .. " above the water")
    end
    -- tools/gen_breach.py anchors() lists the same 46.
    assert.are.equal(46, n)
    for _, id in ipairs({ "B91", "R01", "R05", "H90", "H96", "X01", "X12", "beacon", "fallenPost", "bridge1", "bridge2",
                          "spawnNode3", "retreat2", "pathM.3", "laneM.4" }) do
      assert.is_not_nil(seen[id], id)
    end
    assert.are.equal(4, #V.views(br9))
  end)

  it("puts the divide in its own frame, with Kauê's valley track among its anchors (C5.7)", function()
    local dv = require("domain.fixtures.divide_10")
    local b = V.toEngine(dv.base.markM, dv)
    assert.are.same(E.DIVIDE_ORIGIN, b)
    assert.are.same({ 102, 0 }, { E.cellOf(b) })
    local seen, n = {}, 0
    for _, a in ipairs(V.anchors(dv)) do
      assert.is_nil(seen[a.id], a.id)
      seen[a.id] = a.enu
      n = n + 1
      assert.is_true(V.toEngine(a.enu, dv)[3] > 0, a.id .. " above the water")
    end
    -- tools/gen_divide.py anchors() lists the same 15.
    assert.are.equal(15, n)
    for _, id in ipairs({ "B101", "D01", "D02", "D03", "spawn", "checkpointSpawn", "spawnNode1", "retreat1",
                          "pathM.3", "valleyTrackM.1", "valleyTrackM.4" }) do
      assert.is_not_nil(seen[id], id)
    end
    -- Kauê's way in is on the valley track.
    assert.are.same(dv.duel.entryM, seen["valleyTrackM.1"])
    assert.are.equal(4, #V.views(dv))
  end)

  it("loads a mission from its chosen base mark, the same table each time (C2.2)", function()
    local C = require("scripts.datum.current")
    local plain = C.load("quarry-03")
    assert.are.equal("B31", plain.base.id)
    assert.is_nil(plain.chosenBaseId)
    local rim = C.load("quarry-03", "B32")
    assert.are.equal("B32", rim.base.id)
    assert.are.equal("B31", rim.planningAlternative.id)
    assert.are.equal(rim, C.load("quarry-03", "B32"), "kept, so scripts can compare definitions")
    assert.are.equal(rim, C.fromSave(C.ref(rim)))
    assert.are.same({ missionId = "quarry-03", baseId = "B32" }, C.ref(rim))
    assert.are.same({ missionId = "relay-01" }, C.ref(C.load("relay-01")))
    -- An unknown mark, or a mark in a mission without a choice, is the plain definition.
    assert.are.equal(plain, C.load("quarry-03", "B99"))
    assert.are.equal(C.load("relay-01"), C.load("relay-01", "B01"))
  end)
end)
