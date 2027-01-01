-- A leap along the ground (domain/leap.lua, C7.10), as the engine moves it:
-- what a frame asks for moves the body in the next frame, for as long as that
-- one lasts. The probe measures the same in the engine (omw_probe.sh --leap).
local H = require("tests.helpers")
local L = require("domain.leap")

-- How far a leap of `length` in `seconds` goes when frame k is dt(k) long, and
-- how many seconds it is under way.
local function leap(length, seconds, dt)
  local st, cmd = L.start({ length, 0, 0 }, length, seconds, dt(1))
  assert.is_true(cmd.start)
  local moved, timer, under, k = 0, 0, 0, 1
  while cmd do
    k = k + 1
    timer = timer + dt(k)
    assert.is_true(cmd.speed >= 0 and cmd.speed <= length / seconds + 1e-9, "speed " .. cmd.speed)
    moved = moved + cmd.speed * dt(k)
    if cmd.speed > 0 then under = under + dt(k) end
    cmd = L.step(st, seconds, timer, dt(k))
  end
  return moved, under
end

describe("a leap", function()
  it("comes down where it means to at any even frame rate, in about its time", function()
    for _, fps in ipairs({ 7, 10, 15, 20, 30, 60, 144 }) do
      for _, way in ipairs({ { 2.5, 0.7 }, { 8, 0.7 }, { 4, 0.6 }, { 14, 0.6 } }) do
        local moved, under = leap(way[1], way[2], function() return 1 / fps end)
        H.near(moved, way[1], 1e-9, ("%g m at %d fps"):format(way[1], fps))
        assert.is_true(under >= way[2] - 1e-9 and under < way[2] + 1 / fps + 1e-9, ("%d fps: %.2f s"):format(fps, under))
      end
    end
  end)

  it("is off by no more than the long frame's extra length when one frame is long", function()
    for _, fps in ipairs({ 10, 20, 30, 60 }) do
      for long = 1, math.ceil(0.7 * fps) + 1 do
        local moved = leap(8, 0.7, function(k) return k == long and 0.17 or 1 / fps end)
        assert.is_true(math.abs(moved - 8) <= 8 / 0.7 * (0.17 - 1 / fps) + 1e-9, ("frame %d at %d fps: %.2f m"):format(long, fps, moved))
      end
    end
  end)
end)
