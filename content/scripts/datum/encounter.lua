-- Encounter director (M0b.1): keeps the level's patrols populated at runtime.
-- Each active patrol has one mutant ant, created when the level gains the
-- patrol and removed when it loses it (perils.populationChange); ants that
-- stay get the new level's stats live. Each ant runs scripts/datum/creature.lua.
-- M4a.1: a checkpoint restore puts every ant back at its patrol's start.
-- M4a.2 (specs/difficulty.md): a level with fewer ants dismisses the surplus
-- ones, which turn non-hostile, walk away and are removed once the player
-- cannot see them; a level with more spawns each added ant at the first spawn
-- node out of the player's sight and at least 40 m away, retrying each second
-- (the player script reports which spawn nodes it can see).
-- C1.3b: the ants walk the current mission's patrols; a new mission removes
-- them all and populates its own (DatumMissionSet). C2.4: a patrol of the
-- crooked-winged mutants (the quarry's rim) gets one of those instead.
-- C6.8: the creatures of the attack (specs/breach.md) are no patrol's:
-- scripts/datum/attack.lua puts each in the world while it is near the
-- Surveyor and takes it out beyond, with the health it had. Each runs
-- creature.lua as a raider.
-- C7.7 (specs/sawmill.md): a patrol with asleepM sleeps there until a noise
-- or the first reading wakes it (wake, from scripts/datum/mission.lua). A
-- restore puts it back there, or on its round if a mark was measured by then.
-- C7.1c (specs/bestiary.md#the-ant): the ants of a pack come together, and
-- what one of them does is passed on to the others: whether the first one
-- patrols (they keep their place by it) and that one sees the Surveyor. Those
-- within reach get their turns to strike here (C.packTurn).
local I = require('openmw.interfaces')
local types = require('openmw.types')
local world = require('openmw.world')
local storage = require('openmw.storage')
local util = require('openmw.util')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local P = require('domain.perils')
local S = require('domain.survey')
local F = require('domain.field')
local crouch = storage.globalSection('DatumCrouch')
crouch:setLifeTime(storage.LIFE_TIME.Temporary)
local C = require('domain.creature')
local Current = require('scripts.datum.current')
local def = Current.default()

-- C2.4: each creature is of its species (P.species); C7.2: and has one of its
-- kind's three looks (P.look), which changes nothing else. C7.3: the cricket
-- and the fly, which come alone, have one; C7.4: so does the cockroach, C7.7:
-- and the Rhinoceros Bug.
local RECORDS = { ['mutant-ant'] = 'ds_mutant_ant', ['winged-mutant'] = 'ds_winged_mutant', ladybug = 'ds_ladybug',
                  bee = 'ds_bee', cricket = 'ds_cricket', fly = 'ds_fly', termite = 'ds_termite', cockroach = 'ds_cockroach',
                  ['rhinoceros-bug'] = 'ds_rhinoceros' }
local ONE_LOOK = { cricket = true, fly = true, cockroach = true, ['rhinoceros-bug'] = true }
local LOOKS = { '', '_b', '_c' }
local function record(id, species)
  local kind = species or P.species(def, id)
  return (RECORDS[kind] or RECORDS['mutant-ant']) .. (ONE_LOOK[kind] and '' or LOOKS[P.look(def, id)])
end
local SCRIPT = 'scripts/datum/creature.lua'

local level = def.encounter.defaultDifficulty
local populated = false
local ants = {}    -- patrol id -> ant object
local leaving = {} -- ants to remove once they are in the world
local modes = {}   -- patrol id -> last reported mode
local dismissed = {} -- ants walking away after a level change, until out of sight
local pending = {}   -- patrol ids added by a level change, waiting for a spawn node
local sight = nil    -- spawn node index -> seen by the player (the player script's last report)
local retry = 0      -- seconds until the next spawn attempt
local raiders = {}   -- C6.8: creature of the attack id -> ant object
local raiderHealth = {}   -- its health while it is out of the world
local raiderSpecies = {}  -- its kind
local started = {}   -- patrol id -> the node its creature was put at
local turns = {}     -- a pack's first patrol id -> its turns to strike (C.newTurns)

local function patrol(id)
  for _, p in ipairs(def.layout.patrols) do if p.id == id then return p end end
end

local function playerEnu()
  local pl = world.players[1]
  if not pl then return def.spawnM end
  local p = pl.position
  return V.toEnu({ p.x, p.y, p.z }, def)
end

-- The first node of the patrol at least spawnMinDistanceM from the player,
-- else the farthest one.
local function spawnNode(id, from)
  local nodes = patrol(id).nodesM
  local minD = def.encounter.creatureCommon.spawnMinDistanceM
  local far, farD = 1, -1
  for i, n in ipairs(nodes) do
    local d = S.distH(n, from)
    if d >= minD then return i end
    if d > farD then far, farD = i, d end
  end
  return far
end

local function place(ant, at, towards)
  local p = V.toEngine(at, def)
  local cx, cy = ENU.cellOf(p)
  ant:teleport(world.getExteriorCell(cx, cy), util.vector3(p[1], p[2], p[3] + 50),
    { onGround = true, rotation = util.transform.rotateZ(V.yawTowards(at, towards)) })
end

-- Its pack: to each of the others that is alive, fn(ant, its id).
local function mates(id, fn)
  local first = P.pack(def, id)
  if not first then return end
  for other, ant in pairs(ants) do
    if other ~= id and P.pack(def, other) == first and ant:isValid() and ant.count > 0
        and not types.Actor.isDead(ant) then fn(ant, other) end
  end
end

-- The first of a pack and whether it patrols, and the ones before it in
-- order, told to ant `id` and to those after it.
local function tellPack(id)
  local first, order = P.pack(def, id)
  if not first then return end
  local patrols = ants[first] ~= nil and modes[first] == 'patrol'
  local function tell(ant, own)
    local mine, before = select(2, P.pack(def, own)), {}
    if mine < order or mine == 0 then return end
    mates(own, function(other, otherId)
      if select(2, P.pack(def, otherId)) < mine then before[#before + 1] = other end
    end)
    ant:sendEvent('DatumPackLead', { object = ants[first], patrols = patrols, before = before })
  end
  if ants[id] and ants[id]:isValid() then tell(ants[id], id) end
  mates(id, tell)
end

-- An ant of a pack came within reach of the Surveyor, or no longer is.
local function packReady(e)
  local first = P.pack(def, e.id)
  if not first or e.object ~= ants[e.id] then return end
  turns[first] = turns[first] or C.newTurns()
  C.packReady(turns[first], e.id, e.ready)
end

local function giveTurns(dt)
  for _, pack in pairs(turns) do
    local id = C.packTurn(pack, P.stat(def, level, 'mutant-ant', 'packGapSeconds') or 0, dt)
    local ant = id and ants[id]
    if ant and ant:isValid() and not types.Actor.isDead(ant) then ant:sendEvent('DatumPackTurn', {}) end
  end
end

-- One that sleeps, in its lair, facing the way out to the nearest node of its
-- round; the node it walks to once it is up.
local function lair(id)
  local at = C.sleeps(def, id)
  if not at then return nil end
  local join = C.nearestNode(def, id, at)
  return at, patrol(id).nodesM[join], join
end

local function spawn(id, at, awake)
  local nodes = patrol(id).nodesM
  local bed, out, join = lair(id)
  if bed and not awake then
    local ant = world.createObject(record(id))
    ant:addScript(SCRIPT, { patrolId = id, level = level, node = join, missionId = def.missionId, baseId = def.chosenBaseId })
    place(ant, bed, out)
    ants[id], modes[id] = ant, 'sleep'
    return
  end
  local first = P.pack(def, id)
  local i = at or first and started[first] or spawnNode(id, playerEnu())
  started[id] = i
  local ant = world.createObject(record(id))
  ant:addScript(SCRIPT, { patrolId = id, level = level, node = i % #nodes + 1, missionId = def.missionId,
    baseId = def.chosenBaseId, awake = true })
  place(ant, nodes[i], nodes[i % #nodes + 1])
  ants[id], modes[id] = ant, 'patrol'
end

-- An ant created this frame is not in a cell until its teleport lands and
-- cannot be removed yet, so removal waits for that.
local function removeWhenPlaced()
  for i = #leaving, 1, -1 do
    local ant = leaving[i]
    if not ant:isValid() then
      table.remove(leaving, i)
    elseif ant.count > 0 and ant.cell then
      ant:remove()
      table.remove(leaving, i)
    end
  end
end

local function despawn(id)
  local ant = ants[id]
  if ant then leaving[#leaving + 1] = ant end
  ants[id], modes[id] = nil, nil
  removeWhenPlaced()
end

-- An added ant at a spawn node, joining its patrol at the nearest node; one
-- of a pack that came with its first stands beside it (off, east and north).
local function spawnAtNode(id, i, off)
  local at = def.layout.spawnNodesM[i]
  if off then at = { at[1] + off[1], at[2] + off[2], at[3] } end
  local nodes = patrol(id).nodesM
  local join = C.nearestNode(def, id, at)
  local ant = world.createObject(record(id))
  ant:addScript(SCRIPT, { patrolId = id, level = level, node = join, missionId = def.missionId,
    baseId = def.chosenBaseId, awake = true })
  place(ant, at, nodes[join])
  ants[id], modes[id] = ant, 'patrol'
  print(('DATUM_ENC spawned id=%s node=%d'):format(id, i))
end

local function trySpawns(dt)
  if next(pending) == nil then return end
  retry = retry - dt
  if retry > 0 then return end
  retry = 1
  local X = playerEnu()
  local taken = {}
  for _, id in ipairs(P.population(def, level)) do
    if pending[id] then
      local i = sight and P.spawnNode(def, X, sight, taken, patrol(id).nodesM) or nil
      if i then
        taken[i] = true
        pending[id] = nil
        spawnAtNode(id, i)
        for _, other in ipairs(P.population(def, level)) do
          local first, _, off = P.pack(def, other)
          if first == id and pending[other] then
            pending[other] = nil
            spawnAtNode(other, i, off)
          end
        end
      end
    end
  end
end

local function dismiss(id)
  local ant = ants[id]
  ants[id], modes[id] = nil, nil
  if ant and ant:isValid() and not types.Actor.isDead(ant) then
    dismissed[#dismissed + 1] = ant
    ant:sendEvent('DatumDismiss', {})
    tellPack(id)
  elseif ant then
    leaving[#leaving + 1] = ant
  end
end

-- A dismissed ant the player cannot see any more: remove it.
local function gone(e)
  for i, ant in ipairs(dismissed) do
    if ant == e.object then
      table.remove(dismissed, i)
      leaving[#leaving + 1] = ant
      print(('DATUM_ENC gone id=%s'):format(tostring(e.id)))
      break
    end
  end
  removeWhenPlaced()
end

-- A dismissed ant left in cells the engine no longer simulates runs no script
-- and cannot be seen: remove it too (checked once a second).
local inactiveClock = 0
local function removeInactive(dt)
  if #dismissed == 0 then return end
  inactiveClock = inactiveClock - dt
  if inactiveClock > 0 then return end
  inactiveClock = 1
  local active = {}
  for _, a in ipairs(world.activeActors) do active[a.id] = true end
  for i = #dismissed, 1, -1 do
    local ant = dismissed[i]
    if not ant:isValid() or not active[ant.id] then
      table.remove(dismissed, i)
      if ant:isValid() then leaving[#leaving + 1] = ant end
      print('DATUM_ENC gone inactive')
    end
  end
  removeWhenPlaced()
end

-- C6.8: a creature of the attack put in the world where the domain has it,
-- { species, at, towards }, with the health it had when it was last here.
local function spawnRaider(id, spec)
  if raiders[id] then return end
  local ant = world.createObject(record(id, spec.species))
  ant:addScript(SCRIPT, { raiderId = id, species = spec.species, level = level, missionId = def.missionId,
    baseId = def.chosenBaseId, health = raiderHealth[id] })
  place(ant, spec.at, spec.towards)
  raiders[id], modes[id], raiderSpecies[id] = ant, 'raid', spec.species
end

-- Out of the world: too far from the Surveyor to be drawn, or gone.
local function removeRaider(id)
  local ant = raiders[id]
  if not ant then return end
  if ant:isValid() and ant.count > 0 then raiderHealth[id] = types.Actor.stats.dynamic.health(ant).current end
  leaving[#leaving + 1] = ant
  raiders[id], modes[id] = nil, nil
  removeWhenPlaced()
end

-- Dead: its body lies with the others (scripts/datum/attack.lua).
local function buryRaider(id)
  local ant = raiders[id]
  raiders[id], modes[id], raiderHealth[id] = nil, nil, nil
  if ant and ant:isValid() and I.DatumAttack then I.DatumAttack.corpse(ant) end
end

-- A soldier's shot brings it down.
local function shotDown(id)
  local ant = raiders[id]
  if ant and ant:isValid() then ant:sendEvent('DatumShotDown', {}) end
  buryRaider(id)
end

local function populate()
  populated = true
  for _, id in ipairs(P.population(def, level)) do
    if not ants[id] then spawn(id) end
  end
end

-- A checkpoint restore (M4a.1): every ant of the level back at the first node
-- of its patrol, patrolling, at full health; a defeated ant comes back.
-- awake: whether one with a lair is up (C7.7).
local function resetPatrols(awake)
  for _, ant in ipairs(dismissed) do leaving[#leaving + 1] = ant end
  dismissed, pending = {}, {}
  for _, id in ipairs(P.population(def, level)) do
    local ant = ants[id]
    if ant and (not ant:isValid() or types.Actor.isDead(ant)) then
      despawn(id)
      ant = nil
    end
    if ant then
      local nodes = patrol(id).nodesM
      local bed, out, join = lair(id)
      local asleep = bed ~= nil and not awake
      place(ant, asleep and bed or nodes[1], asleep and out or nodes[2])
      modes[id] = asleep and 'sleep' or 'patrol'
      ant:sendEvent('DatumCreatureReset', { node = asleep and join or 2, heal = true, awake = not asleep })
    else
      spawn(id, 1, awake)
    end
  end
end

-- C7.7: the reading that calls the ones with a lair, taken at `at` (ENU).
local function wake(at)
  for id, ant in pairs(ants) do
    if C.sleeps(def, id) and ant:isValid() and ant.count > 0 then
      ant:sendEvent('DatumWake', { at = at })
      print(('DATUM_ENC wake id=%s at=%.1f,%.1f'):format(id, at[1], at[2]))
    end
  end
end

-- A new mission (C1.3b): every ant of the old one goes, the new mission's
-- patrols are populated on the next update at the same level.
local function setMission(id, baseId)
  local nextDef = Current.load(id, baseId)
  if not nextDef or nextDef == def then return end
  for pid in pairs(ants) do despawn(pid) end
  for _, ant in pairs(raiders) do leaving[#leaving + 1] = ant end
  raiders, raiderHealth, raiderSpecies = {}, {}, {}
  for _, ant in ipairs(dismissed) do leaving[#leaving + 1] = ant end
  dismissed, pending, sight, modes, started, turns = {}, {}, nil, {}, {}, {}
  def = nextDef
  populated = false
  removeWhenPlaced()
  print(('DATUM_ENC mission=%s level=%s ants=%d'):format(def.missionId, level, #P.population(def, level)))
end

local function setLevel(newLevel)
  assert(P.isLevel(newLevel), 'unknown difficulty ' .. tostring(newLevel))
  local change = P.populationChange(def, level, newLevel)
  level = newLevel
  for _, id in ipairs(change.remove) do
    if pending[id] then pending[id] = nil else dismiss(id) end
  end
  for _, group in ipairs({ ants, raiders }) do
    for _, ant in pairs(group) do
      if ant:isValid() then ant:sendEvent('DatumLevel', { level = level }) end
    end
  end
  for _, id in ipairs(change.add) do
    if not ants[id] then pending[id] = true end
  end
  retry = 0
end

return {
  interfaceName = 'DatumEncounter',
  interface = {
    level = function() return level end,
    missionId = function() return def.missionId end,
    resetPatrols = resetPatrols,
    wake = wake,
    setLevel = setLevel,
    ants = function() return ants end,
    -- Ants walking away after a level change, and patrol ids waiting to spawn.
    dismissed = function() return dismissed end,
    pending = function() return pending end,
    mode = function(id) return modes[id] end,
    -- C6.8: the creatures of the attack in the world, by id.
    raiders = function() return raiders end,
    -- Where the live ones are (ENU), by id: what the attack's rules need.
    raiderPositions = function()
      local out = {}
      for id, ant in pairs(raiders) do
        if ant:isValid() and ant.count > 0 and ant.cell and not types.Actor.isDead(ant) then
          local p = ant.position
          out[id] = V.toEnu({ p.x, p.y, p.z }, def)
        end
      end
      return out
    end,
    spawnRaider = spawnRaider,
    removeRaider = removeRaider,
    buryRaider = buryRaider,
    shotDown = shotDown,
    -- Move an ant (ENU) facing a point and send it back to patrol from `node`.
    place = function(id, at, towards, node)
      local ant = ants[id]
      place(ant, at, towards)
      modes[id] = 'patrol'
      ant:sendEvent('DatumCreatureReset', { node = node or 1, awake = true })
    end,
  },
  engineHandlers = {
    onUpdate = function(dt)
      if #leaving > 0 then removeWhenPlaced() end
      if not populated and world.players[1] then populate() end
      if dt > 0 then
        trySpawns(dt)
        giveTurns(dt)
        removeInactive(dt)
      end
    end,
    onSave = function()
      return { level = level, ants = ants, populated = populated, dismissed = dismissed, pending = pending,
        missionId = def.missionId, baseId = def.chosenBaseId, raiders = raiders, raiderHealth = raiderHealth,
        raiderSpecies = raiderSpecies }
    end,
    onLoad = function(data)
      if not data then return end
      def = Current.fromSave(data)
      level, ants, populated = data.level or level, data.ants or {}, data.populated == true
      dismissed, pending = data.dismissed or {}, data.pending or {}
      raiders, raiderHealth, raiderSpecies = data.raiders or {}, data.raiderHealth or {}, data.raiderSpecies or {}
      for id in pairs(ants) do modes[id] = 'patrol' end
      for id in pairs(raiders) do modes[id] = 'raid' end
      -- A save from before the mission had as many creatures: the ones it
      -- lacks come as a level change's do.
      for _, id in ipairs(populated and P.population(def, level) or {}) do
        if not ants[id] then pending[id] = true end
      end
    end,
  },
  eventHandlers = {
    DatumSetDifficulty = function(e) setLevel(e.level) end,
    DatumMissionSet = function(e) setMission(e.missionId, e.baseId) end,
    DatumCreatureGone = gone,
    DatumSpawnSight = function(e) sight = e.visible end,
    DatumCreatureMode = function(e)
      modes[e.id] = e.mode
      if not ants[e.id] or e.object ~= ants[e.id] then return end
      tellPack(e.id)
      if e.call then
        local from = ants[e.id].position
        mates(e.id, function(ant)
          if (ant.position - from):length() <= C.PACK_CALL_M * ENU.UNITS_PER_METRE then ant:sendEvent('DatumPackCall', {}) end
        end)
      end
    end,
    DatumPackReady = packReady,
    -- C2.4: a creature's threat cue (the wing rattle), for the log and probes.
    DatumCreatureCue = function(e)
      print(('DATUM_CUE id=%s cue=%s windup=%s'):format(tostring(e.id), tostring(e.cue), tostring(e.windup)))
    end,
    -- C7.6: whether the Surveyor crouches, for every creature to read.
    DatumCrouch = function(e)
      crouch:set('on', e.crouched == true)
      print('DATUM_CROUCH on=' .. tostring(e.crouched == true))
    end,
    -- A noise from the player: every ant that hears it investigates. C7.4:
    -- the termite feels steps from reaches of its own, and is told of them in
    -- the attack too, where the others see whom they go for.
    DatumNoise = function(e)
      local function tell(ant, species)
        if not (ant:isValid() and ant.count > 0) then return end
        local p = ant.position
        if F.hears(def, V.toEnu({ p.x, p.y, p.z }, def), e.kind, e.at, level, species) then
          ant:sendEvent('DatumNoise', { at = e.at, kind = e.kind })
        end
      end
      for id, ant in pairs(ants) do tell(ant, P.species(def, id)) end
      for id, ant in pairs(raiders) do
        if raiderSpecies[id] and P.stat(def, level, raiderSpecies[id], 'touchM') then tell(ant, raiderSpecies[id]) end
      end
    end,
  },
}
