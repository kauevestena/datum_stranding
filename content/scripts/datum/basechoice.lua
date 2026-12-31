-- The register's choice of base mark (C2.3b, specs/quarry.md#the-choice-of-base,
-- QU02). In the basement, when the next commission offers candidate base
-- marks, the register opens this window instead of the journal: each mark
-- with its setup (in the light or in the open), its GOOD count and its fence
-- worst H, as domain/basechoice.lua compares them. The player picks one with
-- the mouse or with its number; the campaign script keeps the choice
-- (Campaign.chooseBase) and the stairs take the Surveyor up to that mark.
-- The window opens in the engine's Interface mode with none of its own
-- windows, so the game pauses; Esc closes it without a choice, and the
-- register opens it again.
--
-- C6.4: the same window asks what the Surveyor does with the flash drive
-- (specs/basement.md#the-flash-drive): the event then names a choiceId, its
-- title and hint, and each row its text; the pick goes to DatumDecide.
--
-- C7.7: and which commission the Surveyor takes, on a visit with an optional
-- job (specs/sawmill.md#in-the-campaign): the pick goes to
-- DatumPickCommission. A line struck through is closed and takes no pick.
local async = require('openmw.async')
local core = require('openmw.core')
local input = require('openmw.input')
local ui = require('openmw.ui')
local util = require('openmw.util')
local I = require('openmw.interfaces')

local L = core.l10n('DS')
local W = 900
local PAD = 20
local ROW_H = 64
local STROKE_PER_CHARACTER = 9.4   -- the stroke through a closed line, about as long as its text
local WHITE = util.color.rgb(1, 1, 1)
local MUTED = util.color.rgb(0.78, 0.80, 0.76)
local PAPER = util.color.rgb(0.08, 0.09, 0.08)
local BOX = util.color.rgb(0.16, 0.18, 0.15)
local CHOSEN = util.color.rgb(0.30, 0.34, 0.20)
local TITLE = util.color.rgb(0.93, 0.85, 0.45)
local SHADOW = util.color.rgb(0, 0, 0)
local KEYS = { { input.KEY._1, input.KEY.NP_1 }, { input.KEY._2, input.KEY.NP_2 }, { input.KEY._3, input.KEY.NP_3 } }

local white = ui.texture { path = 'textures/datum/hud_white.png' }
local choice = nil      -- { rows, chosen, nameKey } from the campaign script
local wanted = false    -- the register asked for the window
local element = nil
local held = {}         -- the number keys down at the last frame

-- `events`: a label over a box takes the box's clicks too, since the engine
-- gives a click to the topmost widget alone.
local function text(props, events)
  props.textColor = props.textColor or WHITE
  props.textSize = props.textSize or 20
  props.textShadow = true
  props.textShadowColor = SHADOW
  return { type = ui.TYPE.Text, props = props, events = events }
end

-- One candidate in the language of the moment.
local function rowText(r)
  if r.key then return L(r.key) .. (r.noteKey and (' · ' .. L(r.noteKey)) or '') end
  return L('basechoice.row', {
    base = r.id, place = L('basechoice.place.' .. r.place),
    setup = L(r.protected and 'basechoice.setup.protected' or 'basechoice.setup.exposed'),
    good = r.good, count = r.count, h = r.h })
end

-- How many characters a text has: its bytes but for those that go on with one.
local function characters(s) return select(2, s:gsub('[^\128-\191]', '')) end

local function close()
  wanted = false
  if element then element:destroy() element = nil end
  if I.UI.getMode() == 'Interface' then I.UI.removeMode('Interface') end
end

local function choose(id)
  if not (choice and wanted) then return false end
  for _, r in ipairs(choice.rows) do
    if r.id == id and not r.struck then
      if choice.commission then
        core.sendGlobalEvent('DatumPickCommission', { missionId = id })
      elseif choice.choiceId then
        core.sendGlobalEvent('DatumDecide', { choiceId = choice.choiceId, option = id })
      else
        core.sendGlobalEvent('DatumChooseBase', { baseId = id })
      end
      print('DATUM_BASECHOICE chose ' .. id)
      close()
      return true
    end
  end
  return false
end

local function height() return PAD * 3 + 40 + #choice.rows * (ROW_H + 10) + 60 end

local function layout()
  local H = height()
  local content = {
    { type = ui.TYPE.Image, props = { resource = white, size = util.vector2(W, H), color = PAPER, alpha = 0.95 } },
    text { text = L(choice.titleKey or 'basechoice.title') .. (choice.nameKey and (' · ' .. L(choice.nameKey)) or ''), textSize = 24,
           textColor = TITLE, position = util.vector2(PAD, PAD) },
    text { text = (choice.hintKey or not choice.commission) and L(choice.hintKey or 'basechoice.hint') or '', textSize = 18, textColor = MUTED, multiline = true, wordWrap = true,
           autoSize = false, size = util.vector2(W - PAD * 2, 50), position = util.vector2(PAD, H - PAD - 50) },
  }
  for i, r in ipairs(choice.rows) do
    local y = PAD * 2 + 40 + (i - 1) * (ROW_H + 10)
    local click = { mouseClick = async:callback(function() choose(r.id) end) }
    content[#content + 1] = {
      type = ui.TYPE.Image,
      props = { resource = white, position = util.vector2(PAD, y), size = util.vector2(W - PAD * 2, ROW_H),
                color = r.id == choice.chosen and CHOSEN or BOX },
      events = click,
    }
    content[#content + 1] = text({ text = tostring(i), textSize = 26, textColor = TITLE,
      position = util.vector2(PAD + 14, y + ROW_H / 2), anchor = util.vector2(0, 0.5) }, click)
    content[#content + 1] = text({ text = rowText(r), textSize = 19, multiline = true, wordWrap = true,
      autoSize = false, size = util.vector2(W - PAD * 2 - 60, ROW_H - 8),
      position = util.vector2(PAD + 50, y + 20), textColor = r.struck and MUTED or nil }, click)
    if r.struck then
      -- The Surveyor's own stroke, through the whole line.
      content[#content + 1] = { type = ui.TYPE.Image, props = { resource = white, color = MUTED,
        position = util.vector2(PAD + 44, y + 29), size = util.vector2(STROKE_PER_CHARACTER * characters(rowText(r)) + 12, 2) } }
    end
  end
  return {
    layer = 'Windows',
    props = { relativePosition = util.vector2(0.5, 0.5), anchor = util.vector2(0.5, 0.5), size = util.vector2(W, H) },
    content = ui.content(content),
  }
