-- Timed-action accumulation (survey model, "Timers").
-- Each update contributes its step dt, clamped to maxStep so a stall cannot
-- complete an action. An action completes on the first update where
-- elapsed >= duration - eps.
local T = {}

function T.clampStep(dt, maxStep)
  if dt ~= dt or dt < 0 then return 0 end
  if dt > maxStep then return maxStep end
  return dt
end

function T.step(elapsed, dt, maxStep)
  return elapsed + T.clampStep(dt, maxStep)
end

function T.isComplete(elapsed, duration, eps)
  return elapsed >= duration - eps
end

return T
