-- Test-only creature script (M0a.2e), attached by probe_global.lua to a
-- spawned mutant ant. Reports which animation groups play in each phase and
-- how fast it walks. Prints DATUM_ANT markers. Never ships.
-- C2.4: attached to the crooked-winged mutant with { tag = 'WINGED' }, it
-- prints DATUM_WINGED markers, checks the rattle group too, and plays the
-- rattle while the creature walks: on the wings alone, with its sound.
local anim = require('openmw.animation')
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local util = require('openmw.util')
local vfs = require('openmw.vfs')
local I = require('openmw.interfaces')
local ENU = require('scripts.datum.enu')
local def = require('domain.fixtures.relay_01')

local GROUPS = { 'idle', 'walkforward', 'walkback', 'runforward', 'attack1', 'hit1', 'death1' }
local TAG = 'ANT'
local RATTLE = 'ds_wing_rattle'
local rattle = nil   -- the rattle played during a walk: what was seen while it played
local EXPECT = { idle = 'idle', walk = 'walkforward', attack = 'attack1', die = 'death1' }
local mode, t, modeStart, seen = 'idle', 0, 0, {}
local walk, notify, reported = nil, nil, false

local function u(p) return { p.x, p.y, p.z } end

local function report()
  if mode == 'rattle' then
    local r = rattle or {}
    -- The probes run the engine without sound (--no-sound): the sound
    -- record and its file are checked, and that playing it raised no error.
    local rec = core.sound.records[RATTLE]
    local file = rec and rec.fileName or 'none'
    local sound = r.sound == true and rec ~= nil and vfs.fileExists(file) and rec.minRange == 10 and rec.maxRange == 60
    local ok = r.played == true and r.walking == true and r.wings == true and r.legs == true and r.moved == true
      and sound
    print(('DATUM_%s mode=rattle ok=%s played=%s walking=%s wings=%s legs=%s moved=%.2f m sound=%s file=%s range=%s,%s')
      :format(TAG, tostring(ok), tostring(r.played), tostring(r.walking), tostring(r.wings), tostring(r.legs),
        (r.distance or 0) / ENU.UNITS_PER_METRE, tostring(sound), file, tostring(rec and rec.minRange),
        tostring(rec and rec.maxRange)))
    return
  end
  local list = {}
  for _, g in ipairs(GROUPS) do if seen[g] then list[#list + 1] = g end end
  local extra, ok = '', seen[EXPECT[mode]] == true
  if mode == 'walk' and walk and #walk > 1 then
    -- Displacement over one second of steady walking: after the turn and the
    -- start, before slowing down at the destination.
    local first, last = nil, walk[#walk]
    for i = 1, #walk do
      if not first and walk[i].t - walk[1].t >= 1.5 then first = walk[i] end
      if first and walk[i].t - first.t <= 1.0 then last = walk[i] end
    end
    first = first or walk[1]
    local d = math.sqrt((last.p[1] - first.p[1]) ^ 2 + (last.p[2] - first.p[2]) ^ 2) / ENU.UNITS_PER_METRE
    local mps = d / math.max(1e-6, last.t - first.t)
    local target = def.encounter.creatureCommon.patrolMps
    extra = (' speed=%.2f engine=%.2f target=%.2f m/s over %.2f s'):format(mps,
      walk.engine / ENU.UNITS_PER_METRE, target, last.t - first.t)
    ok = ok and math.abs(mps / target - 1) < 0.1 and math.abs(walk.engine / ENU.UNITS_PER_METRE / target - 1) < 0.05
  end
  if mode == 'die' then
    extra = (' health=%.1f dead=%s'):format(types.Actor.stats.dynamic.health(self).current,
      tostring(types.Actor.isDead(self)))
    ok = ok and types.Actor.isDead(self)
  end
  print(('DATUM_%s mode=%s ok=%s groups=%s%s'):format(TAG, mode, tostring(ok), table.concat(list, ','), extra))
end

local function onActive()
  if reported then return end
  reported = true
  local has = 0
  for _, g in ipairs(GROUPS) do if anim.hasGroup(self, g) then has = has + 1 end end
  local hitKey = anim.getTextKeyTime(self, 'attack1: hit')
  print(('DATUM_' .. TAG .. ' ready ok=%s groups=%d/%d hitKey=%s bip01=%s health=%.0f speedAttr=%.0f walk=%.2f run=%.2f m/s'):format(
    tostring(has == #GROUPS and hitKey ~= nil), has, #GROUPS, tostring(hitKey),
    tostring(anim.hasBone(self, 'Bip01')), types.Actor.stats.dynamic.health(self).current,
    types.Actor.stats.attributes.speed(self).modified,
    types.Actor.getWalkSpeed(self) / ENU.UNITS_PER_METRE, types.Actor.getRunSpeed(self) / ENU.UNITS_PER_METRE))
end

local function onUpdate(dt)
  if dt <= 0 then return end
  t = t + dt
  if rattle and rattle.from then
    -- While the rattle plays: the walk goes on under it.
    if anim.isPlaying(self, 'rattle') then
      -- The masks: the arms (here the wings) take the rattle, the legs walk.
      local G = anim.BONE_GROUP
      if anim.getActiveGroup(self, G.LeftArm) == 'rattle' and anim.getActiveGroup(self, G.RightArm) == 'rattle' then
        rattle.wings = true
      end
      rattle.legs = rattle.legs or anim.getActiveGroup(self, G.LowerBody) == 'walkforward'
      rattle.played = true
      rattle.walking = rattle.walking or anim.isPlaying(self, 'walkforward')
      local p = self.position
      rattle.distance = math.sqrt((p.x - rattle.from.x) ^ 2 + (p.y - rattle.from.y) ^ 2)
      rattle.moved = rattle.distance > 0.5 * ENU.UNITS_PER_METRE
    end
  end
  for _, g in ipairs(GROUPS) do
    if anim.isPlaying(self, g) then
      if not seen[g] and notify then notify:sendEvent('DatumAntState', { group = g }) end
      seen[g] = true
    end
  end
  if mode == 'walk' and walk then
    local v = types.Actor.getCurrentSpeed(self)
    if v > 0 then
      walk[#walk + 1] = { t = t, p = u(self.position) }
      walk.engine = math.max(walk.engine, v)
    end
  end
end

local function command(e)
  if e.cmd == 'report' then report() return end
  if e.cmd == 'rattle' then
    -- Over the walk already under way, as scripts/datum/creature.lua plays it.
    mode, rattle = 'rattle', { from = self.position }
    rattle.sound = pcall(core.sound.playSound3d, RATTLE, self)
    I.AnimationController.playBlendedAnimation('rattle', { startKey = 'start', stopKey = 'stop',
      priority = anim.PRIORITY.Scripted, blendMask = anim.BLEND_MASK.LeftArm + anim.BLEND_MASK.RightArm,
      autoDisable = true, speed = e.speed or 1 })
    return
  end
  mode, modeStart, seen = e.cmd, t, {}
  notify = e.target
  I.AI.removePackages()
  if e.cmd == 'walk' then
    walk = { engine = 0 }
    I.AI.startPackage({ type = 'Travel', destPosition = util.vector3(e.x, e.y, e.z) })
  elseif e.cmd == 'attack' then
    I.AI.startPackage({ type = 'Combat', target = e.target })
  elseif e.cmd == 'die' then
    types.Actor.stats.dynamic.health(self).current = 0
  end
end

return {
  engineHandlers = {
    onInit = function(data)
      if data and data.tag then
        TAG = data.tag
        GROUPS[#GROUPS + 1] = 'rattle'
      end
    end,
    onActive = onActive, onUpdate = onUpdate,
  },
  eventHandlers = { DatumAntCmd = command },
}