end

local function onFrame()
  if not (wanted and choice) then
    if element then close() end
    return
  end
  if element and I.UI.getMode() ~= 'Interface' then
    -- Esc, or another window: closed without a choice.
    wanted = false
    element:destroy() element = nil
    return
  end
  if I.UI.getMode() == nil then I.UI.addMode('Interface', { windows = {} }) end
  if I.UI.getMode() ~= 'Interface' then return end
  if not element then element = ui.create(layout()) end
  for i, keys in ipairs(KEYS) do
    local down = input.isKeyPressed(keys[1]) or input.isKeyPressed(keys[2])
    if down and not held[i] and choice.rows[i] then held[i] = true choose(choice.rows[i].id) return end
    held[i] = down
  end
end

return {
  interfaceName = 'DatumBaseChoice',
  interface = {
    -- For probes: { open, rows = { 'B31 · …', … } in the language of the moment, ids, chosen }.
    view = function()
      local rows, ids = {}, {}
      for _, r in ipairs(choice and choice.rows or {}) do
        rows[#rows + 1] = rowText(r)
        ids[#ids + 1] = r.id
      end
      return { open = element ~= nil, rows = rows, ids = ids, chosen = choice and choice.chosen or nil,
        choiceId = choice and choice.choiceId or nil, commission = choice and choice.commission or nil,
        struck = choice ~= nil and #choice.rows > 0 and choice.rows[#choice.rows].struck == true }
    end,
    -- Pick as a click would; false when the window is not open or the mark unknown.
    choose = choose,
  },
  engineHandlers = { onFrame = onFrame },
  eventHandlers = {
    DatumBaseChoice = function(e)
      choice = { rows = e.rows, chosen = e.chosen, nameKey = e.nameKey, choiceId = e.choiceId, titleKey = e.titleKey,
                 hintKey = e.hintKey, commission = e.commission }
      if e.open then
        wanted = true
        -- The key held when the register was used does not pick a mark.
        for i, keys in ipairs(KEYS) do held[i] = input.isKeyPressed(keys[1]) or input.isKeyPressed(keys[2]) end
      end
      if element then element.layout = layout() element:update() end
    end,
  },
}
