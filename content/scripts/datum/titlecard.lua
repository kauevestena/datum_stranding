-- The title card (C6.10, specs/twilight.md#how-the-player-learns-of-it):
-- player. As missions 2 to 5 start in the campaign, two lines on black: six
-- months later, the season, and the satellites left. The campaign sends
-- DatumTitleCard { seasonKey, satellites } from the basement's stairs, so a
-- load, a restored checkpoint or a mission run on its own shows none.
--
-- The screen goes black at once; the lines come when the Surveyor stands on
-- the mission's ground, so that loading it takes nothing from their time.
-- They open in the engine's Interface mode with none of its windows, so the
-- game is paused under them; the card runs on the real clock. After
-- HOLD_SECONDS, or at Space, E, Enter, Esc or a click, the mode closes and
-- the black fades off the mission's ground.
local core = require('openmw.core')
local input = require('openmw.input')
local self = require('openmw.self')
local ui = require('openmw.ui')
local util = require('openmw.util')
local I = require('openmw.interfaces')

local L = core.l10n('DS')
local HOLD_SECONDS = 3.0
local FADE_SECONDS = 1.0
local STEP_MAX = 0.1       -- a frame spent loading the ground takes no more of the fade
local BLACK = util.color.rgb(0, 0, 0)
local WHITE = util.color.rgb(1, 1, 1)
local MUTED = util.color.rgb(0.78, 0.80, 0.76)

local white = ui.texture { path = 'textures/datum/hud_white.png' }
local card = nil           -- { seasonKey, satellites, started, fading, last, held } while it shows
local element = nil
local opened = false       -- the lines are on the black
local count = 0
local lastText = nil       -- the last card's lines, for probes

local function lines()
  return L('sky.card.later', { season = L(card.seasonKey) }), L('sky.card.count', { n = card.satellites })
end

local function layout(alpha)
  local first, second = '', ''
  if opened then first, second = lines() end
  local function text(s, size, color, y)
    return { type = ui.TYPE.Text, props = { text = s, textSize = size, textColor = color, alpha = alpha,
      relativePosition = util.vector2(0.5, 0.5), anchor = util.vector2(0.5, 0.5), position = util.vector2(0, y) } }
  end
  return { layer = 'Windows', props = { relativeSize = util.vector2(1, 1) }, content = ui.content {
    { type = ui.TYPE.Image, props = { resource = white, relativeSize = util.vector2(1, 1), color = BLACK, alpha = alpha } },
    text(first, 34, WHITE, -24), text(second, 24, MUTED, 24),
  } }
end

local function draw(alpha)
  if element then element.layout = layout(alpha) element:update() else element = ui.create(layout(alpha)) end
end

local function stop()
  card, opened = nil, false
  if element then element:destroy() element = nil end
end

local function pressed()
  return input.isKeyPressed(input.KEY.Space) or input.isKeyPressed(input.KEY.E) or input.isKeyPressed(input.KEY.Enter)
    or input.isMouseButtonPressed(1)
end

local function onFrame()
  if not card then return end
  local now = core.getRealTime()
  if card.fading then
    card.fading = card.fading + math.min(STEP_MAX, now - card.last)
    card.last = now
    if card.fading >= FADE_SECONDS then
      print('DATUM_CARD closed')
      return stop()
    end
    return draw(1 - card.fading / FADE_SECONDS)
  end
  if not element then draw(1) end
  local mode, ended = I.UI.getMode(), false
  if not opened then
    -- The basement is the one interior the stairs leave from.
    if not (self.cell and self.cell.isExterior) then return end
    if mode == nil then I.UI.addMode('Interface', { windows = {} }) end
    if I.UI.getMode() ~= 'Interface' then return end
    opened = true
    card.started, count = now, count + 1
    draw(1)
    local first, second = lines()
    lastText = first .. ' / ' .. second
    print(('DATUM_CARD open count=%d text=%s'):format(count, lastText))
  elseif mode == nil then
    ended = true      -- Esc (the engine's own Loading mode is not)
  end
  -- The key that took the stairs does not end the card.
  local down = pressed()
  if down and not card.held then ended = true end
  card.held = down
  if ended or now - card.started >= HOLD_SECONDS then
    print(('DATUM_CARD fading held=%.1f'):format(now - card.started))
    card.fading, card.last = 0, now
    if I.UI.getMode() == 'Interface' then I.UI.removeMode('Interface') end
  end
end

return {
  interfaceName = 'DatumTitleCard',
  interface = {
    -- busy, from the stairs to the end of the fade, for the journal; for probes: { open, fading, count (cards since the game was started or loaded), text (the last card's lines) }.
    view = function()
      return { busy = card ~= nil, open = opened, fading = card ~= nil and card.fading ~= nil, count = count, text = lastText }
    end,
  },
  engineHandlers = { onFrame = onFrame, onLoad = function() stop() count, lastText = 0, nil end },
  eventHandlers = {
    DatumTitleCard = function(e)
      stop()
      card = { seasonKey = e.seasonKey, satellites = e.satellites, held = true }
    end,
  },
}
