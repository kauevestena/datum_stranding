-- C2.5 mission 3 probe (tools/omw_probe.sh --quarry BASE [--level LEVEL]): a
-- new game starts in Relay Valley, then the old quarry is started from BASE
-- (DatumStartMission with its baseId), its ground and definition in every
-- script (specs/quarry.md#acceptance).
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
local quarry = require('domain.fixtures.quarry_03')
local okConf, CONF = pcall(require, 'scripts.quarry_config')
if not okConf then CONF = {} end
local BASE = CONF.base or 'B31'
local LEVEL = CONF.level or 'easy'
local MEDIUM = LEVEL == 'medium'

local t = 0
local steps, current, stepStart = {}, 0, 0
local events = {}       -- mission events seen, by type
local clues = {}        -- clue id -> true, from CLUE_FOUND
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

local function log(fmt, ...) print(('DATUM_Q3 ' .. fmt):format(...)) end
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
local OTHER = BASE == 'B31' and 'B32' or 'B31'
local B = candidate(BASE).markM
local function ask(label) report = nil core.sendGlobalEvent('DatumM1Ask', { label = label }) end
local function go(at, towards) core.sendGlobalEvent('DatumM1Teleport', { at = at, towards = towards }) end
local function act() lastResult = nil core.sendGlobalEvent('DatumSurveyAction', {}) end
local function shot(name) print('DATUM_SHOT q3-' .. name) end
local function near(a, b, tol) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) <= tol end
local function health() return types.Actor.stats.dynamic.health(self).current end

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
    check('spawn', r.here and near(r.here, quarry.spawnM, 3.0) and r.cellX == 32 and r.cellY == -1,
      ('cell=%s,%s'):format(tostring(r.cellX), tostring(r.cellY)))
    check('hour', r.hour and math.abs(r.hour - 13.0) < 0.05, ('hour=%.2f'):format(r.hour or -1))
    local want = quarry.encounter.difficulties[LEVEL].creatures
    check('encounter', r.encounter == quarry.missionId and r.ants == want and r.level == LEVEL,
      ('encounter=%s creatures=%s level=%s'):format(tostring(r.encounter), tostring(r.ants), tostring(r.level)))
    shot('spawn')
  end)
end

-- The base on BASE: installed, and its setup's 30 s in the refuge (B31) or
-- in the open (B32).
local function baseSteps()
  add(2.0, function() go(B, point('Q01')) end)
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
    local inRefuge = BASE == 'B31'
    check('setup-' .. (inRefuge and 'protected' or 'exposed'),
      protectedAtStart == inRefuge and report and report.protected == inRefuge,
      ('start=%s end=%s'):format(tostring(protectedAtStart), tostring(report and report.protected)))
  end)
end

