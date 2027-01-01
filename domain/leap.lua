-- A leap along the ground (C7.3, C7.10): how fast the one who leaps goes in
-- each frame so as to come down where it means to, in the time it means to
-- take. The cricket's (domain/creature.lua) and the mantis's
-- (domain/harmless.lua); scripts/datum/walker.lua moves the body.
local L = {}

-- A leap of `length` metres to `to` in `seconds`, in a frame dt long. The
-- leap, and what to do in this frame: { to, speed, start }.
function L.start(to, length, seconds, dt)
  local speed = length / seconds
  return { to = to, speed = speed, length = length, done = speed * dt },
    { to = to, speed = speed, start = true }
end

-- The next frame, `timer` seconds after the start: { to, speed }, or nil once
-- it has come down.
function L.step(leap, seconds, timer, dt)
  if timer >= seconds - 1e-6 then return nil end
  local speed = math.min(leap.speed, (leap.length - leap.done) / dt)
  leap.done = leap.done + speed * dt
  return { to = leap.to, speed = speed }
end

return L
