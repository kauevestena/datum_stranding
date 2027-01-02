-- Player-local adapter for the Relay Valley slice. Movement speed comes from
-- game settings in the generated addon (tools/gen_valley.py); this script
-- applies the fixture's jump rule through the engine's Jumping control switch
-- (M0a.2d) and keeps the refuge safe (M0b.1): a creature never damages a
-- protected player (encounter tuning). M0b.3: a quick save outside the
-- refuge names why it is refused (on the HUD's message line since M2.1).
-- M2.1: E sends the survey action. M2.3: the rover pack is worn, and
-- checkpoint autosaves pass through to the menu script. M0b.2: a facão cut clears brush in
-- reach, and the player's steps, cuts and shots make noises the encounter
-- director passes to the ants that hear them, and Space (the jump key, with
-- jump disabled) dodges. M4a.1: a lethal hit incapacitates (the mission
-- restores the latest checkpoint) and the restore heals and stows. M4a.4:
-- the engine's rest window never stays open: resting would move the fixed
-- clock, heal outside the refuge and write the engine's rest autosave.
-- M4b.2: which trap sites the camera can see goes to the mission four times
-- a second (a Survival trap is set only out of sight), and a snare takes its
-- damage, holds the player still for its seconds and makes its noise.
-- C7.6: the engine's own sneak is the game's crouching. Its step makes a
-- noise of its own, running and dodging end it, and the creatures are told of
-- it, so they look for lower eyes (scripts/datum/creature.lua).
local anim = require('openmw.animation')
local async = require('openmw.async')
local camera = require('openmw.camera')
local core = require('openmw.core')
local input = require('openmw.input')
local nearby = require('openmw.nearby')
local storage = require('openmw.storage')
local util = require('openmw.util')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local I = require('openmw.interfaces')
local ENU = require('scripts.datum.enu')
local M = require('domain.mission')
local F = require('domain.field')
local P = require('domain.perils')
local V = require('scripts.datum.valley')
local Current = require('scripts.datum.current')
local Sn = require('domain.snares')
-- The current mission (C1.3b): DatumMissionSet moves it, the save keeps it.
local def = Current.default()

-- The case, mast and antenna pivot all ride the animated chest. The head
-- levels itself around that pivot as the wearer leans, turns and crouches.
local PACK_VFX = 'datum_rover_pack'
local HEAD_VFX = 'datum_rover_head'
local packWorn = false
local packFirstPerson = nil
local function wearPack()
  anim.removeVfx(self, PACK_VFX)
  anim.removeVfx(self, HEAD_VFX)
  anim.addVfx(self, types.Static.records['ds_rover_pack'].model,
    { boneName = 'Chest', loop = true, vfxId = PACK_VFX, useAmbientLight = false })
  anim.addVfx(self, 'meshes/datum/ds_rover_head.osgt',
    { boneName = 'Chest', loop = true, vfxId = HEAD_VFX, useAmbientLight = false })
  packWorn = true
  packFirstPerson = camera.getMode() == camera.MODE.FirstPerson
end

-- Third person only (controls-and-hud.md): the engine starts every game in
-- first person and its view switch is off here, so the game puts the camera
-- behind the surveyor itself, on every update it finds it in first person.
-- Other modes (the engine's preview, a probe's static camera) are left alone.
-- The engine rebuilds the player's model a little after the switch, so the
-- pack is worn again only once it has settled.
local PACK_SETTLE = 0.5   -- seconds after a switch
local packWait = 0
local function keepThirdPerson()
  if camera.getMode() == camera.MODE.FirstPerson then
    camera.setMode(camera.MODE.ThirdPerson)
    packWorn, packWait = false, PACK_SETTLE
  end
end

-- The engine's over-the-shoulder view is the slice's default: the surveyor
-- off-centre, the way ahead clear and the crosshair shown for the pistol. Set
-- once per profile, so a player who turns it off in Options (Camera) keeps
-- their choice.
local function shoulderDefault()
  local own = storage.playerSection('DatumCamera')
  if own:get('shoulderDefault') then return end
  storage.playerSection('SettingsOMWCameraThirdPerson'):set('viewOverShoulder', true)
  own:set('shoulderDefault', true)
end

local function applyControlRules()
  shoulderDefault()
  types.Player.setControlSwitch(self, types.Player.CONTROL_SWITCH.Jumping,
    def.encounter.player.jumpEnabled == true)
  -- Third person only: Tab is the pack status (scripts/datum/plan.lua), not the view switch.
  types.Player.setControlSwitch(self, types.Player.CONTROL_SWITCH.ViewMode, false)
  -- No vanity orbit after 30 s without input: a surveyor waiting in cover
  -- keeps the view they chose.
  types.Player.setControlSwitch(self, types.Player.CONTROL_SWITCH.VanityMode, false)
  types.Actor.stats.attributes.speed(self).base = 0
  -- M4a.1: the surveyor's health is the fixture's (encounter tuning), not the
  -- template character's: on Medium four hits incapacitate.
  local health = types.Actor.stats.dynamic.health(self)
  if health.base ~= def.encounter.player.health then
    local fresh = health.current >= health.base
    health.base = def.encounter.player.health
    if fresh then health.current = health.base end
  end
  packWorn = false
end

local function enu() return V.enuOf(self, def) end

-- C6.8: the hall's lamps are out during the attack of mission 9: no refuge
-- (scripts/datum/mission.lua says when, DatumDark).
local dark = false
-- C6.9: whether the refuge's light heals now (domain/mission.lua M.heals):
-- not while Kauê stands with his shield whole.
local heals = true

local function protected()
  return not dark and M.isProtected(def, enu())
end

local function noise(kind)
  core.sendGlobalEvent('DatumNoise', { kind = kind, at = enu() })
end

local function wielding(recordId)
  local w = types.Actor.getEquipment(self, types.Actor.EQUIPMENT_SLOT.CarriedRight)
  return w ~= nil and w.recordId == recordId
end

-- The moment a one-handed swing or a crossbow shot lands, from the
-- animation's text keys: the facão cuts brush in reach and makes its noise;
-- the pistol makes the shot noise once the round is released.
I.AnimationController.addTextKeyHandler('weapononehand', function(_, key)
  if not (key == 'chop hit' or key == 'slash hit' or key == 'thrust hit') then return end
  if not wielding('ds_facao') then return end
  noise('facaoCut')
  local id = F.brushInReach(def, enu(), math.deg(self.rotation:getYaw()))
  if id then core.sendGlobalEvent('DatumCutBrush', { id = id }) end
end)
-- C7.11: the engine tells only of a round that hits someone alive, so a shot
-- at a snare is judged by the line through the middle of the view
-- (domain/snares.lua): past a snare that is spotted and still set
-- (scripts/datum/snares.lua tells which), with nothing solid and nobody
-- before it.
local SHOT_RAY = nearby.COLLISION_TYPE.World + nearby.COLLISION_TYPE.HeightMap + nearby.COLLISION_TYPE.Door
  + nearby.COLLISION_TYPE.Actor
local snaresSet = {}         -- trap ID -> its body's points, engine units
local function shotAtSnare()
  local from, along = camera.getPosition(), camera.viewportToWorldVector(util.vector2(0.5, 0.5)):normalize()
  local near = Sn.SHOT_M * ENU.UNITS_PER_METRE
  local hit, hitAt = nil, nil
  for id, body in pairs(snaresSet) do
    local points = {}
    for k, p in ipairs(body) do points[k] = { p.x, p.y, p.z } end
    local at = Sn.struck({ from.x, from.y, from.z }, { along.x, along.y, along.z }, camera.getViewDistance(), points, near)
    if at and (not hitAt or at < hitAt) then hit, hitAt = id, at end
  end
  if not hit then return end
  local way = math.max(0, hitAt - near - 1)
  local r = nearby.castRay(from, from + along * way, { collisionType = SHOT_RAY, ignore = self })
  print(('DATUM_SNARE shot id=%s at=%.1f m blocked=%s'):format(hit, hitAt / ENU.UNITS_PER_METRE, tostring(r.hit)))
  if not r.hit then core.sendGlobalEvent('DatumCommand', { action = 'TRAP_HIT', targetId = hit }) end
end
local lastShot = nil
I.AnimationController.addTextKeyHandler('crossbow', function(_, key)
  if key == 'shoot release' and wielding('ds_pistol') then
    -- The engine reads the key once for each part of the body that it moves.
    local now = core.getSimulationTime()
    if lastShot == now then return end
    lastShot = now
    noise('shot')
    shotAtSnare()
  end
end)

-- Footsteps: one walk or run noise every half second while moving.
local STEP_PERIOD = 0.5
local stepClock = 0
local function footsteps(dt)
  stepClock = stepClock - dt
  if stepClock > 0 then return end
  stepClock = STEP_PERIOD
  local kind = F.stepNoise(def, types.Actor.getCurrentSpeed(self) / ENU.UNITS_PER_METRE, self.controls.sneak)
  if kind then noise(kind) end
end

-- Whoever runs stands up. The rest of the time the engine's controls decide.
local crouched = nil
local function updateCrouch()
  if self.controls.sneak and self.controls.run and (self.controls.movement ~= 0 or self.controls.sideMovement ~= 0) then
    self.controls.sneak = false
  end
  if self.controls.sneak ~= crouched then
    crouched = self.controls.sneak
    core.sendGlobalEvent('DatumCrouch', { crouched = crouched })
  end
end

-- The dodge: the engine runs the player in the dodge's direction at a raised
-- Speed. The script adds up the distance it has asked for, frame by frame,
-- and slows the frame that reaches the dodge's distance (domain/field.lua):
-- the positions the engine reports trail the movement by a frame or two, so
-- they cannot steer it. C7.9: each frame is planned in onFrame, which runs
-- before that frame's movement and knows its length. What onUpdate sets moves
-- the player only in the next frame, whose length nobody knows yet.
local dodge = nil          -- { t, planned, pace, from, direction, movement, side, walked }
local cooldown = 0

local function drive(pace)
  local speed, held = F.dodgeDrive(def, dodge.direction, pace, dodge.walked)
  dodge.pace, dodge.walked = pace, false
  types.Actor.stats.attributes.speed(self).base = speed
  self.controls.movement, self.controls.sideMovement, self.controls.run = dodge.movement * held, dodge.side * held, true
  self.controls.sneak = false
end

-- C6.3: during Kauê's close-up the Surveyor stands and no key acts.
local function closeUp() return I.DatumCloseUp ~= nil and I.DatumCloseUp.active() end

local snared = 0   -- seconds of a snare's hold left

local function startDodge()
  if dodge or snared > 0 or cooldown > 0 or not types.Actor.canMove(self) or core.isWorldPaused() or closeUp() then return end
  -- Space jumps when jumping is allowed (never in the slice, but the probe's
  -- control jump turns it on).
  if types.Player.getControlSwitch(self, types.Player.CONTROL_SWITCH.Jumping) then return end
  local direction = F.dodgeDirection(self.controls.movement, self.controls.sideMovement)
  local axis = {
    forward = { 1, 0 }, back = { -1, 0 }, left = { 0, -1 }, right = { 0, 1 },
  }
  local c = self.controls
  local moving = c.movement ~= 0 or c.sideMovement ~= 0
  dodge = { t = 0, planned = 0, from = self.position, direction = direction,
    movement = axis[direction][1], side = axis[direction][2],
    walked = not (c.run and moving) or c.sneak }
  -- The key is pressed before onFrame, which moves the player in this frame.
  I.Controls.overrideMovementControls(true)
  noise('dodge')
  self:sendEvent('DatumDodge', { phase = 'start', direction = direction })
  core.sendGlobalEvent('DatumDodge', { phase = 'start' })
end

local function endDodge()
  self.controls.movement, self.controls.sideMovement, self.controls.run = 0, 0, false
  types.Actor.stats.attributes.speed(self).base = 0
  I.Controls.overrideMovementControls(false)
  self:sendEvent('DatumDodge', { phase = 'end', direction = dodge.direction, seconds = dodge.t, from = dodge.from })
  core.sendGlobalEvent('DatumDodge', { phase = 'end' })
  dodge = nil
  cooldown = def.encounter.dodge.cooldownSeconds
end

local function updateDodge(dt)
  if cooldown > 0 then cooldown = math.max(0, cooldown - dt) end
  if not dodge then return end
  local pace = F.dodgePace(def, dodge.planned, dt)
  if pace <= 0 then endDodge() return end
  drive(pace)
  dodge.planned = dodge.planned + pace * dt
end

local function invulnerable()
  return dodge ~= nil and F.dodgeInvulnerable(def, dodge.t)
end

input.registerTriggerHandler('Jump', async:callback(startDodge))

-- Saving outside the refuge: the engine refuses it (scripts/datum/mission.lua
-- holds CharGenState) with its own generic line; this names the reason.
input.registerTriggerHandler('QuickSave', async:callback(function()
  if not protected() then self:sendEvent('DatumHudMessage', { key = 'hud.message.saveRefused' }) end
end))

-- E, the survey action: the mission script picks Install, Observe or Submit
-- for where the player stands, or nothing outside survey context, where the
-- engine's own activation runs as usual (M2.1).
input.registerTriggerHandler('Activate', async:callback(function()
  if core.isWorldPaused() or closeUp() then return end
  core.sendGlobalEvent('DatumSurveyAction', {})
end))

-- Registered after the built-in damage handler, so it runs first and stops
-- it for creature hits. A creature never damages a protected player; outside
-- the refuge its hit deals exactly the fixture's damage, with no armor or
-- engine difficulty scaling (the built-in handler would apply both). The
-- first 0.25 s of a dodge ignore creature hits too.
-- M4a.1: a hit that would take the last health incapacitates instead of
-- killing: the engine never sees zero health, the mission restores the latest
-- checkpoint, and hits wait until the restore is done (DatumRestored).
local incapacitated = false

-- No movement and no dodge for some seconds: a snare's hold, or Kauê's
-- charge. A dodge under way stops.
local function holdStill(seconds)
  if dodge then endDodge() end
  snared = math.max(snared, seconds)
  I.Controls.overrideMovementControls(true)
  self.controls.movement, self.controls.sideMovement, self.controls.run = 0, 0, false
end

-- C6.9: Kauê's charge lands (scripts/datum/kaue.lua): down and up again, over
-- the seconds the Surveyor cannot move.
local function knockDown(seconds)
  holdStill(seconds)
  if anim.hasGroup(self, 'knockdown') then
    local a, b = anim.getTextKeyTime(self, 'knockdown: start'), anim.getTextKeyTime(self, 'knockdown: stop')
    I.AnimationController.playBlendedAnimation('knockdown', { startKey = 'start', stopKey = 'stop',
      priority = anim.PRIORITY.Scripted, autoDisable = true, speed = a and b and (b - a) / seconds or 1 })
  end
  print(('DATUM_KNOCK seconds=%.1f'):format(seconds))
end

I.Combat.addOnHitHandler(function(attack)
  local a = attack.attacker
  if not (a and types.Creature.objectIsInstance(a)) then return end
  -- C5.8b: Kauê is a man, not a creature: the refuge does not keep his bash off.
  local kaue = a.recordId == 'ds_kaue' or a.recordId == 'ds_kaue_bare'
  if attack.successful and not incapacitated and (kaue or not protected()) and not invulnerable() then
    local damage = attack.damage and attack.damage.health or 0
    local health = types.Actor.stats.dynamic.health(self)
    if damage > 0 and health.current - damage <= 0 then
      incapacitated = true
      health.current = 1
      core.sendGlobalEvent('DatumPlayerHurt', { damage = damage, lethal = true })
    elseif damage > 0 then
      health.current = health.current - damage
      core.sound.playSound3d('Health Damage', self)
      core.sendGlobalEvent('DatumPlayerHurt', { damage = damage })
      if attack.knockSeconds then knockDown(attack.knockSeconds) end
    end
    -- C7.3: a bee leaves its sting behind, and dies of it.
    if damage > 0 and attack.sting then a:sendEvent('DatumStung') end
  elseif attack.successful and attack.knockSeconds and invulnerable() then
    a:sendEvent('DatumSurveyorSlipped')
  end
  attack.successful = false
  return false
end)

-- M4a.2: which spawn nodes the player can see, once a second, for the
-- encounter director: an ant added by a level change appears only where the
-- player cannot see it (specs/difficulty.md): nearer than the view distance,
-- with a clear line. Only a global script decides
-- spawns, and only a local one can cast rays.
local SIGHT_PERIOD = 1.0
local SIGHT_RAY = nearby.COLLISION_TYPE.World + nearby.COLLISION_TYPE.HeightMap + nearby.COLLISION_TYPE.Door
local sightClock = 0
local function reportSpawnSight(dt)
  sightClock = sightClock - dt
  if sightClock > 0 then return end
  sightClock = SIGHT_PERIOD
  local eye = self.position + util.vector3(0, 0, 1.6 * ENU.UNITS_PER_METRE)
  local X = V.toEnu({ eye.x, eye.y, eye.z }, def)
  -- Beyond the view distance nothing is seen: a ray there finds no land
  -- (its cells are not loaded), and C4's nodes 300 m off counted as seen
  -- (M4b.4).
  local farM = camera.getViewDistance() / ENU.UNITS_PER_METRE
  local visible = {}
  for i, n in ipairs(def.layout.spawnNodesM) do
    local dx, dy = n[1] - X[1], n[2] - X[2]
    if dx * dx + dy * dy > farM * farM then
      visible[i] = false
    else
      local p = V.toEngine({ n[1], n[2], n[3] + 1 }, def)
      local r = nearby.castRay(eye, util.vector3(p[1], p[2], p[3]), { collisionType = SIGHT_RAY, ignore = self })
      visible[i] = not r.hit
    end
  end
  core.sendGlobalEvent('DatumSpawnSight', { visible = visible })
end

-- M4b.2: the trap sites the player can see, four times a second: inside the
-- camera's horizontal view (widened by a margin, and always within a few
-- metres), nearer than the view distance and with a clear line from the
-- camera to just above the site. A selected trap waits until its site is
-- out of this set (specs/difficulty.md#difficulty-changes).
local TRAP_SIGHT_PERIOD = 0.25
local TRAP_SIGHT_MARGIN = math.rad(10)
local TRAP_SIGHT_NEAR_M = 4
local TRAP_SIGHT_HEIGHT_M = 0.3
local trapSightClock = 0
local function reportTrapSight(dt)
  trapSightClock = trapSightClock - dt
  if trapSightClock > 0 then return end
  trapSightClock = TRAP_SIGHT_PERIOD
  local cam = camera.getPosition()
  local eye = V.toEnu({ cam.x, cam.y, cam.z }, def)
  local size = ui.screenSize()
  local aspect = size.y > 0 and size.x / size.y or 16 / 9
  local half = math.atan(math.tan(camera.getFieldOfView() / 2) * aspect) + TRAP_SIGHT_MARGIN
  local yaw = camera.getYaw() + camera.getExtraYaw()
  local farM = camera.getViewDistance() / ENU.UNITS_PER_METRE
  local seen = {}
  for _, site in ipairs(def.layout.trapSites) do
    local c = site.centerM
    local X = { c[1], c[2], c[3] + TRAP_SIGHT_HEIGHT_M }
    local dx, dy = X[1] - eye[1], X[2] - eye[2]
    if dx * dx + dy * dy <= farM * farM and P.inViewCone(eye, yaw, half, X, TRAP_SIGHT_NEAR_M) then
      local p = V.toEngine(X, def)
      local r = nearby.castRay(cam, util.vector3(p[1], p[2], p[3]), { collisionType = SIGHT_RAY, ignore = self })
      if not r.hit then seen[site.id] = true end
    end
  end
  core.sendGlobalEvent('DatumTrapSight', { seen = seen })
end

-- The refuge's light gives health back, the fixture's points a second
-- (encounter tuning).
local function rest(dt)
  if not heals or incapacitated or not protected() then return end
  local health = types.Actor.stats.dynamic.health(self)
  if health.current > 0 and health.current < health.base then
    health.current = math.min(health.base, health.current + def.encounter.player.refugeRegenPerSecond * dt)
  end
end

-- A snare (scripts/datum/mission.lua): its damage as a creature hit's,
-- incapacitating at the last health, its noise, and the hold: no movement
-- and no dodge for its seconds. A dodge under way stops.
local function snare(e)
  if dodge then endDodge() end
  local health = types.Actor.stats.dynamic.health(self)
  if not incapacitated then
    if health.current - e.damage <= 0 then
      incapacitated = true
      health.current = 1
      core.sendGlobalEvent('DatumPlayerHurt', { damage = e.damage, lethal = true })
    else
      health.current = health.current - e.damage
      core.sound.playSound3d('Health Damage', self)
    end
  end
  noise('trapTrigger')
  holdStill(e.seconds)
  print(('DATUM_TRAP snared id=%s health=%d seconds=%.1f'):format(e.trapId, health.current, e.seconds))
end

-- C7.3: inside a fly's smell (scripts/datum/creature.lua tells it a few times
-- a second): after a second in it and then every second it does its harm, as
-- a snare's damage without the hold, however many flies are near. The green
-- and the HUD's word (scripts/datum/smell.lua, hud.lua) come at once.
local SMELL_FRESH = 0.5      -- without word for this long they are out of it
local smelt = { left = 0, inside = 0, damage = 0 }
local function updateSmell(dt)
  local was = smelt.inside > 0
  smelt.left = math.max(0, smelt.left - dt)
  if smelt.left <= 0 or incapacitated then
    smelt.inside = 0
    if was then self:sendEvent('DatumSmelling', { on = false }) end
    return
  end
  local before = math.floor(smelt.inside)
  smelt.inside = smelt.inside + dt
  if not was then self:sendEvent('DatumSmelling', { on = true }) end
  if math.floor(smelt.inside) == before then return end
  local health = types.Actor.stats.dynamic.health(self)
  if health.current - smelt.damage <= 0 then
    incapacitated = true
    health.current = 1
    core.sendGlobalEvent('DatumPlayerHurt', { damage = smelt.damage, lethal = true })
  else
    health.current = health.current - smelt.damage
    core.sendGlobalEvent('DatumPlayerHurt', { damage = smelt.damage })
  end
  print(('DATUM_SMELL harm=%d health=%d'):format(smelt.damage, health.current))
