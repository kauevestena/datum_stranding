-- Engine adapter for one creature (M0b.1): a mutant ant, or (C2.4) a
-- crooked-winged mutant, which also rattles its wings (C.cue). Attached at runtime by
-- encounter.lua with { patrolId, level, node, missionId } (C1.3b: the
-- mission whose patrol it walks, kept in its save). It senses (positions, line of
-- sight, damage), asks the pure domain (domain/creature.lua) what to do and
-- carries the answer out: walks with AI Travel packages, raises its Speed
-- while it pursues, plays the attack and sends the Hit.
--
-- C6.8: a creature of the attack comes with { raiderId, species } instead of
-- a patrol (C.newRaider): it goes for the person scripts/datum/attack.lua
-- names (DatumRaidTarget), or the Surveyor when it names none, and no refuge
-- stops it: the hall's lamps are out. Its id stands where a patrol's would in
-- the events it sends.
--
-- C7.1c: in a pack the encounter names the first ant (DatumPackLead), and
-- tells it that another sees the Surveyor or strikes at them (DatumPackCall) and when its turn to
-- strike has come (DatumPackTurn), once it is within reach (DatumPackReady).
-- It strikes from its own side of the Surveyor (C.packSide), facing them.
--
-- C7.3: the cricket leaps as the Surveyor dodges (scripts/datum/player.lua):
-- by its own controls, the engine's AI off, it runs straight at the point the
-- domain names (cmd.leap) while its `leap` animation carries the body through
-- the air. A bee's sting that lands is its death: the Surveyor's script, which
-- alone knows whether they were hurt, answers DatumStung. Each kind that is
-- heard has its voice (C.voice): a chirp at a time, or a hum that goes on.
--
-- C7.4: the termite is sent every step it can feel (encounter.lua) and goes
-- by those alone. Now and then it stops and knocks its head on the ground:
-- the `knock` group plays at scripted priority, which stands it still.
--
-- The engine runs creatures at their walk speed whether they walk or run
-- (M0a.2e), so the Speed attribute sets each mode's speed:
-- walk = fMinWalkSpeedCreature + Speed / 100 * (fMax - fMin), in units/s.
local anim = require('openmw.animation')
local core = require('openmw.core')
local nearby = require('openmw.nearby')
local self = require('openmw.self')
local types = require('openmw.types')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local ENU = require('scripts.datum.enu')
local At = require('domain.attack')
local C = require('domain.creature')
local M = require('domain.mission')
local P = require('domain.perils')
local V = require('scripts.datum.valley')
local Current = require('scripts.datum.current')
local def = Current.default()

local Actor = types.Actor
local U = ENU.UNITS_PER_METRE
local EYE_M = 0.6           -- the ant's eye height
local PLAYER_EYE_M = 1.6
local SIGHT_PERIOD = 0.1    -- seconds between line-of-sight rays
local REPATH_M = 1.0        -- re-issue a walk when its goal moved this far
local REPATH_ENDED_M = 0.1  -- and this far when the walk has ended
local MAX_LEG_M = 60.0      -- the farthest a single Travel package is sent (see walkTo)

local st, level, patrolId = nil, nil, nil
local hurt = false
local heard = nil           -- a noise to consider on the next step (ENU)
local sightClock, clear = 0, false
local issued = nil          -- the goal of the active Travel package (ENU)
local retreatHidden = nil   -- whether the chosen retreat node was hidden from the player
local reportPending = false -- report the mode once after a load or a spawn
local goneSent = false      -- a dismissed ant told the director it is out of sight
local raiderId = nil        -- C6.8: a creature of the attack's id
local species = nil         -- its kind (specs/bestiary.md)
local target = nil          -- whom it goes for (ENU), or nil for the Surveyor
local busy, slowed = false, nil   -- on someone; the beacon is lit: its speed's share
local rules = nil           -- the definition as it sees it (domain/attack.lua darkDef)
local lead, leads = nil, false   -- the first of its pack, and whether it patrols
local before = {}                -- its pack's ants before it in order
local turning = false            -- the engine's AI is off while it turns to the player
local called, turn = false, false   -- told by its pack since the last step
local ready = false              -- what it last said of being within reach

