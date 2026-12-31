-- C1.3b mission 1 probe, global side (tools/omw_probe.sh --mission1): moves
-- the surveyor for the player side, and reports what only the global
-- scripts know: the mission's definition, the deployed base, the report,
-- and (C1.5, --campaign) the campaign record and the player's cell, with
-- (C2.3b) the base mark the mission runs from and the one chosen for mission 3.
-- C1.6 (--level medium): where the ants have stood all along (TU05: never on
-- ground brighter than their tolerance), their modes, the lure that puts the
-- surveyor in front of the woodlot's ant, and hits for the knockout.
-- C2.5 (--quarry): each observation's grade, the planning comparison, the
-- clue props activated by the surveyor, whether the surveyor stands in the
-- refuge, each creature's species, record and heights, its modes and threat
-- cues passed on to the player side as they come.
-- C3.4 (--watchpost): the story's state and the checkpoint the mission would
-- restore, and the story's props (a body, the terminal) activated by the
-- surveyor at a position.
local types = require('openmw.types')
local world = require('openmw.world')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local P = require('domain.perils')
local M = require('domain.mission')
local Campaign = require('domain.campaign')

local function player() return world.players[1] end

-- Every ant's track since the mission was set: samples, those on ground its
-- level forbids, the brightest sunlight stood in, the nearest it came to B00.
local modes = {}
local awayTo = {}   -- patrol id -> the retreat node it walks to
local HUNTING = { pursue = true, attack = true }
local cues = {}
local track = { samples = 0, bright = 0, maxSun = nil, minBaseM = nil, def = nil, heights = {}, apart = {}, refugeM = nil }
local function trackAnts()
  if not (I.DatumEncounter and I.DatumMission) then return end
  local def = I.DatumMission.definition()
  if track.def ~= def.missionId then
    track = { samples = 0, bright = 0, maxSun = nil, minBaseM = nil, def = def.missionId, heights = {}, apart = {}, refugeM = nil }
  end
  -- Only the ants of the mission running: at the switch from the new game's
  -- Relay Valley, its ants are still out for a moment.
  if I.DatumEncounter.missionId() ~= def.missionId then return end
  local level = I.DatumEncounter.level()
  for id, ant in pairs(I.DatumEncounter.ants()) do
    if ant:isValid() and ant.cell and ant.cell.isExterior then
      local X = V.toEnu({ ant.position.x, ant.position.y, ant.position.z }, def)
      local sun = P.sunLevelAt(def, X)
      track.samples = track.samples + 1
      if not P.creatureMayEnter(def, level, X, P.species(def, id)) then
        track.bright = track.bright + 1
        print(('DATUM_M1 bright id=%s at=%.2f,%.2f sun=%s mode=%s'):format(tostring(id), X[1], X[2], P.sunLevelAt(def, X),
          tostring(modes[id])))
      end
      if not track.maxSun or P.sunRank(def, sun) > P.sunRank(def, track.maxSun) then track.maxSun = sun end
      local d = math.sqrt((X[1] - def.base.markM[1]) ^ 2 + (X[2] - def.base.markM[2]) ^ 2)
      if not track.minBaseM or d < track.minBaseM then track.minBaseM = d end
      -- C2.5: the lowest and highest each creature stood, how far it walked,
      -- and the nearest any came to the refuge's centre.
      local h = track.heights[id] or { lo = X[3], hi = X[3], walked = 0, last = X }
      h.lo, h.hi = math.min(h.lo, X[3]), math.max(h.hi, X[3])
      h.walked = h.walked + math.sqrt((X[1] - h.last[1]) ^ 2 + (X[2] - h.last[2]) ^ 2)
      h.last = X
      -- The ground of the Surveyor it was after, near enough to be seen: a
      -- creature leaves its patrol's heights for its prey's.
      local S = V.enuOf(player(), def)
      if HUNTING[modes[id]] and math.sqrt((X[1] - S[1]) ^ 2 + (X[2] - S[2]) ^ 2) 
          <= (P.stat(def, level, 'mutant-ant', 'sightM') or P.stat(def, level, P.species(def, id), 'sightM')) then
        h.preyLo, h.preyHi = math.min(h.preyLo or S[3], S[3]), math.max(h.preyHi or S[3], S[3])
      end
      -- And for those of the place it walks away to when they reach the refuge.
      local away = modes[id] == 'retreat' and def.layout.retreatNodesM[awayTo[id] or 0]
      if away then h.preyLo, h.preyHi = math.min(h.preyLo or away[3], away[3]), math.max(h.preyHi or away[3], away[3]) end
      track.heights[id] = h
      -- C7.1c: how far one of a pack goes from its first one while both patrol,
      -- from when it has first gathered to it. After the Surveyor is set down
      -- somewhere the engine starts each creature in its own time: with its
      -- order in hand one stood 2 to 3 s more than the others. One that never
      -- gathers has no distance here, and fails the check.
      local first, order = P.pack(def, id)
      local lead = first and order > 0 and I.DatumEncounter.ants()[first]
      if lead and lead:isValid() and (modes[id] or 'patrol') == 'patrol' and (modes[first] or 'patrol') == 'patrol' then
        local L = V.toEnu({ lead.position.x, lead.position.y, lead.position.z }, def)
        local apart = math.sqrt((X[1] - L[1]) ^ 2 + (X[2] - L[2]) ^ 2)
        if track.apart[id] or (h.walked > 3 and apart <= 5) then track.apart[id] = math.max(track.apart[id] or 0, apart) end
      end
      local r = math.sqrt((X[1] - def.clearing.centerM[1]) ^ 2 + (X[2] - def.clearing.centerM[2]) ^ 2)
      if not track.refugeM or r < track.refugeM then track.refugeM = r end
      -- C3.4b: the nearest any came to a story's body.
      for _, c in ipairs(def.story and def.story.crew or {}) do
        local dc = math.sqrt((X[1] - c.positionM[1]) ^ 2 + (X[2] - c.positionM[2]) ^ 2)
        if not track.crewM or dc < track.crewM then track.crewM = dc end
      end
    end
  end