end

local function updateSnare(dt)
  if snared <= 0 then return end
  snared = snared - dt
  self.controls.movement, self.controls.sideMovement, self.controls.run = 0, 0, false
  if snared <= 0 then
    snared = 0
    I.Controls.overrideMovementControls(false)
    print('DATUM_TRAP released')
  end
end

-- A checkpoint restore (scripts/datum/mission.lua has moved the player and
-- reset the kit): full health, the weapon stowed, the restored rounds back in
-- the pistol if it is still equipped.
-- The rounds in the pack go back in the pistol if it is in hand and empty.
local function loadPistol()
  local eq = types.Actor.getEquipment(self)
  local SLOT = types.Actor.EQUIPMENT_SLOT
  local round = types.Actor.inventory(self):find('ds_pistol_round')
  if round and eq[SLOT.CarriedRight] and eq[SLOT.CarriedRight].recordId == 'ds_pistol' and not eq[SLOT.Ammunition] then
    eq[SLOT.Ammunition] = round
    types.Actor.setEquipment(self, eq)
    return true
  end
  return false
end

-- C6.8: an ammunition box or a first-aid kit (domain/attack.lua): the rounds
-- are in the pack a frame or two later.
local refill = 0
local function refilled(e)
  refill = 1.0
  if e.health and not incapacitated then
    local health = types.Actor.stats.dynamic.health(self)
    health.current = math.min(health.base, health.current + e.health)
  end
