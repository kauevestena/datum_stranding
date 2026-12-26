-- The slice's settings page (M4a.2, specs/difficulty.md): the difficulty,
-- changed at any time before the report from the pause menu's settings. It
-- is stored in the save, as the level is game state. A change applies on the
-- next unpaused update, all at once: the encounter director changes the
-- population and the stats, and the mission records the level's time.
-- Easy, Medium and Hard (M4b.1); Survival, with its traps (M4b.2).
local async = require('openmw.async')
local core = require('openmw.core')
local storage = require('openmw.storage')
local I = require('openmw.interfaces')
-- Every mission has the same default level: the new game's mission gives it.
local def = require('scripts.datum.current').default()

local GROUP = 'SettingsDatumDifficulty'
local LEVELS = { 'easy', 'medium', 'hard', 'survival' }
local PREFIX = 'difficulty.'

I.Settings.registerPage { key = 'DatumStranding', l10n = 'DS', name = 'settings.page', description = 'settings.page.description' }

local items = {}
for i, l in ipairs(LEVELS) do items[i] = PREFIX .. l end
I.Settings.registerGroup {
  key = GROUP, page = 'DatumStranding', l10n = 'DS', name = 'settings.difficulty.group', permanentStorage = false, order = 0,
  settings = { {
    key = 'level', renderer = 'select', name = 'settings.difficulty', description = 'settings.difficulty.description',
    default = PREFIX .. def.encounter.defaultDifficulty, argument = { l10n = 'DS', items = items },
  } },
}

local section = storage.playerSection(GROUP)
local pending = nil   -- a level chosen in the menu, applied on the next unpaused update

local function chosen()
  local v = section:get('level')
  return type(v) == 'string' and v:sub(#PREFIX + 1) or def.encounter.defaultDifficulty
end

section:subscribe(async:callback(function(_, key)
  if key == nil or key == 'level' then pending = chosen() end
end))

return {
  interfaceName = 'DatumSettings',
  interface = {
    -- The level the settings hold.
    level = chosen,
    -- Choose a level as the settings page does (probes).
    setLevel = function(level) section:set('level', PREFIX .. level) end,
  },
  engineHandlers = {
    onUpdate = function(dt)
      if dt <= 0 or not pending then return end
      core.sendGlobalEvent('DatumSetDifficulty', { level = pending })
      pending = nil
    end,
  },
}
