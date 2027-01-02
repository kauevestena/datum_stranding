-- Mission coordinator (global, M0b.3): owns the mission state of the pure
-- domain (domain/mission.lua), feeds it the player's position and actions
-- every frame, runs its commands and keeps it in the save. It also decides
-- whether the engine may save: manual saves are accepted only while the
-- player is protected (specs/field-mission.md#saving).
--
-- The engine refuses every save, quick save and menu save alike, while the
-- CharGenState global is not -1 (M0b.3). The template's start script used to
-- reset it to -1; the generated addon overrides that (tools/gen_valley.py),
-- so this script owns the value: -1 inside the refuge, 1 outside.
--
-- M2.1: the deployed base stands on B01 while the mission says it is out of
-- the pack, and the player's HUD (scripts/datum/hud.lua) gets the progress
-- bar every frame it shows, the events and each command's result.
--
-- M2.3: the base receiver is an item in the player's pack while the base is
-- carried: Install needs it, it leaves the pack once, and a restored entry
-- checkpoint puts it back. The entry checkpoint (mission start) and the
-- active-base checkpoint (activation) are also written as autosaves, by the
-- menu script (scripts/datum/menu.lua), with the save gate held open until
-- the save is written.
--
-- M3.1: a command sees the same running state as the update, so Observe
-- while running is refused with its reason.
--
-- M3.2: activating a clue prop (an activator at a clue's position) collects
-- the clue; the player's journal (scripts/datum/journal.lua) gets the found
-- clues, and a truth mission's sites seen (C4.3b), whenever they change and
-- after a load.
--
-- M4a.1: the mission keeps a copy of the field kit (the rounds and the cleared
-- brush, scripts/datum/field.lua) so each checkpoint stores it. A lethal hit
-- (scripts/datum/player.lua) incapacitates the player: the domain restores the
-- latest checkpoint, and this script puts the world back to it: the player at
-- its spawn, the kit, the base and every ant of the level at its patrol start.
--
-- M4b.2: on Survival the domain sets each selected trap once the player
-- cannot see its site (the player script reports which sites are in view),
-- and a trap the player steps into snares them: its damage, the hold and its
-- noise are the player script's to apply (DatumSnared).
--
-- C1.3b: the mission is the current one (scripts/datum/current.lua), Relay
-- Valley on a new game. DatumStartMission { missionId } starts another: a
-- fresh mission state at the same level with the same surveyor, the base
-- back in the pack, and DatumMissionSet sent to the global scripts and the
-- player so each moves to it. A load restores the saved mission's
-- definition before its state.
--
-- C1.4: the mission's theory panels (domain/teaching.lua) are stepped here
-- with the player's position, the events of the update and of the commands
-- since, and the Observe rejections; the panels due go to the journal
-- (DatumTheory). Their state is saved beside the mission's but is no part of
-- it, so a checkpoint restore shows no panel again.
--
-- C6.8: in the breach mission (specs/breach.md) the domain's attack gets
-- where the people and the creatures near the Surveyor really are in each
-- update (`attack`), from scripts/datum/attack.lua, which draws them as its
-- events and its state say, and each creature the Surveyor brings down
-- (BREACH_DOWN). E at the beacon or at an ammunition box is the survey action
-- there; a box's rounds and first aid are handed over here. While the lamps
-- are out the player's scripts know there is no refuge (DatumDark).
--
-- C5.8b: in the final mission (specs/divide.md) the domain's duel gets
-- where Kauê stands in each update and command (`kaue`), from
-- scripts/datum/divide.lua, which puts his figure where the duel's events
-- say; the Surveyor's hits on him come back from his own script
-- (scripts/datum/kaue.lua) as KAUE_HIT, and the RTK panel reads JAMMED while
-- his shield jams the solution. E by him once he is down is KNEEL.
local core = require('openmw.core')
local I = require('openmw.interfaces')
local types = require('openmw.types')
local util = require('openmw.util')
local world = require('openmw.world')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local M = require('domain.mission')
local HUD = require('domain.hud')
local T = require('domain.teaching')
local Tr = require('domain.truths')
local Ou = require('domain.outsider')
local At = require('domain.attack')
local Du = require('domain.duel')
local Sp = require('domain.spoof')
local Current = require('scripts.datum.current')
local Content = require('domain.validate')
local def = Current.default()

-- M6.6 (N07): the mission definition is checked before play. Content that
-- fails starts no mission: no state, no saving, and the player is shown the
-- first error (scripts/datum/hud.lua) instead.
local contentOk, contentError
local function checkContent()
  local ok, errors = Content.validate(def)
  contentOk, contentError = ok, not ok and tostring(errors[1]) or nil
  print(('DATUM_CONTENT ok=%s errors=%d%s mission=%s'):format(tostring(ok), ok and 0 or #errors,
    contentError and (' first=' .. contentError) or '', tostring(def.missionId)))
end
checkContent()
local contentShown = false
-- N06: a save this version cannot continue (another save version, another
-- mission) starts no mission either; the player is told why.
local loadRefused = nil

local CAN_SAVE, CANNOT_SAVE = -1, 1

local state = nil
local commandId = 0
local dodging, damaged, incapacitated = false, false, false
local allowed = nil   -- the CharGenState last written
local station = nil   -- the deployed base on B01
local barShown = false
local panelSent = nil -- the last RTK panel and pending line sent, as a signature
local hunchSent = nil -- the trap the hunch last showed (M4b.3)

local STATION = 'ds_base_station'
local BASE_ITEM = 'ds_base_receiver'
local AUTOSAVE_WAIT = 3   -- seconds the gate stays open for a checkpoint autosave
local lastBase = nil      -- the base state the pack was last synced to
local entrySaved = false  -- the entry checkpoint's autosave was requested
local autosave = nil      -- { checkpoint, left } while a checkpoint autosave is pending
local seenTraps = nil     -- the trap sites in view, from the player script
local lastX = nil         -- the player's position last update (ENU), for the velocity
local MAX_MPS = 10        -- a faster step is a teleport, not a velocity
local VEL_TAU = 0.25      -- seconds the velocity is smoothed over: one frame's step read a 1.6 m/s walk as up to 1.75
local smoothV = { 0, 0 }

-- Until the player script has reported, every site counts as in view.
-- These tables follow the definition (useDefinition, below).
local ALL_SEEN, TRAP_CENTRE, FACING = {}, {}, {}

local function enu(p) return V.toEnu({ p.x, p.y, p.z }, def) end

-- Running: faster than halfway between the fixture's walk and run speeds.
local function isRunning(player)
  return types.Actor.getCurrentSpeed(player) / ENU.UNITS_PER_METRE
    > (def.encounter.player.walkMps + def.encounter.player.runMps) / 2
end
local function weaponDrawn(player)
  return types.Actor.getStance(player) ~= types.Actor.STANCE.Nothing
end

local function publish(player, events)
  if player and #events > 0 then player:sendEvent('DatumMissionEvents', { events = events }) end
  for _, e in ipairs(events) do
    print(('DATUM_MISSION event=%s%s'):format(e.type, e.cause and (' cause=' .. e.cause) or ''))
  end
  if I.DatumSnares then I.DatumSnares.hear(events) end
end

-- Saving is allowed exactly while the player is protected, or while a
-- checkpoint autosave is being written.
local function updateSaving(player)
  -- No mission (content that failed its check, a save this version refused):
  -- no save either, so the refused save is not overwritten by an empty one.
  local value = state and (autosave or M.canSave(def, V.enuOf(player, def), state)) and CAN_SAVE or CANNOT_SAVE
  if value == allowed then return end
  world.mwscript.getGlobalVariables(player).chargenstate = value
  allowed = value
end

-- The base stands on B01 exactly while it is out of the pack: deployed,
-- initializing or active. A restored entry checkpoint puts it back.
local function syncStation()
  local out = state.base.state ~= 'CARRIED'
  if station and not station:isValid() then station = nil end
  if out and not station then
    station = world.createObject(STATION)
    local p = V.toEngine(def.base.markM, def)
    local cx, cy = ENU.cellOf(p)
    station:teleport(world.getExteriorCell(cx, cy), util.vector3(p[1], p[2], p[3]))
  elseif station and not out then
    station:remove()
    station = nil
  end
end

-- The base receiver is in the pack exactly while the base is carried. It
-- leaves the pack when the base deploys and comes back when a restored
-- entry checkpoint carries the base again; a dropped receiver is not replaced.
local function syncPack(player)
  local s = state.base.state
  local inv = types.Actor.inventory(player)
  if s ~= 'CARRIED' then
    local item = inv:find(BASE_ITEM)
    if item then item:remove() end
  elseif lastBase and lastBase ~= 'CARRIED' and inv:countOf(BASE_ITEM) == 0 then
    world.createObject(BASE_ITEM):moveInto(inv)
  end
  lastBase = s
end

-- A checkpoint's autosave: the gate opens, the menu script saves and says so.
local function requestAutosave(player, checkpoint)
  autosave = { checkpoint = checkpoint, left = AUTOSAVE_WAIT }
  updateSaving(player)
  -- The mission's own name for the checkpoint, if it has one (domain/campaign.lua).
  local entry = Current.entry(def.missionId)
  local keys = entry and entry.texts and entry.texts.checkpointKeys
  player:sendEvent('DatumAutosave', { checkpoint = checkpoint, labelKey = keys and keys[checkpoint] })
  print('DATUM_CHECKPOINT request checkpoint=' .. checkpoint)
end

local function updateAutosave(dt)
  if not autosave then return end
  autosave.left = autosave.left - dt
  if autosave.left <= 0 then
    print('DATUM_CHECKPOINT autosave checkpoint=' .. autosave.checkpoint .. ' ok=false why=timeout')
    autosave = nil
  end
end

-- The found clue IDs, in fixture order.
local function foundClues()
  local ids = {}
  for _, k in ipairs(def.clues) do
    if state.clues[k.id] then ids[#ids + 1] = k.id end
  end
  return ids
end
-- The theory panels: their state, and what the commands added since the
-- last update.
local teach = T.new()
local teachEvents, teachRejections = {}, {}
local theorySent = nil
local function noteTeaching(action, result)
  for _, e in ipairs(result.events or {}) do teachEvents[#teachEvents + 1] = e end
  if action == 'OBSERVE' and not result.ok and not result.ignored and result.reason then
    teachRejections[#teachRejections + 1] = result.reason
  end
end
local function stepTeaching(player, X, events)
  for _, e in ipairs(events) do teachEvents[#teachEvents + 1] = e end
  local due = T.step(teach, def, { X = X, events = teachEvents, rejections = teachRejections })
  teachEvents, teachRejections = {}, {}
  for _, id in ipairs(due) do print('DATUM_THEORY due id=' .. id) end
  if #due > 0 or not theorySent then
    theorySent = true
    player:sendEvent('DatumTheory', { due = due, shown = T.shownIds(teach, def) })
  end
end

local journalSent = nil
local function sendJournal(player)
  local ids = foundClues()
  -- C3.4: a special mission's video, once watched, adds its lore entry.
  local watched = state.story ~= nil and state.story.watched
  -- C4.3b: a truth mission's sites seen so far (domain/truths.lua).
  local seen = state.truths and Tr.seenIds(def, state.truths) or nil
  local sig = table.concat(ids, ',') .. (watched and ';watched' or '') .. (seen and (';' .. table.concat(seen, ',')) or '')
    .. (state.truths and state.truths.solved and ';solved' or '')
    .. (state.suspicion and state.suspicion.raised and ';suspicion' or '')
  if sig == journalSent then return end
  journalSent = sig
  player:sendEvent('DatumJournal', { clues = ids, story = state.story and { watched = watched } or nil, truths = seen,
    solved = state.truths and state.truths.solved == true,
    -- C6.7: mission 8's suspicion, once raised (domain/suspicion.lua).
    suspicion = state.suspicion and state.suspicion.raised or nil })
end

-- What the pack status and the map need (M3.3, domain/plan.lua), sent when it
-- changes: the phase, the base, the ledger and whether corrections reach the
-- player. The player script reads its own position for the baseline. After
-- delivery it carries the frozen report, for the debrief (M5.1).
local planSent = nil
local function sendPlan(player, coverage)
  local status = M.jammed(state) and 'JAMMED' or coverage and coverage.status or 'NO_BASE'
  -- C5.11b: how far the counterfeit has walked the fix, to the metre, and
  -- the spoofer the map marks once the filter has locked (domain/spoof.lua).
  local fix = Sp.fix(def, state.spoof)
  -- C6.9: the jam turned on the pack: it puts the Surveyor anywhere.
  local wild = M.jammed(state) and Du.nonsense(def, state.duel)
  if wild then fix = { offsetM = wild.offsetM } end
  local sig = table.concat({ state.phase, state.base.state, state.observationCount, status,
    fix and ('%.0f,%.0f'):format(fix.offsetM[1], fix.offsetM[2]) or '-',
    fix and fix.spoofer and tostring(fix.spoofer.found) or '-',
    state.suspicion and tostring(state.suspicion.raised) or '-' }, '|')
  if sig == planSent then return end
  planSent = sig
  local obs = {}
  for id, o in pairs(state.observations) do
    obs[id] = { class = o.class, H = o.H, V = o.V, baselineM = o.baselineM }
  end
  player:sendEvent('DatumPlan', { phase = state.phase, base = { state = state.base.state },
    observations = obs, observationCount = state.observationCount, coverage = { status = status },
    fix = fix, report = state.report,
    suspicion = state.suspicion and { raised = state.suspicion.raised } or nil,
    -- The debrief's line on what the Surveyor decided in the basement (C6.4).
    echoKey = state.report and I.DatumCampaign and I.DatumCampaign.echo(state.missionId, 'report') or nil })
end

-- The protagonist (M5.2): sent on the first frame of a game, after a load
-- and when it is chosen; nil asks the player script to offer the choice.
-- Each surveyor wears their body (A03) as clothing the player script keeps
-- on (scripts/datum/protagonist.lua); it comes with the choice and stays in
-- the save.
local protagonistSent = nil
local BODY = { masc = 'ds_surveyor_a', fem = 'ds_surveyor_b' }
local function sendProtagonist(player)
  local now = state.protagonist or 'none'
  if now == protagonistSent then return end
  protagonistSent = now
  local inv = types.Actor.inventory(player)
  if BODY[now] and inv:countOf(BODY[now]) == 0 then
    world.createObject(BODY[now]):moveInto(inv)
  end
  player:sendEvent('DatumProtagonist', { gender = state.protagonist })
end

-- The bottom-centre bar: every frame while it shows, once when it goes.
local function sendProgress(player)
  local bar = HUD.progress(state, def)
  if bar or barShown then player:sendEvent('DatumHudProgress', { bar = bar }) end
  barShown = bar ~= nil
end

-- The RTK panel and the pending IDs (M2.2): sent when what they show changes.
-- C5.8b: JAMMED while Kauê's shield jams the solution.
local function sendPanel(player, coverage)
  local rtk = HUD.rtkPanel(state, def, coverage, M.jammed(state), M.satellites(state, def))
  local pendingKey, pendingArgs = HUD.pending(state, def)
  local sig = rtk and table.concat({ rtk.status, tostring(rtk.args.h), tostring(rtk.args.v),
    rtk.base and rtk.base.key or '-', rtk.base and rtk.base.args.d and ('%.1f'):format(rtk.base.args.d) or '-',
    rtk.base and tostring(rtk.base.args.n) or '-', rtk.satellites and tostring(rtk.satellites.n) or '-' }, '|')
    or 'hidden'
  sig = sig .. '|' .. pendingKey .. '|' .. tostring(pendingArgs.ids)
  if sig == panelSent then return end
  panelSent = sig
  player:sendEvent('DatumHudPanel', { rtk = rtk, pendingKey = pendingKey, pendingArgs = pendingArgs })
end

-- The hunch (M4b.3): the trap it shows, when that changes, and each trap it
-- fires for. The HUD reads its own position and the camera for the arc's
-- direction and the chevrons, and plays the hiss when it fires.
local function sendHunch(player, events, X)
  local id = state.traps and state.traps.shownId or nil
  local fired = {}
  for _, e in ipairs(events) do
    if e.type == 'HUNCH' then
      local c = TRAP_CENTRE[e.trapId]
      local s = math.sqrt((c[1] - X[1]) ^ 2 + (c[2] - X[2]) ^ 2) - def.encounter.trap.triggerRadiusM
      print(('DATUM_HUNCH fired id=%s s=%.2f at=%.2f,%.2f'):format(e.trapId, s, X[1], X[2]))
      fired[#fired + 1] = { id = e.trapId, center = c, s = s }
    end
  end
  if id == hunchSent and #fired == 0 then return end
  hunchSent = id
  player:sendEvent('DatumHudHunch', { shown = id and { id = id, center = TRAP_CENTRE[id] } or nil, fired = fired,
    radius = def.encounter.trap.triggerRadiusM })
end

-- Where a restore puts the player, facing the way they will go: from the
-- road towards the clearing, from the clearing towards the first point
-- (FACING, set by useDefinition).

-- The tables that follow the definition.
local function useDefinition(d)
  def = d
  ALL_SEEN, TRAP_CENTRE = {}, {}
  for _, site in ipairs(def.layout.trapSites) do
    ALL_SEEN[site.id] = true
    TRAP_CENTRE[site.id] = site.centerM
  end
  FACING = { ENTRY = def.clearing.centerM, ACTIVE_BASE = def.points[1].markM }
  if def.attack then FACING.BREACH, FACING.BEACON = def.attack.beacon.positionM, def.attack.beacon.positionM end
end
useDefinition(def)

local lastRestore = nil   -- the last CHECKPOINT_RESTORED event, for probes
local function restoreWorld(player, e)
  lastRestore = e
  local p = V.toEngine(e.spawnM, def)
  local cx, cy = ENU.cellOf(p)
  player:teleport(world.getExteriorCell(cx, cy), util.vector3(p[1], p[2], p[3] + 100), {
    onGround = true,
    rotation = util.transform.rotateZ(V.yawTowards(e.spawnM, FACING[e.checkpoint] or def.clearing.centerM)),
  })
  if I.DatumField then I.DatumField.restore(player, e.brushCleared or {}, e.ammo) end
  -- A sleeper that a reading woke is awake at a checkpoint after it (domain/lastjob.lua).
  if I.DatumEncounter then I.DatumEncounter.resetPatrols(state.observationCount > 0) end
  if I.DatumHarmless then I.DatumHarmless.reset() end
  player:sendEvent('DatumRestored', { checkpoint = e.checkpoint, lost = e.lost })
  print(('DATUM_RECOVERY restored checkpoint=%s lost=%d ammo=%d epoch=%d incapacitations=%d'):format(
    e.checkpoint, e.lost, e.ammo, state.epoch, state.incapacitations))
end

-- C6.8: the attack's events: its figures' (scripts/datum/attack.lua), and
-- what an ammunition box gives.
local function attackEvents(events)
  if not (state and state.attack and I.DatumAttack) then return end
  I.DatumAttack.events(def, state.attack, events)
  for _, e in ipairs(events) do
    local player = world.players[1]
    if e.type == 'BOX_OPENED' and player then
      I.DatumField.setRounds(player, e.rounds)
      player:sendEvent('DatumRefill', { health = e.health })
    end
    if e.type == 'BREACH_SIGHTED' then print('DATUM_BREACH sighted') end
  end
end

-- C7.1b: a bag searched (domain/supply.lua): its bullets go in the pack.
local function supplyEvents(events)
  for _, e in ipairs(events) do
    local player = world.players[1]
    if e.type == 'SUPPLY_TAKEN' and player then
      I.DatumField.setRounds(player, e.rounds)
      player:sendEvent('DatumRefill', {})
      print(('DATUM_SUPPLY taken id=%s found=%d rounds=%d'):format(e.supplyId, e.found, e.rounds))
    end
  end
end

-- C7.7: the uncle's last job (domain/lastjob.lua): his pouch's bullets go in
-- the pack, and the first reading wakes what sleeps there.
local function lastjobEvents(events)
  for _, e in ipairs(events) do
    local player = world.players[1]
    if e.type == 'KEEPSAKE_TAKEN' and player then
      I.DatumField.setRounds(player, e.rounds)
      player:sendEvent('DatumRefill', {})
      print(('DATUM_LASTJOB event=%s found=%d rounds=%d'):format(e.type, e.found, e.rounds))
    end
    if e.type == 'SLEEPER_CALLED' and I.DatumEncounter then I.DatumEncounter.wake(e.at) end
  end
end

-- C6.8: whether the lamps are out, for the player's scripts: no refuge; and
-- C6.9, whether its light heals (not while Kauê stands with his shield whole).
local darkSent = nil
local function sendDark(player)
  local dark = At.dark(state.attack)
  local heals = Du.heals(state.duel)
  local now = tostring(dark) .. tostring(heals)
  if now == darkSent then return end
  darkSent = now
  player:sendEvent('DatumDark', { dark = dark, heals = heals })
end

-- The selected traps, for the log: each with set or waiting.
local function printTraps(why)
  local parts = {}
  for _, id in ipairs(state.armedTraps) do
    parts[#parts + 1] = id .. ((state.traps.waiting or {})[id] and ':waiting' or ':set')
  end
  print(('DATUM_TRAP selection why=%s epoch=%d traps=%s'):format(why, state.epoch, table.concat(parts, ',')))
end

-- C5.8b: Kauê, through scripts/datum/divide.lua: where he stands (ENU), or
-- nil; the duel's events for his figure.
local function kaueAt()
  return state and state.duel and I.DatumDivide and I.DatumDivide.position(def) or nil
end
local function duelEvents(events)
  if not (state and state.duel and I.DatumDivide) then return end
  I.DatumDivide.events(def, events)
  for _, e in ipairs(events) do
    if e.type == 'KAUE_CAME' or e.type == 'KAUE_JAMMED' or e.type == 'SHIELD_BROKEN' or e.type == 'KAUE_DOWN'
      or e.type == 'KAUE_RESET' or e.type == 'KAUE_WITHDRAWN' or e.type == 'ACCOUNT_STARTED' or e.type == 'JAM_STARTED' then
      print(('DATUM_DIVIDE event=%s%s'):format(e.type, e.broken ~= nil and (' broken=' .. tostring(e.broken)) or ''))
    end
  end
end

-- C6.5: the outsider of mission 6 (domain/outsider.lua): her figure hears
-- of her events (scripts/datum/outsider.lua), and her talk opens its window.
local function outsiderEvents(events)
  if not (state and state.outsider) then return end
  for _, e in ipairs(events) do
    if e.outsiderId then
      print(('DATUM_OUTSIDER event=%s id=%s'):format(e.type, e.outsiderId))
      if e.type == 'TALK_STARTED' and world.players[1] then
        world.players[1]:sendEvent('DatumTalk', { kind = 'outsider', keys = Ou.pageKeys(def), canLeave = true,
          speakerKey = ('story.outsider.%s.speaker'):format(e.outsiderId) })
      end
    end
  end
  if I.DatumOutsider then I.DatumOutsider.events(def, events) end
end
-- Whether a creature is after the Surveyor now.
local AFTER = { pursue = true, attack = true }
local function pursued()
  if not I.DatumEncounter then return false end
  for id, ant in pairs(I.DatumEncounter.ants()) do
    if AFTER[I.DatumEncounter.mode(id)] and ant:isValid() and not types.Actor.isDead(ant) then return true end
  end
  return false
end

-- C5.10: the spoof and the filter (domain/spoof.lua), missions 5 and 10, for
-- the probes. The solution check's window (scripts/datum/check.lua, C5.11)
-- is asked for while the check is open, once per opening and per load, and
-- told when it is over. The window pauses the game, so this runs whatever
-- the frame's time.
local checkSent = false
local function sendCheck(player)
  local open = state.spoof ~= nil and state.spoof.checkOpen == true
  if open == checkSent then return end
  checkSent = open
  player:sendEvent('DatumCheck', { missionId = state.missionId, check = Sp.check(def, state.spoof, state.difficulty) })
end
local function spoofEvents(events)
  if not (state and state.spoof) then return end
  for _, e in ipairs(events) do
    if e.type == 'SPOOF_STARTED' or e.type == 'SPOOF_HINT' or e.type == 'CHECK_OPENED' or e.type == 'CHECK_CLOSED'
      or e.type == 'FILTER_LOCKED' or e.type == 'FILTER_MISSED' or e.type == 'SPOOFER_FOUND' or e.type == 'SPOOF_RESET' then
      print(('DATUM_SPOOF event=%s%s'):format(e.type, e.misses ~= nil and (' misses=' .. e.misses) or ''))
    end
  end
end

-- C5.8c: the account's window while the Surveyor kneels by Kauê and it is
-- not over (scripts/datum/talk.lua), and the game's end once it is
-- (scripts/datum/ending.lua): each asked for once per load. Both pause the
-- game, so this runs whatever the frame's time.
local accountSent, finaleSent = false, false
local function sendEnding(player)
  local du = state.duel
  if du and du.kneeled and not du.ended and not accountSent then
    accountSent = true
    -- With the page on what the Surveyor did with the drive (C6.4).
    local keys = I.DatumCampaign.accountKeys(state.missionId, def.duel.accountPages)
    player:sendEvent('DatumTalk', { kind = 'account', speakerKey = 'story.divide.account.speaker', keys = keys })
    print(('DATUM_DIVIDE account asked pages=%d'):format(#keys))
  end
  if state.phase == 'FINALE' and not finaleSent then
    finaleSent = true
    -- C5.9: a save made once the campaign is over goes to the title screen.
    local camp = I.DatumCampaign and I.DatumCampaign.record()
    if camp and camp.stage == 'ENDED' then
      player:sendEvent('DatumTitle', {})
      print('DATUM_DIVIDE title asked')
    else
      player:sendEvent('DatumFinale', {})
      print('DATUM_DIVIDE finale asked')
    end
  end
end

local command   -- a player action (below); the update reports the breach's defeats with it

local function onUpdate(dt)
  local player = world.players[1]
  if player and (contentError or loadRefused) and not contentShown then
    contentShown = true
    if contentError then
      player:sendEvent('DatumBlocked', { key = 'content.invalid', args = { error = contentError } })
    else
      player:sendEvent('DatumBlocked', { key = loadRefused == 'WRONG_MISSION' and 'save.refused.mission'
        or 'save.refused.version' })
    end
  end
  if player and not state then updateSaving(player) end
  if not player or not state then return end
  if not entrySaved then
    entrySaved = true
    requestAutosave(player, 'ENTRY')
  end
  updateAutosave(dt)
  updateSaving(player)
  syncStation()
  syncPack(player)
  sendEnding(player)
  sendCheck(player)
  if dt <= 0 then return end
  if I.DatumField then M.syncKit(state, I.DatumField.rounds(player), I.DatumField.clearedSet()) end
  local X = V.enuOf(player, def)
  if lastX then
    local step = { (X[1] - lastX[1]) / dt, (X[2] - lastX[2]) / dt }
    if step[1] * step[1] + step[2] * step[2] > MAX_MPS * MAX_MPS then
      smoothV = { 0, 0 }
    else
      local k = math.min(1, dt / VEL_TAU)
      smoothV = { smoothV[1] + (step[1] - smoothV[1]) * k, smoothV[2] + (step[2] - smoothV[2]) * k }
    end
  end
  lastX = X
  local v = { smoothV[1], smoothV[2] }
  -- C6.8: a creature of the attack found dead is reported before the update.
  if state.attack and I.DatumEncounter then
    local dead = {}
    for id, ant in pairs(I.DatumEncounter.raiders()) do
      if ant:isValid() and types.Actor.isDead(ant) then dead[#dead + 1] = id end
    end
    for _, id in ipairs(dead) do
      if state.attack.creatures[id] then command({ action = 'BREACH_DOWN', targetId = id }) end
      I.DatumEncounter.buryRaider(id)
    end
  end
  local events, coverage = M.update(state, def, {
    dt = dt, X = X, running = isRunning(player), dodging = dodging,
    weaponDrawn = weaponDrawn(player), damaged = damaged, incapacitated = incapacitated,
    velocityEN = v, seenTraps = seenTraps or ALL_SEEN,
    -- In an interior V.enuOf puts the player in the middle of the refuge: sight nothing from there.
    indoors = player.cell ~= nil and not player.cell.isExterior,
    attack = I.DatumAttack and I.DatumAttack.input(def, state.attack) or nil,
    kaue = kaueAt(),
  })
  local wasIncapacitated = incapacitated
  damaged, incapacitated = false, false
  publish(player, events)
  local restoredNow = false
  for _, e in ipairs(events) do
    if e.type == 'CHECKPOINT_CREATED' then requestAutosave(player, e.checkpoint) end
    if e.type == 'CHECKPOINT_RESTORED' then restoreWorld(player, e) restoredNow = true lastX = nil end
    if e.type == 'TRAP_SET' then print('DATUM_TRAP set id=' .. e.trapId) end
    if e.type == 'TRAP_TRIGGERED' then
      local trap = def.encounter.trap
      print(('DATUM_TRAP triggered id=%s at=%.2f,%.2f'):format(e.trapId, X[1], X[2]))
      player:sendEvent('DatumSnared', { trapId = e.trapId, damage = trap.damage, seconds = trap.immobiliseSeconds })
    end
  end
  attackEvents(events)
  if I.DatumAttack then I.DatumAttack.sync(def, state.attack, X, dt) end
  sendDark(player)
  duelEvents(events)
  spoofEvents(events)
  outsiderEvents(events)
  if I.DatumOutsider then I.DatumOutsider.sync(def, state.outsider) end
  if I.DatumSupply then I.DatumSupply.sync(def, state.supplies) end
  if I.DatumSnares then I.DatumSnares.sync(def, state, player) end
  lastjobEvents(events)
  if I.DatumLastJob then I.DatumLastJob.sync(def, state.lastjob) end
  if I.DatumDivide then I.DatumDivide.sync(def, state.duel, state.difficulty, dt) end
  if restoredNow and state.difficulty == 'survival' then printTraps('restore') end
  -- After the report there is no checkpoint to return to (M5): the player
  -- only gets their health back.
  if wasIncapacitated and not restoredNow then player:sendEvent('DatumRestored', {}) end
  syncStation()
  syncPack(player)
  sendProgress(player)
  sendPanel(player, coverage)
  sendHunch(player, events, X)
  stepTeaching(player, X, events)
  sendJournal(player)
  sendPlan(player, coverage)
  sendProtagonist(player)
end

-- A player action: { action = 'INSTALL' | 'OBSERVE' | 'SUBMIT' | ..., targetId }.
function command(e)
  local player = world.players[1]
  if not player or not state then return end
  commandId = commandId + 1
  local result = M.command(state, def,
    { missionId = state.missionId, epoch = state.epoch, id = commandId, action = e.action, targetId = e.targetId, order = e.order,
      at = e.at, t = e.t },
    { X = V.enuOf(player, def), weaponDrawn = weaponDrawn(player), running = isRunning(player), dodging = dodging,
      kaue = kaueAt(), pursued = state.outsider ~= nil and pursued() })
  print(('DATUM_MISSION command=%s ok=%s reason=%s'):format(e.action, tostring(result.ok), tostring(result.reason)))
  publish(player, result.events)
  attackEvents(result.events)
  duelEvents(result.events)
  spoofEvents(result.events)
  outsiderEvents(result.events)
  supplyEvents(result.events)
  lastjobEvents(result.events)
  noteTeaching(e.action, result)
  syncStation()
  player:sendEvent('DatumCommandResult', { action = e.action, ok = result.ok, reason = result.reason,
    ignored = result.ignored, pointId = result.pointId, missing = result.missing })
  return result
end

-- A clue prop stands on its clue's position: the clue there, or nil.
local function clueAt(object)
  local X = enu(object.position)
  for _, k in ipairs(def.clues) do
    local p = k.positionM
    if math.abs(X[1] - p[1]) < 0.5 and math.abs(X[2] - p[2]) < 0.5 then return k end
  end
  return nil
end

-- C3.4: a special mission's story props (specs/watchpost.md#the-story): a
-- crew member's body on its position, and the terminal on its own. Returns
-- the command E on it sends, or nil.
local function storyAt(object)
  local s = def.story
  if not s then return nil end
  local X = enu(object.position)
  local function on(p) return math.abs(X[1] - p[1]) < 0.5 and math.abs(X[2] - p[2]) < 0.5 end
  for _, c in ipairs(s.crew) do
    if on(c.positionM) then return { action = 'FIND_BODY', targetId = c.id } end
  end
  if on(s.terminalM) then return { action = 'PLAY_DRIVE' } end
  return nil
end

-- E on a clue prop is the engine's own activation (outside survey context).
I.Activation.addHandlerForType(types.Activator, function(object, actor)
  if not state or not types.Player.objectIsInstance(actor) then return end
  local story = storyAt(object)
  if story then
    local result = command(story)
    if result then print(('DATUM_STORY %s target=%s ok=%s reason=%s'):format(story.action, tostring(story.targetId),
      tostring(result.ok), tostring(result.reason))) end
    sendJournal(actor)
    return false
  end
  local clue = clueAt(object)
  if not clue then return end
  local result = command({ action = 'COLLECT_CLUE', targetId = clue.id })
  sendJournal(actor)
  -- Found now or before, the clue opens at its journal entry.
  if result and (result.ok or result.reason == 'ALREADY_RECORDED') then
    actor:sendEvent('DatumJournalOpen', { entry = clue.id })
  end
  return false
end)

-- E, the survey action (specs/controls-and-hud.md#input-arbitration): the
-- domain names the action for where the player stands; outside survey
-- context E is only the native activation, and nothing happens here.
local function surveyAction()
  local player = world.players[1]
  if not player or not state then return end
  local action, targetId = M.surveyAction(state, def, V.enuOf(player, def), kaueAt())
  if action == 'INSTALL' and types.Actor.inventory(player):countOf(BASE_ITEM) == 0 then
    player:sendEvent('DatumHudMessage', { key = 'hud.message.baseNotInPack' })
    return
  end
  if action then command({ action = action, targetId = targetId }) end
end

-- Every per-mission sync starts again: the HUD, pack, journal and plan are
-- sent afresh and the next update writes the save gate.
local function resetSync()
  autosave = nil
  dodging, damaged, incapacitated, allowed, barShown, panelSent, journalSent = false, false, false, nil, true, nil, nil
  protagonistSent = nil
  planSent, hunchSent = nil, nil
  seenTraps, lastX = nil, nil
  teachEvents, teachRejections, theorySent = {}, {}, nil
  darkSent = nil
  accountSent, finaleSent, checkSent = false, false, false
end

-- A new mission (C1.3b): its definition, checked before play, and a fresh
-- state at the current level with the same surveyor, and the mission's own
-- rounds in the pack (C5.4b). The base goes back in the pack and the entry
-- checkpoint is written once the player is there.
local function startMission(e)
  local nextDef = Current.load(e.missionId, e.baseId)
  if not nextDef then
    print('DATUM_MISSION start refused mission=' .. tostring(e.missionId))
    return
  end
  local level = state and state.difficulty or nil
  local protagonist = state and state.protagonist or nil
  if station and station:isValid() then station:remove() end
  station = nil
  useDefinition(nextDef)
  checkContent()
  -- C7.7: with the bullets that a closed job puts in every later pack.
  state = contentOk and M.new(def, { difficulty = level, extraRounds = e.extraRounds }) or nil
  if state then state.protagonist = protagonist end
  -- C5.4b: each mission's kit is handed over with its own rounds (the
  -- breach's twelve), as its entry checkpoint keeps them, whatever the last
  -- mission left in the pack.
  if state and I.DatumField then
    for _, player in ipairs(world.players) do I.DatumField.setRounds(player, state.player.ammo) end
  end
  teach = T.new()
  -- syncPack puts the receiver back in the pack when the base was out.
  lastBase = lastBase or 'CARRIED'
  commandId, entrySaved, lastRestore = 0, false, nil
  resetSync()
  contentShown = false
  print(('DATUM_MISSION started mission=%s level=%s'):format(def.missionId, state and state.difficulty or '-'))
  core.sendGlobalEvent('DatumMissionSet', Current.ref(def))
  for _, player in ipairs(world.players) do player:sendEvent('DatumMissionSet', Current.ref(def)) end
end

return {
  interfaceName = 'DatumMission',
  interface = {
    -- The live state, for probes and HUD adapters: read it, never change it.
    state = function() return state end,
    -- The deployed base on B01, or nil while it is in the pack.
    station = function() return station end,
    -- The last checkpoint restore's event (checkpoint, lost, ammo, brush), or nil.
    lastRestore = function() return lastRestore end,
    -- The current mission's definition (C1.3b).
    definition = function() return def end,
    -- The theory panels shown in this mission, in definition order (C1.5).
    theoryShown = function() return T.shownIds(teach, def) end,
    -- C5.9: a checkpoint autosave asked by the campaign (ENDED).
    autosave = function(checkpoint)
      local player = world.players[1]
      if player and state then requestAutosave(player, checkpoint) end
    end,
  },
  engineHandlers = {
    onInit = function() if contentOk then state = M.new(def) end end,
    onUpdate = onUpdate,
    onPlayerAdded = function(player) allowed = nil updateSaving(player) end,
    -- A body dropped from the engine's inventory goes back in the pack, where
    -- the player script puts it on again.
    onObjectActive = function(object)
      if (object.recordId == BODY.masc or object.recordId == BODY.fem) and world.players[1] then
        print('DATUM_PROTAGONIST body returned ' .. object.recordId)
        object:moveInto(types.Actor.inventory(world.players[1]))
      end
    end,
    onSave = function()
      if not state then return nil end
      return { mission = M.save(state), commandId = commandId, station = station, lastBase = lastBase,
        entrySaved = entrySaved, teaching = teach, baseId = def.chosenBaseId }
    end,
    onLoad = function(data)
      -- The saved mission's definition first (C1.3b); a save of a mission
      -- this version does not know is refused below.
      local saved = data and data.mission and data.mission.missionId
      local savedDef = saved and Current.load(saved, data.baseId)
      if savedDef and savedDef ~= def then
        useDefinition(savedDef)
        checkContent()
      end
      if not contentOk then return end
      local events
      state, events = M.load(def, data and data.mission)
      if not state then
        print('DATUM_MISSION load refused reason=' .. tostring(events))
        if data and data.mission then
          -- The mission in the save cannot be continued: no mission now.
          loadRefused, contentShown, allowed = tostring(events), false, nil
          return
        end
        -- A save from before the mission had any state: a new mission.
        state, events = M.new(def), {}
      end
      commandId = data and data.commandId or 0
      station = data and data.station or nil
      lastBase = data and data.lastBase or state.base.state
      entrySaved = not data or data.entrySaved ~= false
      teach = (data and type(data.teaching) == 'table' and type(data.teaching.shown) == 'table') and data.teaching or T.new()
      resetSync()
      if state.difficulty == 'survival' then printTraps('load') end
      -- The player may not be in the world yet: tell them next frame.
      for _, e in ipairs(events) do print('DATUM_MISSION event=' .. e.type .. ' cause=' .. tostring(e.cause)) end
    end,
  },
  eventHandlers = {
    DatumCommand = command,
    DatumStartMission = startMission,
    DatumSurveyAction = surveyAction,
    DatumAutosaved = function(e)
      print(('DATUM_CHECKPOINT autosave checkpoint=%s ok=%s'):format(tostring(e.checkpoint), tostring(e.ok)))
      autosave = nil
    end,
    DatumDodge = function(e) dodging = e.phase == 'start' end,
    -- C5.8b: a hit of the Surveyor's on Kauê's figure (scripts/datum/kaue.lua).
    DatumKaueHit = function(e)
      if not (state and state.duel and I.DatumDivide and e.object == I.DatumDivide.kaue()) then return end
      local result = command({ action = 'KAUE_HIT', targetId = e.tool })
      local du = state.duel
      print(('DATUM_DIVIDE hit tool=%s ok=%s strikes=%d broken=%s wounds=%s down=%s'):format(tostring(e.tool),
        tostring(result and result.ok), du.strikes, tostring(du.broken), tostring(du.wounds), tostring(du.down)))
    end,
    -- C6.6: the journal's records put in the right order (scripts/datum/journal.lua),
    -- those of this mission; the campaign hears it too (scripts/datum/campaign.lua).
    DatumPuzzleSolved = function(e)
      if not (state and state.missionId == e.missionId) then return end
      local result = command({ action = 'SOLVE', order = e.order })
      print(('DATUM_MISSION solved ok=%s reason=%s'):format(tostring(result and result.ok), tostring(result and result.reason)))
      -- At once: the journal pauses the game, and with it the update.
      sendJournal(world.players[1])
    end,
    -- The talk window closed (scripts/datum/talk.lua). C6.5: the outsider's,
    -- after its last page or left before. C5.8c: the account's: Kauê dies
    -- and the mission is over.
    DatumTalkEnded = function(t)
      if t.kind == 'outsider' then
        command({ action = t.finished and 'TALK_ENDED' or 'TALK_LEFT' })
        return
      end
      if not (state and state.duel) then return end
      local result = command({ action = 'ACCOUNT_ENDED' })
      for _, e in ipairs(result and result.events or {}) do print('DATUM_DIVIDE event=' .. e.type) end
      print(('DATUM_DIVIDE account ended ok=%s phase=%s'):format(tostring(result and result.ok), state.phase))
      -- The end, asked for now: the campaign ends with it (C5.9,
      -- scripts/datum/campaign.lua), and once it has, only a load of its save
      -- goes to the title screen alone.
      local player = world.players[1]
      if result and result.ok and player and not finaleSent then
        finaleSent = true
        player:sendEvent('DatumFinale', {})
        print('DATUM_DIVIDE finale asked')
      end
      if result and result.ok and I.DatumCampaign then I.DatumCampaign.finish() end
    end,
    -- C3.4: the video's window closed after its last frame (scripts/datum/video.lua).
    DatumVideoEnded = function()
      local result = command({ action = 'VIDEO_ENDED' })
      local player = world.players[1]
      if player then sendJournal(player) end
      print('DATUM_STORY VIDEO_ENDED ok=' .. tostring(result and result.ok))
    end,
    -- The level changed (scripts/datum/settings.lua, M4a.2): its time counts
    -- from now in the report's timeline.
    DatumSetDifficulty = function(e)
      if state and state.difficulty ~= e.level then
        M.setDifficulty(state, def, e.level)
        printTraps('level-' .. e.level)
      end
    end,
    -- The trap sites the player can see now (scripts/datum/player.lua).
    DatumTrapSight = function(e) seenTraps = e.seen end,
    DatumPlayerHurt = function(e)
      damaged = true
      if e.lethal then incapacitated = true end
    end,
  },
}
