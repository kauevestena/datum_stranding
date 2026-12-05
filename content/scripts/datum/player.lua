-- Player-local adapter for the Relay Valley slice (M0a.2d). Movement speed
-- comes from game settings in the generated addon (tools/gen_valley.py);
-- this script only applies the fixture's jump rule through the engine's
-- Jumping control switch, which the built-in controls already honour.
local self = require('openmw.self')
local types = require('openmw.types')
local def = require('domain.fixtures.relay_01')

local function applyControlRules()
  types.Player.setControlSwitch(self, types.Player.CONTROL_SWITCH.Jumping,
    def.encounter.player.jumpEnabled == true)
end

return {
  engineHandlers = {
    onInit = applyControlRules,
    onLoad = applyControlRules,
    onActive = applyControlRules,
  },
}
