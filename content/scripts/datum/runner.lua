-- One of the lower quarter's people or soldiers (C6.8, specs/breach.md#the-people):
-- attached to their figure (tools/gen_people.py) by scripts/datum/attack.lua
-- with { id, missionId, baseId } and what they are: a `soldier`, someone who
-- only `kneel`s, or already `dead`. They run to the goal they are given by
-- their own controls (the engine's AI is off), step aside when something
-- stands in the way (and ask for a hand if that does not help), stop when a creature has hold of them, and shoot when told. Who is killed
-- is given a figure of their own with the wound on it, which falls.
-- Nothing of the Surveyor's hurts them.
local anim = require('openmw.animation')
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local V = require('scripts.datum.valley')
local Current = require('scripts.datum.current')
local def = Current.default()

local TURN_RAD_S = 7.0             -- how fast they turn, radians a second
local ARRIVED_M = 0.45
local STUCK_SECONDS, STUCK_M = 0.7, 0.5
local ASIDE_SECONDS = 0.6
local ASIDES = 4                   -- steps aside in a row before asking for a hand
local SHOT = 'ds_soldier_shot'

local me = {}
local goal, held, aiOff, dressed, face = nil, false, false, false, nil
local stuckAt, stuckT, aside, asideSide, asides = nil, 0, 0, 1, 0
local freeAt = nil                 -- where they last ran freely
local shootLeft = 0

local function enu(p) return V.toEnu({ p.x, p.y, p.z }, def) end

local function play(group, opts)
  local o = { startKey = 'start', stopKey = 'stop', priority = anim.PRIORITY.Scripted, autoDisable = true }
  for k, v in pairs(opts or {}) do o[k] = v end
  I.AnimationController.playBlendedAnimation(group, o)
end

local function turnTo(want, dt)
  local delta = (want - self.rotation:getYaw() + math.pi) % (2 * math.pi) - math.pi
  local most = TURN_RAD_S * dt
  self.controls.yawChange = util.clamp(delta, -most, most)
  return math.abs(delta)
end

local function fall()
  me.dead = true
  types.Actor.stats.dynamic.health(self).current = 0
end

local function onUpdate(dt)
  if dt <= 0 then return end
  if not aiOff then
    aiOff = true
    self:enableAI(false)
  end
  if not dressed then
    dressed = true
    if me.kneel then play('kneel', { loops = 1000000, autoDisable = false }) end
  end
  if me.dead then
    if types.Actor.stats.dynamic.health(self).current > 0 then fall() end
    return
  end
  self.controls.movement, self.controls.sideMovement, self.controls.yawChange, self.controls.run = 0, 0, 0, false
  if me.kneel then return end
  if shootLeft > 0 then shootLeft = shootLeft - dt end
  if held then
    if face then turnTo(face, dt) end
    return
  end
  local X = enu(self.position)
  local dx, dy = 0, 0
  if goal then dx, dy = goal[1] - X[1], goal[2] - X[2] end
  local d = math.sqrt(dx * dx + dy * dy)
  if not goal or d <= ARRIVED_M then
    stuckAt, stuckT = nil, 0
    if face and (me.soldier or shootLeft > 0) then turnTo(face, dt) end
    return
  end
  local off = turnTo(math.atan2(dx, dy), dt)
  if off < 1.0 then self.controls.movement = 1 end
  -- Something in the way: a step to one side, then the other.
  if aside > 0 then
    aside = aside - dt
    self.controls.sideMovement = asideSide
  else
    stuckT = stuckT + dt
    if not stuckAt or (X[1] - stuckAt[1]) ^ 2 + (X[2] - stuckAt[2]) ^ 2 > STUCK_M ^ 2 then
      stuckAt, stuckT = X, 0
    elseif stuckT > STUCK_SECONDS then
      stuckT, aside, asideSide = 0, ASIDE_SECONDS, -asideSide
      -- Going to and fro at the same place.
      if not freeAt or (X[1] - freeAt[1]) ^ 2 + (X[2] - freeAt[2]) ^ 2 > 2.25 then freeAt, asides = X, 0 end
      asides = asides + 1
      if asides > ASIDES then
        freeAt, asides = nil, 0
        core.sendGlobalEvent('DatumRunnerStuck', { object = self.object, at = X, goal = goal })
      end
    end
  end
end

I.Combat.addOnHitHandler(function(attack)
  attack.successful = false
  return false
end)

local function start(data)
  def = Current.fromSave(data)
  me = { id = data.id, soldier = data.soldier == true, kneel = data.kneel == true, dead = data.dead == true }
  goal, held, face = data.goal, data.held == true, nil
  aiOff, dressed = false, false
end

return {
  engineHandlers = {
    onInit = function(data) start(data or {}) end,
    onUpdate = onUpdate,
    onSave = function()
      return { missionId = def.missionId, baseId = def.chosenBaseId, id = me.id, soldier = me.soldier, kneel = me.kneel,
        dead = me.dead, goal = goal, held = held }
    end,
    onLoad = function(data) if data then start(data) end end,
  },
  eventHandlers = {
    DatumRunnerGoal = function(e) goal = e.goal end,
    DatumRunnerHeld = function(e)
      held = e.held == true
      if held and not me.dead then play('hit1', { priority = anim.PRIORITY.Hit }) end
    end,
    -- A soldier's shot at a point (ENU).
    DatumRunnerShoot = function(e)
      local X = enu(self.position)
      face, shootLeft = math.atan2(e.at[1] - X[1], e.at[2] - X[2]), 0.6
      play('shoot', { blendMask = anim.BLEND_MASK.LeftArm + anim.BLEND_MASK.RightArm + anim.BLEND_MASK.Torso })
      core.sound.playSound3d(SHOT, self)
    end,
  },
}
