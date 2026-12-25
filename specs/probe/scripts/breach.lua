-- C5.4a mission 9 probe (tools/omw_probe.sh --breach B91): a new game starts
-- in Relay Valley, then the breach is started (DatumStartMission), its
-- ground, definition, rescue and props in every script
-- (specs/breach.md#walkthrough-and-feature-acceptance). On Medium:
-- - The spawn on the lane at 22:00, no creature anywhere, the gap's own fence
--   standing and every window lit; the base installed on B91 and set up.
-- - BR02: R01 to R03 measured (their grades checked in the filed report).
-- - BR03: the moment R03 is accepted the fence falls: BREACH_STARTED and its
--   HUD line, the BREACH checkpoint, the gap's bays and glow gone and the
--   fallen posts there; the first creature, A91, released at the bridge's far
--   end ten seconds on.
-- - BR04, BR08: at R04 the post's line, once, and both gap marks refused
--   until the rescue's end (RESCUE_UNFINISHED).
-- - BR07: a knockout after BREACH restores the Surveyor in the hall's yard
--   with R01 to R03 kept and the creatures withdrawn; then H96, H93 and H95
--   saved from their doors, HALF made at the third, and a knockout after HALF
--   keeps the three.
-- - BR06: three households lost (each creature put at a door on cue): the
--   rescue's failure line, then the restore of HALF with its three, every
--   window lit again.
-- - BR05: A91 walks to H91 by the bridge and the gap; E at H91 while it is
--   within 8 m is refused (CREATURE_AT_DOOR, its line); it reaches the door
--   and H91 is lost, its window dark. The other creatures out are shot down
--   (BREACH_DOWN from their deaths); H92 is saved; the next one out is left
--   alive; H94 saved ends the rescue: the guards' cart and lamps at the gap,
--   the survivor sent back over the bridge.
-- - BR08: R04 and R05 GOOD, the gap 10.00 m; the report filed at B91 with
--   five households of six and the Surveyor's own last line.
-- - Throughout: no creature of the breach in the ravine off the bridge, or
--   across the fence but by the gap.
-- Its lines are DATUM_BR.
local core = require('openmw.core')
local interfaces = require('openmw.interfaces')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local Campaign = require('domain.campaign')

local MISSION = 'breach-09'
local ENTRY
for _, m in ipairs(Campaign.MISSIONS) do if m.id == MISSION then ENTRY = m end end
local br = require('domain.fixtures.' .. ENTRY.fixture)
local RS = br.rescue
local HOUR = 22.0
local GAP_M, GAP_WORST_H_MM = 10.0, 0.74   -- specs/breach.md BR08, tests/breach_spec.lua

local t = 0
local steps, current, stepStart = {}, 0, 0
local events = {}       -- mission events seen, by type
local created = {}      -- checkpoint id -> true
local accepted = {}     -- point id -> true
local released = {}     -- creature id -> its CREATURE_RELEASED event
local lastResult = nil
local report = nil      -- the last DatumM1Report
local rescue = nil      -- the last DatumBreachReport
-- C6.1: --level hard or survival; Medium unless told.
local okLevel, LEVEL = pcall(require, 'scripts.mission1_level')
if not okLevel then LEVEL = 'medium' end
local missionSet = nil
local submitted = false
local debriefSeen = false
local hudLines = {}
local restored = nil
local sightedCount = 0
local fails = {}

local function log(fmt, ...) print(('DATUM_BR ' .. fmt):format(...)) end
local function check(label, ok, detail)
  log('check %s ok=%s %s', label, tostring(ok), detail or '')
  if not ok then fails[#fails + 1] = label end
end
local function point(id)
  for _, p in ipairs(br.points) do if p.id == id then return p.markM end end
end
local function door(id)
  for _, h in ipairs(RS.households) do if h.id == id then return h.doorM end end
end
local B = br.base.markM
local YARD = br.checkpointSpawnM
local SPAWN_CELL = { ENU.cellOf(V.toEngine(br.spawnM, br)) }
local function ask(label) report = nil core.sendGlobalEvent('DatumM1Ask', { label = label }) end
local function askRescue(label) rescue = nil core.sendGlobalEvent('DatumBreachAsk', { label = label }) end
local function go(at, towards) core.sendGlobalEvent('DatumM1Teleport', { at = at, towards = towards }) end
local function act() lastResult = nil core.sendGlobalEvent('DatumSurveyAction', {}) end
local function knockout() restored = nil core.sendGlobalEvent('DatumPlayerHurt', { damage = 500, lethal = true }) end
local function shot(name) print('DATUM_SHOT br-' .. name) end
local function dist(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) end
local function near(a, b, tol) return dist(a, b) <= tol end
local function hasHud(key) for _, k in ipairs(hudLines) do if k == key then return true end end return false end
-- The last time a HUD line was shown: its place in the order of lines.
local function hudAt(key) local at = 0 for i, k in ipairs(hudLines) do if k == key then at = i end end return at end
local function raider(id)
  for _, r in ipairs(rescue and rescue.raiders or {}) do if r.id == id then return r end end
end
local function liveRaiders()
  local out = {}
  for _, r in ipairs(rescue and rescue.raiders or {}) do if not r.dead then out[#out + 1] = r.id end end
  return out
end
local function prop(group) local c = rescue and rescue.props[group] or {} return c.enabled or 0, c.total or 0 end
-- A door seen from a step outside it, facing it.
local function atDoor(id) local d = door(id) return { d[1], d[2] - 1.0, d[3] } end

local function add(dur, start, finish, until_)
  steps[#steps + 1] = { dur = dur, start = start, finish = finish, until_ = until_ }
end
-- A step that asks for the rescue's state each half second until cond holds.
local function waitRescue(dur, label, cond, finish)
  local asked = -1
  add(dur, function() askRescue(label) asked = t end, finish, function()
    if rescue and cond(rescue) then return true end
    if t - asked > 0.5 then askRescue(label) asked = t end
    return false
  end)
end

local function observeSteps(id)
  add(2.0, function() go(point(id), B) end)
  add(br.rover.dwellSeconds + 2.0, function() act() end, function()
    check('observe-' .. id, accepted[id] == true, 'result=' .. tostring(lastResult and lastResult.reason))
  end, function() return accepted[id] == true and t - stepStart > br.rover.dwellSeconds end)
end

local function saveSteps(id)
  add(1.5, function() go(atDoor(id), door(id)) end)
  add(2.0, function() act() end, function()
    check('saved-' .. id, lastResult and lastResult.action == 'SAVE_HOUSEHOLD' and lastResult.ok == true,
      'result=' .. tostring(lastResult and lastResult.reason))
  end, function() return lastResult ~= nil end)
end

-- A knockout: restored in the hall's yard at the checkpoint, with what it kept.
local function knockoutSteps(name, want)
  add(6.0, function() knockout() end, function()
    check('restored-' .. name, restored ~= nil and restored.checkpoint == name,
      'restored=' .. tostring(restored and restored.checkpoint))
    ask('restored-' .. name)
    askRescue('restored-' .. name)
  end, function() return restored ~= nil and t - stepStart > 1.5 end)
  add(1.0, nil, function()
    local r, s = report or {}, rescue and rescue.rescue or {}
    check('kept-' .. name, r.here and near(r.here, YARD, 3.0) and r.observations == want.points
      and s.saved == want.saved and s.lost == 0 and #(rescue and rescue.raiders or {}) == 0,
      ('at=%s points=%s saved=%s lost=%s raiders=%d'):format(r.here and ('%.1f,%.1f'):format(r.here[1], r.here[2]) or '-',
        tostring(r.observations), tostring(s.saved), tostring(s.lost), #(rescue and rescue.raiders or {})))
  end)
end

-- Shoot every live creature of the breach down, one round a step: first one
-- that is not backing off from the yard, which no round hurts from in there.
local shotLogged = -10
local function shootAll(label)
  waitRescue(60.0, label, function(rr)
    local live = {}
    for _, r in ipairs(rr.raiders) do
      if not r.dead then table.insert(live, r.mode == 'retreat' and #live + 1 or 1, r.id) end
    end
    if #live == 0 then return true end
    if t - shotLogged > 4 then
      shotLogged = t
      local out = {}
      for _, r in ipairs(rr.raiders) do
        if not r.dead then
          out[#out + 1] = ('%s:%s@%.0f,%.0f/%.0f'):format(r.id, tostring(r.mode), r.at[1], r.at[2], r.health)
        end
      end
      log('live %s', table.concat(out, ' '))
    end
    core.sendGlobalEvent('DatumBreachShoot', { id = live[1] })
    return false
  end, function()
    check('shot-' .. label, #liveRaiders() == 0, 'live=' .. table.concat(liveRaiders(), ','))
  end)
end

-- The rescue's end: one household lost on Medium; on Hard one or two, and
-- never fewer saved than the mission asks.
local function outcome(saved, lost)
  if LEVEL == 'medium' then return saved == 5 and lost == 1 end
  return saved + lost == #RS.households and saved >= RS.saveAtLeast and lost >= 1
end
local RAIDERS = #require('domain.rescue').creatures(br, LEVEL)

local function build()
  add(1.5, function() interfaces.DatumSettings.setLevel(LEVEL) end)
  add(4.0, function() core.sendGlobalEvent('DatumStartMission', { missionId = MISSION }) end)
  add(1.5, function() ask('start') askRescue('start') end, function()
    local r = report or {}
    check('mission', r.missionId == MISSION and missionSet == MISSION and r.baseId == br.base.id,
      ('mission=%s set=%s'):format(tostring(r.missionId), tostring(missionSet)))
    check('spawn', r.here and near(r.here, br.spawnM, 3.0) and r.cellX == SPAWN_CELL[1] and r.cellY == SPAWN_CELL[2],
      ('cell=%s,%s'):format(tostring(r.cellX), tostring(r.cellY)))
    check('hour', r.hour and math.abs(r.hour - HOUR) < 0.05, ('hour=%.2f'):format(r.hour or -1))
    -- C5.4b: the White Dovers' extra rounds, twelve, not the six the new game gave.
    check('rounds', r.rounds == br.encounter.pistol.rounds and r.rounds == 12, 'rounds=' .. tostring(r.rounds))
    check('no-creatures', r.encounter == MISSION and r.ants == 0 and r.level == LEVEL
      and rescue and #rescue.raiders == 0, ('ants=%s level=%s'):format(tostring(r.ants), tostring(r.level)))
    shot('spawn')
  end)
  -- The quarter whole: its props once the cells around the gap are loaded.
  add(2.0, function() go(point('R02'), point('R04')) end)
  waitRescue(6.0, 'whole', function(rr) return rr.props.intact and rr.props.intact.total > 0 end, function()
    local on, all = prop('intact')
    local f = prop('fallen')
    local g = prop('guards')
    local w = 0
    for _, lit in pairs(rescue.windows) do if lit then w = w + 1 end end
    check('whole', on == 5 and all == 5 and f == 0 and g == 0 and w == #RS.households,
      ('intact=%d/%d fallen=%d guards=%d windows=%d'):format(on, all, f, g, w))
    shot('whole')
  end)
  add(2.0, function() go(B, point('R01')) end)
  add(2.0, function() act() end, function() check('install', events.BASE_DEPLOYED ~= nil) end)
  add(br.base.setupSeconds + 1.0, nil, function() check('active', events.BASE_ACTIVE ~= nil) end,
    function() return events.BASE_ACTIVE ~= nil end)
  observeSteps('R01')
  observeSteps('R02')
  add(0.5, nil, function() check('standing', events.BREACH_STARTED == nil) end)
  observeSteps('R03')
  -- BR03: the fall.
  waitRescue(4.0, 'fall', function(rr) return rr.rescue and rr.rescue.started and (rr.props.fallen or {}).enabled == 2 end,
    function()
      local on = prop('intact')
      local f = prop('fallen')
      check('fall', events.BREACH_STARTED ~= nil and created.BREACH == true and hasHud('story.breach.hud.started')
        and on == 0 and f == 2, ('started=%s checkpoint=%s intact=%d fallen=%d'):format(
          tostring(events.BREACH_STARTED ~= nil), tostring(created.BREACH), on, f))
    end)
  -- BR04, BR08: the post read at R04, the gap's marks refused.
  add(2.0, function() go(point('R04'), RS.fallenPostM) end, function() shot('gap') end)
  add(br.rover.dwellSeconds + 1.5, function() act() end, function()
    check('r04-waits', lastResult and lastResult.reason == 'RESCUE_UNFINISHED' and hasHud('story.breach.unfinished'),
      'result=' .. tostring(lastResult and lastResult.reason))
    check('sighted', events.BREACH_SIGHTED ~= nil and hasHud('story.breach.hud.sighted'))
  end)
  add(2.0, function() go(point('R05'), RS.fallenPostM) end)
  add(br.rover.dwellSeconds + 1.5, function() act() end, function()
    check('r05-waits', lastResult and lastResult.reason == 'RESCUE_UNFINISHED',
      'result=' .. tostring(lastResult and lastResult.reason))
    check('sighted-once', sightedCount == 1, 'count=' .. sightedCount)
  end)
  -- The first creature, at the bridge's far end.
  add(2.0, function() go(YARD, RS.bridgeM[1]) end)
  waitRescue(14.0, 'A91', function(rr) for _, r in ipairs(rr.raiders) do if r.id == 'A91' then return true end end end,
    function()
      local a = raider('A91')
      check('released-A91', released.A91 ~= nil and a and dist(a.at, RS.bridgeM[1]) < 6.0,
        ('at=%s'):format(a and ('%.1f,%.1f'):format(a.at[1], a.at[2]) or '-'))
    end)
  -- BR07: a knockout after BREACH.
  knockoutSteps('BREACH', { points = 3, saved = 0 })
  -- Three households before any creature is out.
  for _, id in ipairs({ 'H96', 'H93', 'H95' }) do saveSteps(id) end
  add(1.0, nil, function()
    check('half', created.HALF == true and hasHud('story.breach.hud.rescued'), 'checkpoint=' .. tostring(created.HALF))
    shot('half')
  end)
  knockoutSteps('HALF', { points = 3, saved = 3 })
  -- BR06: three households lost: the rescue fails, HALF comes back.
  waitRescue(30.0, 'two-out', function(rr)
    local a, b = false, false
    for _, r in ipairs(rr.raiders) do a = a or r.id == 'A91' b = b or r.id == 'A94' end
    return a and b
  end, function()
    core.sendGlobalEvent('DatumBreachPlace', { id = 'A91', at = door('H91') })
    core.sendGlobalEvent('DatumBreachPlace', { id = 'A94', at = door('H92') })
  end)
  waitRescue(6.0, 'two-lost', function(rr) return rr.rescue.lost == 2 end, function()
    check('two-lost', rescue.rescue.lost == 2 and rescue.windows.H91 == false and rescue.windows.H92 == false,
      ('lost=%s H91=%s H92=%s'):format(tostring(rescue.rescue.lost), tostring(rescue.windows.H91), tostring(rescue.windows.H92)))
  end)
  waitRescue(25.0, 'third-out', function(rr) for _, r in ipairs(rr.raiders) do if r.id == 'A92' then return true end end end,
    function()
      restored = nil
      core.sendGlobalEvent('DatumBreachPlace', { id = 'A92', at = door('H94') })
    end)
  add(12.0, nil, function()
    check('failed', events.RESCUE_FAILED ~= nil and hasHud('story.breach.hud.failed') and restored ~= nil
      and restored.checkpoint == 'HALF'
      and hudAt('story.breach.hud.failed') < hudAt('hud.message.checkpointRestored.HALF'),
      ('restored=%s failedAt=%d restoreAt=%d'):format(tostring(restored and restored.checkpoint),
        hudAt('story.breach.hud.failed'), hudAt('hud.message.checkpointRestored.HALF')))
    askRescue('after-failure')
  end, function()
    local f = hudAt('story.breach.hud.failed')
    return restored ~= nil and f > 0 and hudAt('hud.message.checkpointRestored.HALF') > f and t - stepStart > 1.0
  end)
  add(1.0, nil, function()
    local s = rescue and rescue.rescue or {}
    local w = 0
    for _, lit in pairs(rescue and rescue.windows or {}) do if lit then w = w + 1 end end
    check('failure-kept', s.saved == 3 and s.lost == 0 and #(rescue.raiders) == 0 and w == #RS.households,
      ('saved=%s lost=%s raiders=%d windows=%d'):format(tostring(s.saved), tostring(s.lost), #rescue.raiders, w))
  end)
  -- BR05: A91 walks over the bridge and through the gap to H91.
  waitRescue(40.0, 'A91-near', function(rr)
    for _, r in ipairs(rr.raiders) do
      if r.id == 'A91' and not r.dead then
        local d = dist(r.at, door('H91'))
        return d <= RS.doorClearM - 1.0 and d > RS.reachM + 1.0
      end
    end
  end, function() log('A91 near H91 mode=%s', tostring(raider('A91') and raider('A91').mode)) end)
  add(1.0, function() go(atDoor('H91'), door('H91')) end)
  add(1.5, function() act() end, function()
    check('door-refused', lastResult and lastResult.reason == 'CREATURE_AT_DOOR' and hasHud('story.breach.hud.door'),
      'result=' .. tostring(lastResult and lastResult.reason))
    shot('door')
  end, function() return lastResult ~= nil end)
  -- Back in the yard A91 gives up its chase; the next household a creature
  -- walks up to is lost, its window dark.
  add(1.0, function() go(YARD, door('H91')) end)
  local walkedLost = nil
  waitRescue(60.0, 'walked-lost', function(rr) return rr.rescue.lost == 1 end, function()
    local e = events.HOUSEHOLD_LOST
    walkedLost = e and e.householdId
    check('lost-walked', e ~= nil and hasHud('story.breach.hud.lost') and rescue.windows[walkedLost] == false,
      ('household=%s by=%s window=%s'):format(tostring(walkedLost), tostring(e and e.creatureId),
        tostring(walkedLost and rescue.windows[walkedLost])))
  end)
  shootAll('first')
  add(1.0, nil, function()
    check('defeated', events.CREATURE_DEFEATED ~= nil, 'last=' .. tostring(events.CREATURE_DEFEATED
      and events.CREATURE_DEFEATED.creatureId))
  end)
  -- Every household still inside but one saved; the next creature out is
  -- left alive, and the last saved ends the rescue.
  local remaining = {}
  add(0.5, function() askRescue('remaining') end, function()
    for _, h in ipairs(RS.households) do
      if not rescue.rescue.households[h.id] then remaining[#remaining + 1] = h.id end
    end
    log('remaining %s', table.concat(remaining, ','))
  end, function() return rescue ~= nil end)
  -- C6.1: on Hard the quicker creatures may have taken a second household:
  -- then one is left to save, and maybe no creature still to come.
  local function left(k) return remaining[k == 2 and #remaining or #remaining > 1 and 1 or 0] end
  for k = 1, 2 do
    add(1.5, function() if left(k) then go(atDoor(left(k)), door(left(k))) end end)
    if k == 2 then
      waitRescue(60.0, 'survivor', function(rr)
        for _, r in ipairs(rr.raiders) do if not r.dead then return true end end
        local out = 0
        for _ in pairs(released) do out = out + 1 end
        return LEVEL ~= 'medium' and out == RAIDERS
      end)
    end
    add(2.0, function() if left(k) then act() else lastResult = {} end end, function()
      if not left(k) then return end
      check('saved-' .. tostring(left(k)), lastResult and lastResult.action == 'SAVE_HOUSEHOLD' and lastResult.ok == true,
        'result=' .. tostring(lastResult and lastResult.reason))
    end, function() return lastResult ~= nil end)
  end
  waitRescue(10.0, 'ended', function(rr)
    return rr.rescue.ended and (rr.props.guards or {}).enabled == 5 and hasHud('story.breach.hud.guards')
  end, function()
    local g = prop('guards')
    check('ended', events.RESCUE_ENDED ~= nil and outcome(events.RESCUE_ENDED.saved, events.RESCUE_ENDED.lost)
      and hasHud('story.breach.hud.guards') and g == 5,
      ('saved=%s lost=%s guards=%d'):format(tostring(events.RESCUE_ENDED and events.RESCUE_ENDED.saved),
        tostring(events.RESCUE_ENDED and events.RESCUE_ENDED.lost), g))
    local survivors = events.RESCUE_ENDED and table.concat(events.RESCUE_ENDED.creatureIds, ',') or ''
    -- The survivors are retired: no longer the breach's, dismissed (and gone
    -- as soon as the Surveyor cannot see them: DATUM_ENC gone in the log).
    local kept = 0
    for id in survivors:gmatch('[^,]+') do if raider(id) then kept = kept + 1 end end
    check('retired', (survivors ~= '' or LEVEL ~= 'medium') and kept == 0 and #liveRaiders() == 0,
      ('survivors=%s kept=%d dismissed=%d'):format(survivors, kept, rescue.dismissed))
  end)
  -- BR08: the gap's marks.
  add(2.0, function() go(point('R04'), point('R05')) end, function() shot('guards') end)
  observeSteps('R04')
  observeSteps('R05')
  add(2.0, function() go(B, point('R01')) end)
  add(3.0, function() submitted = true act() end, function()
    check('submit', events.REPORT_READY ~= nil, 'result=' .. tostring(lastResult and lastResult.reason))
    ask('report')
    askRescue('report')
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
    local keys, households = {}, nil
    for _, l in ipairs(pv.debrief or {}) do
      keys[#keys + 1] = l.key
      if l.key == 'report.breach.households' then households = l.args end
    end
    local last = pv.debrief and pv.debrief[#pv.debrief]
    check('filed', pv.debriefTitleKey == ENTRY.texts.reportTitleKey and last and last.key == ENTRY.texts.storyKey
      and households and outcome(households.saved, #RS.households - households.saved) and households.total == #RS.households,
      ('title=%s households=%s lines=%s'):format(tostring(pv.debriefTitleKey),
        households and (households.saved .. '/' .. households.total) or '-', table.concat(keys, ',')))
    local tr = rescue and rescue.track or {}
    check('ways', tr.samples and tr.samples > 0 and tr.ravine == 0 and tr.fence == 0,
      ('samples=%s ravine=%s fence=%s refuge=%.1f'):format(tostring(tr.samples), tostring(tr.ravine), tostring(tr.fence),
        tr.refugeM or -1))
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
  local now = core.getRealTime()
  local dt = last and now - last or 0
  last = now
  if dt <= 0 then return end
  t = t + dt
  if not built then
    if t < 1.0 or interfaces.UI.getMode() ~= nil then return end
    built = true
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
      log('done ok=%s level=%s fails=%s', tostring(#fails == 0), LEVEL, table.concat(fails, ','))
      print('DATUM_VIEWS done')
      core.quit()
    end
  end
end

return {
  engineHandlers = { onFrame = function() onFrame() onFrameSteps() end },
  eventHandlers = {
    DatumMissionEvents = function(e)
      for _, ev in ipairs(e.events) do
        events[ev.type] = ev
        if ev.type == 'OBSERVATION_ACCEPTED' then accepted[ev.pointId] = true end
        if ev.type == 'CHECKPOINT_CREATED' then created[ev.checkpoint] = true log('checkpoint %s', ev.checkpoint) end
        if ev.type == 'CREATURE_RELEASED' then released[ev.creatureId] = ev end
        if ev.type == 'BREACH_SIGHTED' then sightedCount = sightedCount + 1 end
      end
    end,
    -- The coordinator's own BREACH_DOWN reports are not the probe's commands.
    DatumCommandResult = function(r) if r.action ~= 'BREACH_DOWN' then lastResult = r end end,
    DatumMissionSet = function(e) missionSet = e.missionId end,
    DatumM1Report = function(r) report = r end,
    DatumBreachReport = function(r) rescue = r end,
    DatumRestored = function(e) if e.checkpoint then restored = e end end,
  },
}
