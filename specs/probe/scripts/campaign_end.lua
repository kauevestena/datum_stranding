-- C5.9 campaign's end probe (tools/omw_probe.sh --campaign-end --load SAVE,
-- specs/divide.md#delivery): the campaign carried on from a save to its end,
-- on the real clock, as the account and the end pause the game. What the
-- save holds decides the part:
--   - divide: the basement after the breach's debrief, the ninth visit, as
--     the --campaign --load run leaves it. The stairs start the divide from
--     B101 at its spawn at 07:30, on the campaign's level (Easy), with the
--     record at mission 10 (DV01). D01 and D02 are measured and Kauê comes;
--     the facão breaks his shield, rounds bring him down, and E by him
--     kneels. His pages are read, with Dalva's (C6.5) if the save's journal
--     has her entry, and the flash drive's before the last; then the last frame, the credits,
--     skipped, and the title screen. The campaign ends (Campaign.finish) and
--     the game saves it (the ENDED checkpoint).
--   - title: that ENDED save. Its load goes to the title screen alone: no
--     account, no last frame, no credits; Return does not close it.
-- It runs beside the campaign probe (whose scripts the campaign's saves
-- name), which stands aside. Its lines are DATUM_CE.
local camera = require('openmw.camera')
local core = require('openmw.core')
local types = require('openmw.types')
local util = require('openmw.util')
local interfaces = require('openmw.interfaces')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local Records = require('scripts.records')

local L = core.l10n('DS')
local dv = require('domain.fixtures.divide_10')
local Sky = require('domain.sky')
local D = dv.duel
local LV = D.levels.easy
local MISSION = 'divide-10'
local HOUR = 7.5

local t = 0
local steps, current, stepStart = {}, 0, 0
local events, counts, accepted = {}, {}, {}
local lastResult, report, duel, missionSet = nil, nil, nil, nil
local stagesSeen, accountSeen = {}, false
local fails = {}
local part = nil
-- Until the kneel, a window over the game (the breach's debrief, reopened by
-- the load, as the campaign probe finds it) is closed as a player would.
local closeWindows, windowAt = true, nil

