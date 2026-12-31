-- One of the harmless ones (C7.5, specs/bestiary.md): a mantis or a
-- butterfly, attached by harmless.lua with { id, missionId, baseId }. It asks
-- domain/harmless.lua what to do and carries it out: walks, leaps and turns
-- (walker.lua), dances and is heard. A bullet or a blow never takes anything
-- from the mantis; the first one ends the butterfly, whose lament gives way
-- to its last sound. It says nothing of that to anybody.
local anim = require('openmw.animation')
local core = require('openmw.core')
local nearby = require('openmw.nearby')
local self = require('openmw.self')
local types = require('openmw.types')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local H = require('domain.harmless')
local V = require('scripts.datum.valley')
local Walker = require('scripts.datum.walker')
local Current = require('scripts.datum.current')
local def = Current.default()

local Actor = types.Actor
local WHET, LAMENT, LAST = 'ds_mantis_whet', 'ds_butterfly_lament', 'ds_butterfly_last'
local TOOL_DAMAGE = { ds_pistol = def.encounter.pistol.damage, ds_facao = def.encounter.facao.damage }

local st = nil
local startled = false
local whetting = false
local ended = false          -- its last sound was let go

local function enu(p) return V.toEnu({ p.x, p.y, p.z }, def) end
-- Its places have no height: a walk goes to the ground there as it is.
local function engine(x)
  local p = V.toEngine({ x[1], x[2], x[3] or 0 }, def)
  return util.vector3(p[1], p[2], x[3] and p[3] or core.land.getHeightAt(util.vector3(p[1], p[2], 0), self.cell))
end
local W = Walker(enu, engine)

local function dress()
  local health = H.stat(st.species, 'creatureHealth')
  if health then
    local h = Actor.stats.dynamic.health(self)
    h.base, h.current = health, health
  end
end

-- The dance goes on for as long as it dances, over the way it stands and
-- turns; the whetting with it.
local function dance(on)
  if on and not anim.isPlaying(self, 'dance') and anim.hasGroup(self, 'dance') then
    I.AnimationController.playBlendedAnimation('dance', {
      startKey = 'start', stopKey = 'stop', priority = anim.PRIORITY.Weapon, loops = 1000, autoDisable = true,
    })
  elseif not on and anim.isPlaying(self, 'dance') then
    anim.cancel(self, 'dance')
  end
  if on and not core.sound.isSoundPlaying(WHET, self) then
    core.sound.playSound3d(WHET, self, { loop = true })
    whetting = true
  elseif not on and whetting then
    core.sound.stopSound3d(WHET, self)
    whetting = false
  end
end

-- Its last sound, in the place of the lament.
local function last()
  if ended or st.species ~= 'butterfly' then return end
  ended = true
  core.sound.stopSound3d(LAMENT, self)
  core.sound.playSound3d(LAST, self)
  print('DATUM_HARMLESS ended id=' .. st.id)
end

local function onUpdate(dt)
  if dt <= 0 or not st then return end
  if Actor.isDead(self) then last() return end
  local active = I.AI.getActivePackage()
  if active and active.type == 'Combat' then W.stop() end
  local player = nearby.players[1]
  local Pl = player and enu(player.position) or nil
  local cmd = H.step(def, st, { X = enu(self.position), player = Pl, startled = startled }, dt)
  startled = false
  if st.species == 'mantis' then dance(cmd.dance == true) end
  if cmd.leap then
    if cmd.leap.start then print(('DATUM_HARMLESS leap id=%s to=%.0f,%.0f'):format(st.id, cmd.leap.to[1], cmd.leap.to[2])) end
    W.leapOn(cmd.leap, H.stat(st.species, 'leapSeconds'), 'dance')
  elseif cmd.goal then
    W.walkTo(cmd.goal, cmd.speed)
  elseif cmd.face and Pl then
    W.faceTo(Pl, dt)
  else
    W.standStill()
  end
  if cmd.lament then core.sound.playSound3d(LAMENT, self) end
end

-- Registered after the built-in damage handler, so it runs first and stops it.
I.Combat.addOnHitHandler(function(attack)
  if not (attack.attacker and types.Player.objectIsInstance(attack.attacker)) then return end
  attack.successful = false
  if not st or st.species == 'mantis' then
    startled = true
    return false
  end
  local tool = attack.ammo == 'ds_pistol_round' and 'ds_pistol' or (attack.weapon and attack.weapon.recordId)
  local health = Actor.stats.dynamic.health(self)
  health.current = math.max(0, health.current - (tool and TOOL_DAMAGE[tool] or 0))
  return false
end)

return {
  engineHandlers = {
    onInit = function(data)
      def = Current.fromSave(data)
      st = H.new(def, data.id)
      dress()
      W.setSpeed(H.stat(st.species, st.species == 'mantis' and 'comeMps' or 'limpMps'))
    end,
    onUpdate = onUpdate,
    onSave = function() return { st = st, missionId = def.missionId, baseId = def.chosenBaseId, ended = ended } end,
    onLoad = function(data)
      if not data then return end
      def = Current.fromSave(data)
      st, ended = data.st, data.ended == true
      W.loaded()
    end,
    onActive = function() if st then H.put(st) end end,
  },
  eventHandlers = {
    DatumStartled = function() startled = true end,
    DatumHarmlessReset = function()
      st = H.new(def, st.id)
      dress()
      W.stop()
    end,
  },
}
