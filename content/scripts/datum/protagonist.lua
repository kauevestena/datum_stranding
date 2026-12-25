-- The protagonist choice (M5.2, specs/world-and-story.md#characters, L07).
-- At a new game, before the briefing, the player picks one of two surveyors:
-- the choice sets the grammatical gender of Portuguese text and is kept in
-- the save by the mission (domain/mission.lua CHOOSE_PROTAGONIST); only a new
-- game changes it. The window opens in the engine's Interface mode with none
-- of its own windows, so the game pauses; it stays until a surveyor is
-- picked, with the mouse or with 1 and 2. Each surveyor has a body of their
-- own (asset A03, tools/gen_body.py): the mission puts it in the pack and
-- this script keeps it worn, as clothing over the template's skin on the
-- same skeleton.
--
-- The mission script sends the choice (DatumProtagonist) on the first frame
-- of a game and whenever it changes; the journal and the debrief follow it.
local async = require('openmw.async')
local core = require('openmw.core')
local input = require('openmw.input')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local util = require('openmw.util')
local I = require('openmw.interfaces')

local L = core.l10n('DS')
local W, H = 760, 330
local PAD = 20
local BOX_W, BOX_H = (W - PAD * 3) / 2, 150
local WHITE = util.color.rgb(1, 1, 1)
local MUTED = util.color.rgb(0.78, 0.80, 0.76)
local PAPER = util.color.rgb(0.08, 0.09, 0.08)
local BOX = util.color.rgb(0.16, 0.18, 0.15)
local TITLE = util.color.rgb(0.93, 0.85, 0.45)
local SHADOW = util.color.rgb(0, 0, 0)
local OPTIONS = { 'masc', 'fem' }
local KEYS = { [input.KEY._1] = 'masc', [input.KEY.NP_1] = 'masc', [input.KEY._2] = 'fem', [input.KEY.NP_2] = 'fem' }

local white = ui.texture { path = 'textures/datum/hud_white.png' }
local known = false      -- whether the mission has said what was chosen
local gender = nil       -- 'masc', 'fem', or nil until chosen
local pending = nil      -- the pick sent to the mission, until it answers
local element = nil
local BODY = { masc = 'ds_surveyor_a', fem = 'ds_surveyor_b' }   -- the body each surveyor wears
local worn = nil         -- the body last put on, for the log
local off = 0            -- seconds the chosen body has been off
local SETTLE = 0.25      -- off this long before it goes back on

-- `events`: a label over a box takes the box's clicks too, since the engine
-- gives a click to the topmost widget alone.
local function text(props, events)
  props.textColor = props.textColor or WHITE
  props.textSize = props.textSize or 20
  props.textShadow = true
  props.textShadowColor = SHADOW
  return { type = ui.TYPE.Text, props = props, events = events }
end

local function close()
  if element then element:destroy() element = nil end
  if I.UI.getMode() == 'Interface' then I.UI.removeMode('Interface') end
end

local function choose(id)
  if gender or pending or not (id == 'masc' or id == 'fem') then return false end
  pending = id
  core.sendGlobalEvent('DatumCommand', { action = 'CHOOSE_PROTAGONIST', targetId = id })
  print('DATUM_PROTAGONIST chose ' .. id)
  close()
  return true
end

local function layout()
  local content = {
    { type = ui.TYPE.Image, props = { resource = white, size = util.vector2(W, H), color = PAPER, alpha = 0.95 } },
    text { text = L('protagonist.title'), textSize = 24, textColor = TITLE, position = util.vector2(PAD, PAD) },
    text { text = L('protagonist.hint'), textSize = 18, textColor = MUTED, position = util.vector2(PAD, H - PAD - 22) },
  }
  for i, id in ipairs(OPTIONS) do
    local x = PAD + (i - 1) * (BOX_W + PAD)
    local click = { mouseClick = async:callback(function() choose(id) end) }
    content[#content + 1] = {
      type = ui.TYPE.Image,
      props = { resource = white, position = util.vector2(x, PAD + 60), size = util.vector2(BOX_W, BOX_H), color = BOX },
      events = click,
    }
    content[#content + 1] = text({ text = L('protagonist.' .. id), textSize = 22,
      position = util.vector2(x + BOX_W / 2, PAD + 60 + BOX_H / 2), anchor = util.vector2(0.5, 0.5) }, click)
  end
  return {
    layer = 'Windows',
    props = { relativePosition = util.vector2(0.5, 0.5), anchor = util.vector2(0.5, 0.5), size = util.vector2(W, H) },
    content = ui.content(content),
  }
end

-- Until a surveyor is picked the window comes back, Esc or not.
local function onFrame()
  local waiting = known and gender == nil and pending == nil
  if not waiting then
    if element then close() end
    return
  end
  if I.UI.getMode() == nil then I.UI.addMode('Interface', { windows = {} }) end
  if I.UI.getMode() ~= 'Interface' then return end
  if not element then element = ui.create(layout()) end
  for key, id in pairs(KEYS) do
    if input.isKeyPressed(key) then choose(id) return end
  end
end

-- Wear the chosen surveyor's body whenever it is in the pack and not on
-- (after the choice, a load, or the engine's inventory taking it off). A
-- script that sets the whole equipment drops it; it goes back on once it has
-- been off for SETTLE, so the equipment it is added to has taken that change.
local function onUpdate(dt)
  local id = gender and BODY[gender]
  if not id then return end
  local SLOT = types.Actor.EQUIPMENT_SLOT
  local on = types.Actor.getEquipment(self, SLOT.Pants)
  if on and on.recordId == id then off = 0 return end
  off = off + dt
  if worn and off < SETTLE then return end
  off = 0
  local item = types.Actor.inventory(self):find(id)
  if not item then return end
  local eq = types.Actor.getEquipment(self)
  eq[SLOT.Pants] = item
  types.Actor.setEquipment(self, eq)
  if worn ~= id then
    worn = id
    print('DATUM_PROTAGONIST body ' .. id)
  end
end

return {
  interfaceName = 'DatumProtagonist',
  interface = {
    -- For probes: { open, gender, pending, body } (body: the worn body's record id, if any).
    view = function()
      local on = types.Actor.getEquipment(self, types.Actor.EQUIPMENT_SLOT.Pants)
      return { open = element ~= nil, gender = gender, pending = pending, body = on and on.recordId or nil }
    end,
    -- Pick as a click would; false when the choice is already made.
    choose = choose,
    -- The protagonist's gender for Portuguese forms: 'masc', 'fem' or 'other'.
    gender = function() return gender or 'other' end,
  },
  engineHandlers = { onFrame = onFrame, onUpdate = onUpdate },
  eventHandlers = {
    DatumProtagonist = function(e)
      known, gender = true, e.gender
      if gender then pending = nil end
    end,
  },
}
