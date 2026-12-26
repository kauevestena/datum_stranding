-- A moment of black (C6.8): player. DatumFade { out, hold, back }, in
-- seconds of the game: the screen goes black, stays so and comes back. The
-- end of mission 9's attack changes the quarter behind it.
local ui = require('openmw.ui')
local util = require('openmw.util')

local white = ui.texture { path = 'textures/datum/hud_white.png' }
local fade, element = nil, nil

local function alpha()
  local t = fade.t
  if t < fade.out then return t / fade.out end
  if t < fade.out + fade.hold then return 1 end
  return math.max(0, 1 - (t - fade.out - fade.hold) / fade.back)
end

local function layout(a)
  return { layer = 'Windows', type = ui.TYPE.Image, props = { resource = white, relativeSize = util.vector2(1, 1),
    color = util.color.rgb(0, 0, 0), alpha = a } }
end

local function stop()
  if element then element:destroy() end
  fade, element = nil, nil
end

return {
  interfaceName = 'DatumFade',
  interface = { alpha = function() return fade and alpha() or 0 end },
  engineHandlers = {
    onFrame = function(dt)
      if not fade then return end
      fade.t = fade.t + dt
      if fade.t >= fade.out + fade.hold + fade.back then stop() return end
      if element then element.layout = layout(alpha()) element:update() else element = ui.create(layout(alpha())) end
    end,
    onLoad = stop,
  },
  eventHandlers = {
    DatumFade = function(e) stop() fade = { t = 0, out = e.out, hold = e.hold, back = e.back } end,
  },
}