local function enu(p) return V.toEnu({ p.x, p.y, p.z }, def) end
local function engine(x) local p = V.toEngine(x, def) return util.vector3(p[1], p[2], p[3]) end

local RAY = nearby.COLLISION_TYPE.World + nearby.COLLISION_TYPE.HeightMap + nearby.COLLISION_TYPE.Door

-- True when nothing solid lies between a and b (engine vectors).
local function lineClear(a, b)
  local r = nearby.castRay(a, b, { collisionType = RAY, ignore = self })
  return not r.hit
end

local function setSpeed(mps)
  local lo, hi = core.getGMST('fMinWalkSpeedCreature'), core.getGMST('fMaxWalkSpeedCreature')
  local want = (mps * U - lo) / (hi - lo) * 100
  -- The base value, written only when it changes: rewriting the modifier
  -- every frame drifted it (M0b.1 finding).
  local speed = Actor.stats.attributes.speed(self)
  if math.abs(speed.base - want) > 0.01 then speed.base = want end
end

local function stat(key) return P.stat(def, level, species, key) end

local function applyLevel(newLevel)
  level = newLevel
  local health = Actor.stats.dynamic.health(self)
  local fraction = health.base > 0 and health.current / health.base or 1
  health.base = stat('creatureHealth')
  health.current = health.base * fraction
end

local function report(call)
  core.sendGlobalEvent('DatumCreatureMode', { id = patrolId, mode = st.mode, object = self.object, call = call == true,
    node = st.mode == 'retreat' and st.retreat or nil, hidden = st.mode == 'retreat' and tostring(retreatHidden) or nil })
end

-- The engine's AI turns an actor only where it walks: an ant of a pack that
-- waits for its turn turns to the player by its own controls, the AI off.
local TURN_RAD_S = 6.0
local function aiOn()
  if not turning then return end
  turning = false
  self.controls.yawChange, self.controls.movement = 0, 0
  self:enableAI(true)
end

local function walkTo(goal, mps)
  aiOn()
  setSpeed(mps)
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

local function standStill()
  aiOn()
  if issued then
    I.AI.removePackages()
    issued = nil
  end
end

-- back: m/s at which it steps back from what it faces (C.ROOM_M), or nil.
local function faceTo(at, dt, back)
  if issued then standStill() end
  if not turning then
    turning = true
    self:enableAI(false)
  end
  local X = enu(self.position)
  local delta = util.normalizeAngle(math.atan2(at[1] - X[1], at[2] - X[2]) - self.rotation:getYaw())
  if back then setSpeed(back) end
  self.controls.movement, self.controls.run = back and math.abs(delta) < 0.5 and -1 or 0, false
  self.controls.yawChange = util.clamp(delta, -TURN_RAD_S * dt, TURN_RAD_S * dt)
end

local BODY = anim.BLEND_MASK.Torso + anim.BLEND_MASK.LeftArm + anim.BLEND_MASK.RightArm

-- One frame of a leap (cmd.leap): straight at where it comes down.
local function leapOn(leap)
  if issued then standStill() end
  if not turning then
    turning = true
    self:enableAI(false)
  end
  -- While anything plays at scripted priority the engine stands an actor
  -- still: the gathering ends here, and the leap plays below that, on the body
  -- alone, over the walk whose motion carries it.
  if leap.start then anim.cancel(self, 'attack1') end
  if leap.start and anim.hasGroup(self, 'leap') then
    I.AnimationController.playBlendedAnimation('leap', {
      startKey = 'start', stopKey = 'stop', priority = anim.PRIORITY.Hit, blendMask = BODY, autoDisable = true,
      speed = (anim.getTextKeyTime(self, 'leap: stop') - anim.getTextKeyTime(self, 'leap: start')) / stat('leapSeconds'),
    })
  end
  setSpeed(leap.speed)
  local X = enu(self.position)
  local dx, dy = leap.to[1] - X[1], leap.to[2] - X[2]
  self.controls.movement = 1
  self.controls.yawChange = dx * dx + dy * dy > 0.1
    and util.normalizeAngle(math.atan2(dx, dy) - self.rotation:getYaw()) or 0
end

