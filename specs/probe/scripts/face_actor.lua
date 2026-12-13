-- On the rigged test head: plays a requested group from Lua, or logs the
-- current group's time ("time"), so the probe sees it advance.
local self = require('openmw.self')
local anim = require('openmw.animation')
local current
local function play(e)
  if e.group == 'time' then
    print(('DATUM_FACE time group=%s t=%s playing=%s'):format(tostring(current),
      tostring(current and anim.getCurrentTime(self, current)), tostring(current and anim.isPlaying(self, current))))
    return
  end
  if current then anim.cancel(self, current) end
  current = e.group
  local has = anim.hasGroup(self, e.group)
  anim.playBlended(self, e.group, { priority = anim.PRIORITY.Scripted, startPoint = e.point or 0,
    speed = e.speed or 1, loops = e.loops or 0, autoDisable = false })
  print(('DATUM_FACE play %s has=%s point=%.3f speed=%.3f'):format(e.group, tostring(has), e.point or 0, e.speed or 1))
end
return { eventHandlers = { FacePlay = play } }