end

local function restored()
  incapacitated = false
  anim.cancel(self, 'knockdown')
  if snared > 0 then
    snared = 0
    I.Controls.overrideMovementControls(false)
  end
  smelt.left = 0
  local health = types.Actor.stats.dynamic.health(self)
  health.current = health.base
  types.Actor.setStance(self, types.Actor.STANCE.Nothing)
  loadPistol()
end

return {
  eventHandlers = {
    DatumMissionSet = function(e) def = Current.load(e.missionId, e.baseId) or def end,
    -- A checkpoint autosave: only a menu script can write it (scripts/datum/menu.lua).
    DatumAutosave = function(e) types.Player.sendMenuEvent(self, 'DatumAutosave', e) end,
    DatumRestored = restored,
    DatumRefill = refilled,
    DatumDark = function(e) dark, heals = e.dark == true, e.heals ~= false end,
    DatumSnared = snare,
    DatumSnares = function(e) snaresSet = e.bodies end,
    DatumSmell = function(e) smelt.left, smelt.damage = SMELL_FRESH, e.damage end,
    -- The slice has no rest (specs/controls-and-hud.md): the rest key and a
    -- bed alike close at once, before any hour passes.
    UiModeChanged = function(e)
      if e.newMode == 'Rest' then
        I.UI.removeMode('Rest')
        print('DATUM_REST closed')
      end
    end,
  },
  engineHandlers = {
    onFrame = function(dt) if dt > 0 then updateDodge(dt) end end,
    onInit = applyControlRules,
    onSave = function() return Current.ref(def) end,
    onLoad = function(data)
      def = Current.fromSave(data)
      applyControlRules()
    end,
    onActive = applyControlRules,
    onUpdate = function(dt)
      keepThirdPerson()
      if packWait > 0 then
        packWait = packWait - dt
      elseif not packWorn or packFirstPerson ~= (camera.getMode() == camera.MODE.FirstPerson) then
        wearPack()
      end
      if dt <= 0 then return end
      -- The frame it moved in counts once its hits have been judged.
      if dodge and dodge.pace then dodge.t = dodge.t + dt end
      updateCrouch()
      footsteps(dt)
      reportSpawnSight(dt)
      reportTrapSight(dt)
      updateSnare(dt)
      updateSmell(dt)
      rest(dt)
      if refill > 0 then refill = loadPistol() and 0 or refill - dt end
    end,
  },
}
