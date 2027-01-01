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
    -- C7.6: crouched, any pace makes the same soft step, and standing none.
    assert.are.equal("crouch", F.stepNoise(def, F.CROUCH.walkMps, true))
    assert.are.equal("crouch", F.stepNoise(def, 1.6, true))
    assert.is_nil(F.stepNoise(def, 0, true))
  end)

  it("hears a crouched step from 1.5 m, and the termite feels it from farther", function()
    local at = { 60, 70, 0 }
    assert.is_true(F.hears(def, { 61.4, 70, 0 }, "crouch", at, "medium", "mutant-ant"))
    assert.is_false(F.hears(def, { 61.6, 70, 0 }, "crouch", at, "medium", "mutant-ant"))
    assert.is_true(F.hears(def, { 62.9, 70, 0 }, "crouch", at, "medium", "termite"))
    assert.is_false(F.hears(def, { 63.1, 70, 0 }, "crouch", at, "medium", "termite"))
    assert.is_true(F.hears(def, { 63.9, 70, 0 }, "crouch", at, "hard", "termite"))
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

    -- The pace the engine gives for what the dodge asks of it, at a run or, in
    -- a first frame, a walk; a Speed under 0 counts as 0 there.
    local function enginePace(direction, mps, walked)
      local p = def.encounter.player
      local speed, held = F.dodgeDrive(def, direction, mps, walked)
      assert.is_true(held > 0 and held <= 1, "the key held " .. held)
      local walk = p.walkMps * (1 + (F.MAX_WALK_FACTOR - 1) * math.max(0, speed) / 100)
      return walk * (walked and 1 or p.runMps / p.walkMps) * F.DIRECTION_FACTOR[direction] * held
    end

    it("asks the engine for the pace it means, in every direction, run or walked", function()
      for _, dir in ipairs({ "forward", "back", "left", "right" }) do
        for _, walked in ipairs({ false, true }) do
          -- The dodge's own pace, one faster and, for the last frame, slower than a run.
          for _, mps in ipairs({ 2.5 / 0.35, 10, 3, 0.4 }) do
            H.near(enginePace(dir, mps, walked), mps, 1e-9, ("%s %s %.1f"):format(dir, tostring(walked), mps))
          end
        end
      end
    end)

    it("plans the nominal pace and lands the last frame on the distance", function()
      local nominal = 2.5 / 0.35
      H.near(F.dodgePace(def, 0, 1 / 60), nominal, 1e-9, "start")
      H.near(F.dodgePace(def, 2.4, 1 / 15), 0.1 * 15, 1e-9, "last frame")
      assert.equal(0, F.dodgePace(def, 2.5, 1 / 15))
      -- Planned frame by frame at any steady frame rate, it lands on 2.5 m in
      -- about the dodge's duration.
      for _, fps in ipairs({ 15, 30, 60, 144 }) do
        local dt, planned, t, pace = 1 / fps, 0, 0, F.dodgePace(def, 0, 1 / fps)
        while pace > 0 do
          planned, t = planned + pace * dt, t + dt
          pace = F.dodgePace(def, planned, dt)
        end
        H.near(planned, 2.5, 1e-9, fps .. " fps")
        assert.is_true(math.abs(t - 0.35) <= dt, fps .. " fps lasts " .. t)
      end
    end)

    it("covers 2.5 m through any frames, whichever of them is long", function()
      for _, long in ipairs({ 1, 2, 3, 5 }) do
        for _, fps in ipairs({ 20, 30, 60 }) do
          local planned, n = 0, 0
          repeat
            n = n + 1
            local dt = n == long and 0.17 or 1 / fps
            local pace = F.dodgePace(def, planned, dt)
            if pace > 0 then planned = planned + enginePace("left", pace, n == 1) * dt end
          until pace == 0
          H.near(planned, 2.5, 1e-9, ("frame %d long at %d fps"):format(long, fps))
        end
      end
    end)

    it("is invulnerable only at first", function()
      assert.is_true(F.dodgeInvulnerable(def, 0.1))
      assert.is_false(F.dodgeInvulnerable(def, 0.25))
    end)
  end)
end)
