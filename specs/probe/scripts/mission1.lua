-- C1.3b mission 1 probe (tools/omw_probe.sh --mission1): a new game starts
-- in Relay Valley, then mission 1 is started (DatumStartMission) and run on
-- Easy, its ground and its definition in every script: the spawn in the home
-- field at its hour and weather, the base installed on B00, E01 and E02
-- accepted, E03's obstructed stance rejected and its mark accepted, the
-- report filed at B00, and a save. With --load it loads that save and checks
-- the game is still in mission 1, after the report.
-- C1.4: each theory panel opens once, at its trigger and in order, and is
-- closed after a second; the journal then holds the sample report and all
-- six; the debrief is mission 1's own (its title, fence, lesson, no snare or
-- clue rows). After the load no panel opens again.
-- C1.6 (--level medium, scripts/mission1_level.lua): the woodlot's ant is
-- out. TU07: after E01 and its panel the surveyor is knocked out, and after
-- the active-base restore no panel opens again, E01 included. TU05: the
-- surveyor stands in front of the ant in the woodlot until it gives chase,
-- then out in the meadow, where the chase ends; E03 is taken once the ant is
-- away from it. The ant never stands on the meadow or in the refuge, and the
-- mission ends with every round.
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local interfaces = require('openmw.interfaces')
local Sky = require('domain.sky')
local home = require('domain.fixtures.tutorial_01')
local Pe = require('domain.perils')
local okLevel, LEVEL = pcall(require, 'scripts.mission1_level')
if not okLevel then LEVEL = 'easy' end
local MEDIUM = LEVEL ~= 'easy'   -- the woodlot's ants, two of them on Hard and Survival (C6.1)

local t = 0
local steps, current, stepStart = {}, 0, 0
local loadedRun = false
local events = {}       -- mission events seen, by type
local accepted = {}     -- point id -> true
local lastResult = nil  -- the last command result
local report = nil      -- the last DatumM1Report
local missionSet = nil  -- the mission id DatumMissionSet named
local submitted = false -- the report filed: the next Interface mode is the debrief
local debriefSeen = false
local panels = {}       -- the theory panels seen, in order
local spaceSent, spaceFailed, spaceClosed = false, false, nil -- the first panel closed with Space
local PANEL_ORDER = {}
for i, p in ipairs(home.teaching.panels) do PANEL_ORDER[i] = p.id end
local fails = {}
local lured = nil       -- the lure's answer: whether the surveyor stood in front of the ant

local function log(fmt, ...) print(('DATUM_M1 ' .. fmt):format(...)) end
local function check(label, ok, detail)
  log('check %s ok=%s %s', label, tostring(ok), detail or '')
  if not ok then fails[#fails + 1] = label end
end
local function point(id)
  for _, p in ipairs(home.points) do if p.id == id then return p.markM end end
end
local function ask(label) report = nil core.sendGlobalEvent('DatumM1Ask', { label = label }) end
local function go(at, towards) core.sendGlobalEvent('DatumM1Teleport', { at = at, towards = towards }) end
local function act() lastResult = nil core.sendGlobalEvent('DatumSurveyAction', {}) end
local function shot(name) print('DATUM_SHOT m1-' .. name) end
local function near(a, b, tol) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) <= tol end