end

local function antView(def)
  local out = {}
  for id, ant in pairs(I.DatumEncounter and I.DatumEncounter.ants() or {}) do
    if ant:isValid() then
      local X = V.toEnu({ ant.position.x, ant.position.y, ant.position.z }, def)
      local yaw = ant.rotation:getYaw()
      local rec = types.Creature.record(ant.recordId)
      local h = track.heights[id]
      out[#out + 1] = { id = id, at = X, mode = modes[id] or 'patrol', now = I.DatumEncounter.mode(id), front = { math.sin(yaw), math.cos(yaw) },
                        species = P.species(def, id), record = ant.recordId,
                        canFly = rec and rec.canFly, canWalk = rec and rec.canWalk,
                        health = types.Actor.stats.dynamic.health(ant).base,
                        left = types.Actor.stats.dynamic.health(ant).current,
                        lo = h and h.lo, hi = h and h.hi, preyLo = h and h.preyLo, preyHi = h and h.preyHi, walked = h and h.walked,
                        apart = track.apart[id] }
    end
  end
  table.sort(out, function(a, b) return a.id < b.id end)
  return out
end

-- Stand at an ENU position of the current mission, facing a point.
local function teleport(e)
  local def = I.DatumMission.definition()
  local p = V.toEngine(e.at, def)
  local cx, cy = ENU.cellOf(p)
  player():teleport(world.getExteriorCell(cx, cy), util.vector3(p[1], p[2], p[3] + 60), {
    onGround = true, rotation = util.transform.rotateZ(V.yawTowards(e.at, e.towards or def.clearing.centerM)) })
end

