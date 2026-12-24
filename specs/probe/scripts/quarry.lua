-- C2.5 mission 3 probe (tools/omw_probe.sh --quarry BASE [--level LEVEL]): a
-- new game starts in Relay Valley, then the old quarry is started from BASE
-- (DatumStartMission with its baseId), its ground and definition in every
-- script (specs/quarry.md#acceptance).
--
-- C2.7b: the same probe runs mission 4 (--flats BASE, specs/reed-flats.md):
-- the mission comes from scripts/quarry_config.lua, and with it the
-- fixture, the hour, the unchosen mark (BC.unchosen), the fence and the
-- creatures' ground. The flats' run also walks the causeway into each reed
-- bed, blocked until the facão's cut clears it (RF05), and its creatures,
-- W1 and A1, are checked never to stand in the water (RF07). Its lines are
-- DATUM_Q4, the quarry's DATUM_Q3.
--
-- C3.4b: on Medium it also runs mission 5 (--watchpost B51 --level medium,
-- WP06), whose one mark is its base: A51 an ant and W51 a crooked-winged
-- mutant on patrol, each lured and lost in the refuge as the quarry's, and
-- neither ever within the story's clearance (story.creatureClearM) of the
-- crew's bodies. Its lines are DATUM_Q5. Its survey and story on Easy are
-- scripts/watchpost.lua's.
--
-- C4.3b: it also runs mission 6 (--orchard B61|B62, specs/orchard.md), the
-- far orchard: its survey from either mark (OR03, OR04, OR05, OR08) and,
-- at the fence's corners, the truth sites beyond the stream (OR06): each
-- seen once, its line on the HUD and its entry in the journal, and the
-- debrief's truth line once all are seen. On Medium W61 and A61 as the
-- quarry's (OR07). Its lines are DATUM_Q6.
--
-- C4.5b: and mission 7 (--station B71|B72, specs/station.md), the monitor
-- station: its survey from either mark (MS03, MS04, MS05, MS08) and, at the
-- fence's corners, the records on the crest (MS06), as the orchard's truth
-- sites. On Medium W71 below the windbreak and A71 on the crest as the
-- quarry's (MS07), both walking while the Surveyor is at the gate. Its lines
-- are DATUM_Q7.
--
-- C4.7b: and mission 8 (--boundary B81|B82, specs/boundary.md), the old
-- boundary: its survey from either mark (BD03, BD04, BD05, BD08) and, at the
-- fence's corners, the contradictions past the wall (BD06). On Medium W81
-- along the wall and A81 on the old line as the quarry's (BD07). Its lines
-- are DATUM_Q8.
--
-- On Easy (no creatures), the survey from BASE: the spawn at 13:00, the base
-- installed, its setup in the refuge from B31 and in the open from B32, the
-- four marks with their grades (QU03 from B31, QU04 from B32), the three
-- clues K31 to K33 activated as E does (QU08), the report filed: the fence's
-- worst H, the clues found out of three, and the debrief naming the mark not
-- chosen with its count of FIX points (QU05).
--
-- On Medium, the quarry's creatures (QU06, QU07): R1 a crooked-winged mutant
-- and F1 a mutant ant, of their records; R1 walks the terraces and the rim
-- and F1 the pit floor, neither able to fly. The surveyor, its base set up in
-- the refuge, stands in front of R1 until it gives chase: R1 rattles on
-- sighting, rattles again in its wind-up, and the blow is dodged; back in the
-- refuge the chase ends. Then F1 gives chase, with no cue, and is lost in the
-- refuge the same way. No creature ever stands in the refuge or on ground
-- brighter than its tolerance.
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local input = require('openmw.input')
local interfaces = require('openmw.interfaces')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local BC = require('domain.basechoice')
local M = require('domain.mission')
local Campaign = require('domain.campaign')
local okConf, CONF = pcall(require, 'scripts.quarry_config')
if not okConf then CONF = {} end
local MISSION = CONF.mission or 'quarry-03'
local ENTRY
for _, m in ipairs(Campaign.MISSIONS) do if m.id == MISSION then ENTRY = m end end
local quarry = require('domain.fixtures.' .. ENTRY.fixture)
local CANDIDATES = quarry.baseCandidates ~= nil   -- mission 5 has one mark, its base
local BASE = CONF.base or (CANDIDATES and quarry.baseCandidates[1].id or quarry.base.id)
local LEVEL = CONF.level or 'easy'
local MEDIUM = LEVEL == 'medium'
local TAG = 'q' .. ENTRY.number
-- Each mission's hour (scripts/datum/bootstrap.lua) and the ground its
-- medium creatures keep to: the quarry's winged mutant on the terraces and
-- rim, its ant on the pit floor; on the flats both on the marsh, out of the
-- water (E.FLATS_ORIGIN stands 1.2 m above the water plane).
local HOUR = { ['quarry-03'] = 13.0, ['flats-04'] = 10.5, ['watchpost-05'] = 16.5, ['orchard-06'] = 9.0,
  ['station-07'] = 14.0, ['boundary-08'] = 12.0 }
local WATER_M = -ENU.ORIGINS[quarry.frameId][3] / ENU.UNITS_PER_METRE
local GROUND = {
  ['quarry-03'] = { wing = function(c) return c.lo > 12 end, ant = function(c) return c.hi < 8 end },
  ['flats-04'] = { wing = function(c) return c.lo > WATER_M + 0.3 and c.hi < 3 end,
                   ant = function(c) return c.lo > WATER_M + 0.3 and c.hi < 3 end },
  -- The watchpost: W51 on the ridge's near side, A51 on the western upland.
  ['watchpost-05'] = { wing = function(c) return c.hi > 3 end, ant = function(c) return c.lo > -1 end },
  -- The orchard: W61 in the east rows, A61 on the far bank, neither in the
  -- stream's bed.
  ['orchard-06'] = { wing = function(c) return c.lo > 1 and c.hi < 7 end,
                     ant = function(c) return c.lo > 1 and c.hi < 7 end },
  -- The station: W71 on the slope below the windbreak, A71 on the crest.
  ['station-07'] = { wing = function(c) return c.lo > 4 and c.hi < 13 end,
                     ant = function(c) return c.lo > 11 end },
  -- The boundary: W81 on the rise on the crossroads' side of the wall, A81
  -- on the level field past it, along the old line (4 m, with the grass's
  -- relief of up to 0.3 m and the actor's own height over it), short of the
  -- hills past the map bounds.
  ['boundary-08'] = { wing = function(c) return c.lo > 0.5 and c.hi < 3.3 end,
                      ant = function(c) return c.lo > 3.5 and c.hi < 5.5 end },
}

-- Where the patrols are watched from, if not the base. The engine moves
-- actors only within the cells around the player's: from B61's cell the far
-- bank's A61 stops at the next cell's edge. From 62 m east of the gate, a
-- cell on, both of the orchard's patrols are in play, and W61's walk is
-- 38 m away, beyond its sight. A61, lured on the far bank, is lost from
-- there too, out of its sight, rather than in the refuge, a cell beyond it.
local WATCH = { ['orchard-06'] = { 62, 0, 2.5 } }

local t = 0
local steps, current, stepStart = {}, 0, 0
local events = {}       -- mission events seen, by type
local clues = {}        -- clue id -> true, from CLUE_FOUND
local truthsSeen = {}   -- C4.3b: truth site id -> TRUTH_SEEN count
local truthsShown = {}  -- the truth lines the HUD has shown, by key
local accepted = {}     -- point id -> true
local lastResult = nil
local report = nil      -- the last DatumM1Report
local missionSet = nil
local submitted = false
local debriefSeen = false
local modes = {}        -- patrol id -> mode, as the creatures report it
local objects = {}      -- patrol id -> creature object
local cues = {}         -- the threat cues, in order
local fails = {}

local function log(fmt, ...) print(('DATUM_Q' .. ENTRY.number .. ' ' .. fmt):format(...)) end
local function check(label, ok, detail)
  log('check %s ok=%s %s', label, tostring(ok), detail or '')
  if not ok then fails[#fails + 1] = label end
end
local function point(id)
  for _, p in ipairs(quarry.points) do if p.id == id then return p.markM end end
end
local function candidate(id)
  for _, c in ipairs(quarry.baseCandidates) do if c.id == id then return c end end
end
local function case(id)
  for _, c in ipairs(quarry.baseChoiceCases) do if c.baseId == id then return c end end
end
local OTHER = CANDIDATES and BC.unchosen(quarry, BASE).id or nil
local B = CANDIDATES and candidate(BASE).markM or quarry.base.markM
local FIRST = quarry.points[1].id
local SPAWN_CELL = { ENU.cellOf(V.toEngine(quarry.spawnM, quarry)) }
local function ask(label) report = nil core.sendGlobalEvent('DatumM1Ask', { label = label }) end
local function go(at, towards) core.sendGlobalEvent('DatumM1Teleport', { at = at, towards = towards }) end
local function act() lastResult = nil core.sendGlobalEvent('DatumSurveyAction', {}) end
local function shot(name) print('DATUM_SHOT ' .. TAG .. '-' .. name) end
local function near(a, b, tol) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) <= tol end
local function health() return types.Actor.stats.dynamic.health(self).current end

local brushSteps
local function add(dur, start, finish, until_)
  steps[#steps + 1] = { dur = dur, start = start, finish = finish, until_ = until_ }
end
local polled = 0
local function poll(label)
  if t - polled >= 0.5 then polled = t ask(label) end
end
local function creature(id)
  for _, a in ipairs(report and report.antList or {}) do
    if a.id == id then return a end
  end
end
local function cueOf(id, windup)
  for _, c in ipairs(cues) do
    if c.id == id and c.windup == windup then return c end
  end
end

local function startSteps()
  add(1.5, function() interfaces.DatumSettings.setLevel(LEVEL) end)
  add(4.0, function() core.sendGlobalEvent('DatumStartMission', { missionId = quarry.missionId, baseId = BASE }) end)
  add(1.5, function() ask('start') end, function()
    local r = report or {}
    check('mission', r.missionId == quarry.missionId and missionSet == quarry.missionId and r.baseId == BASE,
      ('mission=%s set=%s base=%s'):format(tostring(r.missionId), tostring(missionSet), tostring(r.baseId)))
    check('spawn', r.here and near(r.here, quarry.spawnM, 3.0) and r.cellX == SPAWN_CELL[1] and r.cellY == SPAWN_CELL[2],
      ('cell=%s,%s'):format(tostring(r.cellX), tostring(r.cellY)))
    check('hour', r.hour and math.abs(r.hour - HOUR[MISSION]) < 0.05, ('hour=%.2f'):format(r.hour or -1))
    -- The map window names this mission's ground, not Relay Valley's.
    local L = core.l10n('DS')
    local title = interfaces.DatumPlan.view().mapTitle
    check('map-title', title == L('plan.map.title', { name = L(ENTRY.nameKey) })
      and not title:find(L('mission.name'), 1, true), 'title=' .. tostring(title))
    local want = quarry.encounter.difficulties[LEVEL].creatures
    check('encounter', r.encounter == quarry.missionId and r.ants == want and r.level == LEVEL,
      ('encounter=%s creatures=%s level=%s'):format(tostring(r.encounter), tostring(r.ants), tostring(r.level)))
    shot('spawn')
  end)
end

-- The base on BASE: installed, and its setup's 30 s in the refuge (B31, B41)
-- or in the open (B32, B42, B43).
local function baseSteps()
  add(2.0, function() go(B, point(FIRST)) end)
  add(2.0, function() act() end, function()
    check('install', events.BASE_DEPLOYED ~= nil, 'result=' .. tostring(lastResult and lastResult.reason))
    ask('setup')
  end)
  local protectedAtStart
  add(1.0, nil, function()
    protectedAtStart = report and report.protected
    shot('setup-' .. BASE:lower())
  end)
  add(quarry.base.setupSeconds + 1.0, nil, function()
    check('active', events.BASE_ACTIVE ~= nil)
    ask('active')
  end)
  add(1.0, nil, function()
    local inRefuge
    if CANDIDATES then inRefuge = case(BASE).protected == true else inRefuge = M.isProtected(quarry, B) end
    check('setup-' .. (inRefuge and 'protected' or 'exposed'),
      protectedAtStart == inRefuge and report and report.protected == inRefuge,
      ('start=%s end=%s'):format(tostring(protectedAtStart), tostring(report and report.protected)))
  end)
end

-- Walks from 6 m before a reed bed along the causeway into it, and back:
-- held at its edge, then cut (DatumCutBrush, as the facão's swing sends
-- it) and walked through.
local WALK_FROM_M = 6.0
local function brushWalk(b, label, passes)
  -- The causeway's segment the bed lies on, walked from its start.
  local cw, prev, best = quarry.layout.causewayM, nil, nil
  for k = 1, #cw - 1 do
    local p0, p1 = cw[k], cw[k + 1]
    local sx, sy = p1[1] - p0[1], p1[2] - p0[2]
    local u = ((b.centerM[1] - p0[1]) * sx + (b.centerM[2] - p0[2]) * sy) / (sx * sx + sy * sy)
    if u > 0 and u <= 1 then
      local off = math.abs((b.centerM[1] - p0[1]) * sy - (b.centerM[2] - p0[2]) * sx) / math.sqrt(sx * sx + sy * sy)
      if not best or off < best then prev, best = p0, off end
    end
  end
  local dx, dy = b.centerM[1] - prev[1], b.centerM[2] - prev[2]
  local d = math.sqrt(dx * dx + dy * dy)
  local ux, uy = dx / d, dy / d
  local from = { b.centerM[1] - ux * WALK_FROM_M, b.centerM[2] - uy * WALK_FROM_M, b.centerM[3] }
  add(2.0, function() go(from, b.centerM) end)
  -- The engine's own controls are set aside while the probe walks.
  add(4.5, function()
    interfaces.Controls.overrideMovementControls(true)
    self.controls.movement, self.controls.run = 1, false
  end, function()
    self.controls.movement = 0
    interfaces.Controls.overrideMovementControls(false)
    ask(label)
  end)
  add(1.0, nil, function()
    local here = report and report.here
    local walked = here and ((here[1] - from[1]) * ux + (here[2] - from[2]) * uy) or -1
    local edge = WALK_FROM_M - b.radiusM
    local ok = passes and walked > edge + 1.5 or (not passes and walked >= 0 and walked < edge + 0.5)
    check(label, ok, ('walked=%.2f m edge=%.2f m'):format(walked, edge))
    if not passes then shot('brush-' .. b.id:lower()) end
  end)
end
brushSteps = function(b)
  brushWalk(b, 'blocked-' .. b.id, false)
  add(1.0, function() core.sendGlobalEvent('DatumCutBrush', { id = b.id }) end)
  brushWalk(b, 'cut-' .. b.id, true)
end

-- C5.10: the planted spoofer's reach (mission 5): standing on the mark until
-- the solution check opens; its window is played in onFrame (playCheck), the
-- game paused under it.
local Sp = require('domain.spoof')
local function spoofSteps(id)
  add(2.0, function() go(point(id), B) end)
  add(20.0, nil, function()
    check('check-open-' .. id, events.CHECK_OPENED ~= nil, 'started=' .. tostring(events.SPOOF_STARTED ~= nil))
  end, function() return events.CHECK_OPENED ~= nil end)
  add(4.0, nil, function()
    check('filter-locked', events.FILTER_LOCKED ~= nil, 'result=' .. tostring(lastResult and lastResult.reason))
  end, function() return events.FILTER_LOCKED ~= nil end)
end

local function surveySteps()
  startSteps()
  baseSteps()
  local want = case(BASE)
  for _, row in ipairs(want.points) do
    local id = row.pointId
    if quarry.story and quarry.story.spoofer and Sp.withinReach(quarry, point(id)) then spoofSteps(id) end
    add(2.0, function() go(point(id), B) end)
    add(quarry.rover.dwellSeconds + 2.0, function() act() end, function()
      check('observe-' .. id, accepted[id] == true, 'result=' .. tostring(lastResult and lastResult.reason))
      ask(id)
    end)
    add(1.0, nil, function()
      local o = report and report.points and report.points[id]
      check('grade-' .. id, o and o.class == row.expected and o.baseId == BASE and math.abs(o.H - row.expectedMm[1]) < 0.02,
        ('class=%s want=%s H=%s want=%.3f'):format(tostring(o and o.class), row.expected, tostring(o and o.H), row.expectedMm[1]))
      shot(id:lower())
    end)
  end
  -- RF05: on the flats, the causeway walked into each reed bed: blocked
  -- until the facão's cut clears it (scripts/datum/field.lua).
  for _, b in ipairs(quarry.layout.brushPatches) do brushSteps(b) end
  -- QU08, RF08: each clue's prop, activated where it stands.
  for _, k in ipairs(quarry.clues) do
    add(2.0, function() go({ k.positionM[1] + 1.5, k.positionM[2], k.positionM[3] }, k.positionM) end)
    add(3.0, function() core.sendGlobalEvent('DatumM1Activate', { clueId = k.id }) end, function()
      check('clue-' .. k.id, clues[k.id] == true)
      if k.id == quarry.clues[1].id then shot('clue') end
    end, function() return clues[k.id] == true end)
  end
  add(2.0, function() go(B, point(FIRST)) end)
  add(3.0, function() submitted = true act() end, function()
    check('submit', events.REPORT_READY ~= nil, 'result=' .. tostring(lastResult and lastResult.reason))
    ask('report')
  end)
  add(2.0, nil, function()
    local r = report or {}
    check('report', r.completionPct == 100 and r.fenceM and math.abs(r.fenceM - quarry.boundaryLine.expectedLengthM) < 0.5
      and r.fenceWorstHMm and math.abs(r.fenceWorstHMm - want.expectedFenceWorstHMm) < 0.02 and r.goodCount == want.expectedGoodCount,
      ('completion=%s fence=%s worstH=%s want=%.3f good=%s'):format(tostring(r.completionPct), tostring(r.fenceM),
        tostring(r.fenceWorstHMm), want.expectedFenceWorstHMm, tostring(r.goodCount)))
    local NK = #quarry.clues
    check('clues', r.cluesFound == NK and r.cluesTotal == NK, ('found=%s/%s'):format(tostring(r.cluesFound), tostring(r.cluesTotal)))
    local other = case(OTHER)
    check('planning', r.planningStatus == 'unchosen' and r.planningBase == OTHER and r.planningGood == other.expectedGoodCount,
      ('status=%s base=%s good=%s'):format(tostring(r.planningStatus), tostring(r.planningBase), tostring(r.planningGood)))
    check('debrief', debriefSeen)
    local pv = interfaces.DatumPlan.view()
    local lines = {}
    for _, l in ipairs(pv.debrief or {}) do lines[l.key] = l.args end
    local u, c, f = lines['report.planning.unchosen'], lines['report.clues'], lines['report.fenceLine']
    local ids = quarry.boundaryLine.pointIds
    check('filed', pv.debriefTitleKey == ENTRY.texts.reportTitleKey and u and u.base == BASE and u.alt == OTHER
      and u.altGood == other.expectedGoodCount and u.good == want.expectedGoodCount and c and c.found == NK and c.total == NK
      and f and f.line == table.concat(ids, '–') and not lines['report.planning'],
      ('title=%s unchosen=%s/%s alt=%s good=%s clues=%s'):format(tostring(pv.debriefTitleKey), tostring(u and u.base),
        tostring(u and u.alt), tostring(u and u.altGood), tostring(u and u.good), tostring(c and c.found)))
    -- OR06: each truth site seen once at the fence's corners, its line on
    -- the HUD and its entry in the journal; the debrief's truth line.
    if quarry.truths then
      local jv = interfaces.DatumJournal.view()
      local inJournal = {}
      for _, id in ipairs(jv.entries) do inJournal[id] = true end
      local ok, list = true, {}
      for _, s in ipairs(quarry.truths.sites) do
        local key = 'story.truth.' .. s.id .. '.seen'
        local one = truthsSeen[s.id] == 1 and truthsShown[key] == true and inJournal[s.id] == true
        ok = ok and one
        list[#list + 1] = ('%s:%s/%s/%s'):format(s.id, tostring(truthsSeen[s.id]), tostring(truthsShown[key]),
          tostring(inJournal[s.id]))
      end
      check('truths', ok, table.concat(list, ','))
      check('truth-line', lines[ENTRY.texts.truthKey] ~= nil, 'key=' .. tostring(ENTRY.texts.truthKey))
    end
  end)
  add(2.0)
end

-- Stands in front of a creature until it gives chase. Returns the step that
-- waits for the pursuit.
local dodgeFor = nil      -- the patrol whose wind-up is to be dodged
local dodged, healthAtDodge = nil, nil
local function lureSteps(id, dodge)
  local placed = nil
  add(20.0, function()
    if dodge then dodgeFor, dodged, healthAtDodge = id, nil, health() end
    core.sendGlobalEvent('DatumM1Lure', { id = id })
  end, function()
    check('lure-' .. id, modes[id] == 'pursue' or modes[id] == 'attack', 'mode=' .. tostring(modes[id]))
    shot('pursued-' .. id:lower())
  end, function()
    poll('lure')
    if not (modes[id] == 'pursue' or modes[id] == 'attack') and t - stepStart > 6 and not placed then
      placed = true
      core.sendGlobalEvent('DatumM1Lure', { id = id })
    end
    return modes[id] == 'pursue' or modes[id] == 'attack'
  end)
end

-- Back in the refuge (or at the mission's WATCH point): the chase ends.
local function refugeSteps(id, at)
  add(1.0, function() go(at or quarry.checkpointSpawnM, quarry.clearing.centerM) end)
  add(25.0, nil, function()
    local m = modes[id]
    check('lost-' .. id, m ~= 'pursue' and m ~= 'attack', 'mode=' .. tostring(m))
  end, function()
    poll('refuge')
    local m = modes[id]
    return t - stepStart > 3 and m ~= nil and m ~= 'pursue' and m ~= 'attack'
  end)
end

local function medium(species)
  for _, p in ipairs(quarry.layout.patrols) do
    if p.minDifficulty == 'medium' and p.species == species then return p.id end
  end
end
local WING, ANT = medium('winged-mutant'), medium('mutant-ant')

local function creaturesSteps()
  startSteps()
  baseSteps()
  -- Their patrols, while the base sets up and after, for the heights: in the
  -- quarry the winged mutant (R1) walks the terraces and the rim and the ant
  -- (F1) the pit floor; on the flats W1 walks the willow ditch and A1 the
  -- reeds, neither in the water.
  if WATCH[MISSION] then add(2.0, function() go(WATCH[MISSION], B) end) end
  add(20.0, nil, function() ask('patrols') end, function() poll('patrols') return false end)
  add(1.0, nil, function()
    local w, a = creature(WING), creature(ANT)
    check('species', w and w.species == 'winged-mutant' and w.record == 'ds_winged_mutant'
      and a and a.species == 'mutant-ant' and a.record == 'ds_mutant_ant',
      ('%s=%s/%s %s=%s/%s'):format(WING, tostring(w and w.species), tostring(w and w.record),
        ANT, tostring(a and a.species), tostring(a and a.record)))
    check('grounded', w and w.canFly == false and w.canWalk == true and a and a.canFly == false,
      ('%s fly=%s walk=%s %s fly=%s'):format(WING, tostring(w and w.canFly), tostring(w and w.canWalk),
        ANT, tostring(a and a.canFly)))
    local g = GROUND[MISSION]
    check('ground-' .. WING, w and w.lo and g.wing(w) and w.walked > 10,
      ('lo=%s hi=%s walked=%s'):format(tostring(w and w.lo), tostring(w and w.hi), tostring(w and w.walked)))
    check('ground-' .. ANT, a and a.hi and g.ant(a) and a.walked > 10,
      ('lo=%s hi=%s walked=%s'):format(tostring(a and a.lo), tostring(a and a.hi), tostring(a and a.walked)))
    shot('patrols')
  end)
  -- QU06, RF07: the winged mutant rattles on sighting, rattles in its
  -- wind-up, the blow dodged.
  lureSteps(WING, true)
  add(1.0, nil, function()
    local c = cueOf(WING, false)
    check('rattle-sighted', c ~= nil and c.cue == 'RATTLE', 'cue=' .. tostring(c and c.cue))
  end)
  -- The blow, dodged as it winds up; its health read once it would have landed.
  add(20.0, nil, function()
    local c = cueOf(WING, true)
    check('rattle-windup', c ~= nil and c.cue == 'RATTLE', 'cue=' .. tostring(c and c.cue))
    check('dodged', dodged ~= nil and health() == healthAtDodge,
      ('dodged=%s health=%s/%s'):format(tostring(dodged), tostring(health()), tostring(healthAtDodge)))
    dodgeFor = nil
  end, function() return dodged ~= nil and t - dodged > 1.2 end)
  refugeSteps(WING)
  -- QU07, RF07: the ant as Relay Valley's ants, with no cue.
  lureSteps(ANT)
  refugeSteps(ANT, WATCH[MISSION])
  add(1.0, function() ask('end') end, function()
    local r = report or {}
    local tr = r.track or {}
    check('no-cue-' .. ANT, cueOf(ANT, false) == nil and cueOf(ANT, true) == nil)
    check('kept-out', (tr.samples or 0) > 0 and tr.bright == 0 and (tr.refugeM or 0) > quarry.clearing.radiusM,
      ('samples=%s bright=%s nearest=%s'):format(tostring(tr.samples), tostring(tr.bright), tostring(tr.refugeM)))
    -- WP06: the story's bodies are never reached.
    if quarry.story then
      check('crew-clear', tr.crewM ~= nil and tr.crewM > quarry.story.creatureClearM,
        ('nearest=%s clear=%s'):format(tostring(tr.crewM), tostring(quarry.story.creatureClearM)))
    end
    local list = {}
    for _, c in ipairs(cues) do list[#list + 1] = ('%s:%s:%s'):format(c.id, c.cue, tostring(c.windup)) end
    log('cues %s', table.concat(list, ','))
  end)
end

local built = false
local debriefAt = nil
-- C5.11: plays the solution check's window as Space does: a press while the
-- line is in the true peak's band. Whether the window is open.
local function playCheck()
  local C = interfaces.DatumCheck
  local v = C and C.view()
  if not (v and v.open) then return false end
  if v.inBand then C.press() end
  return true
end

local function onFrame()
  if playCheck() then return end
  if interfaces.UI.getMode() == 'Interface' and submitted then
    if not debriefAt then
      debriefAt = core.getRealTime()
      debriefSeen = true
      shot('debrief-' .. BASE:lower())
    elseif core.getRealTime() - debriefAt > 2.5 then
      interfaces.UI.removeMode('Interface')
    end
  end
  local P = interfaces.DatumProtagonist
  local v = P and P.view()
  if v and v.open then P.choose('masc') end
  -- A clue opens the journal at its entry: closed again.
  if interfaces.UI.getMode() == 'Journal' then interfaces.UI.removeMode('Journal') end
  -- C4.3b: the truth lines as the HUD shows them.
  local H = interfaces.DatumHud
  local key = H and H.view().messageKey
  if key and key:find('^story%.truth%.') then truthsShown[key] = true end
end

-- The dodge, sideways, as a blow winds up within reach.
local function watchDodge()
  if not dodgeFor or dodged then return end
  local o = objects[dodgeFor]
  if modes[dodgeFor] == 'attack' and o and o:isValid() then
    local d = (o.position - self.position):length() / ENU.UNITS_PER_METRE
    if d < 4 then
      dodged = t
      self.controls.movement, self.controls.sideMovement = 0, 1
      input.activateTrigger('Jump')
      log('dodge at %.2f m', d)
    end
  end
end

local function onUpdate(dt)
  if dt <= 0 then return end
  t = t + dt
  if not built then
    if t < 1.0 or interfaces.UI.getMode() ~= nil then return end
    built = true
    if MEDIUM then creaturesSteps() else surveySteps() end
    current, stepStart = 1, t
    if steps[1].start then steps[1].start() end
    return
  end
  watchDodge()
  if dodged and t - dodged > 0.6 then self.controls.sideMovement = 0 end
  local s = steps[current]
  if not s then return end
  if t - stepStart >= (s.dur or 0) or (s.until_ and t - stepStart >= 0.2 and s.until_()) then
    if s.finish then s.finish() end
    current, stepStart = current + 1, t
    local n = steps[current]
    if n then
      if n.start then n.start() end
    else
      log('done ok=%s base=%s level=%s fails=%s', tostring(#fails == 0), BASE, LEVEL, table.concat(fails, ','))
      print('DATUM_VIEWS done')
      core.quit()
    end
  end
end

return {
  engineHandlers = { onFrame = onFrame, onUpdate = onUpdate },
  eventHandlers = {
    DatumMissionEvents = function(e)
      for _, ev in ipairs(e.events) do
        events[ev.type] = ev
        if ev.type == 'OBSERVATION_ACCEPTED' then accepted[ev.pointId] = true end
        if ev.type == 'CLUE_FOUND' then clues[ev.clueId] = true end
        if ev.type == 'TRUTH_SEEN' then truthsSeen[ev.siteId] = (truthsSeen[ev.siteId] or 0) + 1 end
      end
    end,
    DatumCommandResult = function(r) lastResult = r end,
    DatumMissionSet = function(e) missionSet = e.missionId end,
    DatumM1Report = function(r) report = r end,
    DatumM1Mode = function(e) modes[e.id], objects[e.id] = e.mode, e.object end,
    DatumM1Cue = function(e) cues[#cues + 1] = e end,
  },
}