-- A step lasts dur seconds, or ends sooner once its until() holds.
local function add(dur, start, finish, until_)
  steps[#steps + 1] = { dur = dur, start = start, finish = finish, until_ = until_ }
end
local function antMode()
  local a = report and report.antList and report.antList[1]
  return a and a.mode
end
local function antDistance(at)
  local best
  for _, a in ipairs(report and report.antList or {}) do   -- the nearest
    local d = math.sqrt((a.at[1] - at[1]) ^ 2 + (a.at[2] - at[2]) ^ 2)
    if not best or d < best then best = d end
  end
  return best
end
-- Asks the global side every half second while a step waits on the ants.
local polled = 0
local function poll(label)
  return function()
    if t - polled >= 0.5 then polled = t ask(label) end
    return false
  end
end

local function newGameSteps()
  add(1.5, function() interfaces.DatumSettings.setLevel(LEVEL) end)
  add(4.0, function() core.sendGlobalEvent('DatumStartMission', { missionId = home.missionId }) end)
  add(1.5, function() ask('start') end, function()
    local r = report or {}
    check('mission', r.missionId == home.missionId and missionSet == home.missionId,
      ('mission=%s set=%s frame=%s'):format(tostring(r.missionId), tostring(missionSet), tostring(r.frameId)))
    check('spawn', r.here and near(r.here, home.spawnM, 3.0) and r.cellX >= 18 and r.cellX <= 23,
      ('cell=%s,%s'):format(tostring(r.cellX), tostring(r.cellY)))
    check('hour', r.hour and math.abs(r.hour - 10.5) < 0.05, ('hour=%.2f'):format(r.hour or -1))
    local w = core.weather.getCurrent(self.cell)
    check('weather', w and w.recordId == 'clear', 'weather=' .. tostring(w and w.recordId))
    local wantAnts = home.encounter.difficulties[LEVEL].creatures
    check('encounter', r.encounter == home.missionId and r.ants == wantAnts and r.level == LEVEL,
      ('encounter=%s ants=%s level=%s'):format(tostring(r.encounter), tostring(r.ants), tostring(r.level)))
    check('phase', r.phase == 'APPROACH' and r.base == 'CARRIED', ('phase=%s base=%s'):format(tostring(r.phase), tostring(r.base)))
    shot('spawn')
  end)
  local B = home.base.markM
  add(2.0, function() go(B, point('E01')) end)
  add(2.0, function() act() end, function()
    check('install', events.BASE_DEPLOYED ~= nil, 'result=' .. tostring(lastResult and lastResult.reason))
  end)
  add(home.base.setupSeconds + 2.0, nil, function()
    check('active', events.BASE_ACTIVE ~= nil)
    ask('base')
  end)
  add(1.0, nil, function()
    local r = report or {}
    check('station', r.stationOffsetM and r.stationOffsetM < 0.5, ('offset=%s'):format(tostring(r.stationOffsetM)))
    shot('base')
  end)
  local function observe(id, label)
    add(2.0, function() go(point(id), B) end)
    add(Sky.dwellAt(home, id) + 2.0, function() act() end, function()
      check(label or ('observe-' .. id), accepted[id] == true, 'result=' .. tostring(lastResult and lastResult.reason))
      shot((label or id):lower())
    end)
  end
  observe('E01')
  if MEDIUM then
    -- TU07: knocked out at E01 after its panel; the restore shows no panel again.
    local before, health = nil, types.Actor.stats.dynamic.health(self)
    local hitDamage = Pe.stat(home, LEVEL, 'mutant-ant', 'hitDamage')
    local hits = math.ceil(health.base / hitDamage)
    add(1.0, function() before = #panels events.CHECKPOINT_RESTORED = nil end)
    for i = 1, hits do add(0.4, function() core.sendGlobalEvent('DatumM1Hit', { damage = hitDamage }) end) end
    add(6.0, nil, function()
      local r = events.CHECKPOINT_RESTORED
      check('knockout', r ~= nil and r.checkpoint == 'ACTIVE_BASE', 'checkpoint=' .. tostring(r and r.checkpoint))
      accepted.E01 = nil
    end, function() return events.CHECKPOINT_RESTORED ~= nil end)
    add(3.0, nil, function()
      check('restore-panels', #panels == before, ('shown=%s'):format(table.concat(panels, ',')))
      shot('restored')
    end)
    observe('E01', 'observe-E01-again')
    add(3.0, nil, function()
      check('again-panels', #panels == before, ('shown=%s'):format(table.concat(panels, ',')))
    end)
  end
  observe('E02')
  if MEDIUM then
    -- TU05: in front of the ant in the woodlot until it gives chase...
    add(20.0, function() lured = nil core.sendGlobalEvent('DatumM1Lure', { id = 'W1' }) end, function()
      check('lure', lured == true, 'placed=' .. tostring(lured))
    end, function()
      if lured == false and t - polled >= 0.5 then polled = t core.sendGlobalEvent('DatumM1Lure', { id = 'W1' }) end
      if lured then ask('lure') end
      return lured == true
    end)
    local healthAtChase
    add(10.0, nil, function()
      check('pursued', antMode() == 'pursue' or antMode() == 'attack', 'mode=' .. tostring(antMode()))
      healthAtChase = report and report.health
      shot('pursued')
    end, function() poll('chase')() return antMode() == 'pursue' end)
    -- ...then out in the meadow, 15 m beyond the woodlot's edge, in plain view.
    local meadow
    add(1.0, function()
      local a = report.antList[1]
      meadow = { a.at[1], 120 - 15, 0 }
      go(meadow, a.at)
    end)
    add(20.0, nil, function()
      local r = report or {}
      local m = antMode()
      check('lost', m ~= 'pursue' and m ~= 'attack' and r.health == healthAtChase,
        ('mode=%s health=%s/%s'):format(tostring(m), tostring(r.health), tostring(healthAtChase)))
      shot('lost')
    end, function()
      poll('meadow')()
      local m = antMode()
      return m ~= nil and m ~= 'pursue' and m ~= 'attack'
    end)
    -- E03 lies in the woodlot: taken once the ant is 30 m away from it.
    add(60.0, nil, function()
      check('ant-away', (antDistance(point('E03')) or 0) >= 30, ('distance=%s'):format(tostring(antDistance(point('E03')))))
    end, function() poll('away')() return (antDistance(point('E03')) or 0) >= 30 end)
  end
  -- TU04: the obstructed stance is rejected, one step aside is accepted.
  add(2.0, function() go(home.obstructedPatch.centerM, point('E02')) end)
  add(2.0, function() act() end, function()
    check('obstructed', lastResult and lastResult.ok == false and lastResult.reason == 'LOW_QUALITY',
      'result=' .. tostring(lastResult and lastResult.reason))
  end)
  add(2.0, function() go(point('E03'), point('E02')) end)
  add(Sky.dwellAt(home, 'E03') + 2.0, function() act() end, function()
    check('observe-E03', accepted.E03 == true, 'result=' .. tostring(lastResult and lastResult.reason))
    shot('e03')
  end)
  add(2.0, function() go(B, point('E02')) end)
  add(3.0, function() submitted = true act() end, function()
    check('submit', events.REPORT_READY ~= nil, 'result=' .. tostring(lastResult and lastResult.reason))
    ask('report')
  end)
  add(2.0, nil, function()
    local r = report or {}
    check('report', r.completionPct == 100 and r.fenceM and math.abs(r.fenceM - home.boundaryLine.expectedLengthM) < 0.001
      and r.planning == false and r.observations == 3,
      ('completion=%s fence=%s planning=%s'):format(tostring(r.completionPct), tostring(r.fenceM), tostring(r.planning)))
    check('debrief', debriefSeen)
    if MEDIUM then
      local tr = r.track or {}
      check('shade', (tr.samples or 0) > 0 and tr.bright == 0 and (tr.minBaseM or 0) > home.clearing.penumbraRadiusM,
        ('samples=%s bright=%s maxSun=%s minB00=%s'):format(tostring(tr.samples), tostring(tr.bright),
          tostring(tr.maxSun), tostring(tr.minBaseM)))
      check('rounds', r.rounds == home.encounter.pistol.rounds, 'rounds=' .. tostring(r.rounds))
    end
    check('space', spaceClosed == true and not spaceFailed, ('sent=%s'):format(tostring(spaceSent)))
    check('panels', table.concat(panels, ',') == table.concat(PANEL_ORDER, ','), 'shown=' .. table.concat(panels, ','))
    local jv = interfaces.DatumJournal.view()
    local want = { 'briefing', 'note', 'report.sample.' .. home.teaching.sampleReport }
    for _, id in ipairs(PANEL_ORDER) do want[#want + 1] = 'theory.' .. id end
    check('journal', table.concat(jv.entries, ',') == table.concat(want, ','), 'entries=' .. table.concat(jv.entries, ','))
    local pv = interfaces.DatumPlan.view()
    local keys, fence = {}, nil
    for _, l in ipairs(pv.debrief or {}) do
      keys[l.key] = true
      if l.key == 'report.fenceLine' then fence = l.args.line end
    end
    check('filed', pv.debriefTitleKey == 'report.tutorial.title' and fence == 'E02–E03' and not keys['report.traps']
      and not keys['report.clues'] and keys['report.tutorial.consequence.PATCH_OBSTRUCTION']
      and keys['story.tutorial.closing'] and not keys['report.planning'],
      ('title=%s fence=%s'):format(tostring(pv.debriefTitleKey), tostring(fence)))
    -- A save in mission 1, for the --load run (the menu writes it).
    types.Player.sendMenuEvent(self, 'DatumAutosave', { checkpoint = 'M1' })
  end)
  -- J reads a panel again: the journal at the canopy panel.
  add(2.0, function()
    self:sendEvent('DatumJournalOpen', { entry = 'theory.CANOPY' })
    shot('journal')
  end, function()
    -- C7.14: the page's row is in view, under its group's open heading.
    local jv = interfaces.DatumJournal.view()
    local rows = ' ' .. table.concat(jv.rows, ' ') .. ' '
    check('reread', jv.selected == 'theory.CANOPY' and rows:find(' group:theory ', 1, true) ~= nil
      and rows:find(' theory.CANOPY ', 1, true) ~= nil,
      'rows=' .. rows)
  end)
  add(3.0)
end

local function loadSteps()
  add(3.0, nil, function() ask('loaded') end)
  add(1.5, nil, function()
    local r = report or {}
    check('loaded', r.missionId == home.missionId and r.encounter == home.missionId and r.phase == 'REPORT'
      and r.observations == 3 and r.here and near(r.here, home.base.markM, 3.0),
      ('mission=%s encounter=%s phase=%s observations=%s'):format(tostring(r.missionId), tostring(r.encounter),
        tostring(r.phase), tostring(r.observations)))
    check('debrief-loaded', debriefSeen)
    check('panels-loaded', #panels == 0, 'shown=' .. table.concat(panels, ','))
    local jv = interfaces.DatumJournal.view()
    check('journal-loaded', #jv.entries == 3 + #PANEL_ORDER and jv.queued == 0, 'entries=' .. table.concat(jv.entries, ','))
    shot('loaded')
  end)
end

local built = false
local function build()
  built = true
  if loadedRun then loadSteps() else newGameSteps() end
end

local journalOpen = nil
local debriefAt = nil
local function onFrame()
  -- The debrief opens by itself and pauses the game: captured, then closed.
  -- At a new game the protagonist window is an Interface mode too: only one
  -- after the report counts (or, loading, the one the save reopens).
  if interfaces.UI.getMode() == 'Interface' and (submitted or loadedRun) then
    if not debriefAt then
      debriefAt = core.getRealTime()
      debriefSeen = true
      shot(loadedRun and 'debrief-loaded' or 'debrief')
    elseif core.getRealTime() - debriefAt > 2.0 then
      interfaces.UI.removeMode('Interface')
    end
  end
  local P = interfaces.DatumProtagonist
  local v = P and P.view()
  if v and v.open then P.choose('masc') end
  local J = interfaces.DatumJournal
  local jv = J and J.view()
  if jv and jv.panel and panels[#panels] ~= jv.panel then
    panels[#panels + 1] = jv.panel
    log('panel %d %s', #panels, jv.panel)
    if #panels == 1 then shot('panel-' .. jv.panel:lower()) end
  end
  if jv and jv.open then
    journalOpen = journalOpen or core.getRealTime()
    local open = core.getRealTime() - journalOpen
    if jv.panel and #panels == 1 and not loadedRun then
      -- The first panel is closed with Space, pressed in the game window;
      -- the probe closes it itself after 4 s if Space did not.
      if open > 1.5 and not spaceSent then spaceSent = true print('DATUM_KEY space') end
      if open > 4.0 then spaceFailed = true interfaces.UI.removeMode('Journal') end
    elseif open > (jv.selected == 'theory.CANOPY' and 2.5 or 1.0) then
      -- The page read again stays long enough for its capture.
      interfaces.UI.removeMode('Journal')
    end
  else
    if journalOpen and spaceSent and not spaceFailed and spaceClosed == nil then spaceClosed = true end
    journalOpen = nil
  end
end

local function onUpdate(dt)
  if dt <= 0 then return end
  t = t + dt
  if not built then
    if t < 1.0 or interfaces.UI.getMode() ~= nil then return end
    build()
    current, stepStart = 1, t
    if steps[1].start then steps[1].start() end
    return
  end
  local s = steps[current]
  if not s then return end
  if t - stepStart >= (s.dur or 0) or (s.until_ and t - stepStart >= 0.2 and s.until_()) then
    if s.finish then s.finish() end
    current, stepStart = current + 1, t
    local n = steps[current]
    if n then
      if n.start then n.start() end
    else
      log('done ok=%s load=%s level=%s fails=%s', tostring(#fails == 0), tostring(loadedRun), LEVEL, table.concat(fails, ','))
      print('DATUM_VIEWS done')
      core.quit()
    end
  end
end

return {
  engineHandlers = {
    onFrame = onFrame,
    onUpdate = onUpdate,
    onSave = function() return { probed = true } end,
    onLoad = function(data) loadedRun = data ~= nil and data.probed == true end,
  },
  eventHandlers = {
    DatumMissionEvents = function(e)
      for _, ev in ipairs(e.events) do
        events[ev.type] = ev
        if ev.type == 'OBSERVATION_ACCEPTED' then accepted[ev.pointId] = true end
      end
    end,
    DatumCommandResult = function(r) lastResult = r end,
    DatumMissionSet = function(e) missionSet = e.missionId end,
    DatumM1Report = function(r) report = r end,
    DatumM1Lured = function(e) lured = e.placed end,
  },
}
