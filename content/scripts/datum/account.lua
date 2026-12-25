-- Kauê's account (C5.8c, specs/divide.md#the-account): once the Surveyor
-- kneels by him (ACCOUNT_STARTED), a window over the paused game shows his
-- account one page at a time (story.divide.account.1 .. n, and before the last
-- the one on the drive, Campaign.accountKeys), under his name,
-- with the page's number. After a short read the window says how to go on;
-- Space reads on, and on the last page Space closes it: the mission hears
-- that the account is over (DatumAccountEnded), and he dies. Esc does not
-- close it. scripts/datum/mission.lua asks for it (DatumAccount) while the
-- Surveyor kneels and the account is not over, so a load while it is open
-- opens it again from its first page. The window opens in the engine's
-- Interface mode with none of its own windows, so the game pauses; the read
-- time is counted on the real clock.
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
local account = nil     -- { keys, pages, at, shownAt, ready } while the window is wanted
local element = nil
local spaceHeld = false

local function gender()
  return I.DatumProtagonist and I.DatumProtagonist.gender() or 'other'
end
local function pageText(k) return L(account.keys[k], { gender = gender() }) end

local function text(props)
  props.textColor = props.textColor or WHITE
  props.textShadow = true
  props.textShadowColor = BLACK
  return { type = ui.TYPE.Text, props = props }
end

local function layout()
  local last = account.at == account.pages
  local content = {
    { type = ui.TYPE.Image, props = { resource = white, relativeSize = util.vector2(1, 1), color = BLACK, alpha = 0.55 } },
    { type = ui.TYPE.Image, props = { resource = white, size = util.vector2(PANEL_W, PANEL_H), color = BLACK, alpha = 0.85,
      relativePosition = util.vector2(0.5, 0.5), anchor = util.vector2(0.5, 0.5) } },
    text { text = L('story.divide.account.speaker'), textSize = 26, textColor = AMBER,
           relativePosition = util.vector2(0.5, 0.5), anchor = util.vector2(0, 0.5),
           position = util.vector2(-PANEL_W / 2 + 40, -PANEL_H / 2 + 40) },
    text { text = ('%d / %d'):format(account.at, account.pages), textSize = 18, textColor = MUTED,
           relativePosition = util.vector2(0.5, 0.5), anchor = util.vector2(1, 0.5),
           position = util.vector2(PANEL_W / 2 - 40, -PANEL_H / 2 + 40) },
    text { text = pageText(account.at), textSize = 24, multiline = true, wordWrap = true, autoSize = false,
           size = util.vector2(PANEL_W - 80, PANEL_H - 150),
           relativePosition = util.vector2(0.5, 0.5), anchor = util.vector2(0.5, 0),
           position = util.vector2(0, -PANEL_H / 2 + 80) },
  }
  if account.ready then
    content[#content + 1] = text { text = L(last and 'story.divide.account.close' or 'story.divide.account.next'),
      textSize = 18, textColor = MUTED, relativePosition = util.vector2(0.5, 0.5), anchor = util.vector2(0.5, 1),
      position = util.vector2(0, PANEL_H / 2 - 24) }
  end
  return { layer = 'Windows', props = { relativeSize = util.vector2(1, 1) }, content = ui.content(content) }
end

local function redraw()
  if element then element.layout = layout() element:update() else element = ui.create(layout()) end
end

local function close(ended)
  local a = account
  account = nil
  if element then element:destroy() element = nil end
  if I.UI.getMode() == 'Interface' then I.UI.removeMode('Interface') end
  if a then print(('DATUM_ACCOUNT closed ended=%s'):format(tostring(ended))) end
  if ended then core.sendGlobalEvent('DatumAccountEnded', {}) end
end

-- Space on a page that has been read: the next page, or the end.
local function readOn()
  if not (account and account.ready) then return false end
  if account.at >= account.pages then
    close(true)
  else
    account.at, account.shownAt, account.ready = account.at + 1, core.getRealTime(), false
    print(('DATUM_ACCOUNT page=%d'):format(account.at))
    redraw()
  end
  return true
end

local function onFrame()
  if not account then return end
  local now = core.getRealTime()
  if I.UI.getMode() ~= 'Interface' then
    -- Esc closed the mode: open it again; the account is not over.
    if I.UI.getMode() == nil then I.UI.addMode('Interface', { windows = {} }) end
    if I.UI.getMode() ~= 'Interface' then return end
  end
  if not element then
    account.shownAt = now
    print(('DATUM_ACCOUNT page=%d'):format(account.at))
    redraw()
  end
  if not account.ready and now - account.shownAt >= MIN_READ_SECONDS then
    account.ready = true
    redraw()
  end
  local down = input.isKeyPressed(input.KEY.Space)
  if down and not spaceHeld then readOn() end
  spaceHeld = down
end

return {
  interfaceName = 'DatumAccount',
  interface = {
    -- For probes: { open, at, pages, ready, speaker, text (in the language of the moment) }.
    view = function()
      if not account then return { open = false } end
      return { open = element ~= nil, at = account.at, pages = account.pages, ready = account.ready,
               speaker = L('story.divide.account.speaker'), key = account.keys[account.at], text = pageText(account.at) }
    end,
    -- Reads on as Space does once the page has been read; false before.
    next = readOn,
  },
  engineHandlers = {
    onFrame = onFrame,
    -- A load closes the window; the mission asks for it again.
    onLoad = function() account = nil if element then element:destroy() element = nil end end,
  },
  eventHandlers = {
    DatumAccount = function(e)
      if account then return end
      account = { keys = e.keys, pages = #e.keys, at = 1, ready = false }
      spaceHeld = input.isKeyPressed(input.KEY.Space)
      print(('DATUM_ACCOUNT started pages=%d'):format(#e.keys))
    end,
  },
}
