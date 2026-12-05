local F = require("domain.field")
local H = require("tests.helpers")

describe("field tools", function()
  local def
  before_each(function() def = H.def() end)

  it("cuts BR01 from within reach of its edge, facing it", function()
    local c, r = def.layout.brushPatches[1].centerM, def.layout.brushPatches[1].radiusM
    local at = { c[1], c[2] - r - 1.0, 0 }                              -- 1 m south of the edge
    assert.are.equal("BR01", F.brushInReach(def, at, 0))                -- facing north
    assert.are.equal("BR01", F.brushInReach(def, at, 50))
    assert.is_nil(F.brushInReach(def, at, 180))                         -- facing away
    assert.is_nil(F.brushInReach(def, { c[1], c[2] - r - 2.0, 0 }, 0)) -- too far
    assert.are.equal("BR01", F.brushInReach(def, { c[1] + 1, c[2], 0 }, 180)) -- inside it
  end)

  it("makes walk and run footsteps", function()
    assert.is_nil(F.stepNoise(def, 0))
    assert.are.equal("walk", F.stepNoise(def, 1.6))
    assert.are.equal("run", F.stepNoise(def, 5.0))
  end)

  it("hears noises within their radius, never from inside the refuge", function()
    assert.is_true(F.hears(def, { 100, 100, 0 }, "shot", { 60, 70, 0 }))   -- 50 m
    assert.is_false(F.hears(def, { 100, 100, 0 }, "walk", { 60, 70, 0 }))
    assert.is_false(F.hears(def, { 30, 30, 0 }, "shot", { 5, 5, 0 }))      -- in the refuge
    assert.has_error(function() F.hears(def, { 0, 0, 0 }, "sneeze", { 50, 50, 0 }) end)
  end)

  describe("dodge", function()
    it("goes the way the player moves, backward when standing", function()
      assert.are.equal("back", F.dodgeDirection(0, 0))
      assert.are.equal("forward", F.dodgeDirection(1, 0.3))
      assert.are.equal("back", F.dodgeDirection(-1, 0))
      assert.are.equal("left", F.dodgeDirection(0.2, -1))
      assert.are.equal("right", F.dodgeDirection(0, 1))
    end)

    it("runs at the Speed that covers 2.5 m in 0.35 s", function()
      local p = def.encounter.player
      local function pace(direction)
        local s = F.dodgeSpeed(def, direction)
        local walk = p.walkMps * (1 + (F.MAX_WALK_FACTOR - 1) * s / 100)
        return walk * p.runMps / p.walkMps * F.DIRECTION_FACTOR[direction]
      end
      for _, dir in ipairs({ "forward", "back", "left", "right" }) do
        H.near(pace(dir), 2.5 / 0.35, 1e-9, dir)
      end
      assert.is_true(F.dodgeSpeed(def, "left") > F.dodgeSpeed(def, "forward"))
    end)

    it("lasts its duration and is invulnerable only at first", function()
      local over, inv = F.dodgeState(def, 0.1)
      assert.is_false(over) assert.is_true(inv)
      over, inv = F.dodgeState(def, 0.3)
      assert.is_false(over) assert.is_false(inv)
      assert.is_true((F.dodgeState(def, 0.35)))
    end)
  end)
end)
