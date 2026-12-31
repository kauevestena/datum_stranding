-- Test-only global probe: runs the pure domain inside OpenMW and performs
-- teleports requested by the player probe. Never ships.
local core = require('openmw.core')
local world = require('openmw.world')
local util = require('openmw.util')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')

local ran = false
local I = require('openmw.interfaces')
local types = require('openmw.types')
local def = require('domain.fixtures.relay_01')
local Pe = require('domain.perils')
local U = require('domain.util')
local Sky = require('domain.sky')

-- The same checks the headless suite makes, on the engine's Lua runtime.
local function domainSelfTest()
  local S = require('domain.survey')
  local P = require('domain.perils')
  local M = require('domain.mission')
  local V = require('domain.validate')
  local def = require('domain.fixtures.relay_01')
  local checks, failures = 0, {}
  local function check(ok, what)
    checks = checks + 1
    if not ok then failures[#failures + 1] = what end
  end
  check(V.validate(def) == true, 'validate')
  local base = { { id = 'B01', markM = def.base.markM, rangeM = def.base.rangeM, active = true } }
  for i, c in ipairs(def.goldenCases) do
    base[1].active = c.active
    local r = S.grade(base, c.offsetM, c.coverClass, def.quality)
    local ok = r.status == c.expected
    if ok and c.expectedMm then
      ok = math.abs(r.H - c.expectedMm[1]) <= 0.001 and math.abs(r.V - c.expectedMm[2]) <= 0.001
    end
    check(ok, 'golden ' .. i)
  end
  for _, c in ipairs(def.trapSelectionCases) do
    local got = table.concat(P.selectTraps(def, c.epoch, 4), ',')
    check(got == table.concat(c.expected, ','), 'traps epoch ' .. c.epoch)
  end
  -- A scripted nominal run: install, 30 s setup at 60 Hz, five dwells, submit.
  local state = M.new(def)
  local id = 0
  local function cmd(action)
    id = id + 1
    return { missionId = state.missionId, epoch = state.epoch, id = 'e' .. id, action = action }
  end
  M.command(state, def, cmd('INSTALL'), { X = def.base.markM })
  for _ = 1, 30 * 60 do M.update(state, def, { dt = 1 / 60, X = def.base.markM }) end
  check(state.phase == 'SURVEY', 'activation')
  for _, p in ipairs(def.points) do
    M.command(state, def, cmd('OBSERVE'), { X = p.markM })
    for _ = 1, math.ceil(Sky.dwellSeconds(def, p.coverClass) * 60) do M.update(state, def, { dt = 1 / 60, X = p.markM }) end
  end
  local r = M.command(state, def, cmd('SUBMIT'), { X = def.base.markM })
  check(r.ok and r.report.goodCount == 2, 'report')
  check(r.ok and math.abs(r.report.fenceLine.lengthM - 110) <= 0.001, 'fence line')
  check(r.ok and math.abs(r.report.longestBaselineM - 192.353841) <= 0.001, 'longest baseline')
  return checks, failures
end

-- M0a.2: the generated land honours every fixture anchor (world layout content checks).
local TERRAIN_TOLERANCE_M = 0.1
-- C1.3a: the home field of mission 1 too, in its own cells (DATUM_TERRAIN_HOME);
-- C2.3a: and mission 3's old quarry (DATUM_TERRAIN_QUARRY); C2.7a: and
-- mission 4's reed flats (DATUM_TERRAIN_FLATS); C3.3a: and mission 5's
-- watchpost (DATUM_TERRAIN_WATCHPOST); C4.3a: and mission 6's far orchard
-- (DATUM_TERRAIN_ORCHARD); C4.5a: and mission 7's monitor station
-- (DATUM_TERRAIN_STATION); C4.7a: and mission 8's old boundary
-- (DATUM_TERRAIN_BOUNDARY); C5.3: and mission 9's lower quarter
-- (DATUM_TERRAIN_BREACH); C5.7: and mission 10's divide (DATUM_TERRAIN_DIVIDE);
-- C7.7: and the open job's sawmill (DATUM_TERRAIN_SAWMILL).
local function terrainCheck()
  for _, item in ipairs({ { 'DATUM_TERRAIN', 'relay_01' }, { 'DATUM_TERRAIN_HOME', 'tutorial_01' },
                          { 'DATUM_TERRAIN_QUARRY', 'quarry_03' }, { 'DATUM_TERRAIN_FLATS', 'flats_04' },
                          { 'DATUM_TERRAIN_WATCHPOST', 'watchpost_05' }, { 'DATUM_TERRAIN_ORCHARD', 'orchard_06' },
                          { 'DATUM_TERRAIN_STATION', 'station_07' }, { 'DATUM_TERRAIN_BOUNDARY', 'boundary_08' },
                          { 'DATUM_TERRAIN_BREACH', 'breach_09' }, { 'DATUM_TERRAIN_DIVIDE', 'divide_10' },
                          { 'DATUM_TERRAIN_SAWMILL', 'sawmill_11' } }) do
    local def = require('domain.fixtures.' .. item[2])
    local worst, worstId, bad, n = 0, '-', {}, 0
    for _, a in ipairs(V.anchors(def)) do
      local p = V.toEngine(a.enu, def)
      local cx, cy = ENU.cellOf(p)
      local h = core.land.getHeightAt(util.vector3(p[1], p[2], p[3]), world.getExteriorCell(cx, cy))
      local err = math.abs((h - p[3]) / ENU.UNITS_PER_METRE)
      n = n + 1
      if err > worst then worst, worstId = err, a.id end
      if err > TERRAIN_TOLERANCE_M then bad[#bad + 1] = a.id end
    end
    print(('%s ok=%s anchors=%d worst=%.3f m at %s %s'):format(
      item[1], tostring(#bad == 0), n, worst, worstId, table.concat(bad, ',')))
  end
end

local encWatch
-- M6.8 (F13): every level, both ways, during one dwell. The player probe
-- switches the level; this side records each level the mission takes and
-- the seconds the mission's timeline gives each while the dwell runs.
local LEVELS = { 'easy', 'medium', 'hard', 'survival' }
local dwell = nil
local function dwellSample()
  local Mi = dwell and I.DatumMission.state()
  if Mi and dwell.levels[#dwell.levels] ~= Mi.difficulty then dwell.levels[#dwell.levels + 1] = Mi.difficulty end
end
local function dwellLevels(e)
  local Mi = I.DatumMission.state()
  if e.cmd == 'start' then
    dwell = { levels = { Mi.difficulty }, timeline = U.deepcopy(Mi.difficultyTimeline) }
    return
  end
  if not dwell then return end
  dwellSample()
  local gained, all = {}, true
  for _, l in ipairs(LEVELS) do
    local g = Mi.difficultyTimeline[l] - (dwell.timeline[l] or 0)
    gained[#gained + 1] = ('%s:%.2f'):format(l, g)
    if g <= 0 then all = false end
  end
  local seen = table.concat(dwell.levels, ',')
  local ok = seen == e.want and all and e.accepted == true and e.interrupted ~= true
  print(('DATUM_FIELD %s ok=%s levels=%s want=%s gained=%s accepted=%s interrupted=%s'):format(e.label, tostring(ok),
    seen, e.want, table.concat(gained, ','), tostring(e.accepted), tostring(e.interrupted == true)))
  dwell = nil
end

local function onUpdate(dt)
  encWatch(dt)
  dwellSample()
  if ran then return end
  ran = true
  -- No ambient ants: the encounter steps set the levels they test.
  I.DatumEncounter.setLevel('easy')
  local ok, checks, failures = pcall(domainSelfTest)
  if not ok then
    print('DATUM_DOMAIN ok=false error=' .. tostring(checks))
  else
    print(('DATUM_DOMAIN ok=%s checks=%d failures=%d lua=%s jit=%s %s'):format(
      tostring(#failures == 0), checks, #failures, tostring(_VERSION), tostring(type(jit) == 'table'),
      table.concat(failures, ';')))
  end
  local tok, terr = pcall(terrainCheck)
  if not tok then print('DATUM_TERRAIN ok=false error=' .. tostring(terr)) end
end

local function teleportPlayer(e)
  local player = world.players[1]
  local opts = { onGround = e.onGround or false }
  if e.yaw then opts.rotation = util.transform.rotateZ(e.yaw) end
  local cx, cy = ENU.cellOf({ e.x, e.y })
  player:teleport(world.getExteriorCell(cx, cy), util.vector3(e.x, e.y, e.z), opts)
end

-- M0a.2e: one mutant ant, spawned at runtime and driven by probe_ant.lua.
local ant = nil
local props = {}
local function antCommand(e)
  if e.cmd == 'spawn' then
    -- C2.4: e.record names another creature (the crooked-winged mutant),
    -- e.tag its marker (DATUM_<tag>).
    -- C5.8a: e.script another test script (Kauê's figure: probe_kaue.lua).
    ant = world.createObject(e.record or 'ds_mutant_ant')
    ant:addScript(e.script or 'scripts/probe_ant.lua', { tag = e.tag })
    local cx, cy = ENU.cellOf({ e.x, e.y })
    ant:teleport(world.getExteriorCell(cx, cy), util.vector3(e.x, e.y, e.z),
      { onGround = true, rotation = util.transform.rotateZ(e.yaw) })
  elseif e.cmd == 'prop' then
    -- C5.8a: a static beside the creature (the broken shield), removed with it.
    local o = world.createObject(e.record)
    local cx, cy = ENU.cellOf({ e.x, e.y })
    o:teleport(world.getExteriorCell(cx, cy), util.vector3(e.x, e.y, e.z),
      { onGround = true, rotation = util.transform.rotateZ(e.yaw or 0) })
    props[#props + 1] = o
    print(('DATUM_KAUE_FIG prop ok=%s record=%s'):format(tostring(o:isValid() and o.recordId == e.record), e.record))
  elseif e.cmd == 'remove' then
    if ant then ant:remove() end
    ant = nil
    for _, o in ipairs(props) do if o:isValid() then o:remove() end end
    props = {}
  elseif ant then
    e.target = world.players[1]
    ant:sendEvent('DatumAntCmd', e)
  end
end


-- M0b.1: the encounter director (content/scripts/datum/encounter.lua) at
-- work. The player probe sets levels, places C1 and asks for reports; this
-- side watches C1 and the player every frame and prints DATUM_ENC markers.
local function enu(o) local p = o.position return ENU.toEnu(ENU.VALLEY_ORIGIN, { p.x, p.y, p.z }) end
local function distH(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) end
local watch = nil   -- { id, t, track = { {t, p, mode} }, since = { mode -> first t }, node }
local clock = 0

local function encReport(e)
  local E = I.DatumEncounter
  local def = require('domain.fixtures.relay_01')
  local player = world.players[1]
  if e.cmd == 'population' then
    local ids, health, ok = {}, {}, true
    for _, id in ipairs(require('domain.perils').population(def, E.level())) do
      local ant = E.ants()[id]
      ok = ok and ant ~= nil and ant:isValid()
      if ant and ant:isValid() then
        local h = types.Actor.stats.dynamic.health(ant)
        health[#health + 1] = ('%s:%.0f/%.0f'):format(id, h.current, h.base)
        ok = ok and h.base == Pe.stat(def, E.level(), 'mutant-ant', 'creatureHealth')
      end
    end
    local all = {}
    for id, ant in pairs(E.ants()) do if ant:isValid() then all[#all + 1] = id end end
    table.sort(all)
    ok = ok and table.concat(all, ',') == (e.expect or '')
    print(('DATUM_ENC population level=%s ok=%s ids=%s health=%s'):format(E.level(), tostring(ok),
      table.concat(all, ','), table.concat(health, ',')))
  elseif e.cmd == 'place' then
    -- C7.1c: these scenes are one ant's. The rest of its pack waits far off,
    -- in cells the engine does not move.
    local first, away = Pe.pack(def, e.id), enu(player)[1] > 40 and { -105, -46, 3 } or { 205, 165, 13 }
    for id, ant in pairs(E.ants()) do
      if first and id ~= e.id and Pe.pack(def, id) == first and distH(enu(ant), away) > 20 then
        E.place(id, away, { 0, 0, 0 }, 1)
      end
    end
    E.place(e.id, e.at, e.towards, e.node)
    watch = { id = e.id, track = {}, since = {}, t0 = clock }
  elseif e.cmd == 'hit' then
    local ant = E.ants()[e.id]
    player:sendEvent('Hit', { attacker = ant, successful = true, strength = 1, sourceType = 'melee',
      damage = { health = e.damage } })
  elseif e.cmd == 'pursue' and watch then
    -- Speed over one second of steady pursuit, after the turn and the start.
    local t0 = watch.since.pursue
    local a, b
    for _, s in ipairs(watch.track) do
      if t0 and s.mode == 'pursue' and s.t - t0 >= 0.6 and not a then a = s end
      if a and s.mode == 'pursue' and s.t - a.t <= 1.0 then b = s end
    end
    local mps = (a and b and b.t > a.t) and distH(a.p, b.p) / (b.t - a.t) or 0
    local want = Pe.stat(def, E.level(), 'mutant-ant', 'pursueMps')
    local ant = E.ants()[watch.id]
    print(('DATUM_ENC pursue ok=%s speed=%.2f target=%.2f m/s engine=%.2f speedAttr=%.0f seen=%s'):format(
      tostring(math.abs(mps / want - 1) < 0.1), mps, want,
      types.Actor.getWalkSpeed(ant) / ENU.UNITS_PER_METRE, types.Actor.stats.attributes.speed(ant).modified,
      tostring(t0 ~= nil)))
  elseif e.cmd == 'strike' then
    local h = types.Actor.stats.dynamic.health(player).current
    print(('DATUM_ENC strike ok=%s health=%.1f expected=%.1f attack=%s'):format(
      tostring(math.abs(h - e.expect) < 0.01), h, e.expect, tostring(watch and watch.since.attack ~= nil)))
  elseif (e.cmd == 'retreat' or e.cmd == 'edge') and watch then
    local minR, arrived = math.huge, nil
    for _, s in ipairs(watch.track) do
      minR = math.min(minR, distH(s.p, def.clearing.centerM))
      if not arrived and s.mode == 'search' then arrived = s end
    end
    local h = types.Actor.stats.dynamic.health(player).current
    local edge = require('domain.creature').edgeRadius(def, E.level())
    local ok = arrived ~= nil and minR >= edge - 0.3 and math.abs(e.lost - e.damage) < 0.01
    local extra = ''
    if e.cmd == 'retreat' then
      local node = watch.node and def.layout.retreatNodesM[watch.node]
      local d = (node and arrived) and distH(arrived.p, node) or -1
      -- The player entered the refuge during the second attack's windup.
      -- The refuge has healed them by now (specs/encounter-tuning.md).
      ok = ok and h == types.Actor.stats.dynamic.health(player).base and (e.attacks or 0) >= 2 and watch.since.retreat ~= nil and node ~= nil and d >= 0 and d <= 1.5
      extra = (' attacks=%d node=%s hidden=%s arrival=%.2f m after=%.1f s'):format(e.attacks or 0, tostring(watch.node),
        tostring(watch.hidden), d, arrived and watch.since.retreat and arrived.t - watch.since.retreat or -1)
    else
      -- It must have stopped at the edge itself, not short of it.
      local r = arrived and distH(arrived.p, def.clearing.centerM) or -1
      ok = ok and watch.since.pursue ~= nil and r <= edge + 1.5
      extra = (' stop=%.2f m from the centre, %.2f m from the player'):format(r,
        arrived and distH(arrived.p, enu(player)) or -1)
    end
    print(('DATUM_ENC %s ok=%s minRadius=%.2f edge=%.1f health=%.1f lost=%.1f%s'):format(e.cmd, tostring(ok), minR, edge, h, e.lost, extra))
  elseif e.cmd == 'seen' and watch then
    -- Seen from where it was placed: the pursuit began with the ant still near it.
    local first
    for _, s in ipairs(watch.track) do
      if s.mode == 'pursue' then first = s break end
    end
    local d = first and distH(first.p, enu(player)) or -1
    print(('DATUM_ENC seen ok=%s level=%s distance=%.1f m sight=%d m'):format(
      tostring(first ~= nil and d >= e.from - 4 and d <= Pe.stat(def, E.level(), 'mutant-ant', 'sightM')), E.level(), d,
      Pe.stat(def, E.level(), 'mutant-ant', 'sightM')))
  elseif e.cmd == 'ring' and watch then
    -- A Hard ant follows the player into the bright ring and strikes there.
    local minR = math.huge
    for _, s in ipairs(watch.track) do minR = math.min(minR, distH(s.p, def.clearing.centerM)) end
    local h = types.Actor.stats.dynamic.health(player).current
    local pr = distH(enu(player), def.clearing.centerM)
    local ok = minR < def.clearing.penumbraRadiusM and minR >= def.clearing.radiusM - 0.3
      and math.abs(h - e.health) < 0.01 and pr > def.clearing.radiusM and pr < def.clearing.penumbraRadiusM
    print(('DATUM_ENC ring ok=%s level=%s minRadius=%.2f player=%.2f health=%.1f expected=%.1f'):format(
      tostring(ok), E.level(), minR, pr, h, e.health))
  elseif e.cmd == 'health' then
    print(('DATUM_ENC %s ok=%s lost=%.1f expected=%.1f'):format(e.label, tostring(math.abs(e.lost - e.damage) < 0.01),
      e.lost, e.damage))
  elseif e.cmd == 'level' then
    E.setLevel(e.level)
  end
end

encWatch = function(dt)
  clock = clock + dt
  if not watch then return end
  local E = I.DatumEncounter
  local ant = E.ants()[watch.id]
  if not (ant and ant:isValid()) then return end
  local mode = E.mode(watch.id)
  local s = { t = clock, p = enu(ant), mode = mode }
  watch.track[#watch.track + 1] = s
  if mode ~= watch.last then
    watch.last = mode
    watch.since[mode] = watch.since[mode] or clock
    print(('DATUM_ENC mode id=%s mode=%s t=%.2f r=%.2f'):format(watch.id, mode, clock - watch.t0,
      distH(s.p, { 0, 0 })))
    world.players[1]:sendEvent('DatumEncMode', { id = watch.id, mode = mode })
  end
end

local function encMode(e)
  if watch and e.id == watch.id and e.mode == 'retreat' then watch.node, watch.hidden = e.node, e.hidden end
end


-- M0b.2: the field tools. Hits on ants arrive as DatumCreatureHurt from
-- the creature script; the player probe asks for the checks.
local hurts, before = {}, nil
local function toolsCommand(e)
  local def = require('domain.fixtures.relay_01')
  local player = world.players[1]
  local inv = types.Actor.inventory(player)
  if e.cmd == 'kit' then
    local f, p, r = inv:countOf('ds_facao'), inv:countOf('ds_pistol'), inv:countOf('ds_pistol_round')
    print(('DATUM_TOOLS kit ok=%s facao=%d pistol=%d rounds=%d'):format(
      tostring(f == 1 and p == 1 and r == def.encounter.pistol.rounds), f, p, r))
  elseif e.cmd == 'arm' then
    hurts = {}
    local ant = I.DatumEncounter.ants()[e.id or 'C1']
    before = ant and types.Actor.stats.dynamic.health(ant).current
  elseif e.cmd == 'hit' then
    local want = e.weapon == 'ds_pistol' and def.encounter.pistol.damage or def.encounter.facao.damage
    local h = hurts[1]
    local ok = #hurts == 1 and h.weapon == e.weapon and math.abs(h.damage - want) < 1e-6
      and before ~= nil and math.abs(h.health - math.max(0, before - want)) < 1e-6
    -- BE02: the blow that ends it, when the probe says this one does.
    if e.kills ~= nil then ok = ok and (h.health <= 0) == e.kills end
    local rounds = inv:countOf('ds_pistol_round')
    if e.rounds then ok = ok and rounds == e.rounds end
    print(('DATUM_TOOLS %s ok=%s hits=%d weapon=%s damage=%s health=%s rounds=%d source=%s'):format(e.label,
      tostring(ok), #hurts, h and h.weapon or '-', h and ('%.1f'):format(h.damage) or '-',
      h and ('%.1f'):format(h.health) or '-', rounds, h and tostring(h.sourceType) or '-'))
  elseif e.cmd == 'empty' then
    local rounds = inv:countOf('ds_pistol_round')
    print(('DATUM_TOOLS empty ok=%s hits=%d rounds=%d'):format(tostring(#hurts == 0 and rounds == 0), #hurts, rounds))
  elseif e.cmd == 'strip' then
    local r = inv:find('ds_pistol_round')
    if r then r:remove() end
  elseif e.cmd == 'brush' then
    local cleared = I.DatumField.cleared('BR01')
    print(('DATUM_TOOLS brush ok=%s cleared=%s'):format(tostring(cleared), tostring(cleared)))
  elseif e.cmd == 'noise' then
    local mode = watch and I.DatumEncounter.mode(watch.id)
    local ok = watch ~= nil and watch.since.investigate ~= nil
    print(('DATUM_TOOLS noise ok=%s mode=%s heardAfter=%s'):format(tostring(ok), tostring(mode),
      watch and watch.since.investigate and ('%.2f'):format(watch.since.investigate - watch.t0) or '-'))
  end
end
local function creatureHurt(e) hurts[#hurts + 1] = e end

-- M0a.2e: the base station on B01, placed at runtime as M2 will install it.
local station = nil
local function kitCommand(e)
  if e.cmd == 'place' then
    station = world.createObject('ds_base_station')
    local cx, cy = ENU.cellOf({ e.x, e.y })
    station:teleport(world.getExteriorCell(cx, cy), util.vector3(e.x, e.y, e.z))
  elseif e.cmd == 'check' and station then
    local p = station.position
    local d = math.sqrt((p.x - e.x) ^ 2 + (p.y - e.y) ^ 2 + (p.z - e.z) ^ 2) / ENU.UNITS_PER_METRE
    print(('DATUM_KIT base ok=%s offset=%.3f m model=%s'):format(tostring(d < 0.01), d,
      tostring(station.type.records[station.recordId].model)))
  elseif e.cmd == 'remove' and station then
    station:remove()
    station = nil
  end
end

-- M0b.3: persistence. The world as the probe sees it: every ant's health
-- and mode, the mission's timer and epoch, the save gate. onSave keeps the
-- snapshot taken at the moment of the save, so the probe can compare the
-- world after the load with it.
local function persistSnapshot()
  local E, Mi = I.DatumEncounter, I.DatumMission.state()
  local ants = {}
  for id, ant in pairs(E.ants()) do
    if ant:isValid() and ant.count > 0 then
      local h = types.Actor.stats.dynamic.health(ant)
      ants[id] = { base = h.base, current = h.current, mode = E.mode(id) }
    end
  end
  local player = world.players[1]
  -- Every base station in B01's cell, and the mission's own one's offset from the mark.
  local b = V.toEngine(def.base.markM)
  local stations = 0
  for _, o in ipairs(world.getExteriorCell(ENU.cellOf(b)):getAll(types.Static)) do
    if o.recordId == 'ds_base_station' and o.count > 0 then stations = stations + 1 end
  end
  local st, offset = I.DatumMission.station(), -1
  if st and st:isValid() then
    local p = st.position
    offset = math.sqrt((p.x - b[1]) ^ 2 + (p.y - b[2]) ^ 2 + (p.z - b[3]) ^ 2) / ENU.UNITS_PER_METRE
  end
  return {
    stations = stations, offset = offset, items = types.Actor.inventory(player):countOf('ds_base_receiver'),
    level = E.level(), ants = ants, epoch = Mi.epoch, phase = Mi.phase, base = Mi.base.state,
    setup = Mi.base.setupElapsed, chargen = world.mwscript.getGlobalVariables(player).chargenstate,
    rounds = types.Actor.inventory(player):countOf('ds_pistol_round'),
    brush = I.DatumField.cleared('BR01'),
    difficulty = Mi.difficulty, armed = table.concat(Mi.armedTraps, ','),
    waiting = U.deepcopy(Mi.traps.waiting or {}), spotted = U.deepcopy(Mi.traps.spotted or {}),
  }
end
local function idSet(set)
  local ids = {}
  for id, v in pairs(set or {}) do if v then ids[#ids + 1] = id end end
  table.sort(ids)
  return table.concat(ids, ',')
end
local function describe(snap)
  local ids = {}
  for id in pairs(snap.ants) do ids[#ids + 1] = id end
  table.sort(ids)
  local parts = {}
  for _, id in ipairs(ids) do
    local a = snap.ants[id]
    parts[#parts + 1] = ('%s:%.0f/%.0f:%s'):format(id, a.current, a.base, tostring(a.mode))
  end
  return ('level=%s ants=%s epoch=%d phase=%s base=%s setup=%.2f chargen=%d rounds=%d brush=%s stations=%d offset=%.3f items=%d difficulty=%s traps=%s waiting=%s spotted=%s'):format(
    snap.level, table.concat(parts, ','), snap.epoch, snap.phase, snap.base, snap.setup, snap.chargen,
    snap.rounds, tostring(snap.brush), snap.stations, snap.offset, snap.items, tostring(snap.difficulty),
    tostring(snap.armed), idSet(snap.waiting), idSet(snap.spotted))
end
local atSave = nil   -- the snapshot taken by the last save (restored by a load)
local function persistCommand(e)   -- e.since: seconds since the load (restored)
  local now = persistSnapshot()
  if e.cmd == 'gate' then
    print(('DATUM_SAVE gate label=%s %s'):format(e.label, describe(now)))
  elseif e.cmd == 'station' then
    -- M2.1: one base on B01 once installed with E, none while carried.
    -- M2.3: the receiver is in the pack while carried and leaves it once.
    local want = e.out and 1 or 0
    local ok = now.stations == want and (not e.out or (now.offset >= 0 and now.offset < 0.01))
      and now.items == 1 - want
    print(('DATUM_BASE %s ok=%s %s'):format(e.label, tostring(ok), describe(now)))
  elseif e.cmd == 'live' then
    -- Stats changed during a pursuit: the ant still pursues, at the new level's health.
    local a = now.ants[e.id]
    local want = Pe.stat(require('domain.fixtures.relay_01'), now.level, 'mutant-ant', 'creatureHealth')
    local ok = a ~= nil and a.base == want and a.mode == 'pursue'
    print(('DATUM_LOAD live ok=%s id=%s %s'):format(tostring(ok), e.id, describe(now)))
  elseif e.cmd == 'restored' then
    local ok, why = atSave ~= nil, atSave and '' or 'no save'
    if atSave then
      local function check(cond, what) if not cond then ok, why = false, why .. what .. ';' end end
      check(now.level == atSave.level, 'level')
      for id, a in pairs(atSave.ants) do
        local b = now.ants[id]
        check(b ~= nil and b.base == a.base and math.abs(b.current - a.current) < 0.01, 'ant ' .. id)
        check(b ~= nil and b.mode == a.mode, 'mode ' .. id)
      end
      for id in pairs(now.ants) do check(atSave.ants[id] ~= nil, 'extra ' .. id) end
      check(now.epoch == atSave.epoch + 1, 'epoch')
      -- The timer picks up where the save left it and has run since the load.
      local ran = now.setup - atSave.setup
      check(now.phase == atSave.phase and ran >= -0.01 and ran <= (e.since or 0) + 0.3, 'timer')
      check(now.rounds == atSave.rounds and now.brush == atSave.brush and now.items == atSave.items, 'kit')
      check(now.chargen == -1, 'gate')
      check(now.stations == 1 and now.offset >= 0 and now.offset < 0.01, 'station')
      -- M4b.2: the level and the selected traps come back as saved; a trap
      -- set at the save stays set (one waiting then may have been set since).
      check(now.difficulty == atSave.difficulty and now.armed == atSave.armed and now.armed ~= '', 'traps')
      check(idSet(now.spotted) == idSet(atSave.spotted), 'spotted')
      for id in pairs(now.waiting or {}) do check(atSave.waiting and atSave.waiting[id], 'waiting ' .. id) end
    end
    print(('DATUM_LOAD restored ok=%s why=%s'):format(tostring(ok), why))
    print('DATUM_LOAD saved ' .. (atSave and describe(atSave) or '-'))
    print('DATUM_LOAD now ' .. describe(now))
  end
end

-- M3.1: an observation recorded in the engine against the fixture's golden
-- case at that mark (same position and cover class): class, H, V and the
-- baseline, and the ground mark reduced exactly into the register's frame
-- (the base's registered coordinates plus the mark's offset from B01, as in
-- the fixture's reduction cases).
local function surveyCommand(e)
  local Mi = I.DatumMission.state()
  if e.cmd == 'obs' then
    local o, p, g = Mi.observations[e.id], nil, nil
    for _, q in ipairs(def.points) do if q.id == e.id then p = q end end
    for _, c in ipairs(def.goldenCases) do
      local m = c.offsetM
      if p and m[1] == p.markM[1] and m[2] == p.markM[2] and m[3] == p.markM[3] and c.coverClass == p.coverClass then g = c end
    end
    local ok, why = o ~= nil and g ~= nil, (o and '' or 'not recorded;') .. (g and '' or 'no golden case;')
    if ok then
      local function check(cond, what) if not cond then ok, why = false, why .. what .. ';' end end
      check(o.class == g.expected, 'class')
      check(math.abs(o.H - g.expectedMm[1]) < 0.004 and math.abs(o.V - g.expectedMm[2]) < 0.004, 'H/V')
      check(not g.expectedBaselineM or math.abs(o.baselineM - g.expectedBaselineM) < 0.1, 'baseline')
      check(o.baseId == def.base.id, 'base')
      local reg, b = def.base.registeredM, def.base.markM
      local ground = true
      for i = 1, 3 do ground = ground and math.abs(o.groundM[i] - (reg[i] + p.markM[i] - b[i])) < 0.001 end
      check(ground, 'ground')
    end
    print(('DATUM_OBS %s ok=%s why=%s class=%s H=%.3f V=%.3f d=%.3f expected=%s %s/%s'):format(e.id, tostring(ok), why,
      o and o.class or '-', o and o.H or -1, o and o.V or -1, o and o.baselineM or -1, g and g.expected or '-',
      g and tostring(g.expectedMm[1]) or '-', g and tostring(g.expectedMm[2]) or '-'))
  elseif e.cmd == 'activate' then
    -- M3.2: the clue's prop, activated by the player as E would.
    local c
    for _, k in ipairs(def.clues) do if k.id == e.id then c = k end end
    local at = V.toEngine(c.positionM)
    local found = nil
    for _, o in ipairs(world.getExteriorCell(ENU.cellOf(at)):getAll(types.Activator)) do
      local p = o.position
      if math.abs(p.x - at[1]) < 0.5 * ENU.UNITS_PER_METRE and math.abs(p.y - at[2]) < 0.5 * ENU.UNITS_PER_METRE then
        found = o
      end
    end
    if found then found:activateBy(world.players[1]) end
    print(('DATUM_CLUE activate id=%s prop=%s'):format(e.id, found and found.recordId or 'none'))
  elseif e.cmd == 'clues' or e.cmd == 'restored' then
    local ids = {}
    for _, k in ipairs(def.clues) do if Mi.clues[k.id] then ids[#ids + 1] = k.id end end
    local n = 0
    for _ in pairs(Mi.observations) do n = n + 1 end
    local ok = table.concat(ids, ',') == table.concat(e.want, ',')
    if e.cmd == 'restored' then
      ok = ok and e.loaded and n == #def.points and Mi.phase == 'RETURN'
      print(('DATUM_LOAD after-survey ok=%s clues=%s observations=%d phase=%s'):format(tostring(ok),
        table.concat(ids, ','), n, Mi.phase))
    else
      print(('DATUM_CLUE %s ok=%s clues=%s'):format(e.label, tostring(ok), table.concat(ids, ',')))
    end
  elseif e.cmd == 'done' then
    local n = 0
    for _ in pairs(Mi.observations) do n = n + 1 end
    local ok = n == #def.points and Mi.observationCount == #def.points and Mi.phase == 'RETURN'
    print(('DATUM_SURVEY order=%s ok=%s recorded=%d count=%d phase=%s'):format(e.order, tostring(ok), n,
      Mi.observationCount, Mi.phase))
  end
end

-- M4a.1: incapacitation and the checkpoint restore. 'mark' notes what must
-- persist through the restore; 'check' compares the world with the checkpoint.
local marked = nil
local function recoveryCommand(e)
  local def = require('domain.fixtures.relay_01')
  local Mi = I.DatumMission.state()
  local player = world.players[1]
  local inv = types.Actor.inventory(player)
  if e.cmd == 'mark' then
    local clues = 0
    for _ in pairs(Mi.clues) do clues = clues + 1 end
    marked = { epoch = Mi.epoch, incapacitations = Mi.incapacitations, elapsed = Mi.elapsedActive,
      difficulty = Mi.difficulty, clues = clues }
  elseif e.cmd == 'spend' then
    local r = inv:find('ds_pistol_round')
    if r then r:remove(1) end
  elseif e.cmd == 'give' then
    world.createObject('ds_pistol_round', e.n):moveInto(inv)
  elseif e.cmd == 'check' and marked then
    local fails = {}
    local function check(cond, what) if not cond then fails[#fails + 1] = what end end
    local r = I.DatumMission.lastRestore()
    local cp = e.checkpoint
    local spawn = cp == 'ENTRY' and def.spawnM or def.checkpointSpawnM
    local clues = 0
    for _ in pairs(Mi.clues) do clues = clues + 1 end
    check(r and r.checkpoint == cp and r.lost == e.lost, 'event')
    check(Mi.phase == (cp == 'ENTRY' and 'APPROACH' or 'SURVEY'), 'phase')
    check(Mi.base.state == (cp == 'ENTRY' and 'CARRIED' or 'ACTIVE'), 'base')
    check(Mi.observationCount == 0, 'ledger')
    check(Mi.epoch == marked.epoch + 1 and Mi.incapacitations == marked.incapacitations + 1, 'epoch')
    check(Mi.difficulty == marked.difficulty and Mi.elapsedActive >= marked.elapsed and clues == marked.clues, 'persisted')
    local d = distH(enu(player), spawn)
    check(d < 1.5, 'spawn')
    local health = types.Actor.stats.dynamic.health(player)
    check(health.current == health.base, 'health')
    local rounds = inv:countOf('ds_pistol_round')
    local wantRounds = e.rounds or Mi.checkpoint.ammo
    check(rounds == wantRounds and (e.notRounds == nil or rounds ~= e.notRounds), 'rounds')
    local brush = I.DatumField.cleared('BR01')
    check(brush == e.brush, 'brush')
    local station = I.DatumMission.station()
    check((station ~= nil) == (cp ~= 'ENTRY'), 'station')
    check(inv:countOf('ds_base_receiver') == (cp == 'ENTRY' and 1 or 0), 'receiver')
    local antsLine = {}
    for _, id in ipairs(require('domain.perils').population(def, I.DatumEncounter.level())) do
      local ant = I.DatumEncounter.ants()[id]
      local nodes
      for _, pt in ipairs(def.layout.patrols) do if pt.id == id then nodes = pt.nodesM end end
      local ok = ant ~= nil and ant:isValid() and not types.Actor.isDead(ant)
      local h = ok and types.Actor.stats.dynamic.health(ant)
      local at = ok and distH(enu(ant), nodes[1]) or -1
      ok = ok and h.current == h.base and I.DatumEncounter.mode(id) == 'patrol' and at < 4
      check(ok, 'ant ' .. id)
      antsLine[#antsLine + 1] = ('%s:%s/%.0f/%.1fm'):format(id, tostring(I.DatumEncounter.mode(id)),
        h and h.current or -1, at)
    end
    print(('DATUM_RECOVERY %s ok=%s checkpoint=%s lost=%s phase=%s base=%s obs=%d epoch=%d incapacitations=%d level=%s spawn=%.2fm health=%.0f/%.0f rounds=%d/%d brush=%s station=%s receiver=%d ants=%s fails=%s'):format(
      e.label, tostring(#fails == 0), tostring(r and r.checkpoint), tostring(r and r.lost), Mi.phase, Mi.base.state,
      Mi.observationCount, Mi.epoch, Mi.incapacitations, Mi.difficulty, d, health.current, health.base, rounds, wantRounds,
      tostring(brush), tostring(station ~= nil), inv:countOf('ds_base_receiver'), table.concat(antsLine, ','),
      table.concat(fails, ',')))
  end
end

-- M4a.2: the encounter in the field. Levels come from the settings page;
-- this side reports what the director and the mission hold.
local function fieldCommand(e)
  local def = require('domain.fixtures.relay_01')
  local E, Mi = I.DatumEncounter, I.DatumMission.state()
  local player = world.players[1]
  local X = enu(player)
  local ids, far = {}, true
  for id, ant in pairs(E.ants()) do
    if ant:isValid() and ant.count > 0 then
      ids[#ids + 1] = ('%s@%.0fm'):format(id, distH(enu(ant), X))
      if distH(enu(ant), X) < def.encounter.creatureCommon.spawnMinDistanceM then far = false end
    end
  end
  table.sort(ids)
  local dismissed = #E.dismissed()
  local leaving = {}
  for _, ant in ipairs(E.dismissed()) do
    if ant:isValid() then
      local a = enu(ant)
      leaving[#leaving + 1] = ('%.0f,%.0f@%.0fm'):format(a[1], a[2], distH(a, X))
    end
  end
  local pending = 0
  for _ in pairs(E.pending()) do pending = pending + 1 end
  if e.cmd == 'poll' then
    if dismissed == 0 then player:sendEvent('DatumFieldGone', {}) end
    return
  end
  local ok
  if e.cmd == 'level' then
    ok = E.level() == e.level and Mi.difficulty == e.level and #ids == e.ants and pending == 0
  elseif e.cmd == 'spawned' then
    ok = E.level() == e.level and Mi.difficulty == e.level and #ids == e.ants and pending == 0 and far
  elseif e.cmd == 'dismissed' then
    ok = E.level() == e.level and Mi.difficulty == e.level and #ids == 0
  elseif e.cmd == 'gone' then
    ok = #ids == 0 and dismissed == 0
  end
  print(('DATUM_FIELD %s ok=%s level=%s mission=%s ants=%s dismissed=%d leaving=%s pending=%d%s'):format(e.label,
    tostring(ok), E.level(), Mi.difficulty, table.concat(ids, ','), dismissed, table.concat(leaving, ';'), pending,
    e.extra or ''))
end

-- M4b.2: Survival traps. The player probe asks which traps the mission will
-- select, and for checks of the selection; the noises a snare makes are
-- counted here (every global script hears DatumNoise).
local trapNoises = 0
local function trapNoise(e) if e.kind == 'trapTrigger' then trapNoises = trapNoises + 1 end end
local function trapCommand(e)
  local def = require('domain.fixtures.relay_01')
  local P = require('domain.perils')
  local Mi = I.DatumMission.state()
  local player = world.players[1]
  local k = def.encounter.difficulties.survival.traps
  if e.cmd == 'predict' then
    player:sendEvent('DatumTrapState', { armed = P.selectTraps(def, Mi.epoch, k), epoch = Mi.epoch })
    return
  end
  local waiting = Mi.traps.waiting or {}
  local parts = {}
  for _, id in ipairs(Mi.armedTraps) do parts[#parts + 1] = id .. (waiting[id] and ':waiting' or ':set') end
  local ok = true
  local function need(cond) ok = ok and cond == true end
  local x = e.expect or {}
  if x.level then need(Mi.difficulty == x.level) end
  if x.selection then need(table.concat(Mi.armedTraps, ',') == table.concat(P.selectTraps(def, Mi.epoch, k), ',')) end
  if x.armed then need(table.concat(Mi.armedTraps, ',') == x.armed) end
  for id, w in pairs(x.waiting or {}) do need((waiting[id] == true) == w) end
  if x.triggered then need(Mi.trapStats.triggered == x.triggered) end
  if x.noises then need(trapNoises == x.noises) end
  if x.epoch then need(Mi.epoch == x.epoch) end
  print(('DATUM_TRAP %s ok=%s level=%s epoch=%d traps=%s triggered=%d noises=%d%s'):format(e.label, tostring(ok),
    Mi.difficulty, Mi.epoch, table.concat(parts, ','), Mi.trapStats.triggered, trapNoises, e.extra or ''))
  player:sendEvent('DatumTrapState', { armed = Mi.armedTraps, epoch = Mi.epoch, triggered = Mi.trapStats.triggered,
    noises = trapNoises })
end

return {
  engineHandlers = {
    onUpdate = onUpdate,
    onSave = function()
      atSave = persistSnapshot()
      return { atSave = atSave, ran = ran }
    end,
    -- After a load the start-up checks have run: never reset the level again.
    onLoad = function(data) atSave, ran = data and data.atSave, data ~= nil and data.ran == true end,
  },
  eventHandlers = { DatumTeleport = teleportPlayer, DatumAnt = antCommand, DatumKit = kitCommand,
    DatumEnc = encReport, DatumCreatureMode = encMode, DatumTools = toolsCommand,
    DatumCreatureHurt = creatureHurt, DatumPersist = persistCommand, DatumSurvey = surveyCommand,
    DatumRecovery = recoveryCommand, DatumEncField = fieldCommand, DatumTrap = trapCommand,
    DatumNoise = trapNoise, DatumDwellLevels = dwellLevels },
}