local function log(fmt, ...) print(('DATUM_CE ' .. fmt):format(...)) end
local function check(label, ok, detail)
  log('check %s ok=%s %s', label, tostring(ok == true), detail or '')
  if ok ~= true then fails[#fails + 1] = label end
end
local function point(id)
  for _, p in ipairs(dv.points) do if p.id == id then return p.markM end end
end
local B = dv.base.markM
local SPAWN_CELL = { ENU.cellOf(V.toEngine(dv.spawnM, dv)) }
local function ask(label) report = nil core.sendGlobalEvent('DatumM1Ask', { label = label }) end
local function askDuel(label) duel = nil core.sendGlobalEvent('DatumDivideAsk', { label = label }) end
local function go(at, towards) core.sendGlobalEvent('DatumM1Teleport', { at = at, towards = towards }) end
local function act() lastResult = nil core.sendGlobalEvent('DatumSurveyAction', {}) end
local function use(what) core.sendGlobalEvent('DatumBasementUse', { what = what }) end
local function shoot() core.sendGlobalEvent('DatumDivideShoot', {}) end
local function strike() core.sendGlobalEvent('DatumDivideStrike', {}) end
local function place(at) core.sendGlobalEvent('DatumDividePlace', { at = at }) end
local function shot(name) print('DATUM_SHOT ce-' .. name) end
local function dist(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) end
local function near(a, b, tol) return a ~= nil and b ~= nil and dist(a, b) <= tol end
local function camp() return (report or {}).campaign or {} end
local function account() return interfaces.DatumTalk.view() end
local function ending() return interfaces.DatumEnding.view() end
local function mode() return interfaces.UI.getMode() end
local function kaueAt() return duel and duel.kaue and duel.kaue.at end
local function inBasement(r) return r.interior == true and tostring(r.cellId):lower() == 'ds_basement' end
-- A point `m` metres from Kauê towards `towards`.
local function offKaue(m, towards)
  local K = kaueAt()
  local dx, dy = towards[1] - K[1], towards[2] - K[2]
  local len = math.sqrt(dx * dx + dy * dy)
  return { K[1] + dx / len * m, K[2] + dy / len * m, K[3] }
end

local function add(dur, start, finish, until_)
  steps[#steps + 1] = { dur = dur, start = start, finish = finish, until_ = until_ }
end
-- A step that asks for the duel's state every half second until cond holds.
local function waitDuel(dur, label, cond, finish)
  local asked = -1
  add(dur, function() askDuel(label) asked = t end, finish, function()
    if duel and cond(duel) then return true end
    if t - asked > 0.5 then askDuel(label) asked = t end
    return false
  end)
end
local function observeSteps(id)
  add(2.0, function() go(point(id), B) end)
  add(Sky.dwellAt(dv, id) + 2.0, function() act() end, function()
    check('observe-' .. id, accepted[id] == true, 'result=' .. tostring(lastResult and lastResult.reason))
  end, function() return accepted[id] == true and t - stepStart > Sky.dwellAt(dv, id) end)
end

-- The ENDED save: the title screen, and nothing before it.
local function titleSteps()
  add(4.0, nil, function()
    local e = ending()
    check('title-loaded', e.stage == 'title' and mode() == 'MainMenu' and not stagesSeen.frame
      and not stagesSeen.credits and not accountSeen,
      ('stage=%s mode=%s frame=%s credits=%s account=%s'):format(tostring(e.stage), tostring(mode()),
        tostring(stagesSeen.frame == true), tostring(stagesSeen.credits == true), tostring(accountSeen)))
    shot('title-loaded')
    interfaces.UI.removeMode('MainMenu')
  end, function() return mode() == 'MainMenu' and t - stepStart > 2.0 end)
  add(2.0, nil, function() check('title-return', mode() == 'MainMenu', 'mode=' .. tostring(mode())) end,
    function() return mode() == 'MainMenu' and t - stepStart > 1.0 end)
end

-- Whether the save's journal has Dalva's entry: the Surveyor spoke to her.
local function hasDalva()
  for _, id in ipairs(interfaces.DatumJournal.view().entries) do if id == 'lore.DALVA' then return true end end
  return false
end
local RAID_PAGE
for _, m in ipairs(require('domain.campaign').MISSIONS) do if m.id == MISSION then RAID_PAGE = m.raidPage end end
local dalvaAt = nil      -- the page of the account that names her

-- The ninth visit: the divide, from the stairs to the title screen.
local function divideSteps()
  check('loaded', inBasement(report) and camp().stage == 'BASEMENT' and camp().visits == 9
    and camp().next == MISSION, ('stage=%s visits=%s next=%s'):format(tostring(camp().stage),
    tostring(camp().visits), tostring(camp().next)))
  -- OJ09: what the open job left is in the basement still, two visits later
  -- and after a load; nothing for who left the job aside.
  -- C7.14: the longest list of the campaign, folded and scrolled.
  local latest
  for _, id in ipairs(interfaces.DatumJournal.view().entries) do latest = latest or id:match('^lore%..*') end
  add(1.0, nil, function() Records.folds(latest, 'theory.CANOPY', 'ce-journal') end)
  add(90.0, nil, function()
    check('journal-folds', Records.done and #Records.fails == 0, table.concat(Records.fails, ' '))
  end, function() return Records.done end)
  local kept = report.lastjob and report.lastjob.kept
  check('keepsake', (kept ~= nil) == (camp().extraRounds > 0) and (not kept or kept.name == L('basement.keepsake')
    and tostring(kept.cellId):lower() == 'ds_basement'), ('name=%s extra=%s'):format(tostring(kept and kept.name), tostring(camp().extraRounds)))
  if kept then
    local u, at = require('scripts.datum.enu').UNITS_PER_METRE, require('scripts.datum.basement_layout').keepsake
    add(1.0, function()
      camera.setMode(camera.MODE.Static)
      camera.setStaticPosition(util.vector3(at[1] - 2.2, at[2] + 2.4, at[3] + 1.9) * u)
      camera.setYaw(math.atan2(2.2, -2.4))
      camera.setPitch(math.atan2(0.9, 3.26))
    end, function() shot('keepsake') end)
    add(1.0, nil, function() camera.setMode(camera.MODE.ThirdPerson) end)
  end
  -- DV01: the stairs up to the divide.
  add(6.0, function() use('stairs') end, nil, function() return missionSet == MISSION and t - stepStart > 3.0 end)
  add(1.5, function() ask('start') askDuel('start') end, function()
    local r, c = report or {}, camp()
    check('mission', r.missionId == MISSION and missionSet == MISSION and r.baseId == dv.base.id
      and c.stage == 'MISSION' and c.missionIndex == 10 and c.delivered == 9,
      ('mission=%s stage=%s index=%s'):format(tostring(r.missionId), tostring(c.stage), tostring(c.missionIndex)))
    -- OJ10: two more with the open job closed before it (the --campaign
    -- run's save), none for a save from who left it aside.
    check('rounds', r.rounds == dv.encounter.pistol.rounds + c.extraRounds, ('rounds=%s extra=%s'):format(tostring(r.rounds), tostring(c.extraRounds)))
    check('spawn', r.here and near(r.here, dv.spawnM, 3.0) and r.cellX == SPAWN_CELL[1] and r.cellY == SPAWN_CELL[2],
      ('cell=%s,%s'):format(tostring(r.cellX), tostring(r.cellY)))
    check('hour', r.hour and math.abs(r.hour - HOUR) < 0.05, ('hour=%.2f'):format(r.hour or -1))
    check('level', r.level == 'easy' and r.ants == 0, ('level=%s ants=%s'):format(tostring(r.level), tostring(r.ants)))
    shot('divide')
  end)
  add(2.0, function() go(B, point('D01')) end)
  add(2.0, function() act() end, function() check('install', events.BASE_DEPLOYED ~= nil) end)
  add(dv.base.setupSeconds + 1.0, nil, function() check('active', events.BASE_ACTIVE ~= nil) end,
    function() return events.BASE_ACTIVE ~= nil end)
  observeSteps('D01')
  observeSteps('D02')
  -- C5.10: the spoof; standing still opens the check; Space on the true
  -- peak locks the filter; the jam's lesson (its JAMMING panel closed), and
  -- a few seconds later Kauê.
  add(20.0, nil, function() check('check-open', events.CHECK_OPENED ~= nil and events.KAUE_CAME == nil) end,
    function() return events.CHECK_OPENED ~= nil end)
  add(15.0, nil, function() check('filter-locked', events.FILTER_LOCKED ~= nil and events.JAM_STARTED ~= nil) end,
    function() return events.FILTER_LOCKED ~= nil end)
  waitDuel(12.0, 'came', function(d) return events.KAUE_CAME ~= nil and d.kaue ~= nil and d.kaue.at ~= nil end, function()
    local k = duel and duel.kaue or {}
    check('came', events.KAUE_CAME ~= nil and k.record == 'ds_kaue', 'record=' .. tostring(k.record))
  end)
  -- He is put 5 m off; the facão breaks his shield on Easy's count.
  add(1.5, function()
    local P = duel.player
    place({ P[1] + 5, P[2], P[3] })
  end)
  for _ = 1, LV.shieldStrikes do add(0.6, function() strike() end) end
  waitDuel(3.0, 'broken', function(d) return d.kaue and d.kaue.record == 'ds_kaue_bare' end, function()
    check('broken', events.SHIELD_BROKEN ~= nil and duel.duel.broken and counts.SHIELD_STRUCK == LV.shieldStrikes,
      ('strikes=%s struck=%s'):format(tostring(duel.duel.strikes), tostring(counts.SHIELD_STRUCK)))
  end)
  -- Rounds until he falls.
  local asked = -1
  add(8.0, function() shoot() asked = t end, function()
    check('down', events.KAUE_DOWN ~= nil and duel and duel.duel.down and duel.kaue.lying,
      ('down=%s wounds=%s'):format(tostring(duel and duel.duel.down), tostring(duel and duel.duel.wounds)))
  end, function()
    if duel and duel.duel and duel.duel.down and duel.kaue and duel.kaue.lying then return true end
    if t - asked > 0.8 then shoot() askDuel('down') asked = t end
    return false
  end)
  add(1.5, function() closeWindows = false go(offKaue(1.2, duel.player), kaueAt()) end)
  add(2.0, function() act() end, function()
    check('kneel', lastResult and lastResult.action == 'KNEEL' and lastResult.ok == true,
      'result=' .. tostring(lastResult and lastResult.reason))
  end, function() return lastResult ~= nil end)
  -- DV09 in the campaign: his pages, with Dalva's after the one on the raid
  -- if the Surveyor spoke to her (C6.5, DV14) and the one on the flash drive
  -- before the last (C6.4), his death, the end.
  local met = hasDalva() and 1 or 0
  local PAGES = D.accountPages + 1 + met
  for k = 1, PAGES do
    add(5.0, nil, function()
      local a = account()
      check('page-' .. k, a.open and a.at == k and a.ready, ('at=%s ready=%s'):format(tostring(a.at), tostring(a.ready)))
      if a.key and a.key:find('account.outsider', 1, true) then dalvaAt = k end
      if k == PAGES then
        check('dalva-page', met == 1 and dalvaAt == RAID_PAGE + 1 or met == 0 and dalvaAt == nil,
          ('met=%d at=%s'):format(met, tostring(dalvaAt)))
      end
      if k == PAGES - 1 then
        local drive = camp().drive
        check('drive-page', drive ~= nil and a.pages == PAGES and a.key == 'story.divide.account.drive.' .. drive
          and a.text == L(a.key, { gender = 'masc' }), ('drive=%s key=%s'):format(tostring(drive), tostring(a.key)))
        shot('drive-page')
      elseif k ~= dalvaAt then
        interfaces.DatumTalk.next()
      end
    end, function() return account().ready end)
    -- The capture first; the page is turned in the next step.
    if k == PAGES - 1 then add(1.0, nil, function() interfaces.DatumTalk.next() end) end
    if met == 1 and k == RAID_PAGE + 1 then
      add(1.0, function() shot('dalva-page') end, function() interfaces.DatumTalk.next() end)
    end
  end
  add(4.0, nil, function()
    check('finale', events.KAUE_DIED ~= nil and events.FINALE ~= nil and not account().open,
      ('died=%s finale=%s'):format(tostring(events.KAUE_DIED ~= nil), tostring(events.FINALE ~= nil)))
  end, function() return events.FINALE ~= nil end)
  add(4.0, nil, function()
    local e = ending()
    check('end-frame', e.stage == 'frame' and e.line == L('story.divide.end', { gender = 'masc' }),
      'stage=' .. tostring(e.stage))
    shot('end')
  end, function() return ending().stage == 'frame' and t - stepStart > 2.0 end)
  add(14.0, nil, nil, function() return ending().stage == 'credits' end)
  add(1.0, nil, function() check('credits-skip', interfaces.DatumEnding.skip() == true) end)
  add(3.0, nil, function()
    check('title', ending().stage == 'title' and mode() == 'MainMenu', 'mode=' .. tostring(mode()))
    shot('title')
  end, function() return mode() == 'MainMenu' and t - stepStart > 1.5 end)
  -- Time for the ENDED save to be written before the probe quits.
  add(4.0)
end

local function build()
  -- What the save holds: the title screen at once, or the basement.
  add(8.0, function() ask('loaded') end, function()
    if ending().stage == 'title' then
      part = 'title'
      titleSteps()
    elseif report then
      part = 'divide'
      divideSteps()
    else
      check('loaded', false, 'nothing reported')
    end
  end, function() return ending().stage == 'title' or report ~= nil end)
end

local built = false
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
  if playCheck() or Records.frame() then return end
  local P = interfaces.DatumProtagonist
  local v = P and P.view()
  if v and v.open then P.choose('masc') end
  if mode() == 'Journal' then interfaces.UI.removeMode('Journal') end
  if part == 'divide' and closeWindows and mode() == 'Interface' then
    windowAt = windowAt or core.getRealTime()
    if core.getRealTime() - windowAt > 1.5 then interfaces.UI.removeMode('Interface') windowAt = nil end
  else
    windowAt = nil
  end
  local e = interfaces.DatumEnding and ending()
  if e and e.stage then stagesSeen[e.stage] = true end
  if interfaces.DatumTalk and account().open then accountSeen = true end
end

local last = nil
local function onFrameSteps()
  local now = core.getRealTime()
  local dt = last and now - last or 0
  last = now
  if dt <= 0 then return end
  t = t + dt
  if not built then
    if t < 3.0 then return end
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
      log('done ok=%s part=%s fails=%s', tostring(#fails == 0), tostring(part), table.concat(fails, ','))
      print('DATUM_VIEWS done')
      core.quit()
    end
  end
end

return {
  -- Its presence tells the campaign probe to stand aside.
  interfaceName = 'DatumCampaignEnd',
  interface = {},
  engineHandlers = { onFrame = function() onFrame() onFrameSteps() end },
  eventHandlers = {
    DatumMissionEvents = function(e)
      for _, ev in ipairs(e.events) do
        events[ev.type] = ev
        counts[ev.type] = (counts[ev.type] or 0) + 1
        if ev.type == 'OBSERVATION_ACCEPTED' then accepted[ev.pointId] = true end
      end
    end,
    DatumCommandResult = function(r) if r.action ~= 'KAUE_HIT' then lastResult = r end end,
    DatumMissionSet = function(e) missionSet = e.missionId end,
    DatumM1Report = function(r) report = r end,
    DatumDivideReport = function(r) duel = r end,
  },
}
