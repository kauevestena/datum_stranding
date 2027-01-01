-- C1.5 campaign probe (tools/omw_probe.sh --campaign, specs/basement.md): a
-- new game as the game starts it. The run checks:
--   - it starts in mission 1, at its spawn and hour, with the campaign record
--     at mission 1 (BA01);
--   - the hatch is shut before the report (BA02);
--   - mission 1 is surveyed on Easy and its report filed;
--   - the hatch then delivers once and takes the Surveyor down;
--   - the journal opens at What we know, with the seven entries, the sample
--     report and the six panels (BA03);
--   - the register shows the next commission (BA04);
--   - a save is made in the basement.
-- With --load, that save is loaded (BA06):
--   - still in the basement, after the delivery;
--   - the hatch delivers nothing more;
--   - the stairs start Relay Valley at its spawn with the same surveyor and
--     level, its own briefing and the lore still in the journal (BA05);
--   - (C2.3b) Relay Valley is surveyed on Easy and its report filed; closing
--     its debrief takes the Surveyor home to the basement, the second visit;
--   - the register opens the quarry's choice of base mark with both marks
--     compared (QU02); closed without a choice, the stairs refuse;
--   - B32 is chosen, and the stairs start the old quarry from it at its
--     spawn, at 13:00 (QU01);
--   - (C2.5) the quarry is surveyed on Easy from B32 and its report filed,
--     with the unchosen B31 in it; closing its debrief takes the Surveyor
--     home, the third visit with three missions delivered;
--   - (C2.7b) the register opens the reed flats' choice with its three marks
--     compared (RF02); B43 is chosen, and the stairs start the flats from it
--     at its spawn, at 10:30 (RF01); they are surveyed on Easy from B43 and
--     the report filed with the unchosen B42 in it (RF06); closing its
--     debrief takes the Surveyor home, the fourth visit with four missions
--     delivered;
--   - (C3.4) the register hands over the silent watchpost, with its one mark
--     and nothing to choose, and the stairs start it from B51 at its spawn
--     at 16:30 (WP01); it is surveyed on Easy, its five bodies found, the
--     drive played on the terminal to its end and the report filed with the
--     Surveyor's own last line; closing its debrief takes the Surveyor home,
--     the fifth visit, with “The flash drive” in the journal (WP07);
--   - (C4.3b) the register opens the far orchard's choice with its two
--     marks compared (OR02); B62 is chosen, and the stairs start the orchard
--     from it at its spawn, at 09:00 (OR01); it is surveyed on Easy from B62,
--     the three truth sites seen, and the report filed with the unchosen B61
--     in it; closing its debrief takes the Surveyor home, the sixth visit,
--     with “The outsiders” in the journal (OR09); in English the Surveyor
--     speaks to Dalva there, whose entry the journal gains, in Portuguese
--     not (C6.5, OR11, OR12);
--   - (C4.5b) the register opens the monitor station's choice with its two
--     marks compared (MS02); B72 is chosen, and the stairs start the station
--     from it at its spawn, at 14:00 (MS01); it is surveyed on Easy from the
--     pillar, the three records seen, and the report filed with the unchosen
--     B71 in it; closing its debrief takes the Surveyor home, the seventh
--     visit, with “The station's records” in the journal (MS09);
--   - (C7.7) the register shows two commissions, the old boundary and the open
--     job; the job is picked, surveyed on Easy and reported, and the Surveyor
--     is home on the same visit: its line struck through, the tripod in the
--     basement, the entry, and two bullets more in missions 8 and 9;
--   - (C4.7b) the register opens the old boundary's choice with its two marks
--     compared (BD02); B82 is chosen, and the stairs start the boundary from
--     it at its spawn, at 12:00 (BD01); it is surveyed on Easy from the
--     boundary stone, the three contradictions seen, and the report filed
--     with the unchosen B81 in it; closing its debrief takes the Surveyor
--     home, the eighth visit, with “The old lines” in the journal (BD09);
--   - (C5.4b) the stairs start the breach from its one mark, B91, at its
--     spawn, at 22:00 (BR01); on Easy the strip is measured, the fence falls,
--     the beacon is lit once it is charged (its clock put forward), the
--     soldiers come, the attack ends, the gap's two posts are measured and
--     the report filed; closing its debrief takes the Surveyor
--     home, the ninth visit, with “The breach” in the journal (BR09);
--   - (C5.9) the register hands over the divide (DV01), and a save is made
--     in the basement for the --campaign-end run.
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local interfaces = require('openmw.interfaces')
local Sky = require('domain.sky')
local home = require('domain.fixtures.tutorial_01')
local relay = require('domain.fixtures.relay_01')
local quarry = require('domain.fixtures.quarry_03')
local flats = require('domain.fixtures.flats_04')
local watchpost = require('domain.fixtures.watchpost_05')
local Sp = require('domain.spoof')
local orchard = require('domain.fixtures.orchard_06')
local station = require('domain.fixtures.station_07')
local boundary = require('domain.fixtures.boundary_08')
local breach = require('domain.fixtures.breach_09')
local sawmill = require('domain.fixtures.sawmill_11')
local Campaign = require('domain.campaign')
local Records = require('scripts.records')