local function report(e)
  -- The watch over the patrols begins: their walks are counted from here.
  if e.label == 'watch' then track.heights, track.apart = {}, {} end
  local def = I.DatumMission.definition()
  local state = I.DatumMission.state()
  local station = I.DatumMission.station()
  local out = { label = e.label, missionId = def.missionId, frameId = def.frameId, baseId = def.base.id,
                phase = state and state.phase or 'none', base = state and state.base.state or 'none',
                observations = state and state.observationCount or 0, level = state and state.difficulty or 'none',
                encounter = I.DatumEncounter and I.DatumEncounter.missionId() or 'none',
                ants = 0 }
  if I.DatumEncounter then for _ in pairs(I.DatumEncounter.ants()) do out.ants = out.ants + 1 end end
  if station and station:isValid() then
    local p = V.toEnu({ station.position.x, station.position.y, station.position.z }, def)
    out.stationOffsetM = math.sqrt((p[1] - def.base.markM[1]) ^ 2 + (p[2] - def.base.markM[2]) ^ 2)
  end
  local r = state and state.report
  if r then
    out.completionPct, out.fenceM, out.planning = r.completionPct, r.fenceLine and r.fenceLine.lengthM, r.planning ~= nil
    -- C2.5: the fence's worst H, the clues, and the comparison's mark.
    out.fenceWorstHMm = r.fenceLine and r.fenceLine.worstHMm
    out.cluesFound, out.cluesTotal, out.goodCount = r.cluesFound, r.cluesTotal, r.goodCount
    if r.planning then
      out.planningStatus, out.planningBase, out.planningGood = r.planning.status, r.planning.baseId, r.planning.goodCount
    end
  end
  -- C2.5: each observation's grade and H.
  out.points = {}
  for id, o in pairs(state and state.observations or {}) do
    out.points[id] = { class = o.class, H = o.H, baseId = o.baseId }
  end
  local pl = player()
  if pl then
    out.here = V.toEnu({ pl.position.x, pl.position.y, pl.position.z }, def)
    out.cellX, out.cellY = ENU.cellOf({ pl.position.x, pl.position.y })
  end
  out.hour = (world.getGameTime() / 3600) % 24
  -- C3.4: the story and the checkpoint.
  local st = state and state.story
  if st then
    out.story = { sighted = st.sighted, found = st.foundCount, drive = st.drive, playing = st.playing,
                  watched = st.watched }
  end
  out.checkpoint = state and state.checkpointName
  -- C6.1: Survival's snares: the attempt's draw, those still waiting to be
  -- set, and how many went off.
  if state and state.difficulty == 'survival' then
    out.snares = { armed = {}, waiting = {}, triggered = state.trapStats.triggered,
                   draw = P.selectTraps(def, state.epoch, def.encounter.difficulties.survival.traps) }
    for i, id in ipairs(state.armedTraps) do out.snares.armed[i] = id end
    for id, w in pairs(state.traps.waiting or {}) do if w then out.snares.waiting[id] = true end end
  end
  out.protagonist = state and state.protagonist or 'none'
  -- C1.5: where the player is, and the campaign record.
  if pl then
    out.interior, out.cellId = not pl.cell.isExterior, pl.cell.id
    out.maySave = world.mwscript.getGlobalVariables(pl).chargenstate == -1
  end
  local c = I.DatumCampaign and I.DatumCampaign.record()
  if c then
    out.campaign = { stage = c.stage, missionIndex = c.missionIndex, visits = c.visits, lore = #c.lore,
                     theory = #c.theory, delivered = #c.completed, solved = c.solved,
                     bases = {} }
    -- C5.9: the next commission, if any.
    out.campaign.next = Campaign.next(c) and Campaign.next(c).id or nil
    -- C2.7b: every mission's chosen mark, copied for the event.
    for id, base in pairs(c.bases or {}) do out.campaign.bases[id] = base end
    -- C6.4: what the Surveyor did with the flash drive.
    out.campaign.drive = c.choices and c.choices.DRIVE or nil
    -- C7.7: the bullets a closed side job adds to every later mission.
    out.campaign.extraRounds = Campaign.extraRounds(c)
  end
  -- C1.6: the ants now and their track, the player's health and rounds.
  out.antList = antView(def)
  out.track = { samples = track.samples, bright = track.bright, maxSun = track.maxSun, minBaseM = track.minBaseM,
                refugeM = track.refugeM, crewM = track.crewM }
  out.cues = cues
  -- C7.1b: the bags with bullets, each as its object is.
  out.bags = {}
  for _, b in ipairs(def and def.supplies or {}) do
    local o = I.DatumSupply.bag(b.id)
    if o and o.cell then
      local at = V.toEnu({ o.position.x, o.position.y, o.position.z }, def)
      out.bags[b.id] = { record = o.recordId, at = { at[1], at[2], at[3] } }
    end
  end
  -- C7.7 (--sawmill, --campaign): the uncle's things on their mark and in the pack, and the basement's keepsake.
  if I.DatumLastJob then
    out.lastjob = { taken = state and state.lastjob and state.lastjob.taken, things = {} }
    for name, o in pairs(I.DatumLastJob.things()) do
      if o:isValid() and o.cell then
        local at = V.toEnu({ o.position.x, o.position.y, o.position.z }, def)
        out.lastjob.things[name] = { record = o.recordId, at = { at[1], at[2], at[3] } }
      end
    end
    local kept = I.DatumLastJob.kept()
    if kept then out.lastjob.kept = { name = types.Activator.record(kept).name, cellId = kept.cell and kept.cell.id } end
  end
  if out.here then out.protected = M.isProtected(def, out.here) end
  if pl then
    out.health = types.Actor.stats.dynamic.health(pl).current
    out.rounds = types.Actor.inventory(pl):countOf('ds_pistol_round')
  end
  pl:sendEvent('DatumM1Report', out)
end