-- The definition its rules run on: no refuge for a creature of the attack.
local function lawOf()
  if not raiderId then return def end
  rules = rules or At.darkDef(def)
  return rules
end

local function attack(seconds)
  standStill()
  local start = anim.getTextKeyTime(self, 'attack1: start') or 0
  local hit = anim.getTextKeyTime(self, 'attack1: hit')
  local windup = seconds or stat('windupSeconds')
  local speed = hit and (hit - start) / windup or 1
  I.AnimationController.playBlendedAnimation('attack1', {
    startKey = 'start', stopKey = 'stop', priority = anim.PRIORITY.Scripted, speed = speed, autoDisable = true,
  })
end

-- C2.4: the threat cue (C.cue). The crooked-winged mutant's rattle: its
-- sound record (tools/gen_audio.py, heard to 43 m) on the creature, and on
-- sighting the `rattle` group on the wings alone (the arm blend masks: the
-- wings hang from the clavicle bones), so it keeps walking or running. In a
-- wind-up the attack's own animation rattles them. C7.4: the termite answers
-- a step with a roll of knocks, the cockroach hisses.
local CUE_SOUND = { RATTLE = 'ds_wing_rattle', ROLL = 'ds_termite_roll', HISS = 'ds_cockroach_hiss' }
local WINGS = anim.BLEND_MASK.LeftArm + anim.BLEND_MASK.RightArm

local function cue(c, windup)
  if not c then return end
  core.sound.playSound3d(CUE_SOUND[c], self)
  if c == 'RATTLE' and not windup and anim.hasGroup(self, 'rattle') then
    I.AnimationController.playBlendedAnimation('rattle', {
      startKey = 'start', stopKey = 'stop', priority = anim.PRIORITY.Scripted, blendMask = WINGS, autoDisable = true,
    })
  end
  core.sendGlobalEvent('DatumCreatureCue', { id = patrolId, cue = c, windup = windup == true, object = self.object })
end

-- C7.3: its voice, a sound record each (tools/gen_audio.py): the chirps and
-- the knocks come so many seconds apart, the hum, the buzz and the dragging
-- go on until it falls silent or dies.
local VOICE = { CHIRP = 'ds_cricket_chirp', HUM = 'ds_bee_hum', BUZZ = 'ds_fly_buzz', KNOCK = 'ds_termite_knock', DRAG = 'ds_cockroach_drag' }
local EVERY_S = { CHIRP = 1.5, KNOCK = 5.0 }
local humming, chirpIn = nil, 0

local function speak(voice, dt)
  local every = EVERY_S[voice]
  local hum = not every and VOICE[voice] or nil
  if humming and humming ~= hum then core.sound.stopSound3d(humming, self) humming = nil end
  if hum and not core.sound.isSoundPlaying(hum, self) then
    humming = hum
    core.sound.playSound3d(hum, self, { loop = true })
  end
  if not every then
    chirpIn = 0
    if anim.isPlaying(self, 'knock') then anim.cancel(self, 'knock') end     -- it felt a step in the middle of it
    return
  end
  chirpIn = chirpIn - dt
  if chirpIn > 0 then return end
  chirpIn = every
  core.sound.playSound3d(VOICE[voice], self)
  if voice == 'KNOCK' and anim.hasGroup(self, 'knock') then
    I.AnimationController.playBlendedAnimation('knock', {
      startKey = 'start', stopKey = 'stop', priority = anim.PRIORITY.Scripted, autoDisable = true,
    })
  end
end

-- A fly tells the Surveyor's script while they are inside its smell (C.smell),
-- a few times a second; the harm is that script's, once whoever tells it.
local SMELL_S = 0.2
local smellIn = 0

local function smell(player, law, X, Pl, protected, dt)
  smellIn = smellIn - dt
  if smellIn > 0 or not Pl or C.kind(law, st) ~= 'fly' then return end
  smellIn = SMELL_S
  local harm = C.smell(law, level, { X }, Pl, protected)
  if harm > 0 then player:sendEvent('DatumSmell', { damage = harm }) end
end

