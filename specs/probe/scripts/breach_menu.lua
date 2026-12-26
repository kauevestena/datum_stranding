-- C6.8 mission 9 probe, menu side: loads the checkpoint autosave of the
-- moment the beacon was charged (DatumBreachLoad), in the middle of the
-- attack, to see it go on from there (specs/breach.md BR13).
local menu = require('openmw.menu')

return {
  eventHandlers = {
    DatumBreachLoad = function()
      for dir, saves in pairs(menu.getAllSaves()) do
        for slot in pairs(saves) do
          -- The slot has the checkpoint's name, in the language played.
          if slot:find('beacon', 1, true) or slot:find('sinalizador', 1, true) then
            print('DATUM_BR loading slot=' .. slot)
            menu.loadGame(dir, slot)
            return
          end
        end
      end
      print('DATUM_BR loading slot=none')
    end,
  },
}
