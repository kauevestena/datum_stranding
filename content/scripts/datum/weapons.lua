-- The weapon keys (specs/controls-and-hud.md): 1 draws the facão, 2 the
-- pistol with its rounds, X stows what is drawn or draws it again. Three
-- triggers, bound by default through the engine's binding storage as the map
-- and the pack status are (scripts/datum/plan.lua). The engine's own quick
-- keys stay empty: it has no window here to fill them.
local async = require('openmw.async')
local core = require('openmw.core')
local input = require('openmw.input')
local self = require('openmw.self')
local storage = require('openmw.storage')
local types = require('openmw.types')

local I = require('openmw.interfaces')
local Actor = types.Actor
local SLOT = Actor.EQUIPMENT_SLOT
local FACAO, PISTOL, ROUND = 'ds_facao', 'ds_pistol', 'ds_pistol_round'

local function wielded()
  local w = Actor.getEquipment(self, SLOT.CarriedRight)
  return w and w.recordId or nil
end

-- The weapon in the hand and drawn; the rest of what is worn stays.
local function draw(id, ammo)
  local inv = Actor.inventory(self)
  local weapon = inv:find(id)
  if not weapon then return end
  local eq = Actor.getEquipment(self)
  eq[SLOT.CarriedRight] = weapon
  if ammo then eq[SLOT.Ammunition] = inv:find(ammo) end
  Actor.setEquipment(self, eq)
  Actor.setStance(self, Actor.STANCE.Weapon)
end

local function stow()
  if Actor.getStance(self) ~= Actor.STANCE.Nothing then
    Actor.setStance(self, Actor.STANCE.Nothing)
  elseif wielded() == FACAO or wielded() == PISTOL then
    Actor.setStance(self, Actor.STANCE.Weapon)
  end
end

local BINDINGS = {
  DatumFacao = { name = 'bind.drawFacao', key = input.KEY._1, run = function() draw(FACAO) end },
  DatumPistol = { name = 'bind.drawPistol', key = input.KEY._2, run = function() draw(PISTOL, ROUND) end },
  DatumStow = { name = 'bind.stow', key = input.KEY.X, run = stow },
}
for id, b in pairs(BINDINGS) do
  input.registerTrigger { key = id, l10n = 'DS', name = b.name, description = b.name }
  input.registerTriggerHandler(id, async:callback(function()
    -- Not from a window: 1 and 2 choose the surveyor and the base there.
    if core.isWorldPaused() or not Actor.canMove(self) then return end
    if I.DatumCloseUp and I.DatumCloseUp.active() then return end
    b.run()
  end))
end

local section = storage.playerSection('OMWInputBindings')
local bound = false

return {
  engineHandlers = {
    onFrame = function()
      if bound then return end
      bound = true
      for id, b in pairs(BINDINGS) do
        if section:get(id) == nil then
          section:set(id, { device = 'keyboard', button = b.key, type = 'trigger', key = id })
        end
      end
    end,
  },
}