local function strike(player, sting)
  player:sendEvent('Hit', {
    sting = sting,
    attacker = self.object, successful = true, strength = 1,
    sourceType = I.Combat.ATTACK_SOURCE_TYPES.Melee, type = I.Combat.ATTACK_TYPES.Chop,
    damage = { health = stat('hitDamage') },
  })
end

local function onUpdate(dt)
  if dt <= 0 or not st then return end
  if Actor.isDead(self) then
    speak(nil, dt)
    return
  end
  if reportPending then
    reportPending = false
    report()
  end
  -- The encounter decides when to fight; never let the engine's own combat
  -- AI take over after the player hits the ant.
  local active = I.AI.getActivePackage()
  if active and active.type == 'Combat' then
    I.AI.removePackages()
    issued = nil
  end
  local player = nearby.players[1]
  local X = enu(self.position)
  local Pl = player and enu(player.position) or nil
  sightClock = sightClock - dt
  if player and sightClock <= 0 then
    sightClock = SIGHT_PERIOD
    clear = lineClear(self.position + util.vector3(0, 0, EYE_M * U),
      player.position + util.vector3(0, 0, PLAYER_EYE_M * U))
  end
  local law = lawOf()
  local protected = Pl ~= nil and M.isProtected(law, Pl)
  local hidden = nil
  if protected and (st.mode == 'pursue' or st.mode == 'attack') then
    -- A retreat starts now: which retreat nodes can the player see?
    hidden = {}
    local eye = player.position + util.vector3(0, 0, PLAYER_EYE_M * U)
    for i, n in ipairs(def.layout.retreatNodesM) do
      hidden[i] = not lineClear(eye, engine({ n[1], n[2], n[3] + 1 }))
    end
  end
  local ahead = nil
  if leads and lead and lead:isValid() and lead.count > 0 and not Actor.isDead(lead) then
    ahead = { at = enu(lead.position), heading = math.deg(lead.rotation:getYaw()) }
  end
  local others = P.pack(def, patrolId) and {} or nil
  for _, ant in ipairs(others and before or {}) do
    if ant:isValid() and ant.count > 0 and not Actor.isDead(ant) then others[#others + 1] = enu(ant.position) end
  end
  local was = st.mode
  local cmd = C.step(law, level, st, {
    X = X, heading = math.deg(self.rotation:getYaw()), player = Pl, clear = clear,
    protected = protected, hidden = hidden, hurt = hurt, noise = heard, target = target, busy = busy,
    lead = ahead, called = called, turn = P.pack(def, patrolId) and turn, before = others,
  }, dt)
  hurt, heard, called, turn = false, nil, false, false
  if (cmd.ready == true) ~= ready then
    ready = cmd.ready == true
    core.sendGlobalEvent('DatumPackReady', { id = patrolId, ready = ready, object = self.object })
  end
  if st.mode == 'retreat' and was ~= 'retreat' then retreatHidden = hidden and hidden[st.retreat] == true end
  if cmd.gone and not goneSent then
    goneSent = true
    core.sendGlobalEvent('DatumCreatureGone', { id = patrolId, object = self.object })
  end
  if cmd.leap then
    leapOn(cmd.leap)
  elseif cmd.windup then
    attack()
  elseif cmd.goal then
    walkTo(cmd.goal, cmd.speed * (slowed or 1))
  elseif cmd.face and Pl then
    faceTo(Pl, dt, cmd.back and cmd.speed * (slowed or 1) or nil)
  else
    standStill()
  end
  if cmd.strike and player then strike(player, cmd.sting) end
  smell(player, law, X, Pl, protected, dt)
  speak(C.voice(def, st, cmd.goal ~= nil), dt)
  cue(C.cue(def, patrolId, cmd, species), cmd.windup)
  if st.mode ~= was then
    report(cmd.call)
  end
end

-- Damage from the player's field tools: exactly the fixture's damage per hit,
-- whatever the engine rolled (hit chance, armor, the difficulty slider).
local TOOL_DAMAGE = {
  ds_pistol = def.encounter.pistol.damage,
  ds_facao = def.encounter.facao.damage,
}

-- Registered after the built-in damage handler, so it runs first and stops
-- it for the player's hits. A retreating ant takes no damage from a
-- protected player: nothing to farm.
I.Combat.addOnHitHandler(function(attack)
  local a = attack.attacker
  if not (a and types.Player.objectIsInstance(a)) then return end
  attack.successful = false
  if st and st.mode == 'retreat' and M.isProtected(lawOf(), enu(a.position)) then return false end
  local tool = attack.ammo == 'ds_pistol_round' and 'ds_pistol' or (attack.weapon and attack.weapon.recordId)
  local damage = tool and TOOL_DAMAGE[tool]
  if not damage then return false end
  local health = Actor.stats.dynamic.health(self)
  health.current = math.max(0, health.current - damage)
  hurt = true
  if health.current > 0 then
    I.AnimationController.playBlendedAnimation('hit1', {
      startKey = 'start', stopKey = 'stop', priority = anim.PRIORITY.Hit, autoDisable = true,
    })
  end
  core.sendGlobalEvent('DatumCreatureHurt', { id = patrolId, damage = damage, health = health.current,
    weapon = tool, ammo = attack.ammo, sourceType = attack.sourceType })
  return false
end)

return {
  engineHandlers = {
    onInit = function(data)
      def = Current.fromSave(data)
      raiderId, rules = data.raiderId, nil
      patrolId = data.patrolId or raiderId
      species = data.species or P.species(def, patrolId)
      st = raiderId and C.newRaider(def, raiderId, species) or C.new(def, patrolId, data.node)
      applyLevel(data.level)
      if data.health then Actor.stats.dynamic.health(self).current = data.health end
      setSpeed(def.encounter.creatureCommon.patrolMps)
      -- An ant added by a level change tells the director and the probes it
      -- is on patrol, as a loaded one does (M4b.4: the route probe plans only
      -- with every ant's mode known).
      reportPending = true
    end,
    onUpdate = onUpdate,
    onSave = function() return { st = st, level = level, patrolId = patrolId, missionId = def.missionId,
      baseId = def.chosenBaseId, raiderId = raiderId, species = species, target = target, busy = busy, slowed = slowed } end,
    onLoad = function(data)
      if not data then return end
      def = Current.fromSave(data)
      st, level, patrolId = data.st, data.level, data.patrolId
      raiderId, target, rules = data.raiderId, data.target, nil
      species = data.species or P.species(def, patrolId)
      busy, slowed = data.busy == true, data.slowed
      turning = true         -- in case it was saved with the AI off: the next step turns it on
      reportPending = true   -- the director restarts with every ant on patrol
    end,
  },
  eventHandlers = {
    DatumLevel = function(e) applyLevel(e.level) end,
    -- A level change takes this ant away: non-hostile at once (M4a.2).
    DatumDismiss = function()
      local player = nearby.players[1]
      C.dismiss(def, st, enu(self.position), player and enu(player.position) or nil)
      issued = nil
      I.AI.removePackages()
      report()
    end,
    DatumNoise = function(e) heard = e.at end,
    DatumPackLead = function(e) lead, leads, before = e.object, e.patrols == true, e.before or {} end,
    DatumPackCall = function() called = true end,
    DatumPackTurn = function() turn = true end,
    -- C6.8: whom this creature of the attack goes for now (nil: the Surveyor),
    -- whether it is on someone, and how much the beacon's light slows it.
    DatumRaidTarget = function(e) target, busy, slowed = e.target, e.busy == true, e.slowed end,
    -- It has hold of someone: the blow, landing when the domain says.
    DatumRaidStrike = function(e) if not Actor.isDead(self) then busy = true attack(e.seconds) end end,
    -- C7.3: its sting is in the Surveyor.
    DatumStung = function() Actor.stats.dynamic.health(self).current = 0 end,
    -- A soldier's shot.
    DatumShotDown = function() Actor.stats.dynamic.health(self).current = 0 end,
    -- Back to patrol from node `node` (the encounter moved the ant).
    DatumCreatureReset = function(e)
      if e.heal then
        local health = Actor.stats.dynamic.health(self)
        health.current = health.base
      end
      st = raiderId and C.newRaider(def, raiderId, species) or C.new(def, patrolId, e.node)
      issued = nil
      I.AI.removePackages()
      report()
    end,
  },
}
