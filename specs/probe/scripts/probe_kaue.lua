-- Test-only script (C5.8a) on Kauê's figure, spawned on the divide by
-- probe_global.lua (DatumAnt with record ds_kaue or ds_kaue_bare and script
-- scripts/probe_kaue.lua). It checks the figure's groups and drives him as
-- the duel's script will (C5.8b): with the engine's AI off, by his own
-- controls, walking forward to a point and backing away facing the player,
-- talking over a walk on the arm masks, bashing, flinching and falling.
-- Prints DATUM_KAUE_FIG markers. Never ships.
local anim = require('openmw.animation')
local self = require('openmw.self')
local types = require('openmw.types')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local ENU = require('scripts.datum.enu')
local def = require('domain.fixtures.divide_10')

local GROUPS = { 'idle', 'walkforward', 'walkback', 'runforward', 'attack1', 'hit1', 'talk', 'death1' }
local EXPECT = { walk = 'walkforward', back = 'walkback', talk = 'talk', bash = 'attack1', hit = 'hit1',
                 die = 'death1', idle = 'idle' }
local U = ENU.UNITS_PER_METRE
local tag = 'KAUE_FIG'
local mode, t, seen, goal, face = 'idle', 0, {}, nil, nil
local track, from, talkSeen = nil, nil, nil
local reported = false

local function report()
  local list = {}
  for _, g in ipairs(GROUPS) do if seen[g] then list[#list + 1] = g end end
  local ok, extra = seen[EXPECT[mode]] == true, ''
  if (mode == 'walk' or mode == 'back') and track and #track > 1 then
    -- Speed over a steady second, after the start; and which way he went
    -- relative to where he faces.
    local a, b = track[math.min(#track, 10)], track[#track]
    local dx, dy = b.p.x - a.p.x, b.p.y - a.p.y
    local mps = math.sqrt(dx * dx + dy * dy) / U / math.max(1e-6, b.t - a.t)
    local yaw = self.rotation:getYaw()
    local fwd = (dx * math.sin(yaw) + dy * math.cos(yaw)) >= 0
    extra = (' speed=%.2f target=%.2f forward=%s'):format(mps, def.duel.walkMps, tostring(fwd))
    ok = ok and math.abs(mps / def.duel.walkMps - 1) < 0.15 and fwd == (mode == 'walk')
  end
  if mode == 'talk' then
    local s = talkSeen or {}
    extra = (' arms=%s legs=%s'):format(tostring(s.arms), tostring(s.legs))
    ok = ok and s.arms == true and s.legs == true
  end
  if mode == 'die' then
    extra = (' dead=%s'):format(tostring(types.Actor.isDead(self)))
    ok = ok and types.Actor.isDead(self)
  end
  local G = anim.BONE_GROUP
  local active = {}
  for _, k in ipairs({ 'LowerBody', 'Torso', 'LeftArm', 'RightArm' }) do
    active[#active + 1] = k .. ':' .. tostring(anim.getActiveGroup(self, G[k]))
  end
  print(('DATUM_%s mode=%s ok=%s record=%s groups=%s%s active=%s'):format(tag, mode, tostring(ok), self.recordId,
    table.concat(list, ','), extra, table.concat(active, ',')))
end

local function onActive()
  if reported then return end
  reported = true
  local has = 0
  for _, g in ipairs(GROUPS) do if anim.hasGroup(self, g) then has = has + 1 end end
  local hitKey = anim.getTextKeyTime(self, 'attack1: hit')
  local walk = types.Actor.getWalkSpeed(self) / U
  print(('DATUM_%s ready ok=%s record=%s groups=%d/%d hitKey=%s bip01=%s walk=%.2f target=%.2f m/s'):format(
    tag, tostring(has == #GROUPS and hitKey ~= nil and math.abs(walk / def.duel.walkMps - 1) < 0.05), self.recordId,
    has, #GROUPS, tostring(hitKey), tostring(anim.hasBone(self, 'Bip01')), walk, def.duel.walkMps))
end

-- Turns him towards a point (engine vector) by his controls.
local function turnTo(p)
  local d = p - self.position
  local want = math.atan2(d.x, d.y)
  local delta = (want - self.rotation:getYaw() + math.pi) % (2 * math.pi) - math.pi
  self.controls.yawChange = util.clamp(delta, -0.12, 0.12)
  return math.abs(delta)
end

local function onUpdate(dt)
  if dt <= 0 then return end
  t = t + dt
  self.controls.movement, self.controls.yawChange = 0, 0
  if mode == 'walk' and goal then
    local off = turnTo(goal)
    if (goal - self.position):length() > 0.6 * U then self.controls.movement = off < 0.6 and 1 or 0 end
  elseif (mode == 'back' or mode == 'talk') and face then
    turnTo(face.position)
    self.controls.movement = mode == 'back' and -1 or 1
  end
  if self.controls.movement ~= 0 and types.Actor.getCurrentSpeed(self) > 0 then
    track = track or {}
    track[#track + 1] = { t = t, p = self.position }
  end
  for _, g in ipairs(GROUPS) do
    if anim.isPlaying(self, g) then seen[g] = true end
  end
  if mode == 'talk' and anim.isPlaying(self, 'talk') then
    local G = anim.BONE_GROUP
    talkSeen = talkSeen or {}
    talkSeen.arms = talkSeen.arms or (anim.getActiveGroup(self, G.LeftArm) == 'talk'
      and anim.getActiveGroup(self, G.RightArm) == 'talk')
    talkSeen.legs = talkSeen.legs or anim.getActiveGroup(self, G.LowerBody) == 'walkforward'
  end
end

local function play(group, opts)
  local o = { startKey = 'start', stopKey = 'stop', priority = anim.PRIORITY.Scripted, autoDisable = true }
  for k, v in pairs(opts or {}) do o[k] = v end
  I.AnimationController.playBlendedAnimation(group, o)
end

local function command(e)
  if e.cmd == 'report' then report() return end
  mode, seen, track, talkSeen = e.cmd, {}, nil, nil
  self:enableAI(false)
  face = e.target
  if e.cmd == 'walk' then
    goal = util.vector3(e.x, e.y, e.z)
  elseif e.cmd == 'talk' then
    play('talk', { blendMask = anim.BLEND_MASK.LeftArm + anim.BLEND_MASK.RightArm, speed = e.speed or 1 })
  elseif e.cmd == 'bash' then
    play('attack1', { speed = e.speed or 1 })
  elseif e.cmd == 'hit' then
    play('hit1', { priority = anim.PRIORITY.Hit, speed = e.speed or 1 })
  elseif e.cmd == 'die' then
    types.Actor.stats.dynamic.health(self).current = 0
  end
end

return {
  engineHandlers = { onActive = onActive, onUpdate = onUpdate },
  eventHandlers = { DatumAntCmd = command },
}
