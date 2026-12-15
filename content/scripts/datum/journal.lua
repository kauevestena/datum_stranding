-- The pack journal (M3.2): replaces the engine's Journal window, so J and Esc
-- open and close it and the game pauses while it is open. It lists the
-- briefing and each found clue (domain/journal.lua); the selected entry's text
-- shows beside the list. The mission script sends the found clue IDs
-- (DatumJournal) and opens the journal at a clue read with E
-- (DatumJournalOpen). The briefing opens by itself at the start of a new game,
-- once the protagonist is chosen (M5.2): its pt-BR greeting follows the
-- choice (DatumProtagonist).
local async = require('openmw.async')
local core = require('openmw.core')
local ui = require('openmw.ui')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local J = require('domain.journal')
local Current = require('scripts.datum.current')
-- The current mission (C1.3b): DatumMissionSet moves it, the save keeps it.
local def = Current.default()

local L = core.l10n('DS')
local W, H = 900, 540
local LIST_W = 250
local PAD = 20
local WHITE = util.color.rgb(1, 1, 1)
local MUTED = util.color.rgb(0.78, 0.80, 0.76)
local PAPER = util.color.rgb(0.08, 0.09, 0.08)
local SELECTED = util.color.rgb(0.93, 0.85, 0.45)
-- The protagonist's gender for pt-BR forms; ICU's other (the masculine
-- form) until the mission says.
local GENDER = 'other'
local chosen = false

local clues = {}
local selected = J.BRIEFING
local element = nil
local briefingShown = false
local white = ui.texture { path = 'textures/datum/hud_white.png' }

local function text(props)
  props.textColor = props.textColor or WHITE
  props.textSize = props.textSize or 20
  return { type = ui.TYPE.Text, props = props }
end

local function layout()
  local entries = J.entries(def, clues)
  local entry = J.select(entries, selected)
  local list = {}
  for i, e in ipairs(entries) do
    local id = e.id
    list[#list + 1] = {
      type = ui.TYPE.Text,
      props = { text = L(e.titleKey), textSize = 20, position = util.vector2(0, (i - 1) * 34),
        textColor = id == entry.id and SELECTED or WHITE },
      events = { mouseClick = async:callback(function()
        selected = id
        if element then element.layout = layout() element:update() end
      end) },
    }
  end
  local body = {}
  for _, k in ipairs(entry.textKeys) do body[#body + 1] = L(k, { gender = GENDER }) end
  local footerKey, footerArgs = J.footer(def, entries)
  return {
    layer = 'Windows',
    props = { relativePosition = util.vector2(0.5, 0.5), anchor = util.vector2(0.5, 0.5), size = util.vector2(W, H) },
    content = ui.content {
      { type = ui.TYPE.Image, props = { resource = white, size = util.vector2(W, H), color = PAPER, alpha = 0.92 } },
      text { text = L('journal.title'), textSize = 24, position = util.vector2(PAD, PAD) },
      { props = { position = util.vector2(PAD, PAD + 50), size = util.vector2(LIST_W, H - 120) },
        content = ui.content(list) },
      text { text = L(entry.titleKey), textSize = 22, textColor = SELECTED,
        position = util.vector2(PAD * 2 + LIST_W, PAD + 50) },
      text { text = table.concat(body, '\n'), multiline = true, wordWrap = true, autoSize = false,
        position = util.vector2(PAD * 2 + LIST_W, PAD + 90),
        size = util.vector2(W - LIST_W - PAD * 3, H - 160) },
      text { text = L(footerKey, footerArgs), textSize = 18, textColor = MUTED,
        position = util.vector2(PAD, H - PAD - 22) },
      text { text = L('journal.close'), textSize = 18, textColor = MUTED,
        relativePosition = util.vector2(1, 0), anchor = util.vector2(1, 0), position = util.vector2(-PAD, H - PAD - 22) },
    },
  }
end

local function show()
  if element then element:destroy() end
  element = ui.create(layout())
end
local function hide()
  if element then element:destroy() end
  element = nil
end
I.UI.registerWindow('Journal', show, hide)

local function open(entry)
  selected = entry or selected
  if I.UI.getMode() == 'Journal' then
    if element then element.layout = layout() element:update() end
  else
    I.UI.addMode('Journal')
  end
end

return {
  interfaceName = 'DatumJournal',
  interface = {
    -- What the journal shows, for probes: { open, entries (IDs), selected }.
    view = function()
      local ids = {}
      for _, e in ipairs(J.entries(def, clues)) do ids[#ids + 1] = e.id end
      return { open = element ~= nil, entries = ids, selected = J.select(J.entries(def, clues), selected).id }
    end,
  },
  engineHandlers = {
    onUpdate = function()
      -- The briefing appears on the pack at the spawn of a new game, after
      -- the protagonist choice.
      if not briefingShown and chosen then
        briefingShown = true
        open(J.BRIEFING)
      end
    end,
    onSave = function() return { clues = clues, briefingShown = briefingShown, missionId = def.missionId } end,
    onLoad = function(data)
      def = Current.fromSave(data)
      clues = data and data.clues or {}
      briefingShown = data == nil or data.briefingShown ~= false
    end,
  },
  eventHandlers = {
    -- A new mission: its own journal, and its briefing opens at its spawn.
    DatumMissionSet = function(e)
      local nextDef = Current.load(e.missionId)
      if not nextDef or nextDef == def then return end
      def, clues, briefingShown = nextDef, {}, false
    end,
    DatumJournal = function(e)
      clues = e.clues
      if element then element.layout = layout() element:update() end
    end,
    DatumJournalOpen = function(e) open(e.entry) end,
    DatumProtagonist = function(e)
      chosen, GENDER = e.gender ~= nil, e.gender or 'other'
      if element then element.layout = layout() element:update() end
    end,
  },
}
