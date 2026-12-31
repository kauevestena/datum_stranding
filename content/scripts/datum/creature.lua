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
-- by its own controls, the engine's AI off (walker.lua), it runs straight at the point the
-- domain names (cmd.leap) while its `leap` animation carries the body through
-- the air. A bee's sting that lands is its death: the Surveyor's script, which
-- alone knows whether they were hurt, answers DatumStung. Each kind that is
-- heard has its voice (C.voice): a chirp at a time, or a hum that goes on.
--
-- C7.4: the termite is sent every step it can feel (encounter.lua) and goes
-- by those alone. Now and then it stops and knocks its head on the ground:
-- the `knock` group plays at scripted priority, which stands it still.
--
-- C7.7: the Rhinoceros Bug sleeps in its lair until the first reading
-- (DatumWake), a noise or a blow, rises, roars at whom it sees and gropes in
-- at a hiding place's gap: groups at scripted priority too (HELD). Its steps
-- sound as its feet come down, by its walk's text keys. A bullet or a blow
-- rings off its shell and takes nothing (C.UNHARMED).
--
-- The engine runs creatures at their walk speed whether they walk or run
-- (M0a.2e), so the Speed attribute sets each mode's speed:
-- walk = fMinWalkSpeedCreature + Speed / 100 * (fMax - fMin), in units/s.
local anim = require('openmw.animation')
local core = require('openmw.core')
local nearby = require('openmw.nearby')
local storage = require('openmw.storage')
local self = require('openmw.self')
local types = require('openmw.types')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local ENU = require('scripts.datum.enu')
local At = require('domain.attack')
local C = require('domain.creature')
local F = require('domain.field')
local M = require('domain.mission')
local P = require('domain.perils')
local V = require('scripts.datum.valley')
local Walker = require('scripts.datum.walker')
local Current = require('scripts.datum.current')
local def = Current.default()

local Actor = types.Actor
local U = ENU.UNITS_PER_METRE
local EYE_M = 0.6           -- the ant's eye height
local EYE_OF = { ['rhinoceros-bug'] = 1.8 }   -- and of a kind that carries its own higher
local PLAYER_EYE_M = 1.6
local crouch = storage.globalSection('DatumCrouch')   -- scripts/datum/encounter.lua
local function eyeOf(player) return player.position + util.vector3(0, 0, (crouch:get('on') and F.CROUCH.eyeM or PLAYER_EYE_M) * U) end
local SIGHT_PERIOD = 0.1    -- seconds between line-of-sight rays

local st, level, patrolId = nil, nil, nil
local hurt = false
local heard, heardKind = nil, nil   -- a noise to consider on the next step (ENU), and which it was
local callsIt = nil         -- C7.7: where the reading was taken that calls it, on the next step
local sightClock, clear = 0, false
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
local called, turn = false, false   -- told by its pack since the last step
local ready = false              -- what it last said of being within reach

local function enu(p) return V.toEnu({ p.x, p.y, p.z }, def) end
local function engine(x) local p = V.toEngine(x, def) return util.vector3(p[1], p[2], p[3]) end
local W = Walker(enu, engine)

local RAY = nearby.COLLISION_TYPE.World + nearby.COLLISION_TYPE.HeightMap + nearby.COLLISION_TYPE.Door

-- True when nothing solid lies between a and b (engine vectors).
local function lineClear(a, b)
  local r = nearby.castRay(a, b, { collisionType = RAY, ignore = self })
  return not r.hit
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

-- The definition its rules run on: no refuge for a creature of the attack.
local function lawOf()
  if not raiderId then return def end
  rules = rules or At.darkDef(def)
  return rules
end

local function attack(seconds)
  W.standStill()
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
-- a step with a roll of knocks, the cockroach hisses. C7.7: the Rhinoceros
-- Bug roars, and snorts (the hiss, far lower) before a blow.
local CUE_SOUND = { RATTLE = 'ds_wing_rattle', ROLL = 'ds_termite_roll', HISS = 'ds_cockroach_hiss',
                    ROAR = 'ds_rhino_roar', SNORT = 'ds_cockroach_hiss' }
local CUE_PITCH = { SNORT = 0.7 }
local WINGS = anim.BLEND_MASK.LeftArm + anim.BLEND_MASK.RightArm

local function cue(c, windup)
  if not c then return end
  core.sound.playSound3d(CUE_SOUND[c], self, { pitch = CUE_PITCH[c] or 1 })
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
local VOICE = { CHIRP = 'ds_cricket_chirp', HUM = 'ds_bee_hum', BUZZ = 'ds_fly_buzz', KNOCK = 'ds_termite_knock', DRAG = 'ds_cockroach_drag',
                BREATH = 'ds_rhino_breath' }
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

-- C7.7: what the Rhinoceros Bug does standing, a group each at scripted
-- priority: asleep, rising, roaring, and at a gap with the Surveyor inside,
-- once it faces them. seconds: how long the domain gives the group; without,
-- it goes on until its time is over. Started again after a load, from where
-- it was.
local HELD = { sleep = {}, wake = { seconds = 'wakeSeconds' }, roar = { seconds = 'roarSeconds' }, reach = {} }
local FACING_RAD = 0.35
local WAKE_ROAR_S = 1.75    -- into its rising, its head back
local holding, roaredAwake = nil, false