local function surveySteps()
  startSteps()
  baseSteps()
  local want = case(BASE)
  for _, row in ipairs(want.points) do
    local id = row.pointId
    add(2.0, function() go(point(id), B) end)
    add(quarry.rover.dwellSeconds + 2.0, function() act() end, function()
      check('observe-' .. id, accepted[id] == true, 'result=' .. tostring(lastResult and lastResult.reason))
      ask(id)
    end)
    add(1.0, nil, function()
      local o = report and report.points and report.points[id]
      check('grade-' .. id, o and o.class == row.expected and o.baseId == BASE and math.abs(o.H - row.expectedMm[1]) < 0.5,
        ('class=%s want=%s H=%s want=%.1f'):format(tostring(o and o.class), row.expected, tostring(o and o.H), row.expectedMm[1]))
      shot(id:lower())
    end)
  end
  -- QU08: each clue's prop, activated where it stands.
  for _, k in ipairs(quarry.clues) do
    add(2.0, function() go({ k.positionM[1] + 1.5, k.positionM[2], k.positionM[3] }, k.positionM) end)
    add(3.0, function() core.sendGlobalEvent('DatumM1Activate', { clueId = k.id }) end, function()
      check('clue-' .. k.id, clues[k.id] == true)
      if k.id == 'K31' then shot('clue') end
    end, function() return clues[k.id] == true end)
  end
  add(2.0, function() go(B, point('Q01')) end)
  add(3.0, function() submitted = true act() end, function()
    check('submit', events.REPORT_READY ~= nil, 'result=' .. tostring(lastResult and lastResult.reason))
    ask('report')
  end)
  add(2.0, nil, function()
    local r = report or {}
    check('report', r.completionPct == 100 and r.fenceM and math.abs(r.fenceM - quarry.boundaryLine.expectedLengthM) < 0.5
      and r.fenceWorstHMm and math.abs(r.fenceWorstHMm - want.expectedFenceWorstHMm) < 0.5 and r.goodCount == want.expectedGoodCount,
      ('completion=%s fence=%s worstH=%s want=%.1f good=%s'):format(tostring(r.completionPct), tostring(r.fenceM),
        tostring(r.fenceWorstHMm), want.expectedFenceWorstHMm, tostring(r.goodCount)))
    check('clues', r.cluesFound == 3 and r.cluesTotal == 3, ('found=%s/%s'):format(tostring(r.cluesFound), tostring(r.cluesTotal)))
    local other = case(OTHER)
    check('planning', r.planningStatus == 'unchosen' and r.planningBase == OTHER and r.planningGood == other.expectedGoodCount,
      ('status=%s base=%s good=%s'):format(tostring(r.planningStatus), tostring(r.planningBase), tostring(r.planningGood)))
    check('debrief', debriefSeen)
    local pv = interfaces.DatumPlan.view()
    local lines = {}
    for _, l in ipairs(pv.debrief or {}) do lines[l.key] = l.args end
    local u, c, f = lines['report.planning.unchosen'], lines['report.clues'], lines['report.fenceLine']
    check('filed', pv.debriefTitleKey == 'report.quarry.title' and u and u.base == BASE and u.alt == OTHER
      and u.altGood == other.expectedGoodCount and u.good == want.expectedGoodCount and c and c.found == 3 and c.total == 3
      and f and f.line == 'Q02–Q04' and not lines['report.planning'],
      ('title=%s unchosen=%s/%s alt=%s good=%s clues=%s'):format(tostring(pv.debriefTitleKey), tostring(u and u.base),
        tostring(u and u.alt), tostring(u and u.altGood), tostring(u and u.good), tostring(c and c.found)))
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

-- Back in the refuge: the chase ends.
local function refugeSteps(id)
  add(1.0, function() go(quarry.checkpointSpawnM, quarry.clearing.centerM) end)
  add(25.0, nil, function()
    local m = modes[id]
    check('lost-' .. id, m ~= 'pursue' and m ~= 'attack', 'mode=' .. tostring(m))
  end, function()
    poll('refuge')
    local m = modes[id]
    return t - stepStart > 3 and m ~= nil and m ~= 'pursue' and m ~= 'attack'
  end)
end

local function creaturesSteps()
  startSteps()
  baseSteps()
  -- Their patrols, while the base sets up and after, for the heights: R1
  -- walks the terraces and the rim, F1 the pit floor.
  add(20.0, nil, function() ask('patrols') end, function() poll('patrols') return false end)
  add(1.0, nil, function()
    local R1, F1 = creature('R1'), creature('F1')
    check('species', R1 and R1.species == 'winged-mutant' and R1.record == 'ds_winged_mutant'
      and F1 and F1.species == 'mutant-ant' and F1.record == 'ds_mutant_ant',
      ('R1=%s/%s F1=%s/%s'):format(tostring(R1 and R1.species), tostring(R1 and R1.record),
        tostring(F1 and F1.species), tostring(F1 and F1.record)))
    check('grounded', R1 and R1.canFly == false and R1.canWalk == true and F1 and F1.canFly == false,
      ('R1 fly=%s walk=%s F1 fly=%s'):format(tostring(R1 and R1.canFly), tostring(R1 and R1.canWalk), tostring(F1 and F1.canFly)))
    -- R1 on the terraces and the rim, F1 on the pit floor.
    check('ground-R1', R1 and R1.lo and R1.lo > 12 and R1.walked > 10,
      ('lo=%s hi=%s walked=%s'):format(tostring(R1 and R1.lo), tostring(R1 and R1.hi), tostring(R1 and R1.walked)))
    check('ground-F1', F1 and F1.hi and F1.hi < 8 and F1.walked > 10,
      ('lo=%s hi=%s walked=%s'):format(tostring(F1 and F1.lo), tostring(F1 and F1.hi), tostring(F1 and F1.walked)))
    shot('patrols')
  end)
  -- QU06: R1 rattles on sighting, rattles in its wind-up, the blow dodged.
  lureSteps('R1', true)
  add(1.0, nil, function()
    local c = cueOf('R1', false)
    check('rattle-sighted', c ~= nil and c.cue == 'RATTLE', 'cue=' .. tostring(c and c.cue))
  end)
  -- The blow, dodged as it winds up; its health read once it would have landed.
  add(20.0, nil, function()
    local c = cueOf('R1', true)
    check('rattle-windup', c ~= nil and c.cue == 'RATTLE', 'cue=' .. tostring(c and c.cue))
    check('dodged', dodged ~= nil and health() == healthAtDodge,
      ('dodged=%s health=%s/%s'):format(tostring(dodged), tostring(health()), tostring(healthAtDodge)))
    dodgeFor = nil
  end, function() return dodged ~= nil and t - dodged > 1.2 end)
  refugeSteps('R1')
  -- QU07: F1 as Relay Valley's ants, with no cue.
  lureSteps('F1')
  refugeSteps('F1')
  add(1.0, function() ask('end') end, function()
    local r = report or {}
    local tr = r.track or {}
    check('no-cue-F1', cueOf('F1', false) == nil and cueOf('F1', true) == nil)
    check('kept-out', (tr.samples or 0) > 0 and tr.bright == 0 and (tr.refugeM or 0) > quarry.clearing.radiusM,
      ('samples=%s bright=%s nearest=%s'):format(tostring(tr.samples), tostring(tr.bright), tostring(tr.refugeM)))
    local list = {}
    for _, c in ipairs(cues) do list[#list + 1] = ('%s:%s:%s'):format(c.id, c.cue, tostring(c.windup)) end
    log('cues %s', table.concat(list, ','))
  end)
end

local built = false
local debriefAt = nil
local function onFrame()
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
      end
    end,
    DatumCommandResult = function(r) lastResult = r end,
    DatumMissionSet = function(e) missionSet = e.missionId end,
    DatumM1Report = function(r) report = r end,
    DatumM1Mode = function(e) modes[e.id], objects[e.id] = e.mode, e.object end,
    DatumM1Cue = function(e) cues[#cues + 1] = e end,
  },
}
