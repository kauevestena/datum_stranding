-- Checkpoint autosaves (M2.3, specs/field-mission.md#checkpoint-rules): the
-- mission script asks, through the player script, for the entry checkpoint
-- at mission start and the active-base checkpoint on activation. Only a menu
-- script can write a save. Each checkpoint has its own slot, so a newer one
-- replaces the older; F9 and Continue load the newest save of any kind.
local core = require('openmw.core')
local menu = require('openmw.menu')

local L = core.l10n('DS')

return {
  eventHandlers = {
    DatumAutosave = function(e)
      if menu.getState() ~= menu.STATE.Running then return end
      -- The save's name is the mission's own when it has one (labelKey).
      local name = L(e.labelKey or ('save.checkpoint.' .. e.checkpoint))
      local ok, err = pcall(menu.saveGame, name, 'datum-checkpoint-' .. e.checkpoint)
      if not ok then print('DATUM_CHECKPOINT menu error=' .. tostring(err)) end
      core.sendGlobalEvent('DatumAutosaved', { checkpoint = e.checkpoint, ok = ok })
    end,
  },
}