local t = 0
local steps, current, stepStart = {}, 0, 0
local loadedRun = false
local events = {}
local truths = {}      -- C4.3b: the truth sites seen (the orchard's, the station's, the boundary's), by id
local accepted = {}
local lastResult = nil
local report = nil
local fails = {}
local panels = {}
local LORE = Campaign.LORE['tutorial-01']

local function log(fmt, ...) print(('DATUM_CP ' .. fmt):format(...)) end
local function check(label, ok, detail)
  log('check %s ok=%s %s', label, tostring(ok == true), detail or '')
  if ok ~= true then fails[#fails + 1] = label end
end
local function point(id, def)
  for _, p in ipairs((def or home).points) do if p.id == id then return p.markM end end
end
local function ask(label) report = nil core.sendGlobalEvent('DatumM1Ask', { label = label }) end
local function go(at, towards) core.sendGlobalEvent('DatumM1Teleport', { at = at, towards = towards }) end
local function act() lastResult = nil core.sendGlobalEvent('DatumSurveyAction', {}) end
local function use(what) core.sendGlobalEvent('DatumBasementUse', { what = what }) end
local function shot(name) print('DATUM_SHOT cp-' .. name) end
local function near(a, b, tol) return a and math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) <= tol end
local guarded = false   -- the attack's: the Surveyor's health is refilled every frame
local function add(dur, start, finish, until_)
  steps[#steps + 1] = { dur = dur, start = start, finish = finish, until_ = until_ }
end
local function camp() return (report or {}).campaign or {} end
-- C6.10 (TW06): the title card that the stairs to a mission show, once each.
-- The game is paused under it, so onFrame notes it (noteCard) and lets it run out.
local cards, cardFrom = {}, nil
local dwellSeen = {}   -- the progress bar's text while each mark is read
local function noteCard()
  local v = interfaces.DatumTitleCard and interfaces.DatumTitleCard.view()
  if not (v and v.open) then cardFrom = nil return false end
  if not cardFrom then
    cardFrom = core.getRealTime()
    cards[#cards + 1] = { text = v.text, mode = interfaces.UI.getMode(), count = v.count }
    shot('card-' .. #cards)
  elseif v.fading and not cards[#cards].held then
    cards[#cards].held = core.getRealTime() - cardFrom
  end
  return not v.fading
end
local function cardCheck(def)
  local L, want, c = core.l10n('DS'), Sky.card(def), cards[16 - def.sky.satellites] or {}
  check('card-' .. def.missionId, #cards == 16 - def.sky.satellites and c.count == #cards and c.mode == 'Interface'
    and c.text == L('sky.card.later', { season = L(want.seasonKey) }) .. ' / ' .. L('sky.card.count', { n = want.satellites })
    and c.held and c.held >= 2.9 and not interfaces.DatumTitleCard.view().open,
    ('cards=%d held=%.1f mode=%s text=%s'):format(#cards, c.held or -1, tostring(c.mode), tostring(c.text)))
end
local function has(list, id)
  for _, x in ipairs(list) do if x == id then return true end end
  return false
end
local function journal() return interfaces.DatumJournal.view() end
-- C2.3b: the base mark to pick when the register's window opens, with its
-- number key as a player would (nil: close it unchosen, as Esc would), and
-- what the window showed.
local protagonistAt, protagonistClicked = nil, false
local pickBase, choiceSeen, choiceShot = nil, nil, false
-- C7.7: the commission to pick in the register's window, by a click on its
-- line (nil: close it unpicked), and what the window showed.
local pickCommission, commissionsSeen, commissionShots = nil, nil, 0
local videoClosed = false   -- C3.4: the watchpost's video closed after its end
local videoEndAt, videoShot = nil, false
-- The journal still lists the first visit's lore, mission 1's sample report
-- and its six panels.
-- C6.4: what this run does with the flash drive, one way in each language,
-- picked by its number key; the lines that remember it, seen in the debrief.
local L = core.l10n('DS')
local DRIVE = L('choice.DRIVE.title') == 'O pen drive' and 'KEPT' or 'GIVEN'
local decideDrive, driveSeen, driveShot, decidedShot = false, nil, false, false
local debriefs = {}   -- by title key: the keys of its lines and the room left under them
local function checkEcho(name, titleKey, key)
  local d = debriefs[titleKey] or { keys = {} }
  check(name, d.keys[#d.keys] == key .. '.' .. DRIVE and (d.room or -1) >= 0,
    ('last=%s room=%s'):format(tostring(d.keys[#d.keys]), tostring(d.room)))
end
local function keepsCampaign(entries)
  for _, id in ipairs(LORE) do if not has(entries, 'lore.' .. id) then return false end end
  for _, p in ipairs(home.teaching.panels) do if not has(entries, 'theory.' .. p.id) then return false end end
  return has(entries, 'report.sample.' .. home.teaching.sampleReport)
end
-- In the basement, which is a refuge after every mission, wherever its base stood (BA06).
local function inBasement(r)
  local state = interfaces.DatumHud.view().state
  print(('DATUM_CP basement hud=%s may save=%s'):format(tostring(state), tostring(r.maySave)))
  return r.interior == true and tostring(r.cellId):lower() == 'ds_basement' and state == 'PROTECTED' and r.maySave == true
end

-- C7.7 (OJ01, OJ09, OJ10): the open job, after mission 7: the register's two
-- commissions, one of them picked; its survey on Easy; home to the same visit
-- with the keepsake, the line struck through, and the next mission as it was.
local function openJobSteps()
  local line = L('mission.sawmill.name') .. ' · ' .. L('register.side')
  local function window(label, name, struck)
    add(6.0, function() pickBase, choiceSeen, commissionsSeen = nil, nil, nil use('register') end, function()
      local v = commissionsSeen or {}
      local rows = v.rows or {}
      check(label, v.open == true and #rows == 2 and table.concat(v.ids or {}, ',') == 'boundary-08,sawmill-11'
        and rows[1] == L('mission.boundary.name') and rows[2] == name and v.struck == struck and v.chosen == 'boundary-08',
        ('rows=%s struck=%s chosen=%s'):format(table.concat(rows, ' | '), tostring(v.struck), tostring(v.chosen)))
    end)
  end
  window('commissions', line, false)
  add(6.0, function() pickCommission, commissionsSeen = 'sawmill-11', nil use('register') end, function() ask('open-job-picked') end)
  add(1.5, nil, function()
    local jv = journal()
    check('open-job-picked', camp().stage == 'BASEMENT' and jv.selected == 'commission' and has(jv.entries, 'lore.UNCLES_JOB')
      and has(jv.entries, 'lore.RHINOCEROS'), 'selected=' .. tostring(jv.selected))
  end)
  add(6.0, function() use('stairs') end, function() ask('open-job') end)
  add(1.5, nil, function()
    local r, c = report or {}, camp()
    check('open-job', r.missionId == sawmill.missionId and r.baseId == 'B111' and r.interior == false and near(r.here, sawmill.spawnM, 3.0)
      and r.hour and math.abs(r.hour - 17.0) < 0.1 and c.stage == 'MISSION' and c.missionIndex == 7 and r.rounds == 4 and r.ants == 1,
      ('mission=%s base=%s index=%s rounds=%s creatures=%s'):format(tostring(r.missionId), tostring(r.baseId), tostring(c.missionIndex),
        tostring(r.rounds), tostring(r.ants)))
    events, accepted = {}, {}
  end)
  local MB = sawmill.base.markM
  add(2.0, function() go(MB, point('V01', sawmill)) end)
  add(2.0, function() act() end)
  add(sawmill.base.setupSeconds + 2.0, nil, function() check('open-job-active', events.BASE_ACTIVE ~= nil) end)
  -- What the first reading wakes comes to V02 while the others are read: his own mark last.
  for _, id in ipairs({ 'V02', 'V03', 'V04', 'V01' }) do
    add(1.5, function() go(point(id, sawmill), MB) end)
    add(Sky.dwellAt(sawmill, id) + 2.0, function() act() end, function()
      check('observe-' .. id, accepted[id] == true, 'result=' .. tostring(lastResult and lastResult.reason))
    end, function() return accepted[id] == true end)
  end
  add(2.0, function() go(MB, point('V01', sawmill)) end)
  add(3.0, function() act() end, function() ask('open-job-report') end)
  add(1.5, nil, function()
    local r = report or {}
    check('open-job-report', r.missionId == sawmill.missionId and r.phase == 'REPORT' and r.completionPct == 100 and r.rounds == 6,
      ('phase=%s completion=%s rounds=%s'):format(tostring(r.phase), tostring(r.completionPct), tostring(r.rounds)))
  end)
  add(6.0, nil, function() ask('home-7-again') end)
  add(1.5, nil, function()
    local r, c, jv = report or {}, camp(), journal()
    local kept = r.lastjob and r.lastjob.kept
    check('extra-rounds', c.extraRounds == sawmill.lastjob.edgeRounds, 'extra=' .. tostring(c.extraRounds))
    check('home-7-again', inBasement(r) and c.stage == 'BASEMENT' and c.visits == 7 and c.delivered == 7 and c.next == 'boundary-08',
      ('cell=%s visits=%s delivered=%s next=%s'):format(tostring(r.cellId), tostring(c.visits), tostring(c.delivered), tostring(c.next)))
    check('line-closed', has(jv.entries, 'lore.LINE_CLOSED') and keepsCampaign(jv.entries), 'entries=' .. table.concat(jv.entries, ','))
    check('keepsake', kept and kept.name == L('basement.keepsake') and tostring(kept.cellId):lower() == 'ds_basement',
      ('name=%s cell=%s'):format(tostring(kept and kept.name), tostring(kept and kept.cellId)))
    local d = debriefs['report.sawmill.title'] or { keys = {} }
    check('open-job-debrief', d.keys[#d.keys] == 'report.sawmill.keepsake' and d.keys[#d.keys - 1] == 'report.sawmill.story' and (d.room or -1) >= 0,
      ('last=%s room=%s'):format(tostring(d.keys[#d.keys]), tostring(d.room)))
  end)
  -- E on it, seen from the foot of the stairs' side of the room.
  add(2.0, function() core.sendGlobalEvent('DatumProbeKeepsake', {}) end, function() shot('keepsake') end)
  add(1.0, function() core.sendGlobalEvent('DatumProbeKeepsake', { use = true }) end, function()
    check('keepsake-read', journal().selected == 'lore.LINE_CLOSED', 'selected=' .. tostring(journal().selected))
  end)
  add(1.5)
  window('commissions-closed', line:gsub(' · .*$', ''), true)
end

local function newGameSteps()
  add(1.5, function() interfaces.DatumSettings.setLevel('easy') end)
  add(1.5, function() ask('start') end, function()
    local r, c = report or {}, camp()
    check('new-game', r.missionId == home.missionId and c.stage == 'MISSION' and c.missionIndex == 1 and c.visits == 0,
      ('mission=%s stage=%s index=%s'):format(tostring(r.missionId), tostring(c.stage), tostring(c.missionIndex)))
    check('spawn', near(r.here, home.spawnM, 3.0) and r.cellX >= 18 and r.cellX <= 23 and r.interior == false,
      ('cell=%s,%s'):format(tostring(r.cellX), tostring(r.cellY)))
    check('hour', r.hour and math.abs(r.hour - 10.5) < 0.1, ('hour=%.2f'):format(r.hour or -1))
    check('first-panel', panels[1] == 'SATELLITES', 'panels=' .. table.concat(panels, ','))
    shot('spawn')
  end)
  -- BA02: shut before the report.
  local B = home.base.markM
  add(2.0, function() go({ B[1] - 4.0, B[2], B[3] }, B) end)
  add(2.0, function() use('hatch') end, function() ask('shut') end)
  add(1.5, nil, function()
    local r, c = report or {}, camp()
    check('hatch-shut', r.interior == false and c.stage == 'MISSION' and c.visits == 0,
      ('interior=%s stage=%s visits=%s'):format(tostring(r.interior), tostring(c.stage), tostring(c.visits)))
  end)
  -- Mission 1, the short way: the base on B00, the three marks, the report.
  add(2.0, function() go(B, point('E01')) end)
  add(2.0, function() act() end)
  add(home.base.setupSeconds + 2.0, nil, function() check('active', events.BASE_ACTIVE ~= nil) end)
  for _, id in ipairs({ 'E01', 'E02', 'E03' }) do
    add(2.0, function() go(point(id), B) end)
    add(Sky.dwellAt(home, id) + 2.0, function() act() end, function()
      check('observe-' .. id, accepted[id] == true, 'result=' .. tostring(lastResult and lastResult.reason))
    end)
  end
  add(2.0, function() go(B, point('E02')) end)
  add(3.0, function() act() end, function() ask('report') end)
  add(1.5, nil, function()
    local r = report or {}
    check('report', r.phase == 'REPORT' and r.completionPct == 100, 'phase=' .. tostring(r.phase))
  end)
  -- BA02, BA03: the hatch delivers and takes the Surveyor down.
  add(2.0, function() go({ B[1] - 4.0, B[2], B[3] }, B) end)
  add(4.0, function() use('hatch') end, function() ask('basement') end)
  add(1.5, nil, function()
    local r, c, jv = report or {}, camp(), journal()
    check('basement', inBasement(r) and c.stage == 'BASEMENT' and c.visits == 1 and c.delivered == 1,
      ('cell=%s stage=%s visits=%s'):format(tostring(r.cellId), tostring(c.stage), tostring(c.visits)))
    check('lore', c.lore == #LORE and jv.selected == 'lore.' .. LORE[1] and keepsCampaign(jv.entries),
      ('lore=%s selected=%s entries=%s'):format(tostring(c.lore), tostring(jv.selected), table.concat(jv.entries, ',')))
    check('theory-kept', c.theory == #home.teaching.panels, 'theory=' .. tostring(c.theory))
    shot('basement')
  end)
  -- BA04: the register shows the next commission.
  add(2.0, function() use('register') end, function()
    local jv = journal()
    check('commission', jv.selected == 'commission' and has(jv.entries, 'commission'), 'selected=' .. tostring(jv.selected))
  end)
  add(1.0, function() shot('commission') end)
  -- A save in the basement, for the --load run.
  add(3.0, function() types.Player.sendMenuEvent(self, 'DatumAutosave', { checkpoint = 'BASEMENT' }) end)
end

local function loadSteps()
  add(3.0, nil, function() ask('loaded') end)
  add(1.5, nil, function()
    local r, c, jv = report or {}, camp(), journal()
    check('loaded', inBasement(r) and c.stage == 'BASEMENT' and c.visits == 1 and r.missionId == home.missionId
      and r.phase == 'REPORT' and keepsCampaign(jv.entries),
      ('cell=%s stage=%s visits=%s mission=%s'):format(tostring(r.cellId), tostring(c.stage), tostring(c.visits),
        tostring(r.missionId)))
  end)
  -- No second delivery.
  add(2.0, function() use('hatch') end, function() ask('again') end)
  add(1.5, nil, function()
    local r, c = report or {}, camp()
    check('delivered-once', inBasement(r) and c.visits == 1 and c.delivered == 1, 'visits=' .. tostring(c.visits))
  end)
  -- BA05: up the stairs to Relay Valley.
  local before = nil
  add(1.0, function() ask('before') end, function() before = report or {} end)
  add(5.0, function() use('stairs') end, function() cardCheck(relay) ask('relay') end)
  add(1.5, nil, function()
    local r, c, jv = report or {}, camp(), journal()
    check('relay', r.missionId == relay.missionId and r.interior == false and r.cellX and r.cellX >= -2 and r.cellX <= 3
      and near(r.here, relay.spawnM, 3.0) and r.phase == 'APPROACH',
      ('mission=%s cell=%s,%s phase=%s'):format(tostring(r.missionId), tostring(r.cellX), tostring(r.cellY), tostring(r.phase)))
    check('relay-setting', r.hour and math.abs(r.hour - 17.5) < 0.1 and r.level == before.level
      and r.protagonist == before.protagonist,
      ('hour=%.2f level=%s protagonist=%s'):format(r.hour or -1, tostring(r.level), tostring(r.protagonist)))
    check('relay-campaign', c.stage == 'MISSION' and c.missionIndex == 2, ('stage=%s index=%s'):format(tostring(c.stage),
      tostring(c.missionIndex)))
    check('relay-journal', jv.entries[1] == 'briefing' and keepsCampaign(jv.entries) and not has(jv.entries, 'commission'),
      'entries=' .. table.concat(jv.entries, ','))
    shot('relay')
    events, accepted = {}, {}
  end)
  -- C2.3b: Relay Valley, the short way (no creatures on Easy).
  local RB = relay.base.markM
  add(2.0, function() go(RB, point('P01', relay)) end)
  add(2.0, function() act() end)
  add(relay.base.setupSeconds + 2.0, nil, function() check('relay-active', events.BASE_ACTIVE ~= nil) end)
  for _, p in ipairs(relay.points) do
    add(2.0, function() go(p.markM, RB) end)
    -- C6.10 (TW02): the reading's own time on the bar, 2 s in the open and
    -- 2.5 s under the trees, whose dwell is still running after 2 s.
    add(2.2, function() act() end, function()
      local open = Sky.dwellAt(relay, p.id) <= 2
      check('time-' .. p.id, open == (accepted[p.id] == true), 'accepted=' .. tostring(accepted[p.id]))
    end)
    add(2.5, nil, function()
      local want = Sky.dwellAt(relay, p.id) == 2 and '2' or '2[.,]5'
      check('bar-' .. p.id, (dwellSeen[p.id] or ''):find('/ ' .. want .. ' s$') ~= nil, 'text=' .. tostring(dwellSeen[p.id]))
      check('observe-' .. p.id, accepted[p.id] == true, 'result=' .. tostring(lastResult and lastResult.reason))
    end)
  end
  add(2.0, function() go(RB, point('P01', relay)) end)
  add(3.0, function() act() end, function() ask('relay-report') end)
  add(1.5, nil, function()
    local r = report or {}
    check('relay-report', r.missionId == relay.missionId and r.phase == 'REPORT' and r.completionPct == 100,
      'phase=' .. tostring(r.phase))
  end)
  -- The debrief opens by itself and is closed (onFrame): home, the second visit.
  add(6.0, nil, function() ask('home') end)
  add(1.5, nil, function()
    local r, c, jv = report or {}, camp(), journal()
    check('home', inBasement(r) and c.stage == 'BASEMENT' and c.visits == 2 and c.delivered == 2,
      ('cell=%s stage=%s visits=%s delivered=%s'):format(tostring(r.cellId), tostring(c.stage), tostring(c.visits),
        tostring(c.delivered)))
    check('home-journal', jv.selected == 'lore.SKY_14' and keepsCampaign(jv.entries), 'selected=' .. tostring(jv.selected))
    shot('home')
  end)
  -- QU02: the register's window compares the two marks; closed unchosen, the
  -- stairs refuse.
  add(3.0, function() pickBase = nil choiceSeen = nil use('register') end, function()
    local v = choiceSeen or {}
    local rows = v.rows or {}
    check('choice-window', v.open == true and #rows == 2 and table.concat(v.ids or {}, ',') == 'B31,B32'
      and rows[1]:find('B31', 1, true) ~= nil and rows[1]:find('1[.,]33 mm') ~= nil
      and rows[2]:find('B32', 1, true) ~= nil and rows[2]:find('0[.,]99 mm') ~= nil,
      'rows=' .. table.concat(rows, ' | '))
  end)
  add(3.0, function() use('stairs') end, function() ask('unchosen') end)
  add(1.5, nil, function()
    local r, c = report or {}, camp()
    check('stairs-wait', inBasement(r) and c.stage == 'BASEMENT' and c.bases['quarry-03'] == nil,
      ('stage=%s base=%s'):format(tostring(c.stage), tostring(c.bases and c.bases['quarry-03'])))
  end)
  add(3.0, function() pickBase = 'B32' use('register') end, function() ask('chosen') end)
  add(1.5, nil, function()
    local c = camp()
    check('choice-made', c.bases['quarry-03'] == 'B32' and c.stage == 'BASEMENT',
      'base=' .. tostring(c.bases and c.bases['quarry-03']))
  end)
  -- QU01: up the stairs to the quarry, from B32.
  add(6.0, function() use('stairs') end, function() cardCheck(quarry) ask('quarry') end)
  add(1.5, nil, function()
    local r, c = report or {}, camp()
    check('quarry', r.missionId == quarry.missionId and r.baseId == 'B32' and r.interior == false
      and r.cellX and r.cellX >= 30 and r.cellX <= 35 and near(r.here, quarry.spawnM, 3.0) and r.phase == 'APPROACH',
      ('mission=%s base=%s cell=%s,%s phase=%s'):format(tostring(r.missionId), tostring(r.baseId), tostring(r.cellX),
        tostring(r.cellY), tostring(r.phase)))
    check('quarry-setting', r.hour and math.abs(r.hour - 13.0) < 0.1 and c.stage == 'MISSION' and c.missionIndex == 3,
      ('hour=%.2f stage=%s index=%s'):format(r.hour or -1, tostring(c.stage), tostring(c.missionIndex)))
    shot('quarry')
    events, accepted = {}, {}
  end)
  -- C2.5: the quarry from B32, the short way (no creatures on Easy).
  local QB = quarry.baseCandidates[2].markM
  add(2.0, function() go(QB, point('Q01', quarry)) end)
  add(2.0, function() act() end)
  add(quarry.base.setupSeconds + 2.0, nil, function() check('quarry-active', events.BASE_ACTIVE ~= nil) end)
  for _, p in ipairs(quarry.points) do
    add(2.0, function() go(p.markM, QB) end)
    add(Sky.dwellAt(quarry, p.id) + 2.0, function() act() end, function()
      check('observe-' .. p.id, accepted[p.id] == true, 'result=' .. tostring(lastResult and lastResult.reason))
    end)
  end
  add(2.0, function() go(QB, point('Q01', quarry)) end)
  add(3.0, function() act() end, function() ask('quarry-report') end)
  add(1.5, nil, function()
    local r = report or {}
    check('quarry-report', r.missionId == quarry.missionId and r.phase == 'REPORT' and r.completionPct == 100
      and r.planningStatus == 'unchosen' and r.planningBase == 'B31' and r.goodCount == 4,
      ('phase=%s planning=%s/%s good=%s'):format(tostring(r.phase), tostring(r.planningStatus),
        tostring(r.planningBase), tostring(r.goodCount)))
  end)
  -- Home again once the debrief is closed: the third visit, and no commission.
  add(6.0, nil, function() ask('home-3') end)
  add(1.5, nil, function()
    local r, c, jv = report or {}, camp(), journal()
    check('home-3', inBasement(r) and c.stage == 'BASEMENT' and c.visits == 3 and c.delivered == 3
      and c.bases['quarry-03'] == 'B32',
      ('cell=%s stage=%s visits=%s delivered=%s'):format(tostring(r.cellId), tostring(c.stage), tostring(c.visits),
        tostring(c.delivered)))
    -- C7.7 (OJ11): it opens at what people say of the Rhinoceros Bug.
    check('home-3-journal', jv.selected == 'lore.RHINOCEROS' and has(jv.entries, 'lore.SKY_13') and keepsCampaign(jv.entries),
      'selected=' .. tostring(jv.selected))
    shot('home-3')
  end)
  -- RF02: the register's window compares the flats' three marks.
  add(3.0, function() pickBase = nil choiceSeen = nil use('register') end, function()
    local v = choiceSeen or {}
    local rows = v.rows or {}
    check('flats-choice-window', v.open == true and #rows == 3 and table.concat(v.ids or {}, ',') == 'B41,B42,B43'
      and rows[1]:find('B41', 1, true) ~= nil and rows[1]:find('1[.,]46 mm') ~= nil
      and rows[2]:find('B42', 1, true) ~= nil and rows[2]:find('1[.,]32 mm') ~= nil
      and rows[3]:find('B43', 1, true) ~= nil and rows[3]:find('1[.,]18 mm') ~= nil,
      'rows=' .. table.concat(rows, ' | '))
  end)
  add(3.0, function() pickBase = 'B43' use('register') end, function() ask('flats-chosen') end)
  add(1.5, nil, function()
    local c = camp()
    check('flats-choice-made', c.bases['flats-04'] == 'B43' and c.stage == 'BASEMENT',
      'base=' .. tostring(c.bases and c.bases['flats-04']))
  end)
  -- RF01: up the stairs to the reed flats, from B43.
  add(6.0, function() use('stairs') end, function() cardCheck(flats) ask('flats') end)
  add(1.5, nil, function()
    local r, c = report or {}, camp()
    check('flats', r.missionId == flats.missionId and r.baseId == 'B43' and r.interior == false
      and r.cellX and r.cellX >= 40 and r.cellX <= 45 and near(r.here, flats.spawnM, 3.0) and r.phase == 'APPROACH',
      ('mission=%s base=%s cell=%s,%s phase=%s'):format(tostring(r.missionId), tostring(r.baseId), tostring(r.cellX),
        tostring(r.cellY), tostring(r.phase)))
    check('flats-setting', r.hour and math.abs(r.hour - 10.5) < 0.1 and c.stage == 'MISSION' and c.missionIndex == 4,
      ('hour=%.2f stage=%s index=%s'):format(r.hour or -1, tostring(c.stage), tostring(c.missionIndex)))
    shot('flats')
    events, accepted = {}, {}
  end)
  -- The flats from B43, the short way (no creatures on Easy).
  local FB = flats.baseCandidates[3].markM
  add(2.0, function() go(FB, point('M01', flats)) end)
  add(2.0, function() act() end)
  add(flats.base.setupSeconds + 2.0, nil, function() check('flats-active', events.BASE_ACTIVE ~= nil) end)
  for _, p in ipairs(flats.points) do
    add(2.0, function() go(p.markM, FB) end)
    add(Sky.dwellAt(flats, p.id) + 2.0, function() act() end, function()
      check('observe-' .. p.id, accepted[p.id] == true, 'result=' .. tostring(lastResult and lastResult.reason))
    end)
  end
  add(2.0, function() go(FB, point('M01', flats)) end)
  add(3.0, function() act() end, function() ask('flats-report') end)
  add(1.5, nil, function()
    local r = report or {}
    check('flats-report', r.missionId == flats.missionId and r.phase == 'REPORT' and r.completionPct == 100
      and r.planningStatus == 'unchosen' and r.planningBase == 'B42' and r.goodCount == 4,
      ('phase=%s planning=%s/%s good=%s'):format(tostring(r.phase), tostring(r.planningStatus),
        tostring(r.planningBase), tostring(r.goodCount)))
  end)
  -- Home again once the debrief is closed: the fourth visit.
  add(6.0, nil, function() ask('home-4') end)
  add(1.5, nil, function()
    local r, c, jv = report or {}, camp(), journal()
    check('home-4', inBasement(r) and c.stage == 'BASEMENT' and c.visits == 4 and c.delivered == 4
      and c.bases['quarry-03'] == 'B32' and c.bases['flats-04'] == 'B43',
      ('cell=%s stage=%s visits=%s delivered=%s'):format(tostring(r.cellId), tostring(c.stage), tostring(c.visits),
        tostring(c.delivered)))
    check('home-4-journal', jv.selected == 'lore.SKY_12' and keepsCampaign(jv.entries),
      'selected=' .. tostring(jv.selected))
    shot('home-4')
  end)
  -- C3.4, WP01: up the stairs to the watchpost, from its one mark.
  add(6.0, function() use('stairs') end, function() cardCheck(watchpost) ask('watchpost') end)
  add(1.5, nil, function()
    local r, c = report or {}, camp()
    check('watchpost', r.missionId == watchpost.missionId and r.baseId == 'B51' and r.interior == false
      and r.cellX and r.cellX >= 50 and r.cellX <= 55 and near(r.here, watchpost.spawnM, 3.0) and r.phase == 'APPROACH',
      ('mission=%s base=%s cell=%s,%s phase=%s'):format(tostring(r.missionId), tostring(r.baseId), tostring(r.cellX),
        tostring(r.cellY), tostring(r.phase)))
    check('watchpost-setting', r.hour and math.abs(r.hour - 16.5) < 0.1 and c.stage == 'MISSION' and c.missionIndex == 5,
      ('hour=%.2f stage=%s index=%s'):format(r.hour or -1, tostring(c.stage), tostring(c.missionIndex)))
    shot('watchpost')
    events, accepted = {}, {}
  end)
  -- The watchpost the short way (no creatures on Easy): the fence, the five
  -- bodies, the video played to its end (onFrame closes it), the report.
  local WB = watchpost.base.markM
  add(2.0, function() go(WB, point('W01', watchpost)) end)
  add(2.0, function() act() end)
  add(watchpost.base.setupSeconds + 2.0, nil, function() check('watchpost-active', events.BASE_ACTIVE ~= nil) end)
  for _, p in ipairs(watchpost.points) do
    -- C5.10: the planted spoofer's reach takes in W04: stand on it until
    -- the solution check opens (its SPOOFING panel closed); its window is
    -- played in onFrame (playCheck), the game paused under it.
    if Sp.withinReach(watchpost, p.markM) then
      add(2.0, function() go(p.markM, WB) end)
      add(20.0, nil, function() check('watchpost-check', events.CHECK_OPENED == true) end,
        function() return events.CHECK_OPENED == true end)
      add(4.0, nil, function() check('watchpost-filter', events.FILTER_LOCKED == true) end,
        function() return events.FILTER_LOCKED == true end)
    end
    add(2.0, function() go(p.markM, WB) end)
    add(Sky.dwellAt(watchpost, p.id) + 2.0, function() act() end, function()
      check('observe-' .. p.id, accepted[p.id] == true, 'result=' .. tostring(lastResult and lastResult.reason))
    end)
  end
  for _, c in ipairs(watchpost.story.crew) do
    local at = c.positionM
    add(2.0, function() go({ at[1] - 1.2, at[2] - 0.6, at[3] }, at) end)
    add(2.0, function() core.sendGlobalEvent('DatumM1Activate', { at = at }) end)
  end
  local T = watchpost.story.terminalM
  add(2.0, function() go({ T[1] - 1.0, T[2] - 0.5, T[3] }, T) end)
  add(3.0, function() core.sendGlobalEvent('DatumM1Activate', { at = T }) end, function()
    check('watchpost-video', events.VIDEO_STARTED == true and events.VIDEO_ENDED == true and videoClosed,
      ('started=%s ended=%s'):format(tostring(events.VIDEO_STARTED), tostring(events.VIDEO_ENDED)))
  end)
  add(2.0, function() go(WB, point('W01', watchpost)) end)
  add(3.0, function() act() end, function() ask('watchpost-report') end)
  add(1.5, nil, function()
    local r = report or {}
    check('watchpost-report', r.missionId == watchpost.missionId and r.phase == 'REPORT' and r.completionPct == 100,
      'phase=' .. tostring(r.phase))
  end)
  -- WP07: home again once the debrief is closed, the fifth visit, with the
  -- flash drive in the journal.
  add(6.0, nil, function() ask('home-5') end)
  add(1.5, nil, function()
    local r, c, jv = report or {}, camp(), journal()
    check('home-5', inBasement(r) and c.stage == 'BASEMENT' and c.visits == 5 and c.delivered == 5,
      ('cell=%s stage=%s visits=%s delivered=%s'):format(tostring(r.cellId), tostring(c.stage), tostring(c.visits),
        tostring(c.delivered)))
    check('home-5-lore', has(jv.entries, 'lore.FLASH_DRIVE') and keepsCampaign(jv.entries),
      'entries=' .. table.concat(jv.entries, ','))
    shot('home-5')
  end)
  -- C6.4: the stairs wait for the drive; the register asks about it before
  -- the orchard's marks, and the pick is for good.
  add(2.0, function() use('stairs') end, function() ask('drive-stairs') end)
  add(1.5, nil, function()
    local c = camp()
    check('drive-first', c.stage == 'BASEMENT' and c.missionIndex == 5 and c.drive == nil,
      ('stage=%s index=%s drive=%s'):format(tostring(c.stage), tostring(c.missionIndex), tostring(c.drive)))
  end)
  add(6.0, function() decideDrive = true use('register') end, function() ask('drive') end)
  add(1.5, nil, function()
    local v, c, jv = driveSeen or {}, camp(), journal()
    check('drive-window', v.choiceId == 'DRIVE' and table.concat(v.ids or {}, ',') == 'GIVEN,KEPT'
      and v.rows[1] == L('choice.DRIVE.GIVEN') and v.rows[2] == L('choice.DRIVE.KEPT'),
      'ids=' .. table.concat(v.ids or {}, ','))
    check('drive-decided', c.drive == DRIVE and jv.selected == 'lore.DRIVE_' .. DRIVE and has(jv.entries, 'lore.DRIVE_' .. DRIVE),
      ('drive=%s selected=%s'):format(tostring(c.drive), tostring(jv.selected)))
  end)
  -- OR02: the register's window compares the orchard's two marks.
  add(3.0, function() pickBase = nil choiceSeen = nil use('register') end, function()
    local v = choiceSeen or {}
    local rows = v.rows or {}
    check('orchard-choice-window', v.open == true and #rows == 2 and table.concat(v.ids or {}, ',') == 'B61,B62'
      and rows[1]:find('B61', 1, true) ~= nil and rows[1]:find('1[.,]22 mm') ~= nil
      and rows[2]:find('B62', 1, true) ~= nil and rows[2]:find('1[.,]18 mm') ~= nil,
      'rows=' .. table.concat(rows, ' | '))
  end)
  add(3.0, function() pickBase = 'B62' use('register') end, function() ask('orchard-chosen') end)
  add(1.5, nil, function()
    local c = camp()
    check('orchard-choice-made', c.bases['orchard-06'] == 'B62' and c.stage == 'BASEMENT',
      'base=' .. tostring(c.bases and c.bases['orchard-06']))
  end)
  -- OR01: up the stairs to the orchard, from B62.
  add(6.0, function() use('stairs') end, function() ask('orchard') end)
  add(1.5, nil, function()
    local r, c = report or {}, camp()
    check('orchard', r.missionId == orchard.missionId and r.baseId == 'B62' and r.interior == false
      and r.cellX and r.cellX >= 60 and r.cellX <= 65 and near(r.here, orchard.spawnM, 3.0) and r.phase == 'APPROACH',
      ('mission=%s base=%s cell=%s,%s phase=%s'):format(tostring(r.missionId), tostring(r.baseId), tostring(r.cellX),
        tostring(r.cellY), tostring(r.phase)))
    -- The commission's message remembers the drive, and stays the mission's.
    local told = journal().briefingKeys
    check('orchard-echo', told[1] == 'story.briefing.greeting' and told[#told] == 'story.orchard.briefing.drive.' .. DRIVE,
      'keys=' .. table.concat(told, ','))
    check('orchard-setting', r.hour and math.abs(r.hour - 9.0) < 0.1 and c.stage == 'MISSION' and c.missionIndex == 6,
      ('hour=%.2f stage=%s index=%s'):format(r.hour or -1, tostring(c.stage), tostring(c.missionIndex)))
    shot('orchard')
    events, accepted, truths = {}, {}, {}
  end)
  -- The orchard from B62, the short way (no creatures on Easy), its truth
  -- sites seen at the fence's corners.
  local OB = orchard.baseCandidates[2].markM
  add(2.0, function() go(OB, point('G01', orchard)) end)
  add(2.0, function() act() end)
  add(orchard.base.setupSeconds + 2.0, nil, function() check('orchard-active', events.BASE_ACTIVE ~= nil) end)
  for _, p in ipairs(orchard.points) do
    add(2.0, function() go(p.markM, OB) end)
    add(Sky.dwellAt(orchard, p.id) + 2.0, function() act() end, function()
      check('observe-' .. p.id, accepted[p.id] == true, 'result=' .. tostring(lastResult and lastResult.reason))
    end)
  end
  if DRIVE == 'GIVEN' then
    local D = orchard.outsider.positionM
    add(2.0, function() go({ D[1] - 1.9, D[2] - 0.4, D[3] }, D) end)
    add(6.0, function() act() end, function()
      check('outsider-talked', events.OUTSIDER_TALKED == true, 'started=' .. tostring(events.TALK_STARTED))
    end, function() return events.OUTSIDER_TALKED == true end)
  end
  add(2.0, function() go(OB, point('G01', orchard)) end)
  add(3.0, function() act() end, function() ask('orchard-report') end)
  add(1.5, nil, function()
    local r = report or {}
    local n = 0
    for _ in pairs(truths) do n = n + 1 end
    check('orchard-report', r.missionId == orchard.missionId and r.phase == 'REPORT' and r.completionPct == 100
      and r.planningStatus == 'unchosen' and r.planningBase == 'B61' and r.goodCount == 4,
      ('phase=%s planning=%s/%s good=%s'):format(tostring(r.phase), tostring(r.planningStatus),
        tostring(r.planningBase), tostring(r.goodCount)))
    check('orchard-truths', n == #orchard.truths.sites, 'seen=' .. n)
  end)
  -- OR09: home again once the debrief is closed, the sixth visit, with the
  -- outsiders in the journal.
  add(6.0, nil, function() ask('home-6') end)
  add(1.5, nil, function()
    local r, c, jv = report or {}, camp(), journal()
    check('home-6', inBasement(r) and c.stage == 'BASEMENT' and c.visits == 6 and c.delivered == 6
      and c.bases['orchard-06'] == 'B62',
      ('cell=%s stage=%s visits=%s delivered=%s'):format(tostring(r.cellId), tostring(c.stage), tostring(c.visits),
        tostring(c.delivered)))
    check('home-6-outsider', has(jv.entries, 'lore.DALVA') == (DRIVE == 'GIVEN'),
      'entry=' .. tostring(has(jv.entries, 'lore.DALVA')))
    check('home-6-lore', has(jv.entries, 'lore.OUTSIDERS') and has(jv.entries, 'lore.FLASH_DRIVE')
      and keepsCampaign(jv.entries), 'entries=' .. table.concat(jv.entries, ','))
    shot('home-6')
  end)
  -- MS02: the register's window compares the station's two marks.
  add(3.0, function() pickBase = nil choiceSeen = nil use('register') end, function()
    local v = choiceSeen or {}
    local rows = v.rows or {}
    check('station-choice-window', v.open == true and #rows == 2 and table.concat(v.ids or {}, ',') == 'B71,B72'
      and rows[1]:find('B71', 1, true) ~= nil and rows[1]:find('1[.,]24 mm') ~= nil
      and rows[2]:find('B72', 1, true) ~= nil and rows[2]:find('1[.,]12 mm') ~= nil,
      'rows=' .. table.concat(rows, ' | '))
  end)
  add(3.0, function() pickBase = 'B72' use('register') end, function() ask('station-chosen') end)
  add(1.5, nil, function()
    local c = camp()
    check('station-choice-made', c.bases['station-07'] == 'B72' and c.stage == 'BASEMENT',
      'base=' .. tostring(c.bases and c.bases['station-07']))
  end)
  -- MS01: up the stairs to the station, from the pillar.
  add(6.0, function() use('stairs') end, function() ask('station') end)
  add(1.5, nil, function()
    local r, c = report or {}, camp()
    check('station', r.missionId == station.missionId and r.baseId == 'B72' and r.interior == false
      and r.cellX and r.cellX >= 70 and r.cellX <= 75 and near(r.here, station.spawnM, 3.0) and r.phase == 'APPROACH',
      ('mission=%s base=%s cell=%s,%s phase=%s'):format(tostring(r.missionId), tostring(r.baseId), tostring(r.cellX),
        tostring(r.cellY), tostring(r.phase)))
    check('station-setting', r.hour and math.abs(r.hour - 14.0) < 0.1 and c.stage == 'MISSION' and c.missionIndex == 7,
      ('hour=%.2f stage=%s index=%s'):format(r.hour or -1, tostring(c.stage), tostring(c.missionIndex)))
    shot('station')
    events, accepted, truths = {}, {}, {}
  end)
  -- The station from B72 (no creatures on Easy), its records seen at the
  -- fence's corners.
  local SB = station.baseCandidates[2].markM
  add(2.0, function() go(SB, point('H03', station)) end)
  add(2.0, function() act() end)
  add(station.base.setupSeconds + 2.0, nil, function() check('station-active', events.BASE_ACTIVE ~= nil) end)
  for _, p in ipairs(station.points) do
    add(2.0, function() go(p.markM, SB) end)
    add(Sky.dwellAt(station, p.id) + 2.0, function() act() end, function()
      check('observe-' .. p.id, accepted[p.id] == true, 'result=' .. tostring(lastResult and lastResult.reason))
    end)
  end
  add(2.0, function() go(SB, point('H03', station)) end)
  add(3.0, function() act() end, function() ask('station-report') end)
  add(1.5, nil, function()
    local r = report or {}
    local n = 0
    for _ in pairs(truths) do n = n + 1 end
    check('station-report', r.missionId == station.missionId and r.phase == 'REPORT' and r.completionPct == 100
      and r.planningStatus == 'unchosen' and r.planningBase == 'B71' and r.goodCount == 3,
      ('phase=%s planning=%s/%s good=%s'):format(tostring(r.phase), tostring(r.planningStatus),
        tostring(r.planningBase), tostring(r.goodCount)))
    check('station-truths', n == #station.truths.sites, 'seen=' .. n)
  end)
  -- MS09: home again once the debrief is closed, the seventh visit, with the
  -- station's records in the journal.
  add(6.0, nil, function() ask('home-7') end)
  add(1.5, nil, function()
    local r, c, jv = report or {}, camp(), journal()
    check('home-7', inBasement(r) and c.stage == 'BASEMENT' and c.visits == 7 and c.delivered == 7
      and c.bases['station-07'] == 'B72',
      ('cell=%s stage=%s visits=%s delivered=%s'):format(tostring(r.cellId), tostring(c.stage), tostring(c.visits),
        tostring(c.delivered)))
    check('home-7-lore', has(jv.entries, 'lore.STATION_RECORDS') and has(jv.entries, 'lore.OUTSIDERS')
      and keepsCampaign(jv.entries), 'entries=' .. table.concat(jv.entries, ','))
    -- MS12: the records left undone: neither the report nor the lore says it.
    local d, said = debriefs['report.station.title'], {}
    for _, k in ipairs(d and d.keys or {}) do said[k] = true end
    check('station-open', said['report.station.open'] and not said['report.station.truth']
      and not (c.solved or {}).STATION_RECORDS and Records.has(jv.offered, 'lore.STATION_RECORDS'),
      ('open=%s truth=%s offered=%s'):format(tostring(said['report.station.open']), tostring(said['report.station.truth']),
        table.concat(jv.offered, ',')))
    shot('home-7')
  end)
  -- MS12: put together in the basement; the lore entry says what they mean.
  add(1.5, function() Records.start('lore.STATION_RECORDS', 'lore.STATION_RECORDS.solved', 'home-records', true) end, function() ask('home-records') end)
  add(1.5, nil, function()
    check('home-records', Records.done and #Records.fails == 0 and (camp().solved or {}).STATION_RECORDS == true,
      table.concat(Records.fails, ' '))
  end)
  openJobSteps()
  -- BD02: the next mission picked, the register's window compares the old boundary's two marks.
  add(5.0, function() pickCommission = 'boundary-08' pickBase = nil choiceSeen = nil use('register') end, function()
    local v = choiceSeen or {}
    local rows = v.rows or {}
    check('boundary-choice-window', v.open == true and #rows == 2 and table.concat(v.ids or {}, ',') == 'B81,B82'
      and rows[1]:find('B81', 1, true) ~= nil and rows[1]:find('1[.,]20 mm') ~= nil
      and rows[2]:find('B82', 1, true) ~= nil and rows[2]:find('1[.,]15 mm') ~= nil,
      'rows=' .. table.concat(rows, ' | '))
  end)
  add(5.0, function() pickCommission = 'boundary-08' pickBase = 'B82' use('register') end, function() ask('boundary-chosen') end)
  add(1.5, nil, function()
    local c = camp()
    check('boundary-choice-made', c.bases['boundary-08'] == 'B82' and c.stage == 'BASEMENT',
      'base=' .. tostring(c.bases and c.bases['boundary-08']))
  end)
  -- BD01: up the stairs to the old boundary, from the boundary stone.
  add(6.0, function() use('stairs') end, function() ask('boundary') end)
  add(1.5, nil, function()
    local r, c = report or {}, camp()
    check('boundary', r.missionId == boundary.missionId and r.baseId == 'B82' and r.interior == false
      and r.cellX and r.cellX >= 80 and r.cellX <= 85 and near(r.here, boundary.spawnM, 3.0) and r.phase == 'APPROACH',
      ('mission=%s base=%s cell=%s,%s phase=%s'):format(tostring(r.missionId), tostring(r.baseId), tostring(r.cellX),
        tostring(r.cellY), tostring(r.phase)))
    check('boundary-setting', r.hour and math.abs(r.hour - 12.0) < 0.1 and c.stage == 'MISSION' and c.missionIndex == 8,
      ('hour=%.2f stage=%s index=%s'):format(r.hour or -1, tostring(c.stage), tostring(c.missionIndex)))
    -- OJ10: the pouch's two bullets, in the pack from now on.
    check('boundary-rounds', r.rounds == boundary.encounter.pistol.rounds + sawmill.lastjob.edgeRounds, 'rounds=' .. tostring(r.rounds))
    shot('boundary')
    events, accepted, truths = {}, {}, {}
  end)
  -- The old boundary from B82 (no creatures on Easy), its contradictions seen
  -- at the fence's corners.
  local BB = boundary.baseCandidates[2].markM
  add(2.0, function() go(BB, point('J03', boundary)) end)
  add(2.0, function() act() end)
  add(boundary.base.setupSeconds + 2.0, nil, function() check('boundary-active', events.BASE_ACTIVE ~= nil) end)
  for _, p in ipairs(boundary.points) do
    add(2.0, function() go(p.markM, BB) end)
    add(Sky.dwellAt(boundary, p.id) + 2.0, function() act() end, function()
      check('observe-' .. p.id, accepted[p.id] == true, 'result=' .. tostring(lastResult and lastResult.reason))
    end)
  end
  -- C6.7 (BD11): the old line, which nobody asked for.
  for _, p in ipairs(boundary.suspicion.points) do
    add(2.0, function() go(p.markM, BB) end)
    add(Sky.dwellAt(boundary, p.id) + 2.0, function() act() end, function()
      check('observe-' .. p.id, accepted[p.id] == true, 'result=' .. tostring(lastResult and lastResult.reason))
    end)
  end
  add(2.0, function() go(BB, point('J03', boundary)) end)
  add(3.0, function() act() end, function() ask('boundary-report') end)
  add(1.5, nil, function()
    local r = report or {}
    local n = 0
    for _ in pairs(truths) do n = n + 1 end
    check('boundary-report', r.missionId == boundary.missionId and r.phase == 'REPORT' and r.completionPct == 100
      and r.planningStatus == 'unchosen' and r.planningBase == 'B81' and r.goodCount == 3,
      ('phase=%s planning=%s/%s good=%s'):format(tostring(r.phase), tostring(r.planningStatus),
        tostring(r.planningBase), tostring(r.goodCount)))
    check('boundary-truths', n == #boundary.truths.sites, 'seen=' .. n)
  end)
  -- BD09: home again once the debrief is closed, the eighth visit, with the
  -- old lines in the journal.
  add(6.0, nil, function() ask('home-8') end)
  add(1.5, nil, function()
    local r, c, jv = report or {}, camp(), journal()
    check('home-8', inBasement(r) and c.stage == 'BASEMENT' and c.visits == 8 and c.delivered == 8
      and c.bases['boundary-08'] == 'B82',
      ('cell=%s stage=%s visits=%s delivered=%s'):format(tostring(r.cellId), tostring(c.stage), tostring(c.visits),
        tostring(c.delivered)))
    check('home-8-lore', has(jv.entries, 'lore.OLD_LINES') and has(jv.entries, 'lore.STATION_RECORDS')
      and keepsCampaign(jv.entries), 'entries=' .. table.concat(jv.entries, ','))
    shot('home-8')
  end)
  -- BR01: up the stairs to the breach, from its one mark.
  add(6.0, function() use('stairs') end, function() ask('breach') end)
  add(1.5, nil, function()
    local r, c = report or {}, camp()
    check('breach', r.missionId == breach.missionId and r.baseId == 'B91' and r.interior == false
      and r.cellX and r.cellX >= 90 and r.cellX <= 95 and near(r.here, breach.spawnM, 3.0) and r.phase == 'APPROACH',
      ('mission=%s base=%s cell=%s,%s phase=%s'):format(tostring(r.missionId), tostring(r.baseId), tostring(r.cellX),
        tostring(r.cellY), tostring(r.phase)))
    check('breach-setting', r.hour and math.abs(r.hour - 22.0) < 0.1 and c.stage == 'MISSION' and c.missionIndex == 9,
      ('hour=%.2f stage=%s index=%s'):format(r.hour or -1, tostring(c.stage), tostring(c.missionIndex)))
    check('breach-rounds', r.rounds == breach.encounter.pistol.rounds + sawmill.lastjob.edgeRounds, 'rounds=' .. tostring(r.rounds))
    shot('breach')
    events, accepted = {}, {}
  end)
  -- The strip from B91; R03 brings the fence down.
  local RB = breach.base.markM
  local RS = breach.attack
  add(2.0, function() go(RB, point('R01', breach)) end)
  add(2.0, function() act() end)
  add(breach.base.setupSeconds + 2.0, nil, function() check('breach-active', events.BASE_ACTIVE ~= nil) end)
  for _, id in ipairs(RS.afterPointIds) do
    add(2.0, function() go(point(id, breach), RB) end)
    add(Sky.dwellAt(breach, id) + 2.0, function() act() end, function()
      check('observe-' .. id, accepted[id] == true, 'result=' .. tostring(lastResult and lastResult.reason))
    end)
  end
  add(0.5, nil, function() check('breach-fall', events.ATTACK_STARTED == true) end)
  -- The three minutes are the --breach probe's to play whole: here the
  -- beacon's clock is put near its end once the attack is under way. The
  -- Surveyor's health is refilled meanwhile.
  add(1.0, function() guarded = true go({ 60, -4, 0.3 }, RS.beacon.positionM) end)
  add(12.0, nil, function() shot('breach-attack') core.sendGlobalEvent('DatumProbeAttackClock', { left = 3 }) end)
  add(20.0, nil, function() check('breach-charged', events.BEACON_CHARGED == true) end,
    function() return events.BEACON_CHARGED == true and t - stepStart > 1.0 end)
  local BEACON = RS.beacon.positionM
  local pressed = -10
  add(60.0, function() go({ BEACON[1] - 1.2, BEACON[2] - 1.0, BEACON[3] }, BEACON) end, function()
    check('breach-lit', events.BEACON_LIT == true)
  end, function()
    if t - pressed > 1.0 and t - stepStart > 1.5 and not events.BEACON_LIT then pressed = t act() end
    return events.BEACON_LIT == true
  end)
  add(150.0, nil, function()
    check('breach-ended', events.ATTACK_ENDED == true and events.SOLDIERS_CAME == true)
    guarded = false
  end, function() return events.ATTACK_ENDED == true end)
  add(5.0)
  for _, id in ipairs(RS.gapPointIds) do
    add(2.0, function() go(point(id, breach), RB) end)
    add(Sky.dwellAt(breach, id) + 2.0, function() act() end, function()
      check('observe-' .. id, accepted[id] == true, 'result=' .. tostring(lastResult and lastResult.reason))
    end)
  end
  add(2.0, function() go(RB, point('R01', breach)) end)
  add(3.0, function() act() end, function() ask('breach-report') end)
  add(1.5, nil, function()
    local r = report or {}
    check('breach-report', r.missionId == breach.missionId and r.phase == 'REPORT' and r.completionPct == 100,
      ('phase=%s completion=%s'):format(tostring(r.phase), tostring(r.completionPct)))
  end)
  -- BR09: home once the debrief is closed, the ninth visit, with the breach
  -- in the journal.
  add(6.0, nil, function() ask('home-9') end)
  add(1.5, nil, function()
    local r, c, jv = report or {}, camp(), journal()
    check('home-9', inBasement(r) and c.stage == 'BASEMENT' and c.visits == 9 and c.delivered == 9,
      ('cell=%s stage=%s visits=%s delivered=%s'):format(tostring(r.cellId), tostring(c.stage), tostring(c.visits),
        tostring(c.delivered)))
    checkEcho('breach-echo', 'report.breach.title', 'report.breach.drive')
    checkEcho('boundary-echo', 'report.boundary.title', 'report.boundary.drive')
    check('home-9-lore', has(jv.entries, 'lore.THE_BREACH') and has(jv.entries, 'lore.OLD_LINES')
      and keepsCampaign(jv.entries), 'entries=' .. table.concat(jv.entries, ','))
    shot('home-9')
  end)
  -- C5.9 (DV01): the register hands over the divide, and a save is made
  -- in the basement for the --campaign-end run, which takes the stairs.
  add(2.0, function() use('register') end, function() ask('divide-commission') end)
  add(1.5, nil, function()
    local r, c, jv = report or {}, camp(), journal()
    check('cards-end', #cards == 4, 'cards=' .. #cards)
    check('divide-commission', inBasement(r) and c.stage == 'BASEMENT' and c.next == 'divide-10'
      and jv.selected == 'commission' and has(jv.entries, 'commission'),
      ('stage=%s next=%s selected=%s'):format(tostring(c.stage), tostring(c.next), tostring(jv.selected)))
    shot('divide-commission')
  end)
  add(3.0, function() types.Player.sendMenuEvent(self, 'DatumAutosave', { checkpoint = 'BASEMENT' }) end)
  add(2.0)   -- the capture, before the probe quits
end

local built = false
local function build()
  built = true
  if loadedRun then loadSteps() else newGameSteps() end
end

local journalOpen, debriefAt = nil, nil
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
  if guarded then
    local h = types.Actor.stats.dynamic.health(self)
    h.current = h.base
  end
  -- C5.9: the campaign's end probe drives the run when it is loaded.
  if interfaces.DatumCampaignEnd then return end
  if playCheck() or Records.frame() then return end
  -- C6.5: Dalva's talk, read to its end (Kauê's account is campaign_end.lua's).
  local TV = interfaces.DatumTalk and interfaces.DatumTalk.view()
  if TV and TV.open then
    if TV.ready then interfaces.DatumTalk.next() end
    return
  end
  -- C3.4: the watchpost's video plays to its end (the game paused), then
  -- is closed as Space closes it.
  local VV = interfaces.DatumVideo and interfaces.DatumVideo.view()
  if VV and VV.open then
    if VV.ended then
      videoEndAt = videoEndAt or core.getRealTime()
      if not videoShot then videoShot = true shot('video') end
      -- The capture first, then closed.
      if core.getRealTime() - videoEndAt > 1.5 then interfaces.DatumVideo.close() videoClosed = true end
    end
    return
  end
  -- C2.3b: the register's base-mark window, read and answered (or left to
  -- close unchosen below).
  local BC = interfaces.DatumBaseChoice
  local bv = BC and BC.view()
  if bv and bv.open and bv.commission then
    if not commissionsSeen then
      commissionsSeen = bv
      commissionShots = commissionShots + 1
      shot('commissions-' .. commissionShots)
    end
    if pickCommission and debriefAt and core.getRealTime() - debriefAt > 1.2 then
      for i, id in ipairs(bv.ids) do
        if id == pickCommission then print(('DATUM_CLICK 360 %d'):format((720 - (160 + #bv.ids * 74)) / 2 + 110 + (i - 1) * 74)) end
      end
      pickCommission = nil
    end
  elseif bv and bv.open and bv.choiceId then
    driveSeen = driveSeen or bv
    if not driveShot then
      driveShot = true
      shot('drive-choice')
    elseif decideDrive and debriefAt and core.getRealTime() - debriefAt > 1.5 then
      decideDrive = false
      for i, id in ipairs(bv.ids) do if id == DRIVE then print('DATUM_KEY ' .. i) end end
    end
  elseif bv and bv.open then
    choiceSeen = choiceSeen or bv
    if not choiceShot then choiceShot = true shot('choice') end
    for i, id in ipairs(bv.ids) do
      if id == pickBase then
        -- The quarry's by its number; the others by a click on the row's
        -- words, where a player clicks (basechoice.lua's window, 720 lines).
        if id == 'B32' then
          print('DATUM_KEY ' .. i)
        else
          print(('DATUM_CLICK 360 %d'):format((720 - (160 + #bv.ids * 74)) / 2 + 110 + (i - 1) * 74))
        end
        pickBase = nil
      end
    end
  end
  -- The debrief (after the report, or reopened by the load) is closed; the
  -- protagonist window comes before any panel and is answered below. The
  -- choice window stays long enough for its capture and the key.
  -- The hold restarts with each window: the choice window closes by itself,
  -- and a time left over from it would close the next debrief unseen.
  local onCard = noteCard()
  local bar = interfaces.DatumHud.view()
  local mark = bar.progressKind == 'dwell' and bar.progressText and bar.progressText:match('%u%d+%d')
  if mark then
    if dwellSeen[mark] == nil and mark == 'P02' then shot('reading-P02') end
    dwellSeen[mark] = bar.progressText
  end
  if not onCard and interfaces.UI.getMode() == 'Interface' and (loadedRun or #panels > 0) then
    debriefAt = debriefAt or core.getRealTime()
    local hold = (bv and bv.open) and 4.0 or 1.5
    if core.getRealTime() - debriefAt > hold then interfaces.UI.removeMode('Interface') debriefAt = nil end
  elseif interfaces.UI.getMode() ~= 'Interface' then
    debriefAt = nil
  end
  local pv = interfaces.DatumPlan and interfaces.DatumPlan.view()
  if pv and pv.showing == 'debrief' and pv.debrief and not debriefs[pv.debriefTitleKey] then
    local keys = {}
    for _, l in ipairs(pv.debrief) do keys[#keys + 1] = l.key end
    debriefs[pv.debriefTitleKey] = { keys = keys, room = pv.debriefRoom }
    if pv.debriefTitleKey == 'report.boundary.title' or pv.debriefTitleKey == 'report.breach.title' then
      shot(pv.debriefTitleKey == 'report.breach.title' and 'debrief-breach' or 'debrief-boundary')
    end
  end
  local P = interfaces.DatumProtagonist
  local v = P and P.view()
  -- Picked by a click on the first surveyor's name; through the interface
  -- after 6 s without an answer, which the probe's caller reports.
  if v and v.open then
    if not protagonistAt then
      protagonistAt = core.getRealTime()
    elseif not protagonistClicked and core.getRealTime() - protagonistAt > 1.0 then
      protagonistClicked = true
      print('DATUM_CLICK 460 350')
    elseif core.getRealTime() - protagonistAt > 7.0 and not v.pending then
      print('DATUM_CP protagonist-forced')
      P.choose('masc')
    end
  end
  local jv = interfaces.DatumJournal and interfaces.DatumJournal.view()
  if jv and jv.panel and panels[#panels] ~= jv.panel then panels[#panels + 1] = jv.panel end
  if jv and jv.open then
    journalOpen = journalOpen or core.getRealTime()
    -- The entry on the drive stays long enough for its capture.
    local onDrive = jv.selected == 'lore.DRIVE_' .. DRIVE and not decidedShot
    if onDrive and core.getRealTime() - journalOpen > 0.7 then decidedShot = true shot('drive-decided') end
    if core.getRealTime() - journalOpen > (jv.selected == 'lore.DRIVE_' .. DRIVE and 2.5 or 1.0) then interfaces.UI.removeMode('Journal') end
  else
    journalOpen = nil
  end
end

local function onUpdate(dt)
  if dt <= 0 or interfaces.DatumCampaignEnd then return end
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
  if t - stepStart >= (s.dur or 0) or (s.until_ and s.until_()) then
    if s.finish then s.finish() end
    current, stepStart = current + 1, t
    local n = steps[current]
    if n then
      if n.start then n.start() end
    else
      log('done ok=%s load=%s fails=%s', tostring(#fails == 0), tostring(loadedRun), table.concat(fails, ','))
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
        events[ev.type] = true
        if ev.type == 'OBSERVATION_ACCEPTED' then accepted[ev.pointId] = true end
        if ev.type == 'TRUTH_SEEN' then truths[ev.siteId] = true end
      end
    end,
    DatumCommandResult = function(e) lastResult = e end,
    DatumM1Report = function(e) report = e end,
  },
}
