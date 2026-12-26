-- Engine adapter for Kauê (C5.8b, specs/divide.md#kauê-and-the-duel):
-- attached by scripts/datum/divide.lua to his figure (tools/gen_kaue_figure.py)
-- with { missionId, baseId, level, broken }. Each frame he runs his own
-- conduct (domain/duel.lua Du.step), as a creature runs domain/creature.lua,
-- and carries it out with his own controls: the engine's AI is off, so he
-- never fights on his own and never shoots (C5.8a: his figure walks, backs
-- away and turns by them at the duel's walk speed).
--
-- - A goal along the line to the Surveyor, or away from it, he walks to
--   facing them: forward when closing, backwards when stepping back to his
--   hold or, once his shield is broken, backing away. Any other goal (his
--   way up the valley track) he turns to and walks to.
-- - A charge (C6.9): he sinks behind the shield (crouch), runs straight at
--   where the Surveyor stood (runforward, at the duel's charge speed) and
--   lands on them with its damage and a knockdown, or stumbles past them. A
--   dodge under way (DatumSurveyorDodge) lets him by. While the jam bursts
--   into the pack (DatumKaueBurst) he runs round them.
-- - A bash: the attack group over the level's windup, and on its last step
--   the bash's damage to the Surveyor as a creature's hit, if Du.step says it
--   landed (a dodge out of reach escapes it).
-- - The Surveyor's hits never take his engine health: each one is reported
--   to the mission (DatumKaueHit, with the tool), which counts the shield's
--   strikes and his wounds; with the shield broken, he flinches.
-- - His lines (DatumKaueSpoke): the talk group on his arms while his legs
--   go on. His fall (DatumKaueDown): the fallen group, which ends breathing on
--   the ground for as long as his story takes; the engine never has him dead.
-- - Whether his cell is loaded (DatumKaueActive) goes to divide.lua, which
--   walks him on his way up while it is not.
local anim = require('openmw.animation')
local core = require('openmw.core')
local nearby = require('openmw.nearby')
local self = require('openmw.self')
local types = require('openmw.types')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local Du = require('domain.duel')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local Current = require('scripts.datum.current')
local def = Current.default()

local Actor = types.Actor
local TURN_RAD_S = 7.2      -- the most he turns in a second, at any frame rate
local turnMax = 0           -- and in this frame
local FACING_RAD = math.rad(40)   -- a goal this near the line to the Surveyor (or away) keeps him facing them
local WALK_OFF_RAD = 0.6    -- he walks forward to a goal once turned this near to it

local level, broken, down, ks = nil, false, false, nil
local lying = false         -- the fallen group plays since the script started or loaded
local dodging = false       -- the Surveyor is in a dodge
local aiOff = false         -- the engine's AI was turned off since the script started or loaded
local activeSent = false    -- the first frame since it started or loaded told divide.lua he is active

local function enu(p) return V.toEnu({ p.x, p.y, p.z }, def) end

-- The yaw change that turns him towards a bearing (radians, east of north).
local function turnTo(want)
  local delta = (want - self.rotation:getYaw() + math.pi) % (2 * math.pi) - math.pi
  self.controls.yawChange = util.clamp(delta, -turnMax, turnMax)
  return math.abs(delta)
end
local function bearing(from, to) return math.atan2(to[1] - from[1], to[2] - from[2]) end

local function play(group, opts)
  local o = { startKey = 'start', stopKey = 'stop', priority = anim.PRIORITY.Scripted, autoDisable = true }
  for k, v in pairs(opts or {}) do o[k] = v end
  I.AnimationController.playBlendedAnimation(group, o)
end

-- The bash over the level's windup: the group's hit key lands as Du.step's strike does.
local function bash()
  local start = anim.getTextKeyTime(self, 'attack1: start') or 0
  local hit = anim.getTextKeyTime(self, 'attack1: hit')
  local windup = Du.level(def, level).windupSeconds
  play('attack1', { speed = hit and (hit - start) / windup or 1 })
  core.sendGlobalEvent('DatumKaueWindup', { seconds = windup })
end

-- His speed, m/s, as the engine's Speed attribute gives it to a creature,
-- walking or running (scripts/datum/creature.lua).
-- The engine times his run by the walk group's pace (duel.walkMps), while the
-- run group carries him at the charge's (tools/gen_kaue_figure.py).
local function setSpeed(mps, run)
  if run then mps = mps * def.duel.walkMps / def.duel.charge.mps end
  local lo, hi = core.getGMST('fMinWalkSpeedCreature'), core.getGMST('fMaxWalkSpeedCreature')
  local want = (mps * ENU.UNITS_PER_METRE - lo) / (hi - lo) * 100
  local speed = Actor.stats.attributes.speed(self)
  if math.abs(speed.base - want) > 0.01 then speed.base = want end
end

-- On the ground: he falls once, then breathes. After a load he lies already.
local function lie(fresh)
  lying = true
  I.AnimationController.playBlendedAnimation('fallen', { startKey = fresh and 'start' or 'loop start', stopKey = 'stop',
    priority = anim.PRIORITY.Scripted, autoDisable = false, loops = 1000000 })
  core.sendGlobalEvent('DatumKaueLies', { object = self.object })
end

local function strike(player, damage, knock)
  player:sendEvent('Hit', {
    attacker = self.object, successful = true, strength = 1,
    sourceType = I.Combat.ATTACK_SOURCE_TYPES.Melee, type = I.Combat.ATTACK_TYPES.Thrust,
    damage = { health = damage }, knockSeconds = knock,
  })
  core.sendGlobalEvent(knock and 'DatumKaueCharge' or 'DatumKaueBash', { stage = 'hit', damage = damage })
end

local function onUpdate(dt)
  if dt <= 0 or not ks then return end
  if not aiOff then
    aiOff = true
    self:enableAI(false)
  end
  if not activeSent then
    activeSent = true
    core.sendGlobalEvent('DatumKaueActive', { object = self.object, active = true })
  end
  self.controls.movement, self.controls.yawChange, self.controls.run = 0, 0, false
  turnMax = TURN_RAD_S * dt
  if down then
    if not lying then lie(false) end
    return
  end
  local player = nearby.players[1]
  local X = enu(self.position)
  local P = player and enu(player.position) or nil
  local cmd = Du.step(def, level, ks, { X = X, player = P, dodging = dodging, broken = broken, down = down }, dt)
  if cmd.windup then bash() end
  if cmd.crouch then
    play('crouch', { autoDisable = false })
    core.sendGlobalEvent('DatumKaueCharge', { stage = 'crouch' })
  elseif cmd.charge then
    anim.cancel(self, 'crouch')
    core.sendGlobalEvent('DatumKaueCharge', { stage = 'charge' })
  elseif cmd.stumble then
    play('stumble')
    core.sendGlobalEvent('DatumKaueCharge', { stage = 'stumble' })
  end
  setSpeed(cmd.speed, cmd.run)
  self.controls.run = cmd.run == true
  if cmd.face then
    local off = turnTo(bearing(X, cmd.face))
    self.controls.movement = cmd.goal and off < WALK_OFF_RAD and 1 or 0
  elseif cmd.goal then
    local toGoal = bearing(X, cmd.goal)
    local toPlayer = P and bearing(X, P)
    local off = toPlayer and math.abs((toGoal - toPlayer + math.pi) % (2 * math.pi) - math.pi)
    if off and off <= FACING_RAD then
      turnTo(toPlayer)
      self.controls.movement = 1
    elseif off and off >= math.pi - FACING_RAD then
      turnTo(toPlayer)
      self.controls.movement = -1
    else
      self.controls.movement = turnTo(toGoal) < WALK_OFF_RAD and 1 or 0
    end
  elseif P then
    turnTo(bearing(X, P))
  end
  if cmd.strike and player then strike(player, cmd.damage, cmd.knock) end
end

-- The Surveyor's tools on him, as a creature's hit handler names them: the
-- pistol by its round, the facão by the weapon.
I.Combat.addOnHitHandler(function(attack)
  local a = attack.attacker
  if not (a and types.Player.objectIsInstance(a)) then return end
  attack.successful = false
  if down then return false end
  local tool = attack.ammo == 'ds_pistol_round' and 'pistol'
    or (attack.weapon and attack.weapon.recordId == 'ds_facao' and 'facao') or nil
  if not tool then return false end
  if broken then play('hit1', { priority = anim.PRIORITY.Hit }) end
  core.sendGlobalEvent('DatumKaueHit', { object = self.object, tool = tool })
  return false
end)

local function start(data)
  def = Current.fromSave(data)
  level = data.level or def.encounter.defaultDifficulty
  broken, down = data.broken == true, data.down == true
  ks = data.ks or Du.newKaue(def)
  aiOff, activeSent, lying, dodging = false, false, false, false
end

return {
  engineHandlers = {
    onInit = function(data) start(data or {}) end,
    onUpdate = onUpdate,
    onActive = function() activeSent = false end,
    onInactive = function()
      activeSent = false
      core.sendGlobalEvent('DatumKaueActive', { object = self.object, active = false })
    end,
    onSave = function()
      return { missionId = def.missionId, baseId = def.chosenBaseId, level = level, broken = broken, down = down, ks = ks }
    end,
    onLoad = function(data) if data then start(data) end end,
  },
  eventHandlers = {
    DatumLevel = function(e) level = e.level end,
    DatumKaueSpoke = function()
      -- Not while he sinks, runs or stumbles.
      if down or ks.phase == 'crouch' or ks.phase == 'charge' or ks.phase == 'stumble' then return end
      play('talk', { blendMask = anim.BLEND_MASK.LeftArm + anim.BLEND_MASK.RightArm })
    end,
    DatumKaueDown = function()
      if down then return end
      down = true
      lie(true)
    end,
    DatumKaueBurst = function(e)
      if ks and not (broken or down) then
        anim.cancel(self, 'crouch')
        anim.cancel(self, 'stumble')
        Du.burstKaue(ks, e.seconds)
      end
    end,
    DatumSurveyorDodge = function(e) dodging = e.on end,
    -- The Surveyor's script answers his charge: they had just dodged.
    DatumSurveyorSlipped = function()
      if not ks or broken or down then return end
      Du.slipped(ks)
      play('stumble')
      core.sendGlobalEvent('DatumKaueCharge', { stage = 'stumble' })
    end,
  },
}