-- TU05: stand the surveyor in the woodlot 8 m in front of an ant, facing it,
-- when that spot is ground the ant may enter; reports whether it could.
local function lure(e)
  local def = I.DatumMission.definition()
  local level = I.DatumEncounter.level()
  local placed = false
  for _, a in ipairs(antView(def)) do
    if not e.id or a.id == e.id then
      local at = { a.at[1] + a.front[1] * 8, a.at[2] + a.front[2] * 8, 0 }
      if P.creatureMayEnter(def, level, at, P.species(def, a.id)) then
        teleport({ at = at, towards = a.at })
        placed = true
        break
      end
    end
  end
  player():sendEvent('DatumM1Lured', { placed = placed })
end

-- C2.5: the surveyor activates a clue's prop, as E on it does. C3.4: or
-- the activator standing at e.at (ENU), a story's body or its terminal.
local function activateAt(def, pl, at)
  local p = V.toEngine(at, def)
  local cx, cy = ENU.cellOf(p)
  for _, o in ipairs(world.getExteriorCell(cx, cy):getAll(types.Activator)) do
    local X = V.toEnu({ o.position.x, o.position.y, o.position.z }, def)
    if math.abs(X[1] - at[1]) < 0.5 and math.abs(X[2] - at[2]) < 0.5 then
      o:activateBy(pl)
      return true
    end
  end
  return false
end
local function activate(e)
  local def = I.DatumMission.definition()
  local pl = player()
  if e.at then
    if not activateAt(def, pl, e.at) then print(('DATUM_WP no prop at %.1f,%.1f'):format(e.at[1], e.at[2])) end
    return
  end
  for _, k in ipairs(def.clues) do
    if k.id == e.clueId then
      -- The prop stands in the clue's cell, the player's or a neighbour.
      local p = V.toEngine(k.positionM, def)
      local cx, cy = ENU.cellOf(p)
      for _, o in ipairs(world.getExteriorCell(cx, cy):getAll(types.Activator)) do
        local X = V.toEnu({ o.position.x, o.position.y, o.position.z }, def)
        if math.abs(X[1] - k.positionM[1]) < 0.5 and math.abs(X[2] - k.positionM[2]) < 0.5 then
          o:activateBy(pl)
          return
        end
      end
    end
  end
  print('DATUM_Q3 no prop for ' .. tostring(e.clueId))
end

-- TU07: a creature's hit on the surveyor, from the first ant.
local function hit(e)
  local pl = player()
  for _, ant in pairs(I.DatumEncounter.ants()) do
    if ant:isValid() then
      pl:sendEvent('Hit', { attacker = ant, successful = true, strength = 1, sourceType = 'melee',
        damage = { health = e.damage } })
      return
    end
  end
end

return {
  engineHandlers = { onUpdate = trackAnts },
  eventHandlers = {
    DatumM1Teleport = teleport, DatumM1Ask = report, DatumM1Lure = lure, DatumM1Hit = hit,
    DatumM1Activate = activate,
    -- C7.7: the Surveyor before the basement's keepsake, or E on it.
    DatumProbeKeepsake = function(e)
      local o, pl = I.DatumLastJob.kept(), player()
      if not o then return end
      if e.use then o:activateBy(pl) return end
      local at = o.position + util.vector3(-1.9, -0.9, 0) * ENU.UNITS_PER_METRE
      pl:teleport(o.cell, at, { rotation = util.transform.rotateZ(math.atan2(o.position.x - at.x, o.position.y - at.y)) })
    end,
    -- C7.6: a creature set down at e.at (ENU), facing e.towards.
    DatumM1Place = function(e) I.DatumEncounter.place(e.id, e.at, e.towards, 1) end,
    -- C6.8 (--campaign): the breach's beacon this many seconds from charged.
    DatumProbeAttackClock = function(e)
      local at = I.DatumMission.state().attack
      if at and at.started and not at.charged then at.clock = I.DatumMission.definition().attack.surviveSeconds - e.left end
    end,
    DatumCreatureMode = function(e)
      if modes[e.id] ~= e.mode then
        local pl = player()
        if pl then pl:sendEvent('DatumM1Mode', { id = e.id, mode = e.mode, object = e.object }) end
      end
      modes[e.id] = e.mode
      awayTo[e.id] = e.node
    end,
    -- C2.5: each threat cue, kept in order and passed on.
    DatumCreatureCue = function(e)
      cues[#cues + 1] = { id = e.id, cue = e.cue, windup = e.windup }
      local pl = player()
      if pl then pl:sendEvent('DatumM1Cue', { id = e.id, cue = e.cue, windup = e.windup }) end
    end,
  },
}
