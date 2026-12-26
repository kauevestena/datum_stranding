-- The talk window (C5.8c, C6.5): what somebody tells the Surveyor, over the
-- paused game, one page at a time under their name, with the page's number.
-- Two talks use it, by `kind`:
--
--   account   Kauê's account (specs/divide.md#kauê-and-the-duel) once the
--             Surveyor kneels by him: story.divide.account.1 .. n, with the
--             pages the campaign adds (Campaign.accountKeys). Esc does not close it.
--   outsider  mission 6's outsider (specs/orchard.md#the-outsider), whose talk
--             the Surveyor may leave with Esc (canLeave) and start again.
--
-- After a short read the window says how to go on; Space reads on, and on the
-- last page closes it. The mission hears that it is over (DatumTalkEnded, with
-- `finished`: whether the last page was read). scripts/datum/mission.lua asks
-- for it (DatumTalk): the account again after a load, until it is over. The
-- window opens in the engine's Interface mode with none of its own windows, so
-- the game pauses; the read time is counted on the real clock.
local core = require('openmw.core')
local input = require('openmw.input')
local ui = require('openmw.ui')
local util = require('openmw.util')
local I = require('openmw.interfaces')

local L = core.l10n('DS')
local PANEL_W, PANEL_H = 820, 300
local WHITE = util.color.rgb(1, 1, 1)
local MUTED = util.color.rgb(0.78, 0.80, 0.76)
local AMBER = util.color.rgb(0.94, 0.70, 0.29)
local BLACK = util.color.rgb(0, 0, 0)
-- Each page is read for this long (real seconds) before Space reads on.
local MIN_READ_SECONDS = 2.0

local white = ui.texture { path = 'textures/datum/hud_white.png' }
local talk = nil        -- { kind, speakerKey, canLeave, keys, pages, at, shownAt, ready } while the window is wanted
local element = nil
local spaceHeld = false

local function gender()
  return I.DatumProtagonist and I.DatumProtagonist.gender() or 'other'
end
local function pageText(k) return L(talk.keys[k], { gender = gender() }) end

local function text(props)
  props.textColor = props.textColor or WHITE
  props.textShadow = true
  props.textShadowColor = BLACK
  return { type = ui.TYPE.Text, props = props }
end

local function layout()
  local last = talk.at == talk.pages
  local content = {
    { type = ui.TYPE.Image, props = { resource = white, relativeSize = util.vector2(1, 1), color = BLACK, alpha = 0.55 } },
    { type = ui.TYPE.Image, props = { resource = white, size = util.vector2(PANEL_W, PANEL_H), color = BLACK, alpha = 0.85,
      relativePosition = util.vector2(0.5, 0.5), anchor = util.vector2(0.5, 0.5) } },
    text { text = L(talk.speakerKey), textSize = 26, textColor = AMBER,
           relativePosition = util.vector2(0.5, 0.5), anchor = util.vector2(0, 0.5),
           position = util.vector2(-PANEL_W / 2 + 40, -PANEL_H / 2 + 40) },
    text { text = ('%d / %d'):format(talk.at, talk.pages), textSize = 18, textColor = MUTED,
           relativePosition = util.vector2(0.5, 0.5), anchor = util.vector2(1, 0.5),
           position = util.vector2(PANEL_W / 2 - 40, -PANEL_H / 2 + 40) },
    text { text = pageText(talk.at), textSize = 24, multiline = true, wordWrap = true, autoSize = false,
           size = util.vector2(PANEL_W - 80, PANEL_H - 150),
           relativePosition = util.vector2(0.5, 0.5), anchor = util.vector2(0.5, 0),
           position = util.vector2(0, -PANEL_H / 2 + 80) },
  }
  if talk.ready then
    content[#content + 1] = text { text = L(last and 'talk.close' or 'talk.next'),
      textSize = 18, textColor = MUTED, relativePosition = util.vector2(0.5, 0.5), anchor = util.vector2(0.5, 1),
      position = util.vector2(0, PANEL_H / 2 - 24) }
  end
  if talk.canLeave then
    content[#content + 1] = text { text = L('talk.leave'),
      textSize = 18, textColor = MUTED, relativePosition = util.vector2(0.5, 0.5), anchor = util.vector2(1, 1),
      position = util.vector2(PANEL_W / 2 - 40, PANEL_H / 2 - 24) }
  end
  return { layer = 'Windows', props = { relativeSize = util.vector2(1, 1) }, content = ui.content(content) }
end

local function redraw()
  if element then element.layout = layout() element:update() else element = ui.create(layout()) end
end

local function close(finished)
  local t = talk
  talk = nil
  if element then element:destroy() element = nil end
  if I.UI.getMode() == 'Interface' then I.UI.removeMode('Interface') end
  if not t then return end
  print(('DATUM_TALK closed kind=%s finished=%s'):format(t.kind, tostring(finished)))
  core.sendGlobalEvent('DatumTalkEnded', { kind = t.kind, finished = finished })
end

-- Space on a page that has been read: the next page, or the end.
local function readOn()
  if not (talk and talk.ready) then return false end
  if talk.at >= talk.pages then
    close(true)
  else
    talk.at, talk.shownAt, talk.ready = talk.at + 1, core.getRealTime(), false
    print(('DATUM_TALK page=%d'):format(talk.at))
    redraw()
  end
  return true
end

local function onFrame()
  if not talk then return end
  local now = core.getRealTime()
  if I.UI.getMode() ~= 'Interface' then
    -- Esc closed the mode: the talk is left, or, where it cannot be, it opens again.
    if element and talk.canLeave then close(false) return end
    if I.UI.getMode() == nil then I.UI.addMode('Interface', { windows = {} }) end
    if I.UI.getMode() ~= 'Interface' then return end
  end
  if not element then
    talk.shownAt = now
    print(('DATUM_TALK page=%d'):format(talk.at))
    redraw()
  end
  if not talk.ready and now - talk.shownAt >= MIN_READ_SECONDS then
    talk.ready = true
    redraw()
  end
  local down = input.isKeyPressed(input.KEY.Space)
  if down and not spaceHeld then readOn() end
  spaceHeld = down
end

return {
  interfaceName = 'DatumTalk',
  interface = {
    -- For probes: { open, kind, at, pages, ready, speaker, text (in the language of the moment) }.
    view = function()
      if not talk then return { open = false } end
      return { open = element ~= nil, kind = talk.kind, at = talk.at, pages = talk.pages, ready = talk.ready,
               speaker = L(talk.speakerKey), key = talk.keys[talk.at], text = pageText(talk.at) }
    end,
    -- Reads on as Space does once the page has been read; false before.
    next = readOn,
  },
  engineHandlers = {
    onFrame = onFrame,
    -- A load closes the window; the mission asks for it again.
    onLoad = function() talk = nil if element then element:destroy() element = nil end end,
  },
  eventHandlers = {
    -- { kind, speakerKey, keys, canLeave }
    DatumTalk = function(e)
      if talk then return end
      talk = { kind = e.kind, speakerKey = e.speakerKey, canLeave = e.canLeave == true, keys = e.keys, pages = #e.keys,
               at = 1, ready = false }
      spaceHeld = input.isKeyPressed(input.KEY.Space)
      print(('DATUM_TALK started kind=%s pages=%d'):format(e.kind, #e.keys))
    end,
  },
}
