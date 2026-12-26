-- A person in the field (C6.5): attached to their figure (tools/gen_people.py)
-- by the script that places them, with { missionId, baseId, noticeM }. They
-- stand where they were put, turn towards the Surveyor within noticeM, and
-- gesture as they speak (DatumPersonGesture). Nothing hurts them: the
-- engine's AI is off, and a hit on them has no effect.
local anim = require('openmw.animation')
local nearby = require('openmw.nearby')
local self = require('openmw.self')
local types = require('openmw.types')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local V = require('scripts.datum.valley')
local Current = require('scripts.datum.current')
local def = Current.default()

local TURN_RAD = 0.05       -- the most they turn in a frame
local SETTLED_RAD = 0.12    -- facing this near to the Surveyor, they stop turning
local noticeM = 15
local aiOff, turning = false, false

local function enu(p) return V.toEnu({ p.x, p.y, p.z }, def) end

local function onUpdate(dt)
  if dt <= 0 then return end
  if not aiOff then
    aiOff = true
    self:enableAI(false)
  end
  self.controls.movement, self.controls.yawChange = 0, 0
  local player = nearby.players[1]
  if not player then return end
  local X, P = enu(self.position), enu(player.position)
  local de, dn = P[1] - X[1], P[2] - X[2]
  if math.sqrt(de * de + dn * dn) > noticeM then turning = false return end
  local delta = (math.atan2(de, dn) - self.rotation:getYaw() + math.pi) % (2 * math.pi) - math.pi
  if math.abs(delta) > 4 * SETTLED_RAD then turning = true end
  if math.abs(delta) < SETTLED_RAD then turning = false end
  if turning then self.controls.yawChange = util.clamp(delta, -TURN_RAD, TURN_RAD) end
end

I.Combat.addOnHitHandler(function(attack)
  attack.successful = false
  return false
end)

local function start(data)
  def = Current.fromSave(data)
  noticeM = data.noticeM or noticeM
  aiOff, turning = false, false
end

return {
  engineHandlers = {
    onInit = function(data) start(data or {}) end,
    onUpdate = onUpdate,
    onSave = function() return { missionId = def.missionId, baseId = def.chosenBaseId, noticeM = noticeM } end,
    onLoad = function(data) if data then start(data) end end,
  },
  eventHandlers = {
    DatumPersonGesture = function(e)
      I.AnimationController.playBlendedAnimation(e.kind, { startKey = 'start', stopKey = 'stop',
        priority = anim.PRIORITY.Scripted, autoDisable = true,
        blendMask = anim.BLEND_MASK.LeftArm + anim.BLEND_MASK.RightArm })
    end,
  },
}
