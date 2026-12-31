-- How a creature is moved (creature.lua and bystander.lua, each with its own):
-- walks by the engine's AI Travel packages, turns and leaps by its own
-- controls with that AI off. enu and engine turn a position into the
-- mission's metres and back.
local anim = require('openmw.animation')
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local ENU = require('scripts.datum.enu')

local U = ENU.UNITS_PER_METRE
local REPATH_M = 1.0        -- re-issue a walk when its goal moved this far
local REPATH_ENDED_M = 0.1  -- and this far when the walk has ended
local MAX_LEG_M = 60.0      -- the farthest a single Travel package is sent
local TURN_RAD_S = 6.0
local BODY = anim.BLEND_MASK.Torso + anim.BLEND_MASK.LeftArm + anim.BLEND_MASK.RightArm

return function(enu, engine)
  local W = {}
  local issued = nil        -- the goal of the active Travel package (ENU)
  local turning = false     -- the engine's AI is off while it turns or leaps

  function W.setSpeed(mps)
    local lo, hi = core.getGMST('fMinWalkSpeedCreature'), core.getGMST('fMaxWalkSpeedCreature')
    local want = (mps * U - lo) / (hi - lo) * 100
    -- The base value, written only when it changes: rewriting the modifier
    -- every frame drifted it (M0b.1 finding).
    local speed = types.Actor.stats.attributes.speed(self)
    if math.abs(speed.base - want) > 0.01 then speed.base = want end
  end

  -- The engine's AI turns an actor only where it walks: one that waits turns
  -- to the player by its own controls, the AI off.
  local function aiOn()
    if not turning then return end
    turning = false
    self.controls.yawChange, self.controls.movement = 0, 0
    self:enableAI(true)
  end

  local function aiOff()
    if issued then W.standStill() end
    if turning then return end
    turning = true
    self:enableAI(false)
  end

  function W.walkTo(goal, mps)
    aiOn()
    W.setSpeed(mps)
    -- The engine's Travel does not move an actor towards a destination more
    -- than 7168 units (about 102 m) away: a Hard ant led off far from its
    -- patrol stood still for good. Walk at most MAX_LEG_M of the way at once.
    local X = enu(self.position)
    local dx, dy = goal[1] - X[1], goal[2] - X[2]
    local d = math.sqrt(dx * dx + dy * dy)
    if d > MAX_LEG_M then
      local k = MAX_LEG_M / d
      goal = { X[1] + dx * k, X[2] + dy * k, (X[3] or 0) + ((goal[3] or 0) - (X[3] or 0)) * k }
    end
    if issued then
      -- A walk the engine has ended, up to 0.6 m short of its goal, is ordered
      -- anew as soon as the goal moves.
      local active = I.AI.getActivePackage()
      local moved = math.abs(issued[1] - goal[1]) + math.abs(issued[2] - goal[2])
      if moved < (active and active.type == 'Travel' and REPATH_M or REPATH_ENDED_M) then return end
    end
    issued = goal
    I.AI.startPackage({ type = 'Travel', destPosition = engine(goal) })
  end

  function W.standStill()
    aiOn()
    if issued then
      I.AI.removePackages()
      issued = nil
    end
  end

  -- The engine's AI has nothing left of what it was told.
  function W.stop()
    issued = nil
    I.AI.removePackages()
  end

  -- After a load: it may have been saved with the AI off, and the next step
  -- turns it on.
  function W.loaded() turning = true end

  -- back: m/s at which it steps back from what it faces (C.ROOM_M), or nil.
  function W.faceTo(at, dt, back)
    aiOff()
    local X = enu(self.position)
    local delta = util.normalizeAngle(math.atan2(at[1] - X[1], at[2] - X[2]) - self.rotation:getYaw())
    if back then W.setSpeed(back) end
    self.controls.movement, self.controls.run = back and math.abs(delta) < 0.5 and -1 or 0, false
    self.controls.yawChange = util.clamp(delta, -TURN_RAD_S * dt, TURN_RAD_S * dt)
  end

  -- One frame of a leap ({ to, speed, start }), `seconds` long: straight at
  -- where it comes down. While anything plays at scripted priority the engine
  -- stands an actor still: `ends`, the group it gathered itself or danced
  -- with, stops here, and the leap plays below that, on the body alone, over
  -- the walk whose motion carries it.
  function W.leapOn(leap, seconds, ends)
    aiOff()
    if leap.start then anim.cancel(self, ends) end
    if leap.start and anim.hasGroup(self, 'leap') then
      I.AnimationController.playBlendedAnimation('leap', {
        startKey = 'start', stopKey = 'stop', priority = anim.PRIORITY.Hit, blendMask = BODY, autoDisable = true,
        speed = (anim.getTextKeyTime(self, 'leap: stop') - anim.getTextKeyTime(self, 'leap: start')) / seconds,
      })
    end
    W.setSpeed(leap.speed)
    local X = enu(self.position)
    local dx, dy = leap.to[1] - X[1], leap.to[2] - X[2]
    self.controls.movement = 1
    self.controls.yawChange = dx * dx + dy * dy > 0.1
      and util.normalizeAngle(math.atan2(dx, dy) - self.rotation:getYaw()) or 0
  end

  return W
end
