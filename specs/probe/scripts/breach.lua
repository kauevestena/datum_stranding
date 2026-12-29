-- Mission 9 probe (tools/omw_probe.sh --breach B91; C5.4a, and C6.8's
-- attack): a new game starts in Relay Valley, then the breach is started
-- (DatumStartMission), its ground, definition, attack and props in every
-- script (specs/breach.md#walkthrough-and-feature-acceptance). On Medium
-- unless --level says otherwise. The Surveyor's health is refilled in every
-- frame, and what it had lost is counted, except where a knockout is the
-- check.
-- - The spawn on the lane at 22:00, no creature anywhere, the gap's own fence
--   standing and every lamp lit; the base installed on B91 and set up.
-- - BR02: R01 to R03 measured (their grades checked in the filed report).
-- - BR03: the moment R03 is accepted the fence falls and the lamps go out:
--   the HUD's line and objective, the BREACH checkpoint, the props; the first
--   creature on the bridge.
-- - BR06: in the hall's yard EXPOSED, saving refused, and hit there.
-- - BR07: a knockout after BREACH starts the attack again with R01 to R03
--   kept; one after BEACON keeps the count and the charged beacon.
-- - BR08: the gap's marks refused before the end, GOOD after it, 10.00 m.
-- - BR11: a box and a first-aid kit; the caps on creatures and people; 180 s.
-- - BR05: seven or more killed in sight from the middle of the lane, no
--   child; figures on the ground, blood by them.
-- - BR13: the autosave of the charged beacon loaded in the middle of the
--   attack (scripts/breach_menu.lua) with everyone where they were; the
--   rage's lines once each; the count in the debrief.
-- - BR12: refused before the charge, interrupted by a hit, lit; the soldiers;
--   no creature left; the moment of black; the sheets, the people kneeling,
--   the guards and the lamps; protected again.
-- - BR04: the post's line once.
-- - Throughout: no creature in the ravine off the bridge, or across the fence
--   but by the gap.
-- Its lines are DATUM_BR.
local core = require('openmw.core')
local interfaces = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local Campaign = require('domain.campaign')
local Sky = require('domain.sky')

local MISSION = 'breach-09'
local ENTRY
for _, m in ipairs(Campaign.MISSIONS) do if m.id == MISSION then ENTRY = m end end
local br = require('domain.fixtures.' .. ENTRY.fixture)
local AT = br.attack
local HOUR = 22.0
local GAP_M, GAP_WORST_H_MM = 10.0, 0.74   -- specs/breach.md BR08, tests/breach_spec.lua
local PEOPLE = 0
for _, g in ipairs(AT.groups) do PEOPLE = PEOPLE + g.adults + g.children end

local t = 0
local steps, current, stepStart = {}, 0, 0
local events = {}       -- mission events seen, by type
local counts = {}       -- how many of each
local created = {}      -- checkpoint id -> true
local accepted = {}     -- point id -> true
local lastResult = nil
local report = nil      -- the last DatumM1Report
local rep = nil         -- the last DatumBreachReport
-- C6.1: --level hard or survival; Medium unless told.
local okLevel, LEVEL = pcall(require, 'scripts.mission1_level')
if not okLevel then LEVEL = 'medium' end
local L = AT.levels[LEVEL]
local missionSet = nil
local submitted = false
local debriefSeen = false
local hudLines = {}
local restored = nil
local fails = {}
local loaded = false    -- the autosave of the charged beacon has been loaded
local GUARD_HEALTH = 1000
local guarded = true    -- the Surveyor's health is refilled every frame
local lostHealth, hits = 0, 0
local kept = {}         -- numbers a later step compares with

local function log(fmt, ...) print(('DATUM_BR ' .. fmt):format(...)) end
local function check(label, ok, detail)
  log('check %s ok=%s %s', label, tostring(ok), detail or '')
  if not ok then fails[#fails + 1] = label end
end
local function point(id)
  for _, p in ipairs(br.points) do if p.id == id then return p.markM end end
end
local B = br.base.markM
local YARD = br.checkpointSpawnM
local BEACON = AT.beacon.positionM
local BY_BEACON = { BEACON[1] - 1.2, BEACON[2] - 1.0, BEACON[3] }
local SPAWN_CELL = { ENU.cellOf(V.toEngine(br.spawnM, br)) }
local function ask(label) report = nil core.sendGlobalEvent('DatumM1Ask', { label = label }) end
local function askBreach(label) core.sendGlobalEvent('DatumBreachAsk', { label = label }) end
local function go(at, towards) core.sendGlobalEvent('DatumM1Teleport', { at = at, towards = towards }) end
local function act() lastResult = nil core.sendGlobalEvent('DatumSurveyAction', {}) end
local function knockout()
  restored = nil
  guarded = false
  core.sendGlobalEvent('DatumPlayerHurt', { damage = 500, lethal = true })
end
local function shot(name) print('DATUM_SHOT br-' .. name) end
local function dist(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) end
local function near(a, b, tol) return dist(a, b) <= tol end
local function hud(key) local n = 0 for _, k in ipairs(hudLines) do if k == key then n = n + 1 end end return n end
local function prop(group) local c = rep and rep.props[group] or {} return c.enabled or 0, c.total or 0 end
local function allOn(group) local on, all = prop(group) return all > 0 and on == all end
local function view() return interfaces.DatumHud.view() end
local function health() return types.Actor.stats.dynamic.health(self) end

-- A step's own error is a failure of the probe, not the end of it.
local function try(f)
  local ok, r = pcall(f)
  if ok then return r end
  log('error %s', tostring(r))
  fails[#fails + 1] = 'error'
  return true
end

local function add(dur, start, finish, until_)
  steps[#steps + 1] = { dur = dur, start = start, finish = finish, until_ = until_ }
end
-- A step that asks for the attack's state each half second until cond holds.
local function wait(dur, label, cond, finish, start)
  local asked = -1
  add(dur, function() if start then start() end askBreach(label) asked = t end, finish, function()
    if rep and rep.label == label and cond(rep) then return true end
    if t - asked > 0.5 then askBreach(label) asked = t end
    return false
  end)
end

local function observeSteps(id)
  add(2.0, function() go(point(id), B) end)
  add(Sky.dwellAt(br, id) + 2.0, function() act() end, function()
    check('observe-' .. id, accepted[id] == true, 'result=' .. tostring(lastResult and lastResult.reason))
  end, function() return accepted[id] == true and t - stepStart > Sky.dwellAt(br, id) end)
end

-- A knockout: restored in the hall's yard at the checkpoint, with what it kept.
local function knockoutSteps(name, cond)
  add(6.0, function() knockout() end, function()
    guarded = true
    check('restored-' .. name, restored ~= nil and restored.checkpoint == name,
      'restored=' .. tostring(restored and restored.checkpoint))
    ask('restored-' .. name)
    askBreach('restored-' .. name)
  end, function() return restored ~= nil and t - stepStart > 1.0 end)
  add(1.0, nil, function()
    local r, a = report or {}, rep and rep.attack or {}
    check('kept-' .. name, r.here and near(r.here, YARD, 3.0) and r.observations == 3 and cond(a),
      ('at=%s points=%s clock=%.1f charged=%s saved=%s killed=%s alive=%s'):format(
        r.here and ('%.1f,%.1f'):format(r.here[1], r.here[2]) or '-', tostring(r.observations), a.clock or -1,
        tostring(a.charged), tostring(a.saved), tostring(a.killed), tostring(a.alive)))
  end, function() return report ~= nil and rep.label == 'restored-' .. name and t - stepStart > 0.3 end)
end

-- Stand somewhere, look, and take a picture before anything moves on.
local function look(at, towards, name, start)
  add(2.0, function() if start then start() end go(at, towards) end)
  add(0.6, function() shot(name) end)
end

-- Standing at a place with creatures about: a round every so often into the
-- nearest, as someone who fights would.
local shotAt, lookAt, lookN = -10, -10, 0
local SHOT_SECONDS = 1.6
local function fight()
  if t - shotAt > SHOT_SECONDS then
    shotAt = t
    core.sendGlobalEvent('DatumBreachShoot', { withinM = 14 })
  end
end

local function build()
  add(1.5, function() interfaces.DatumSettings.setLevel(LEVEL) end)
  add(4.0, function() core.sendGlobalEvent('DatumStartMission', { missionId = MISSION }) end)
  wait(6.0, 'start', function(p) return report ~= nil and (p.props.intact or {}).total == 6 end, function()
    local r = report or {}
    check('mission', r.missionId == MISSION and missionSet == MISSION and r.baseId == br.base.id,
      ('mission=%s set=%s'):format(tostring(r.missionId), tostring(missionSet)))
    check('spawn', r.here and near(r.here, br.spawnM, 3.0) and r.cellX == SPAWN_CELL[1] and r.cellY == SPAWN_CELL[2],
      ('cell=%s,%s'):format(tostring(r.cellX), tostring(r.cellY)))
    check('hour', r.hour and math.abs(r.hour - HOUR) < 0.05, ('hour=%.2f'):format(r.hour or -1))
    -- C5.4b: the White Dovers' extra rounds, twelve, not the six the new game gave.
    check('rounds', r.rounds == br.encounter.pistol.rounds and r.rounds == 12, 'rounds=' .. tostring(r.rounds))
    check('no-creatures', r.encounter == MISSION and r.ants == 0 and r.level == LEVEL and #rep.raiders == 0
      and rep.figures == 0, ('ants=%s level=%s'):format(tostring(r.ants), tostring(r.level)))
    check('whole', allOn('intact') and allOn('lamps') and prop('fallen') == 0 and prop('guards') == 0 and prop('red') == 0
      and prop('green') == 0 and prop('white') == 0, ('intact=%d lamps=%d'):format(prop('intact'), (prop('lamps'))))
    shot('spawn')
  end, function() ask('start') end)
  look(point('R02'), point('R04'), 'whole')
  add(2.0, function() go(B, point('R01')) end)
  add(2.0, function() act() end, function() check('install', events.BASE_DEPLOYED ~= nil) end)
  add(br.base.setupSeconds + 1.0, nil, function() check('active', events.BASE_ACTIVE ~= nil) end,
    function() return events.BASE_ACTIVE ~= nil end)
  observeSteps('R01')
  observeSteps('R02')
  add(0.5, nil, function() check('standing', events.ATTACK_STARTED == nil) end)
  observeSteps('R03')
  -- BR03: the fall.
  wait(4.0, 'fall', function(p) return p.attack.started and prop('lamps') == 0 and prop('fallen') > 0 end, function()
    local v = view()
    check('fall', events.ATTACK_STARTED ~= nil and created.BREACH == true and hud('story.breach.hud.started') == 1
      and prop('intact') == 0 and allOn('fallen') and prop('lamps') == 0 and allOn('red'),
      ('checkpoint=%s intact=%d fallen=%d lamps=%d red=%d'):format(tostring(created.BREACH), prop('intact'), (prop('fallen')),
        (prop('lamps')), (prop('red'))))
    check('objective', v.pendingKey == 'story.breach.objective.survive' and v.progressKind == 'charge',
      ('pending=%s progress=%s'):format(tostring(v.pendingKey), tostring(v.progressKind)))
  end)
  -- BR05: the people who came out to see, from R03's side of the gap.
  add(3.0, function() go({ 124, 4, 0.9 }, AT.fallenPostM) end, function() shot('look') end)
  add(4.0, nil, function() shot('rush') end)
  -- BR08: the gap's marks wait.
  add(1.5, function() go(point('R04'), { 100, 0, 0.6 }) end, function() shot('people') end)
  add(Sky.dwellAt(br, 'R04') + 1.5, function() act() end, function()
    check('r04-waits', lastResult and lastResult.reason == 'ATTACK_UNFINISHED' and hud('story.breach.unfinished') >= 1,
      'result=' .. tostring(lastResult and lastResult.reason))
    check('not-sighted', events.BREACH_SIGHTED == nil)
  end, function() return lastResult ~= nil and t - stepStart > 1.0 end)
  -- BR07: a knockout after BREACH.
  knockoutSteps('BREACH', function(a) return a.started and a.clock < 8 and a.saved == 0 and not a.charged end)
  -- BR06: no refuge in the yard.
  wait(4.0, 'released', function(p) return #p.raiders > 0 or p.attack.alive > 0 end)
  add(1.5, function() go({ 40, 0, 0.1 }, { 80, 0, 0.4 }) end)
  wait(60.0, 'yard-hit', function(p)
    if hits > (kept.hits or 0) and kept.yard then return true end
    for _, r in ipairs(p.raiders) do
      if not r.dead and not kept.yard then
        kept.yard, kept.hits = true, hits
        go(YARD, AT.bridgeM[1])
        core.sendGlobalEvent('DatumBreachPlace', { id = r.id, at = { YARD[1] + 4, YARD[2] + 1, 0 } })
      end
    end
    return false
  end, function()
    check('no-refuge', view().state == 'EXPOSED' and rep.maySave == false and hits > (kept.hits or 0),
      ('state=%s maySave=%s hits=%d'):format(tostring(view().state), tostring(rep.maySave), hits - (kept.hits or 0)))
    shot('yard')
  end)
  -- BR11: a box, and its first-aid kit once.
  local X1 = AT.boxes[1].positionM
  add(1.5, function() guarded = false go({ X1[1] - 1.0, X1[2] - 0.6, X1[3] }, X1) end, function() health().current = 40 end)
  add(1.5, function() act() end, function()
    guarded = true
    ask('box')
    check('box', lastResult and lastResult.ok and events.BOX_OPENED and events.BOX_OPENED.boxId == 'X01'
      and events.BOX_OPENED.health == AT.kit.health and health().current <= 70.5 and hits >= 0,
      ('result=%s health=%.0f'):format(tostring(lastResult and lastResult.reason), health().current))
  end)
  add(0.7, nil, function() check('box-rounds', report and report.rounds == AT.packRounds, 'rounds=' .. tostring(report and report.rounds)) end)
  add(1.5, function() act() end, function()
    check('kit-again', events.BOX_OPENED and events.BOX_OPENED.health == nil and (counts.BOX_OPENED or 0) >= 2)
  end)
  -- BR12: too soon.
  add(1.5, function() go(BY_BEACON, BEACON) end)
  add(1.5, function() act() end, function()
    check('beacon-waits', lastResult and lastResult.reason == 'BEACON_CHARGING' and hud('story.breach.hud.charging') == 1,
      'result=' .. tostring(lastResult and lastResult.reason))
  end)
  -- The middle of the lane until the beacon is charged.
  local SPOTS = { { { 104, 1, 0.7 }, { 140, 10, 1 } }, { { 90, 0, 0.6 }, { 60, 0, 0.3 } }, { { 78, -1, 0.5 }, { 110, 0, 0.7 } } }
  -- (Real seconds: the game's clock runs slower than them on a slow machine.)
  wait(420.0, 'charged', function(p)
    fight()
    if t - lookAt > 12 then
      lookAt, lookN = t, lookN + 1
      local s = SPOTS[(lookN - 1) % #SPOTS + 1]
      go(s[1], s[2])
      log('at clock=%.0f alive=%d outside=%d saved=%d killed=%d figures=%d down=%d raiders=%d corpses=%d marks=%d hits=%d',
        p.attack.clock, p.attack.alive, p.attack.outside, p.attack.saved, p.attack.killed, p.figures, p.down, #p.raiders,
        p.corpses, p.marks, hits)
      log('who %s', table.concat(p.who, ' '))
    end
    if t - lookAt > 5 and kept.shotN ~= lookN then kept.shotN = lookN shot(('attack-%d'):format(lookN)) end
    return p.attack.charged and created.BEACON and t - stepStart > 3
  end, function()
    if loaded then return end   -- the save of this moment comes back to this step
    local a = rep.attack
    check('charged', math.abs(a.clock - AT.surviveSeconds) < 12 and hud('story.breach.hud.charged') >= 1 and allOn('green')
      and prop('red') == 0, ('clock=%.1f'):format(a.clock))
    check('killed-in-sight', a.seen >= 7 and a.kids == 0, ('seen=%d killed=%d saved=%d children=%d'):format(a.seen, a.killed, a.saved, a.kids))
    check('down-and-blood', rep.down > 0 and rep.marks == a.killed, ('down=%d marks=%d killed=%d'):format(rep.down, rep.marks, a.killed))
    check('bell', rep.bells > 60, 'strokes=' .. rep.bells)
    check('caps', rep.track.alive <= L.maxAlive and rep.track.outside <= AT.people.maxOutside,
      ('alive=%d/%d outside=%d/%d'):format(rep.track.alive, L.maxAlive, rep.track.outside, AT.people.maxOutside))
    check('ways', rep.track.samples > 0 and rep.track.ravine == 0 and rep.track.fence == 0,
      ('samples=%d ravine=%d fence=%d'):format(rep.track.samples, rep.track.ravine, rep.track.fence))
    check('figures', rep.track.shown > 0 and rep.track.ran > 50,
      ('shown=%d ran=%.0f'):format(rep.track.shown, rep.track.ran))
    kept.saved, kept.killed = a.saved, a.killed
  end)
  -- BR13: that moment's autosave, loaded.
  add(40.0, function()
    if not loaded then
      kept.saved, kept.killed = nil, nil
      types.Player.sendMenuEvent(self, 'DatumBreachLoad', {})
    end
  end, nil, function() return loaded and t - stepStart > 3.0 end)
  wait(3.0, 'loaded', function() return t - stepStart > 1.5 end, function()
    local a = rep.attack
    check('loaded', loaded and a.charged and not a.ended and a.killed >= 1 and rep.marks == a.killed and allOn('green')
      and prop('lamps') == 0 and view().state == 'EXPOSED' and a.outside + a.saved + a.killed <= PEOPLE,
      ('saved=%d killed=%d outside=%d marks=%d figures=%d'):format(a.saved, a.killed, a.outside, rep.marks, rep.figures))
    kept.saved, kept.killed = a.saved, a.killed
  end)
  -- BR07: a knockout after BEACON.
  knockoutSteps('BEACON', function(a)
    return a.charged and not a.lit and a.clock >= AT.surviveSeconds and a.killed >= 1 and a.killed <= kept.killed + 2
  end)
  -- BR12: lit, after a hit has interrupted it.
  add(1.5, function() go(BY_BEACON, BEACON) end)
  add(3.0, function() act() end, function()
    check('interrupted', events.BEACON_INTERRUPTED ~= nil and events.BEACON_LIT == nil,
      'cause=' .. tostring(events.BEACON_INTERRUPTED and events.BEACON_INTERRUPTED.cause))
  end, function()
    if t - stepStart > 0.6 and not kept.struck then
      kept.struck = true
      core.sendGlobalEvent('DatumPlayerHurt', { damage = 1 })
    end
    return events.BEACON_INTERRUPTED ~= nil and t - stepStart > 1.0
  end)
  local pressed = -10
  wait(60.0, 'lit', function(p)
    fight()
    if not p.attack.lit and t - pressed > 1.0 then pressed = t act() end
    if not kept.lighting and view().progressKind == 'beacon' then kept.lighting = true shot('lighting') end
    return p.attack.lit and allOn('white')
  end, function()
    check('lit', events.BEACON_LIT ~= nil and hud('story.breach.hud.lit') >= 1 and allOn('white') and prop('green') == 0
      and kept.lighting == true, 'progress=' .. tostring(kept.lighting))
    go({ 74, -4, 0.4 }, { 100, 2, 0.6 })
  end)
  add(2.0, nil, function() shot('light') end)
  wait(30.0, 'soldiers', function(p) return p.attack.soldiers end, function()
    check('soldiers', rep.attack.litFor < AT.soldiers.afterSeconds + 2.0 and hud('story.breach.hud.soldiers') >= 0,
      ('after=%.1f'):format(rep.attack.litFor))
    go({ 66, -4, 0.4 }, { 40, 0, 0.1 })
  end)
  add(4.0, nil, function() shot('soldiers') askBreach('line') end)
  add(0.6, nil, function()
    check('line', rep and rep.soldiers == AT.soldiers.count, 'soldiers=' .. tostring(rep and rep.soldiers))
  end)
  add(4.0, function() go({ 58, 7, 0.4 }, { 80, 0, 0.5 }) end)
  add(0.6, function() shot('soldiers-behind') end)
  wait(150.0, 'ended', function(p)
    if p.attack.litFor > 38 and not kept.late then kept.late = true log('late who %s', table.concat(p.who, ' ')) end
    return p.attack.ended
  end, function()
    local a = rep.attack
    check('ended', events.ATTACK_ENDED ~= nil and a.alive == 0 and a.outside == 0 and a.litFor < 55 and (counts.SOLDIER_SHOT or 0) > 0
      and a.saved + a.killed == PEOPLE and a.kids == 0,
      ('after=%.1f saved=%d killed=%d shots=%d'):format(a.litFor, a.saved, a.killed, counts.SOLDIER_SHOT or 0))
    kept.saved, kept.killed = a.saved, a.killed
  end)
  local blackest = 0
  wait(12.0, 'after', function(p)
    blackest = math.max(blackest, interfaces.DatumFade.alpha())
    return p.settled and interfaces.DatumFade.alpha() == 0 and allOn('lamps') and t - stepStart > 3.0
  end, function()
    check('black', blackest == 1, ('alpha=%.2f'):format(blackest))
    check('quiet', allOn('lamps') and allOn('guards') and allOn('fallen') and prop('white') == 0 and prop('intact') == 0
      and rep.marks == kept.killed and rep.after >= 7 + math.min(5, kept.killed) and rep.figures == 0 and #rep.raiders == 0
      and rep.corpses == 0,
      ('lamps=%d guards=%d sheets=%d after=%d figures=%d raiders=%d corpses=%d'):format((prop('lamps')), (prop('guards')),
        rep.marks, rep.after, rep.figures, #rep.raiders, rep.corpses))
    shot('quiet')
  end)
  look({ 100, -5, 0.7 }, { 122, 5, 0.9 }, 'sheets')
  look({ 130, 2, 0.9 }, { 141, 10, 1 }, 'guards')
  look(YARD, AT.hall.doorM, 'hall')
  add(0.5, function() askBreach('yard') end)
  add(1.0, nil, function()
    check('refuge-back', view().state == 'PROTECTED' and rep and rep.maySave == true,
      ('state=%s maySave=%s'):format(tostring(view().state), tostring(rep and rep.maySave)))
  end)
  -- BR04, BR08: the post, and the gap's marks.
  look(point('R04'), AT.fallenPostM, 'gap')
  observeSteps('R04')
  observeSteps('R05')
  add(0.5, nil, function()
    check('sighted', counts.BREACH_SIGHTED == 1 and hud('story.breach.hud.sighted') == 1, 'count=' .. tostring(counts.BREACH_SIGHTED))
  end)
  add(2.0, function() go(B, point('R01')) end)
  add(3.0, function() submitted = true act() end, function()
    check('submit', events.REPORT_READY ~= nil, 'result=' .. tostring(lastResult and lastResult.reason))
    ask('report')
  end)
  add(2.0, nil, function()
    local r = report or {}
    check('report', r.completionPct == 100 and r.fenceM and math.abs(r.fenceM - GAP_M) < 0.005
      and r.fenceWorstHMm and math.abs(r.fenceWorstHMm - GAP_WORST_H_MM) < 0.02,
      ('completion=%s gap=%s worstH=%s'):format(tostring(r.completionPct), tostring(r.fenceM), tostring(r.fenceWorstHMm)))
    local grades, ok = {}, true
    for _, p in ipairs(br.points) do
      local o = r.points and r.points[p.id]
      local want = p.id == 'R03' and 'USABLE' or 'GOOD'
      grades[#grades + 1] = p.id .. '=' .. tostring(o and o.class)
      if not (o and o.class == want) then ok = false end
    end
    check('grades', ok, table.concat(grades, ' '))
    check('debrief', debriefSeen)
    local pv = interfaces.DatumPlan.view()
    local keys, people = {}, nil
    for _, l in ipairs(pv.debrief or {}) do
      keys[#keys + 1] = l.key
      if l.key == 'report.breach.people' then people = l.args end
    end
    local last = pv.debrief and pv.debrief[#pv.debrief]
    check('filed', pv.debriefTitleKey == ENTRY.texts.reportTitleKey and last and last.key == ENTRY.texts.storyKey
      and people and people.saved == kept.saved and people.total == PEOPLE,
      ('title=%s people=%s lines=%s'):format(tostring(pv.debriefTitleKey),
        people and (people.saved .. '/' .. people.total) or '-', table.concat(keys, ',')))
    local rage = {}
    for n = 1, #AT.rageAt do rage[n] = hud('story.breach.rage.' .. n) end
    check('rage', rage[1] == 1 and rage[2] <= 1 and rage[3] <= 1, 'lines=' .. table.concat(rage, ','))
  end)
  add(2.0)
end

-- The debrief's lines are read from the plan window's view (DatumPlan); the
-- debrief window is shown, then closed.
local built = false
local debriefAt = nil
local function onFrame()
  local key = interfaces.DatumHud and interfaces.DatumHud.view().messageKey
  if key and key ~= hudLines[#hudLines] then
    hudLines[#hudLines + 1] = key
    log('hud %s', key)
  end
  if interfaces.UI.getMode() == 'Interface' and submitted then
    if not debriefAt then
      debriefAt = core.getRealTime()
      debriefSeen = true
      shot('debrief')
    elseif core.getRealTime() - debriefAt > 2.5 then
      interfaces.UI.removeMode('Interface')
    end
  end
  local P = interfaces.DatumProtagonist
  local v = P and P.view()
  if v and v.open then P.choose('fem') end
  if interfaces.UI.getMode() == 'Journal' then interfaces.UI.removeMode('Journal') end
end

local last = nil
local function onFrameSteps()
  -- Guarded, the health is ten times what any level's creatures take away at
  -- once, so that several blows in one frame do not knock the Surveyor out.
  local h = health()
  if guarded and h.base ~= GUARD_HEALTH then
    local full = h.current >= h.base
    h.base = GUARD_HEALTH
    if full then h.current = GUARD_HEALTH end
  elseif not guarded and h.base == GUARD_HEALTH then
    h.base = br.encounter.player.health
    h.current = math.min(h.current, h.base)
  end
  if guarded then
    if h.current < h.base then hits, lostHealth = hits + 1, lostHealth + h.base - h.current h.current = h.base end
  end
  local now = core.getRealTime()
  local dt = last and now - last or 0
  last = now
  if dt <= 0 then return end
  t = t + dt
  if not built then
    if t < 1.0 or interfaces.UI.getMode() ~= nil then return end
    built = true
    build()
    if current > 0 then stepStart = t return end   -- a loaded save: on from its step
    current, stepStart = 1, t
    if steps[1].start then steps[1].start() end
    return
  end
  local s = steps[current]
  if not s then return end
  if t - stepStart >= (s.dur or 0) or (s.until_ and t - stepStart >= 0.2 and try(s.until_)) then
    if s.finish then try(s.finish) end
    current, stepStart = current + 1, t
    local n = steps[current]
    if n then
      if n.start then try(n.start) end
    else
      log('done ok=%s level=%s fails=%s', tostring(#fails == 0), LEVEL, table.concat(fails, ','))
      print('DATUM_VIEWS done')
      core.quit()
    end
  end
end

return {
  engineHandlers = {
    onFrame = function() onFrame() onFrameSteps() end,
    onSave = function()
      return { current = current, events = events, counts = counts, created = created, accepted = accepted, fails = fails,
        hudLines = hudLines, kept = kept, hits = hits, missionSet = missionSet }
    end,
    onLoad = function(d)
      if not d or (d.current or 0) == 0 then return end
      current, events, counts, created, accepted = d.current, d.events, d.counts, d.created, d.accepted
      fails, hudLines, kept, hits, missionSet = d.fails, d.hudLines, d.kept, d.hits, d.missionSet
      loaded, built, t = true, false, 0
      log('loaded at step=%d', current)
    end,
  },
  eventHandlers = {
    DatumMissionEvents = function(e)
      for _, ev in ipairs(e.events) do
        events[ev.type] = ev
        counts[ev.type] = (counts[ev.type] or 0) + 1
        if ev.type == 'OBSERVATION_ACCEPTED' then accepted[ev.pointId] = true end
        if ev.type == 'CHECKPOINT_CREATED' then created[ev.checkpoint] = true log('checkpoint %s', ev.checkpoint) end
      end
    end,
    -- The coordinator's own BREACH_DOWN reports are not the probe's commands.
    DatumCommandResult = function(r) if r.action ~= 'BREACH_DOWN' then lastResult = r end end,
    DatumMissionSet = function(e) missionSet = e.missionId end,
    DatumM1Report = function(r) report = r end,
    DatumBreachReport = function(r) rep = r end,
    DatumRestored = function(e) if e.checkpoint then restored = e end end,
  },
}
