-- The attack of mission 9 in the world (C6.8, specs/breach.md#the-attack):
-- global. domain/attack.lua simulates everyone; this script draws whoever is
-- near the Surveyor and tells the mission coordinator where they really are
-- (scripts/datum/mission.lua hands it over in each update).
--
-- - People within SHOW_M stand in the world as figures (tools/gen_people.py)
--   and walk where the domain sends them by their own script
--   (scripts/datum/runner.lua). Beyond HIDE_M they are taken away and the
--   domain walks them on. Whoever reaches the hall goes behind its blankets
--   and is gone.
-- - The creatures likewise, through the encounter director
--   (scripts/datum/encounter.lua), which keeps their health while they are
--   out of the world. Each is told whom it goes for.
-- - A person killed falls and stays, in a figure with the wound on it, with
--   blood on the ground.
-- - The soldiers come down the lane where the domain has their line, and
--   shoot what it says they shot.
-- - The bell rings from the fall to the end.
-- - The end: a moment of black (scripts/datum/fade.lua), and in it the
--   quarter as it is afterwards: the dead under sheets, some of the living by
--   them, the soldiers at the gap.
--
-- What stands in the world follows the domain's state, frame by frame, so a
-- restore, a load or a new mission needs nothing of its own.
local core = require('openmw.core')
local I = require('openmw.interfaces')
local types = require('openmw.types')
local util = require('openmw.util')
local world = require('openmw.world')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local At = require('domain.attack')
local S = require('domain.survey')

local SHOW_M, HIDE_M = 86, 94      -- the engine moves an actor within about 100 m of the player
local SCRIPT = 'scripts/datum/runner.lua'
local ADULTS = { 'ds_townswoman_a', 'ds_townsman_a', 'ds_townswoman_b', 'ds_townsman_b' }
local CHILD, SOLDIER = 'ds_child', 'ds_soldier'
local BLOOD, SHEET, HALL = 'ds_br_blood', 'ds_br_sheet', 'ds_br_hall'
local IS_FIGURE = { [CHILD] = true, [SOLDIER] = true }
for _, r in ipairs(ADULTS) do IS_FIGURE[r], IS_FIGURE[r .. '_hurt'] = true, true end
local BELL, BELL_SECONDS = 'ds_alarm_bell', 1.35
local STEP_M = 2.5                 -- how far someone stuck is moved on
local LEAD_SECONDS = 1.0           -- a soldier runs to where his place in the line will be
local MAX_CORPSES = 10             -- creatures' bodies left lying at once
local BLACK = { out = 0.7, hold = 1.3, back = 1.4 }   -- the moment of black, seconds
local MOVED_M = 1.5                -- a creature is told anew when whom it goes for has moved this far
-- Afterwards: where the soldiers stand (E, N, the way they look) and the
-- people outside the hall's door.
local GUARDS = { { 142.4, 6.4, 90 }, { 142.4, 13.6, 80 }, { 134.2, 7.0, 100 }, { 135.0, 13.4, 85 } }
local WAITING = { { -3.6, 8.2, 150 }, { -2.6, 7.2, 330 }, { 3.4, 8.0, 120 } }
local KNEELERS = 5

local figures = {}     -- person id -> their figure
local soldiers = {}    -- 1 .. count -> a soldier's
local marks = {}       -- person id -> { object, kind = 'blood' | 'sheet' }: what lies on the ground
local after = {}       -- figures and guards of the quiet afterwards
local corpses = {}     -- dead creatures, oldest first
local leaving = {}     -- objects to remove once their teleport has landed
local told = {}        -- creature id -> the target last sent, as a point or 'surveyor'
local sentGoal = {}    -- figure's object id -> the goal last sent
local settledAt = nil  -- the attack whose end has been set up (a state table), or true after a load
local blackLeft = nil  -- seconds until the black is full and the quarter changes
local bellIn, bellCount = 0, 0
local hall = nil

local function valid(o) return o ~= nil and o:isValid() end
local function present(o) return valid(o) and o.count > 0 and o.cell ~= nil end

local function removeWhenPlaced()
  for i = #leaving, 1, -1 do
    local o = leaving[i]
    if not o:isValid() then
      table.remove(leaving, i)
    elseif o.count > 0 and o.cell then
      o:remove()
      table.remove(leaving, i)
    end
  end
end
local function drop(o) if o then leaving[#leaving + 1] = o end end

-- On the ground at an ENU point, turned to a bearing (degrees).
local function put(object, def, at, bearing)
  local p = V.toEngine(at, def)
  local cell = world.getExteriorCell(ENU.cellOf(p))
  local z = core.land.getHeightAt(util.vector3(p[1], p[2], 0), cell)
  local actor = types.Actor.objectIsInstance(object)
  object:teleport(cell, util.vector3(p[1], p[2], z + (actor and 20 or 1)),
    { onGround = actor, rotation = util.transform.rotateZ(math.rad(bearing or 0)) })
end

local function figure(def, record, at, bearing, data)
  local o = world.createObject(record)
  data.missionId, data.baseId = def.missionId, def.chosenBaseId
  o:addScript(SCRIPT, data)
  put(o, def, at, bearing)
  return o
end

local function bearing(a, b) return math.deg(math.atan2(b[1] - a[1], b[2] - a[2])) end

-- Whoever is killed has a figure of their own, with the wound in the mesh:
-- one worn as an effect (anim.addVfx) crashes the engine once several people
-- wear it, as it writes to the render state all of them share.
local HURT = '_hurt'
local function recordOf(p, killed)
  if not p.adult then return CHILD end
  return ADULTS[p.n % #ADULTS + 1] .. (killed and HURT or '')
end

local function where(def, o)
  local p = o.position
  return V.toEnu({ p.x, p.y, p.z }, def)
end

local function clearAll()
  for _, o in pairs(figures) do drop(o) end
  for _, o in pairs(soldiers) do drop(o) end
  for _, m in pairs(marks) do drop(m.object) end
  for _, o in ipairs(after) do drop(o) end
  for _, o in ipairs(corpses) do drop(o) end
  figures, soldiers, marks, after, corpses, told, sentGoal = {}, {}, {}, {}, {}, {}, {}
  settledAt, blackLeft, hall = nil, nil, nil
end

-- ------------------------------------------------------------ for the domain

local DRAWN = { pursue = true, attack = true, search = true, investigate = true }

-- What the domain's update needs of the engine: who stands where, and which
-- creatures are after the Surveyor.
local function input(def, at)
  if not at or not at.started or at.ended then return nil end
  local out = { people = {}, creatures = I.DatumEncounter.raiderPositions(), drawn = {} }
  for id, o in pairs(figures) do
    if present(o) and not types.Actor.isDead(o) then out.people[id] = where(def, o) end
  end
  for id in pairs(out.creatures) do if DRAWN[I.DatumEncounter.mode(id)] then out.drawn[id] = true end end
  return out
end

-- ------------------------------------------------------------ the living

local function tellGoal(o, goal, mps)
  local g = sentGoal[o.id]
  if g and math.abs(g[1] - goal[1]) + math.abs(g[2] - goal[2]) < 0.6 and g[3] == mps then return end
  sentGoal[o.id] = { goal[1], goal[2], mps }
  o:sendEvent('DatumRunnerGoal', { goal = goal })
end

local function syncPeople(def, at, X)
  for _, p in ipairs(At.people(def)) do
    local s, o = at.people[p.id], figures[p.id]
    if o and not o:isValid() then figures[p.id], o = nil, nil end
    local d = s and s.X and S.distH(s.X, X) or math.huge
    if not s or s.s == 'SAVED' then
      if o then drop(o) figures[p.id] = nil end
    elseif not o and d <= SHOW_M then
      figures[p.id] = figure(def, recordOf(p, s.s == 'KILLED'), s.X, bearing(s.X, s.goal or def.attack.hall.doorM),
        { id = p.id, dead = s.s == 'KILLED' })
    elseif o and d > HIDE_M then
      drop(o)
      figures[p.id] = nil
    elseif o and s.s == 'OUT' then
      if s.goal then tellGoal(o, s.goal) end
    end
  end
end

-- The figure that falls, in the place of the one that ran.
local function strickenDown(def, id)
  local old = figures[id]
  if not present(old) then
    if old then drop(old) figures[id] = nil end   -- drawn anew where the domain has them (syncPeople)
    return
  end
  local o = world.createObject(old.recordId .. HURT)
  o:addScript(SCRIPT, { missionId = def.missionId, baseId = def.chosenBaseId, id = id, dead = true })
  o:teleport(old.cell, old.position, { rotation = util.transform.rotateZ(old.rotation:getYaw()) })
  drop(old)
  figures[id] = o
end

local function syncMarks(def, at)
  local want = settledAt and 'sheet' or 'blood'
  for _, p in ipairs(At.people(def)) do
    local s, m = at.people[p.id], marks[p.id]
    local killed = s ~= nil and s.s == 'KILLED' and s.X ~= nil
    if m and (not killed or m.kind ~= want or not m.object:isValid()) then
      drop(m.object)
      marks[p.id], m = nil, nil
    end
    if killed and not m then
      local o = world.createObject(want == 'sheet' and SHEET or BLOOD)
      put(o, def, s.X, (p.n * 67) % 360)
      marks[p.id] = { object = o, kind = want }
    end
  end
end

local function syncCreatures(def, at, X)
  local raiders = I.DatumEncounter.raiders()
  for id, o in pairs(raiders) do
    if not at.creatures[id] and not (o:isValid() and types.Actor.isDead(o)) then
      I.DatumEncounter.removeRaider(id)
      told[id] = nil
    end
  end
  for id, c in pairs(at.creatures) do
    local d = S.distH(c.X, X)
    local o = raiders[id]
    if not o and d <= SHOW_M then
      local prey = c.target and at.people[c.target]
      I.DatumEncounter.spawnRaider(id, { species = c.species, at = c.X, towards = prey and prey.X or X })
    elseif o and d > HIDE_M then
      I.DatumEncounter.removeRaider(id)
      told[id] = nil
    elseif present(o) then
      local busy = c.strike ~= nil or c.feed ~= nil
      local prey = c.target and at.people[c.target]
      local t, now = told[id], prey and prey.X or nil
      if not t or t.busy ~= busy or t.lit ~= at.lit or (t.at == nil) ~= (now == nil)
        or (now and math.abs(t.at[1] - now[1]) + math.abs(t.at[2] - now[2]) > MOVED_M) then
        told[id] = { busy = busy, lit = at.lit, at = now and { now[1], now[2] } or nil }
        o:sendEvent('DatumRaidTarget', { target = now, busy = busy, slowed = at.lit and def.attack.creatures.slowed or nil })
      end
    end
  end
  -- The dead stay where they fell, but not all of them.
  while #corpses > MAX_CORPSES do drop(table.remove(corpses, 1)) end
end

local function syncSoldiers(def, at, X)
  local n = def.attack.soldiers.count
  for k = 1, n do
    local o = soldiers[k]
    local s = at.soldiers and At.soldierAt(def, { litFor = at.litFor }, k) or nil
    if not s then
      if o then drop(o) soldiers[k] = nil end
    elseif not valid(o) then
      if S.distH(s, X) <= SHOW_M then
        soldiers[k] = figure(def, SOLDIER, s, 90, { id = 'S' .. k, soldier = true })
      end
    else
      tellGoal(o, At.soldierAt(def, { litFor = at.litFor + LEAD_SECONDS }, k))
    end
  end
end

-- ------------------------------------------------------------ the bell

local function ring(def, dt)
  bellIn = bellIn - dt
  if bellIn > 0 then return end
  bellIn = BELL_SECONDS
  if not valid(hall) then
    local h = def.layout.hallM
    for _, o in ipairs(world.getExteriorCell(ENU.cellOf(V.toEngine(h, def))):getAll(types.Static)) do
      if o.recordId == HALL then hall = o end
    end
  end
  if valid(hall) then
    core.sound.playSound3d(BELL, hall)
    bellCount = bellCount + 1
  end
end

-- ------------------------------------------------------------ the quiet after

-- The sheets nearest the lane, each with someone who kneels by it.
local function mourned(def, at)
  local list = {}
  for _, p in ipairs(At.people(def)) do
    local s = at.people[p.id]
    if s and s.s == 'KILLED' and s.X then list[#list + 1] = { X = s.X, d = S.distH(s.X, def.clearing.centerM), n = p.n } end
  end
  table.sort(list, function(a, b) return a.d < b.d end)
  return list
end

local function setUpAfter(def, at)
  settledAt = at
  for _, o in pairs(figures) do drop(o) end
  for _, o in pairs(soldiers) do drop(o) end
  for _, o in ipairs(corpses) do drop(o) end
  for id in pairs(I.DatumEncounter.raiders()) do I.DatumEncounter.removeRaider(id) end
  for _, o in ipairs(after) do drop(o) end
  figures, soldiers, corpses, told, sentGoal, after = {}, {}, {}, {}, {}, {}
  local list = mourned(def, at)
  local n = math.min(KNEELERS, #list)
  for k = 1, n do
    -- Spread over the whole street, from the hall to the gap.
    local m = list[n == 1 and 1 or 1 + math.floor((k - 1) * (#list - 1) / (n - 1))]
    local yaw = math.rad((m.n * 67) % 360 + 90)
    local at1 = { m.X[1] + 0.85 * math.sin(yaw), m.X[2] + 0.85 * math.cos(yaw), m.X[3] }
    after[#after + 1] = figure(def, ADULTS[(m.n + 1) % #ADULTS + 1], at1, bearing(at1, m.X), { id = 'K' .. k, kneel = true })
  end
  for k, g in ipairs(GUARDS) do
    after[#after + 1] = figure(def, SOLDIER, { g[1], g[2], 1 }, g[3], { id = 'S' .. k, soldier = true })
  end
  for k, w in ipairs(WAITING) do
    after[#after + 1] = figure(def, k == 2 and CHILD or ADULTS[k % #ADULTS + 1], { w[1], w[2], 0 }, w[3], { id = 'W' .. k })
  end
  print(('DATUM_ATTACK after sheets=%d kneeling=%d guards=%d'):format(#list, n, #GUARDS))
end

-- ------------------------------------------------------------ every frame

-- Every update of the mission: at is the attack's state, X the Surveyor.
local function sync(def, at, X, dt)
  removeWhenPlaced()
  if not def.attack or not at then
    if next(figures) or next(marks) or #after > 0 or #corpses > 0 or next(soldiers) then clearAll() end
    return
  end
  if at.ended then
    if blackLeft then
      blackLeft = blackLeft - dt
      if blackLeft <= 0 then
        blackLeft = nil
        setUpAfter(def, at)
      end
    elseif not settledAt then
      setUpAfter(def, at)
    end
    if settledAt then syncMarks(def, at) end
    return
  end
  if settledAt then clearAll() end
  if not at.started then
    if next(figures) or next(marks) then clearAll() end
    return
  end
  syncPeople(def, at, X)
  syncMarks(def, at)
  syncCreatures(def, at, X)
  syncSoldiers(def, at, X)
  ring(def, dt)
end

local LOG = { GROUP_OUT = 'groupId', PERSON_CAUGHT = 'personId', PERSON_FREED = 'personId', PERSON_KILLED = 'personId',
  PERSON_SAVED = 'personId', CREATURE_RELEASED = 'creatureId', CREATURE_DEFEATED = 'creatureId', SOLDIER_SHOT = 'creatureId', CREATURE_SPENT = 'creatureId',
  BOX_OPENED = 'boxId' }

-- The attack's events, as they come.
local function events(def, at, list)
  if not def.attack or not at then return end
  for _, e in ipairs(list) do
    if LOG[e.type] then
      print(('DATUM_ATTACK event=%s id=%s%s'):format(e.type, tostring(e[LOG[e.type]]),
        e.inSight ~= nil and (' inSight=' .. tostring(e.inSight)) or ''))
    elseif e.type:find('^BEACON') or e.type:find('^ATTACK') or e.type == 'SOLDIERS_CAME' or e.type == 'RAGE' then
      print(('DATUM_ATTACK event=%s clock=%.1f%s%s'):format(e.type, at.clock, e.n and (' n=' .. e.n) or '',
        e.saved and (' saved=%d killed=%d total=%d'):format(e.saved, e.killed, e.total) or ''))
    end
    if e.type == 'PERSON_CAUGHT' then
      local o, c = figures[e.personId], I.DatumEncounter.raiders()[e.creatureId]
      if valid(o) then o:sendEvent('DatumRunnerHeld', { held = true }) end
      if valid(c) then
        c:sendEvent('DatumRaidStrike', { at = at.people[e.personId].X, seconds = def.attack.creatures.strikeSeconds })
      end
    elseif e.type == 'PERSON_FREED' then
      local o = figures[e.personId]
      if valid(o) then o:sendEvent('DatumRunnerHeld', { held = false }) end
    elseif e.type == 'PERSON_KILLED' then
      strickenDown(def, e.personId)
    elseif e.type == 'SOLDIER_SHOT' then
      local o = soldiers[e.soldier]
      if valid(o) then o:sendEvent('DatumRunnerShoot', { at = e.atM }) end
      I.DatumEncounter.shotDown(e.creatureId)
    elseif e.type == 'CREATURE_SPENT' then          -- a bee, dead of its own sting
      I.DatumEncounter.shotDown(e.creatureId)
    elseif e.type == 'ATTACK_RESET' then
      for id in pairs(I.DatumEncounter.raiders()) do I.DatumEncounter.removeRaider(id) end
      for _, c in ipairs(corpses) do drop(c) end
      for _, o in pairs(figures) do drop(o) end
      for _, o in pairs(soldiers) do drop(o) end
      corpses, figures, soldiers, told, sentGoal = {}, {}, {}, {}, {}
    elseif e.type == 'ATTACK_STARTED' then
      bellIn = 0
    elseif e.type == 'ATTACK_ENDED' then
      blackLeft = BLACK.out
      local player = world.players[1]
      if player then player:sendEvent('DatumFade', BLACK) end
    end
  end
end

I.Activation.addHandlerForType(types.Creature, function(object)
  if IS_FIGURE[object.recordId] then return false end
end)

return {
  interfaceName = 'DatumAttack',
  interface = {
    input = input,
    sync = sync,
    events = events,
    -- Whether the quarter shows the quiet after the attack: from the middle of the black.
    settled = function() return settledAt ~= nil end,
    -- A dead creature's body, left to lie with the others (encounter.lua).
    corpse = function(o) corpses[#corpses + 1] = o end,
    -- For probes.
    figures = function() return figures end,
    soldiers = function() return soldiers end,
    marks = function() return marks end,
    after = function() return after end,
    corpses = function() return corpses end,
    bells = function() return bellCount end,
    black = function() return blackLeft ~= nil end,
  },
  eventHandlers = {
    -- Someone who cannot get past what stands in their way: a few steps on.
    DatumRunnerStuck = function(e)
      if not present(e.object) or types.Actor.isDead(e.object) then return end
      local dx, dy = e.goal[1] - e.at[1], e.goal[2] - e.at[2]
      local d = math.sqrt(dx * dx + dy * dy)
      local k = math.min(STEP_M, d) / math.max(d, 0.01)
      print(('DATUM_ATTACK stuck at=%.1f,%.1f goal=%.1f,%.1f'):format(e.at[1], e.at[2], e.goal[1], e.goal[2]))
      put(e.object, I.DatumMission.definition(), { e.at[1] + dx * k, e.at[2] + dy * k, 0 }, bearing(e.at, e.goal))
    end,
  },
  engineHandlers = {
    onSave = function()
      return { figures = figures, soldiers = soldiers, marks = marks, after = after, corpses = corpses,
        settled = settledAt ~= nil, leaving = leaving }
    end,
    onLoad = function(data)
      data = data or {}
      figures, soldiers, marks = data.figures or {}, data.soldiers or {}, data.marks or {}
      after, corpses, leaving = data.after or {}, data.corpses or {}, data.leaving or {}
      told, sentGoal, hall, blackLeft = {}, {}, nil, nil
      settledAt = data.settled and true or nil
    end,
  },
}
