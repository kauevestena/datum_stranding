-- A fly's smell on the picture (C7.3, specs/bestiary.md#the-fly): player.
-- While the Surveyor is inside it (scripts/datum/player.lua says so,
-- DatumSmelling) the picture turns green, thicker at the edges, and sways
-- slowly; nothing flashes. The harm is player.lua's, and the HUD says the same
-- with an icon and a word, so nothing depends on seeing the green.
--
-- How strong it is, is the player's: Options, Scripts, this game's page, full,
-- low or off, kept for every save, as the jam's haze is (interference.lua).
local storage = require('openmw.storage')
local ui = require('openmw.ui')
local util = require('openmw.util')
local I = require('openmw.interfaces')

local GROUP = 'SettingsDatumSmell'
local PREFIX = 'interference.'          -- the same three words
local STRENGTH = { full = 1, low = 0.35, off = 0 }
local FADE_SECONDS = 0.8                -- in and out
local SWAY = 0.08                       -- how far it grows and shrinks
local SWAY_SECONDS = 3.0

local items = { PREFIX .. 'full', PREFIX .. 'low', PREFIX .. 'off' }
I.Settings.registerGroup {
  key = GROUP, page = 'DatumStranding', l10n = 'DS', name = 'settings.smell.group', permanentStorage = true, order = 2,
  settings = { { key = 'green', renderer = 'select', name = 'settings.smell.green', description = 'settings.smell.green.description',
                 default = items[1], argument = { l10n = 'DS', items = items } } },
}
local section = storage.playerSection(GROUP)
local function strength() return STRENGTH[tostring(section:get('green')):sub(#PREFIX + 1)] or 1 end

local LAYER = 'DatumHaze'
if not ui.layers.indexOf(LAYER) then ui.layers.insertAfter('HUD', LAYER, { interactive = false }) end
local texture = ui.texture { path = 'textures/datum/smell_haze.png' }
local on, level, t = false, 0, 0        -- level: 0 to 1, how far it has come in
local element = nil

local function clear()
  if element then element:destroy() element = nil end
  level, t = 0, 0
end

return {
  interfaceName = 'DatumSmell',
  interface = {
    -- For probes: { on, alpha (the green's now) }.
    view = function() return { on = on, alpha = element and element.layout.props.alpha or 0 } end,
    -- Set as the settings page does (probes): full, low or off.
    set = function(value) section:set('green', PREFIX .. value) end,
  },
  engineHandlers = {
    onFrame = function(dt)
      if dt <= 0 or not (on or level > 0) then return end
      t = t + dt
      level = math.max(0, math.min(1, level + (on and dt or -dt) / FADE_SECONDS))
      local alpha = strength() * level
      if alpha <= 0 then
        if level <= 0 then clear() elseif element then element:destroy() element = nil end
        return
      end
      element = element or ui.create { layer = LAYER, type = ui.TYPE.Image, props = { resource = texture, alpha = 0,
        relativePosition = util.vector2(0.5, 0.5), anchor = util.vector2(0.5, 0.5), relativeSize = util.vector2(1, 1) } }
      local size = 1 + SWAY * (1 - math.cos(2 * math.pi * t / SWAY_SECONDS)) / 2
      element.layout.props.alpha = alpha
      element.layout.props.relativeSize = util.vector2(size, size)
      element:update()
    end,
  },
  eventHandlers = {
    DatumSmelling = function(e) on = e.on == true end,
    DatumRestored = function() on = false clear() end,
  },
}
