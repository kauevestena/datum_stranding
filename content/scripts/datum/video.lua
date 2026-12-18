-- The flash drive's video (C3.4, specs/watchpost.md#the-video): when the
-- mission plays the drive on the crew's terminal (VIDEO_STARTED), a dark
-- window over the game shows its frames one after another
-- (textures/datum/video_<id>.png, tools/gen_video.py), each with its
-- subtitle in the player's language (story.<kind>.video.<id>). After the
-- last frame the window says how to close it; Space or Esc closes it, and
-- the mission hears that the video was watched (DatumVideoEnded). Until
-- then Esc does not close it. A knockout or a load while it plays cuts it
-- short (VIDEO_INTERRUPTED, or nothing kept in the save): it is played again
-- from the start. The window opens in the engine's Interface mode with none
-- of its own windows, so the game pauses; the frames are timed on the real
-- clock.
local core = require('openmw.core')
local input = require('openmw.input')
local ui = require('openmw.ui')
local util = require('openmw.util')
local I = require('openmw.interfaces')

local L = core.l10n('DS')
local FRAME_W, FRAME_H = 960, 540
local SUB_H = 110
local WHITE = util.color.rgb(1, 1, 1)
local MUTED = util.color.rgb(0.78, 0.80, 0.76)
local BLACK = util.color.rgb(0, 0, 0)
-- Each frame shows for a base time and longer for a longer subtitle.
local BASE_SECONDS, PER_CHAR_SECONDS, MIN_SECONDS = 2.5, 0.055, 4.0

local white = ui.texture { path = 'textures/datum/hud_white.png' }
local textures = {}
local video = nil       -- { kind, frames, at, started, ended } while the window is wanted
local element = nil
local spaceHeld = false

local function texture(id)
  textures[id] = textures[id] or ui.texture { path = 'textures/datum/video_' .. id .. '.png' }
  return textures[id]
end
local function subtitleKey(id) return 'story.' .. video.kind .. '.video.' .. id end
local function seconds(id) return math.max(MIN_SECONDS, BASE_SECONDS + PER_CHAR_SECONDS * #L(subtitleKey(id))) end

local function text(props)
  props.textColor = props.textColor or WHITE
  props.textShadow = true
  props.textShadowColor = BLACK
  return { type = ui.TYPE.Text, props = props }
end

local function layout()
  local id = video.frames[video.at]
  local content = {
    { type = ui.TYPE.Image, props = { resource = white, relativeSize = util.vector2(1, 1), color = BLACK, alpha = 0.92 } },
    { type = ui.TYPE.Image, props = { resource = texture(id), size = util.vector2(FRAME_W, FRAME_H),
      relativePosition = util.vector2(0.5, 0.45), anchor = util.vector2(0.5, 0.5) } },
    text { text = L(subtitleKey(id)), textSize = 24, multiline = true, wordWrap = true, autoSize = false,
           textAlignH = ui.ALIGNMENT.Center, size = util.vector2(FRAME_W, SUB_H),
           relativePosition = util.vector2(0.5, 0.45), anchor = util.vector2(0.5, 0),
           position = util.vector2(0, FRAME_H / 2 + 16) },
  }
  if video.ended then
    content[#content + 1] = text { text = L('story.' .. video.kind .. '.video.close'), textSize = 18, textColor = MUTED,
      relativePosition = util.vector2(0.5, 0.95), anchor = util.vector2(0.5, 1) }
  end
  return { layer = 'Windows', props = { relativeSize = util.vector2(1, 1) }, content = ui.content(content) }
end

local function redraw()
  if element then element.layout = layout() element:update() else element = ui.create(layout()) end
end

local function close(watched)
  local v = video
  video = nil
  if element then element:destroy() element = nil end
  if I.UI.getMode() == 'Interface' then I.UI.removeMode('Interface') end
  if v then print(('DATUM_VIDEO closed watched=%s'):format(tostring(watched))) end
  if watched then core.sendGlobalEvent('DatumVideoEnded', {}) end
end

local function onFrame()
  if not video then return end
  local now = core.getRealTime()
  if I.UI.getMode() ~= 'Interface' then
    if video.ended and element then return close(true) end   -- Esc, once it has ended
    if I.UI.getMode() == nil then I.UI.addMode('Interface', { windows = {} }) end
    if I.UI.getMode() ~= 'Interface' then return end
    video.started = video.started or now
  end
  if not element then
    video.started = now
    print(('DATUM_VIDEO frame=%s'):format(video.frames[video.at]))
    redraw()
  end
  if not video.ended and now - video.started >= seconds(video.frames[video.at]) then
    if video.at < #video.frames then
      video.at, video.started = video.at + 1, now
      print(('DATUM_VIDEO frame=%s'):format(video.frames[video.at]))
    else
      video.ended = true
      print('DATUM_VIDEO ended')
    end
    redraw()
  end
  local down = input.isKeyPressed(input.KEY.Space)
  if down and not spaceHeld and video.ended then close(true) end
  spaceHeld = down
end

return {
  interfaceName = 'DatumVideo',
  interface = {
    -- For probes: { open, frame (the id shown), ended, subtitle (in the language of the moment) }.
    view = function()
      if not video then return { open = false } end
      local id = video.frames[video.at]
      return { open = element ~= nil, frame = id, at = video.at, count = #video.frames, ended = video.ended,
               subtitle = L(subtitleKey(id)) }
    end,
    -- Closes the window as Space does once the video has ended; false before.
    close = function()
      if not (video and video.ended) then return false end
      close(true)
      return true
    end,
  },
  engineHandlers = {
    onFrame = onFrame,
    -- A load cuts the video short: nothing of it is kept.
    onLoad = function() video = nil if element then element:destroy() element = nil end end,
  },
  eventHandlers = {
    DatumMissionEvents = function(e)
      for _, ev in ipairs(e.events) do
        if ev.type == 'VIDEO_STARTED' then
          video = { kind = ev.story, frames = ev.frames, at = 1, ended = false }
          spaceHeld = input.isKeyPressed(input.KEY.Space)
          print(('DATUM_VIDEO started frames=%d replay=%s'):format(#ev.frames, tostring(ev.replay)))
        elseif ev.type == 'VIDEO_INTERRUPTED' and video then
          print('DATUM_VIDEO interrupted cause=' .. tostring(ev.cause))
          close(false)
        end
      end
    end,
  },
}
