local R = require("domain.route")
local H = require("tests.helpers")

describe("route", function()
  local def
  before_each(function() def = H.def() end)

  it("runs from the road to the base, the five marks in order and back to submit", function()
    local plan = R.plan(def)
    local actions = {}
    for _, p in ipairs(plan) do
      if p.install then actions[#actions + 1] = "install" end
      if p.observe then actions[#actions + 1] = p.observe end
      if p.submit then actions[#actions + 1] = "submit" end
    end
    assert.are.same({ "install", "P01", "P02", "P03", "P04", "P05", "submit" }, actions)
    assert.are.same(def.spawnM, plan[1].go[1])
    -- Each leg starts where the last one ended, and each mark's leg ends
    -- within its occupation radius; P04's clear of the obstructed patch.
    local at
    for i, p in ipairs(plan) do
      if p.go then
        if at then H.near(R.length({ at, p.go[1] }), 0, 1e-9, "leg " .. i) end
        at = p.go[#p.go]
      elseif p.observe then
        local m
        for _, q in ipairs(def.points) do if q.id == p.observe then m = q.markM end end
        assert.is_true(R.length({ at, m }) <= def.rover.occupyRadiusM, p.observe)
      end
    end
    local _, spots = R.plan(def)
    assert.is_true(R.length({ spots.westOfP04, def.obstructedPatch.centerM }) > def.obstructedPatch.radiusM)
    assert.is_true(R.length({ spots.atBase, def.base.markM }) <= def.base.installRadiusM)
    assert.is_true(R.length({ spots.beside, def.base.markM }) <= def.base.submitRadiusM)
  end)

  it("notices by sight within range and field of view, and running footsteps within earshot", function()
    local A, north = { 0, 0 }, { 0, 1 }
    assert.is_true(R.notices(def, "medium", A, north, { 0, 24 }, false))
    assert.is_false(R.notices(def, "medium", A, north, { 0, 26 }, false))
    assert.is_true(R.notices(def, "hard", A, north, { 0, 30 }, false))
    -- Behind it, standing still: unnoticed even close; running: heard.
    assert.is_false(R.notices(def, "medium", A, north, { 0, -10 }, false))
    assert.is_true(R.notices(def, "medium", A, north, { 0, -10 }, true))
    assert.is_false(R.notices(def, "medium", A, north, { 0, -16 }, true))
  end)

  it("walks a patrol loop at its nodes and between them", function()
    local nodes = { { 0, 0 }, { 10, 0 }, { 10, 10 } }
    local X, dir = R.onLoop(nodes, 5)
    assert.are.same({ 5, 0 }, X)
    assert.are.same({ 1, 0 }, dir)
    X = R.onLoop(nodes, 10 + 10 + math.sqrt(200) + 5)
    assert.are.same({ 5, 0 }, X)
  end)

  -- F07: a no-kill route exists by timing alone. On Easy nothing patrols; on
  -- Medium and Hard each leg of the reference route has moments when no ant
  -- on its patrol would see or hear the surveyor on the leg and the dwell at
  -- its end. The thinnest windows are the legs to and from P05, inside C2's
  -- loop (specs/openmw.md M4a.3).
  it("leaves every leg a window on every level", function()
    for _, r in ipairs(R.windows(def, "easy")) do assert.are.equal(1, r.all) end
    local thinnest = 1
    for _, r in ipairs(R.windows(def, "medium")) do
      assert.is_true(r.all > 0, "medium leg " .. r.leg)
      thinnest = math.min(thinnest, r.all)
    end
    assert.is_true(thinnest >= 0.05, ("medium %.3f"):format(thinnest))
    for _, r in ipairs(R.windows(def, "hard")) do assert.is_true(r.all > 0, "hard leg " .. r.leg) end
  end)
end)