local function hold(cmd, Pl, X)
  local want = HELD[st.mode] and st.mode or nil
  if cmd.gap and Pl then
    local off = util.normalizeAngle(math.atan2(Pl[1] - X[1], Pl[2] - X[2]) - self.rotation:getYaw())
    want = (holding == 'reach' or math.abs(off) < FACING_RAD) and 'reach' or nil
  end
  if want and not anim.hasGroup(self, want) then want = nil end
  if holding and holding ~= want then
    anim.cancel(self, holding)
    holding = nil
  end
  if st.mode ~= 'wake' then
    roaredAwake = false
  elseif not roaredAwake and st.timer >= WAKE_ROAR_S then
    roaredAwake = true
    core.sound.playSound3d(CUE_SOUND.ROAR, self)
  end
  if not want or holding == want and (HELD[want].seconds or anim.isPlaying(self, want)) then return end
  holding = want
  local seconds = HELD[want].seconds and stat(HELD[want].seconds) or nil
  local long = anim.getTextKeyTime(self, want .. ': stop') - anim.getTextKeyTime(self, want .. ': start')
  I.AnimationController.playBlendedAnimation(want, {
    startKey = 'start', stopKey = 'stop', priority = anim.PRIORITY.Scripted, autoDisable = seconds ~= nil,
    speed = seconds and long / seconds or 1, startPoint = seconds and math.min(0.99, st.timer / seconds) or 0,
    loops = seconds and 0 or 100000,
  })
end

-- Its steps, each as the foot comes down.
local FOOT = { left = true, right = true }
local function step(_, key)
  if FOOT[key] and st and not Actor.isDead(self) then core.sound.playSound3d('ds_rhino_step', self) end
end
local function shod()
  if species == 'rhinoceros-bug' then I.AnimationController.addTextKeyHandler('', step) end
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
    W.stop()
  end
  local player = nearby.players[1]
  local X = enu(self.position)
  local Pl = player and enu(player.position) or nil
  sightClock = sightClock - dt
  if player and sightClock <= 0 then
    sightClock = SIGHT_PERIOD
    clear = lineClear(self.position + util.vector3(0, 0, (EYE_OF[species] or EYE_M) * U),
      eyeOf(player))
  end
  local law = lawOf()
  local protected = Pl ~= nil and M.isProtected(law, Pl)
  local hidden = nil
  if protected and (st.mode == 'pursue' or st.mode == 'attack') then
    -- A retreat starts now: which retreat nodes can the player see?
    hidden = {}
    local eye = eyeOf(player)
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
    protected = protected, crouched = crouch:get('on') == true, hidden = hidden, hurt = hurt, noise = heard, noiseKind = heardKind,
    wake = callsIt, target = target, busy = busy,
    lead = ahead, called = called, turn = P.pack(def, patrolId) and turn, before = others,
  }, dt)
  hurt, heard, heardKind, callsIt, called, turn = false, nil, nil, nil, false, false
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
    W.leapOn(cmd.leap, stat('leapSeconds'), 'attack1')
  elseif cmd.windup then
    attack()
  elseif cmd.goal then
    W.walkTo(cmd.goal, cmd.speed * (slowed or 1))
  elseif cmd.face and Pl then
    W.faceTo(Pl, dt, cmd.back and cmd.speed * (slowed or 1) or nil)
  else
    W.standStill()
  end
  if HELD[st.mode] or cmd.gap or holding then hold(cmd, Pl, X) end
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
  if C.UNHARMED[species] then
    damage = 0
    core.sound.playSound3d('ds_rhino_ring', self)
  end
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
      st = raiderId and C.newRaider(def, raiderId, species) or C.new(def, patrolId, data.node, data.awake)
      applyLevel(data.level)
      shod()
      if data.health then Actor.stats.dynamic.health(self).current = data.health end
      W.setSpeed(def.encounter.creatureCommon.patrolMps)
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
      shod()
      roaredAwake = st.mode == 'wake' and st.timer >= WAKE_ROAR_S
      W.loaded()
      reportPending = true   -- the director restarts with every ant on patrol
    end,
  },
  eventHandlers = {
    DatumLevel = function(e) applyLevel(e.level) end,
    -- A level change takes this ant away: non-hostile at once (M4a.2).
    DatumDismiss = function()
      local player = nearby.players[1]
      C.dismiss(def, st, enu(self.position), player and enu(player.position) or nil)
      W.stop()
      report()
    end,
    -- Of two noises in one frame, the one that would wake it counts.
    DatumNoise = function(e)
      if not heard or C.WAKES[e.kind] or not C.WAKES[heardKind] then heard, heardKind = e.at, e.kind end
    end,
    DatumWake = function(e) callsIt = e.at end,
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
      st = raiderId and C.newRaider(def, raiderId, species) or C.new(def, patrolId, e.node, e.awake)
      W.stop()
      report()
    end,
  },
}
