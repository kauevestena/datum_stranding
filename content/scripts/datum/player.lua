-- Player-local adapter for the Relay Valley slice. Movement speed comes from
-- game settings in the generated addon (tools/gen_valley.py); this script
-- applies the fixture's jump rule through the engine's Jumping control switch
-- (M0a.2d) and keeps the refuge safe (M0b.1): a creature never damages a
-- protected player (encounter tuning).
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local ENU = require('scripts.datum.enu')
local M = require('domain.mission')
local def = require('domain.fixtures.relay_01')

local function applyControlRules()
  types.Player.setControlSwitch(self, types.Player.CONTROL_SWITCH.Jumping,
    def.encounter.player.jumpEnabled == true)
end

local function protected()
  local p = self.position
  return M.isProtected(def, ENU.toEnu(ENU.VALLEY_ORIGIN, { p.x, p.y, p.z }))
end

-- Registered after the built-in damage handler, so it runs first and stops
-- it for creature hits. A creature never damages a protected player; outside
-- the refuge its hit deals exactly the fixture's damage, with no armor or
-- engine difficulty scaling (the built-in handler would apply both).
I.Combat.addOnHitHandler(function(attack)
  local a = attack.attacker
  if not (a and types.Creature.objectIsInstance(a)) then return end
  if attack.successful and not protected() then
    local damage = attack.damage and attack.damage.health or 0
    local health = types.Actor.stats.dynamic.health(self)
    health.current = math.max(0, health.current - damage)
    if damage > 0 then core.sound.playSound3d('Health Damage', self) end
  end
  attack.successful = false
  return false
end)

return {
  engineHandlers = {
    onInit = applyControlRules,
    onLoad = applyControlRules,
    onActive = applyControlRules,
  },
}
