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
-- debrief's truth line once all are seen. On Medium H61, a bee, and A61 as
-- the quarry's (OR07). Its lines are DATUM_Q6.
--
-- C6.5: its outsider, Dalva. From B61 the Surveyor speaks to her (OR11): her
-- call, once, as G04 is surveyed; her figure on her place, turned to the
-- Surveyor; the talk left on its first page and started again, its four
-- pages, her short line after it, and her place empty once the Surveyor has
-- gone; then her line in the debrief. From B62 the Surveyor passes her by
-- (OR12): the call alone, and no line. On Medium, E by her with H61 in
-- pursuit: her warning and no window (OR12).
--
-- C4.5b: and mission 7 (--station B71|B72, specs/station.md), the monitor
-- station: its survey from either mark (MS03, MS04, MS05, MS08) and, at the
-- fence's corners, the records on the crest (MS06), as the orchard's truth
-- sites. On Medium A71 on the crest as the quarry's (MS07), and in the place
-- of a winged mutant the termite U71 on the slope and the cockroach G71 below
-- the cages (C7.4), all walking while the Surveyor is at the gate. Its lines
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
-- C7.3: on Medium, the kinds with a way of their own, one mission each. In the
-- orchard the winged mutant's part is a bee's: it hums, its sting is dodged,
-- and the next one lands and is its death (BE05). In the quarry the cricket:
-- its chirp, its silence as it gathers itself, a leap dodged and a leap that
-- lands, and one strike of the facão (BE06). On the flats the fly: its smell's
-- harm, its icon and word with the green off, nothing past its reach, and its
-- end with the fly (BE07). C7.4, at the station: the termite, which knocks as
-- it goes, passes a Surveyor who stands by its way, answers a run with its
-- roll, comes to where the last step fell and, with nobody there, gives up
-- (BE04); and the cockroach, which hisses on sighting and in its wind-up, is
-- dodged, and follows all the way down to the refuge, however far ahead the
-- Surveyor keeps, to be lost only there (BE10).
--
-- On Medium, the quarry's creatures (QU06, QU07): R1 a crooked-winged mutant
-- and F1 a mutant ant, of their records; R1 walks the terraces and the rim
-- and F1 the pit floor, neither able to fly. The surveyor, its base set up in
-- the refuge, stands in front of R1 until it gives chase: R1 rattles on
-- sighting, rattles again in its wind-up, and the blow is dodged; back in the
-- refuge the chase ends. Then F1 gives chase, with no cue, and is lost in the
-- refuge the same way. No creature ever stands in the refuge or on ground
-- brighter than its tolerance.
--
-- C7.1b, BE13 (specs/bestiary.md#the-bags): the mission's bags with bullets,
-- on Easy from its first mark (mission 5, which has one mark, on Medium):
-- each stands closed on its ground, E beside it adds its two bullets with the
-- line that says how many there are, and leaves it open and empty; a second E
-- gives nothing; and a knockout gives back bullets and bags as they were when
-- the base went active.
--
-- C6.1, on Hard and Survival (missions 3 to 8): the level's own checks. All
-- four creatures are out with the level's health; each in turn gives chase
-- and is lost, the first one's quicker blow dodged; none enters the refuge.
-- On Survival the attempt's four snares are drawn as the seed says and set
-- once out of sight, every one of the eight sites is ground to stand on, and
-- each set snare is walked into: the hunch warns first, then the snare takes
-- its damage and holds the surveyor. Then the survey goes on to its report
-- with the creatures about, health kept up (a knockout takes marks
-- back, which scripts/mission1.lua and the tests cover), a mark
-- interrupted by a blow taken again (mission 5's ends in its story, which
-- scripts/watchpost.lua plays, so it stops before the survey).
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local input = require('openmw.input')
local interfaces = require('openmw.interfaces')
local nearby = require('openmw.nearby')
local camera = require('openmw.camera')
local util = require('openmw.util')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local Records = require('scripts.records')
local S = require('domain.survey')
local BC = require('domain.basechoice')
local M = require('domain.mission')
local Sky = require('domain.sky')
local Campaign = require('domain.campaign')
local okConf, CONF = pcall(require, 'scripts.quarry_config')
if not okConf then CONF = {} end
local MISSION = CONF.mission or 'quarry-03'
local ENTRY
for _, m in ipairs(Campaign.MISSIONS) do if m.id == MISSION then ENTRY = m end end
local quarry = require('domain.fixtures.' .. ENTRY.fixture)
local Pe = require('domain.perils')
local CANDIDATES = quarry.baseCandidates ~= nil   -- mission 5 has one mark, its base
local BASE = CONF.base or (CANDIDATES and quarry.baseCandidates[1].id or quarry.base.id)
local LEVEL = CONF.level or 'easy'
local MEDIUM = LEVEL == 'medium'
local HARD = LEVEL == 'hard' or LEVEL == 'survival'
local SURVIVAL = LEVEL == 'survival'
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
  -- The orchard: H61 in the east rows, A61 on the far bank, neither in the
  -- stream's bed.
  ['orchard-06'] = { wing = function(c) return c.lo > 1 and c.hi < 7 end,
                     ant = function(c) return c.lo > 1 and c.hi < 7 end },
  -- The station: A71 on the crest, U71 on the slope below the windbreak and
  -- G71 on the one below the cages.
  ['station-07'] = { ant = function(c) return c.lo > 11 end, termite = function(c) return c.lo > 4 and c.hi < 13 end,
                     cockroach = function(c) return c.lo > 5 and c.hi < 15 end },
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
-- cell on, both of the orchard's patrols are in play, and H61's walk is
-- 38 m away, beyond its sight. A61, lured on the far bank, is lost from
-- there too, out of its sight, rather than in the refuge, a cell beyond it.
-- C7.1c: from B71 the station's far patrol, 160 m off, stands still as well;
-- it is watched from the slope north of it, and lost near where it is met. C7.4: the termite
-- and the cockroach from the slope between them.
-- A61's loop is 117 to 148 m from the orchard's: in one run of three it stood
-- still all the while, so it is watched from the ridge east of it as well.
local WATCH_ANT = { ['orchard-06'] = { 230, 20, 4.7 }, ['station-07'] = { 125, 118, 12.8 } }
local WATCH = { ['orchard-06'] = { 62, 0, 2.5 }, ['station-07'] = { 95, -18, 9 } }

local t = 0
local steps, current, stepStart = {}, 0, 0
local events = {}       -- mission events seen, by type
local clues = {}        -- clue id -> true, from CLUE_FOUND
local truthsSeen = {}   -- C4.3b: truth site id -> TRUTH_SEEN count
-- C6.6: the station's records, put together from its first mark.
local PUZZLE = quarry.truths and quarry.truths.puzzle
local SOLVES = PUZZLE and BASE == quarry.baseCandidates[1].id
local offeredEarly = false
local marksBefore       -- C6.7: the map's marks as each was measured, before the old line's
local debriefRoom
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
local blows = {}        -- the blows begun, { id, t }, in order
local called = {}       -- C7.1c: the ones of a pack seen to give chase, by id
local keptUp = false    -- health put back every frame, for the pack's fight
local fails = {}
local outsider = {}     -- C6.5: the outsider's events, counted by type
local linesShown = {}   -- her lines the HUD has shown, by key
local hunches = {}      -- trap id -> the warning distance its hunch fired at (C6.1)
local surveying = false   -- on the survey's marks, on Hard and Survival
local restored = nil    -- C7.1b: the last checkpoint restored
local snared = nil      -- the last snare that caught the surveyor, and where

local function log(fmt, ...) print(('DATUM_Q' .. ENTRY.number .. ' ' .. fmt):format(...)) end
local function check(label, ok, detail)
  log('check %s ok=%s %s', label, tostring(ok), detail or '')
  if not ok then fails[#fails + 1] = label end
end
local function point(id) return S.findPoint(quarry, id).markM end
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

-- C6.5: the outsider (mission 6). Her figure as the engine has it.
local OU = quarry.outsider
local TALKS = OU and BASE == 'B61'
local function herFigure()
  for _, a in ipairs(nearby.actors) do
    if a.recordId == 'ds_dalva' and a:isValid() then return a end
  end
end
local talkPlan, talkPages = nil, {}     -- how the talk's window is to be played ('leave' or 'read'); the pages read
local shotAt = nil
-- Plays her window as a player would: left on its first page, or read to its end.
local function playTalk()
  local T = interfaces.DatumTalk
  local v = T and T.view()
  if not (talkPlan and v and v.open) then return false end
  if not v.ready then return true end
  local key = talkPlan .. v.at
  if not shotAt or shotAt.key ~= key then
    shotAt = { key = key, at = core.getRealTime() }
    if talkPlan == 'read' then
      talkPages[#talkPages + 1] = v
      shot('dalva-page-' .. v.at)
    end
  elseif core.getRealTime() - shotAt.at > 1.0 then
    if talkPlan == 'leave' then interfaces.UI.removeMode('Interface') else T.next() end
  end
  return true
end
-- A capture of her, `off` metres from her and `up` over her feet, from `side` degrees round her.
local function portrait(name, off, up, side)
  add(1.5, function()
    local f = herFigure()
    if not f then return end
    local yaw = f.rotation:getYaw() + math.rad(side)
    local U = ENU.UNITS_PER_METRE
    camera.setMode(camera.MODE.Static)
    camera.setStaticPosition(f.position + util.vector3(math.sin(yaw) * off * U, math.cos(yaw) * off * U, up * U))
    camera.setYaw(yaw + math.pi)
    camera.setPitch(0)
  end, function() shot(name) end)
  add(1.0, nil, function() camera.setMode(camera.MODE.ThirdPerson) end)
end
local function outsiderSteps()
  local by = { OU.positionM[1] - 1.9, OU.positionM[2] - 0.4, OU.positionM[3] }
  local call = 'story.outsider.' .. OU.id .. '.call'
  add(2.0, function() go({ OU.positionM[1] - 12, OU.positionM[2] - 2, OU.positionM[3] }, OU.positionM) end, function()
    check('outsider-call', outsider.OUTSIDER_CALLED == 1 and linesShown[call] == true,
      ('called=%s shown=%s'):format(tostring(outsider.OUTSIDER_CALLED), tostring(linesShown[call])))
    shot('dalva-far')
  end)
  if not TALKS then return end
  add(3.0, function() go(by, OU.positionM) end, function()
    local f = herFigure()
    local at = f and V.enuOf(f, quarry)
    local off = f and math.deg(math.abs((math.atan2(by[1] - at[1], by[2] - at[2]) - f.rotation:getYaw() + math.pi)
      % (2 * math.pi) - math.pi)) or -1
    check('outsider-figure', f and near(at, OU.positionM, 0.6) and off < 15,
      ('at=%s turned=%.0f'):format(at and ('%.1f,%.1f,%.1f'):format(at[1], at[2], at[3]) or '-', off))
  end)
  portrait('dalva-face', 0.62, 1.47, 14)
  portrait('dalva-figure', 2.6, 0.95, 30)
  portrait('dalva-back', 2.6, 0.95, 200)
  add(4.0, function() talkPlan = 'leave' act() end, function()
    check('talk-left', outsider.TALK_LEFT == 1 and not outsider.OUTSIDER_TALKED,
      ('left=%s result=%s'):format(tostring(outsider.TALK_LEFT), tostring(lastResult and lastResult.reason)))
  end, function() return outsider.TALK_LEFT ~= nil end)
  add(4.0, function() talkPlan = 'read' act() end, function()
    local ok, L = #talkPages == OU.pages, core.l10n('DS')
    for k, v in ipairs(talkPages) do
      ok = ok and v.at == k and v.pages == OU.pages and v.kind == 'outsider' and v.speaker == L('story.outsider.DALVA.speaker')
        and v.key == ('story.outsider.%s.%d'):format(OU.id, k) and v.text ~= v.key
    end
    check('talk-read', ok and outsider.TALK_STARTED == 2 and outsider.OUTSIDER_TALKED == 1,
      ('pages=%d talked=%s'):format(#talkPages, tostring(outsider.OUTSIDER_TALKED)))
  end, function() return outsider.OUTSIDER_TALKED ~= nil end)
  add(1.5, function() talkPlan = nil act() end, function()
    check('talk-again', outsider.OUTSIDER_AGAIN == 1 and linesShown['story.outsider.' .. OU.id .. '.again'] == true
      and not interfaces.DatumTalk.view().open, 'again=' .. tostring(outsider.OUTSIDER_AGAIN))
  end)
  add(3.0, function() go({ OU.positionM[1] - 50, OU.positionM[2], 2 }, OU.positionM) end, function()
    check('outsider-gone', outsider.OUTSIDER_LEFT == 1 and herFigure() == nil,
      ('left=%s figure=%s'):format(tostring(outsider.OUTSIDER_LEFT), tostring(herFigure() ~= nil)))
  end)
end

-- C7.1b: every bag searched, and then a knockout (BE13).
local function bagView(name, p)
  add(1.2, function()
    local U = ENU.UNITS_PER_METRE
    local e = V.toEngine(p, quarry)
    local yaw = V.yawTowards(p, quarry.base.markM) + math.rad(25)
    camera.setMode(camera.MODE.Static)
    camera.setStaticPosition(util.vector3(e[1] + math.sin(yaw) * 1.7 * U, e[2] + math.cos(yaw) * 1.7 * U, e[3] + 1.0 * U))
    camera.setYaw(yaw + math.pi)
    camera.setPitch(math.rad(26))
  end, function() shot(name) end)
  add(1.0, nil, function() camera.setMode(camera.MODE.ThirdPerson) end)
end
-- C7.1c: a camera of its own set down by an object, dM metres off on its left
-- and ahead of it (or `off` degrees round from its front), hM up, looking at it.
local function watchFrom(o, dM, hM, off)
  local U = ENU.UNITS_PER_METRE
  local yaw = o.rotation:getYaw() - math.rad(off or 60)
  camera.setMode(camera.MODE.Static)
  camera.setStaticPosition(o.position + util.vector3(math.sin(yaw) * dM * U, math.cos(yaw) * dM * U, hM * U))
  camera.setYaw(yaw + math.pi)
  camera.setPitch(math.atan2(hM - 0.9, dM))
end
local HAS_BAGS = quarry.supplies and (not CANDIDATES or BASE == quarry.baseCandidates[1].id)
local function supplySteps()
  local start = quarry.encounter.pistol.rounds
  local function bagOf(id) return report and report.bags and report.bags[id] or {} end
  for k, bag in ipairs(quarry.supplies) do
    local p = bag.positionM
    -- From the base's side, the way its front looks.
    local d = math.sqrt(p[1] ^ 2 + p[2] ^ 2)
    local by = { p[1] - p[1] / d * 2.2, p[2] - p[2] / d * 2.2, p[3] }
    local want = start + bag.rounds * k
    -- As a player comes upon it, 7 m off and a little to its side.
    add(2.0, function() go({ p[1] - (p[1] + 0.35 * p[2]) / d * 7, p[2] - (p[2] - 0.35 * p[1]) / d * 7, p[3] }, p) end,
      function() shot('bag-' .. bag.id:lower() .. '-far') end)
    add(1.0)
    add(2.0, function() go(by, p) end, function() ask('bag') end)
    add(0.6, nil, function()
      local b = bagOf(bag.id)
      check('bag-' .. bag.id, b.record == 'ds_patrol_bag' and near(b.at, p, 0.2) and math.abs(b.at[3] - p[3]) < 1.0
        and report.rounds == want - bag.rounds, ('record=%s at=%s rounds=%s'):format(tostring(b.record),
          b.at and ('%.1f,%.1f,%.1f'):format(b.at[1], b.at[2], b.at[3]) or '-', tostring(report and report.rounds)))
    end)
    bagView('bag-' .. bag.id:lower(), p)
    add(1.5, function() act() end, function()
      local v = interfaces.DatumHud.view()
      check('bag-line-' .. bag.id, lastResult and lastResult.ok and v.messageKey == 'hud.message.box'
        and v.message:find(tostring(want), 1, true) ~= nil,
        ('result=%s message=%s'):format(tostring(lastResult and lastResult.reason), tostring(v.message)))
      act()
    end)
    add(0.6, nil, function() ask('searched') end)
    add(0.6, nil, function()
      local b = bagOf(bag.id)
      check('bag-empty-' .. bag.id, b.record == 'ds_patrol_bag_open' and near(b.at, p, 0.2) and report.rounds == want
        and lastResult == nil, ('record=%s rounds=%s want=%d again=%s'):format(tostring(b.record),
          tostring(report and report.rounds), want, tostring(lastResult and (lastResult.reason or 'ok'))))
    end)
    bagView('bag-' .. bag.id:lower() .. '-open', p)
  end
  add(6.0, function()
    restored = nil
    core.sendGlobalEvent('DatumPlayerHurt', { damage = 500, lethal = true })
  end, function() ask('bags-restored') end, function() return restored ~= nil and t - stepStart > 1.5 end)
  add(1.0, nil, function()
    local ok, ids = restored ~= nil and restored.checkpoint == 'ACTIVE_BASE' and report and report.rounds == start, {}
    for _, bag in ipairs(quarry.supplies) do
      local r = bagOf(bag.id).record
      ok = ok and r == 'ds_patrol_bag'
      ids[#ids + 1] = bag.id .. '=' .. tostring(r)
    end
    check('bags-restored', ok, ('checkpoint=%s rounds=%s %s'):format(tostring(restored and restored.checkpoint),
      tostring(report and report.rounds), table.concat(ids, ' ')))
  end)
end

-- Out of a creature's sight on Hard: the refuge, or from ground too far from
-- it for the engine to move creatures there, 65 m towards it.
local function retreatFrom(X)
  local far = math.sqrt(X[1] ^ 2 + X[2] ^ 2)
  if far <= 110 then return quarry.checkpointSpawnM end
  return { X[1] * (1 - 65 / far), X[2] * (1 - 65 / far), 0 }
end
-- Farther than a creature runs while a mark is occupied (4.5 m/s).
local CLEAR_M = 24
local restHealth
-- Walks to a mark and measures it, whatever is about.
local function measure(id)
  -- C6.1: with creatures about, a blow can interrupt the dwell: again, up to four times.
  for _ = 1, HARD and 3 or 0 do
    -- As a player would: from a way off, not while a creature is by the mark.
    add(60.0, function()
      if not accepted[id] then go(retreatFrom(point(id)), point(id)) end
      report = nil
    end, nil, function()
      if accepted[id] then return true end
      poll('clear')
      if not report or t - stepStart < 1 then return false end
      for _, a in ipairs(report.antList) do
        if (a.at[1] - point(id)[1]) ^ 2 + (a.at[2] - point(id)[2]) ^ 2 < CLEAR_M ^ 2 then return false end
      end
      return true
    end)
    add(1.5, function() if not accepted[id] then go(point(id), B) end end, nil, function() return accepted[id] == true end)
    add(Sky.dwellAt(quarry, id) + 1.0, function() if not accepted[id] then act() end end, nil, function() return accepted[id] == true end)
    -- Interrupted: the chase is led away and lost, as a player would.
    add(20.0, function() if not accepted[id] then go(retreatFrom(point(id)), B) end end, nil, function()
      if accepted[id] then return true end
      for _, m in pairs(modes) do if m == 'pursue' or m == 'attack' then return false end end
      return t - stepStart > 6
    end)
  end
  add(2.0, function() restHealth() go(point(id), B) end)
  add(Sky.dwellAt(quarry, id) + 2.0, function() if not accepted[id] then act() end end, function()
    check('observe-' .. id, accepted[id] == true, 'result=' .. tostring(lastResult and lastResult.reason))
    ask(id)
  end)
end
-- C6.7 (BD11, BD12): the job done, the Surveyor cannot go home: the lines,
-- the two marks on the map and the list only now, the report refused, then
-- both measured.
local function suspicionSteps()
  local su, stem = quarry.suspicion, 'story.' .. quarry.suspicion.kind .. '.'
  local function markIds()
    local ids = {}
    for _, m in ipairs(interfaces.DatumPlan.view().marks) do ids[#ids + 1] = m:match('^[^=]+') end
    return table.concat(ids, ' ')
  end
  add(9.0, function() go(B, point(FIRST)) end, function()
    local missing = {}
    for _, k in ipairs({ 'thought.1', 'thought.2', 'thought.3', 'done', 'flea', 'go' }) do
      if not linesShown[stem .. k] then missing[#missing + 1] = k end
    end
    check('flea', events.SUSPICION_RAISED ~= nil and #missing == 0 and events.SUSPICION_GREW.n == 3 and not events.RETURN_PROMPT,
      'missing=' .. table.concat(missing, ','))
    local want, has = {}, false
    for _, p in ipairs(quarry.points) do want[#want + 1] = p.id end
    check('flea-unseen', marksBefore == table.concat(want, ' '), 'marks=' .. tostring(marksBefore))
    for _, p in ipairs(su.points) do want[#want + 1] = p.id end
    for _, id in ipairs(interfaces.DatumJournal.view().entries) do has = has or id == 'suspicion' end
    check('flea-marks', markIds() == table.concat(want, ' ') and has, ('marks=%s journal=%s'):format(markIds(), tostring(has)))
    shot('flea')
  end)
  add(1.5, function() act() end, function()
    check('flea-waits', lastResult and lastResult.reason == 'OLD_LINE_UNMEASURED' and events.REPORT_READY == nil,
      'result=' .. tostring(lastResult and lastResult.reason))
  end)
  for i, p in ipairs(su.points) do
    measure(p.id)
    if i == 1 then add(0.1, nil, function() shot('oldline') end) end
  end
  add(6.0, nil, function()
    check('flea-answer', events.SUSPICION_ANSWERED ~= nil and events.RETURN_PROMPT ~= nil and linesShown[stem .. 'answer'] == true,
      'answered=' .. tostring(events.SUSPICION_ANSWERED ~= nil))
  end)
end
local harmlessSteps, harmlessAgain      -- C7.5, below
local harmlessLine                      -- a line the HUD showed while one of them was looked at
local function surveySteps(begun)
  if not begun then
    startSteps()
    baseSteps()
  end
  if not HARD then harmlessSteps() end
  if HAS_BAGS and not HARD then
    supplySteps()
    harmlessAgain()
  end
  local want = case(BASE)
  for _, row in ipairs(want.points) do
    local id = row.pointId
    if quarry.story and quarry.story.spoofer and Sp.withinReach(quarry, point(id)) then spoofSteps(id) end
    measure(id)
    add(1.0, nil, function()
      local o = report and report.points and report.points[id]
      check('grade-' .. id, o and o.class == row.expected and o.baseId == BASE and math.abs(o.H - row.expectedMm[1]) < 0.02,
        ('class=%s want=%s H=%s want=%.3f'):format(tostring(o and o.class), row.expected, tostring(o and o.H), row.expectedMm[1]))
      shot(id:lower())
    end)
  end
  if OU and not HARD then outsiderSteps() end
  if quarry.suspicion then suspicionSteps() end
  if PUZZLE then
    -- MS11: once the third is seen, a line, and an offer under each; put
    -- together from the first mark, left undone from the other (MS12).
    add(4.0, nil, function()
      local v = interfaces.DatumJournal.view()
      check('records-offered', offeredEarly == false and events.PUZZLE_READY ~= nil
        and linesShown['story.puzzle.' .. quarry.truths.kind .. '.ready'] == true and #v.offered == #quarry.truths.sites,
        ('early=%s offered=%s'):format(tostring(offeredEarly), table.concat(v.offered, ',')))
    end)
    if SOLVES then
      add(1.5, function()
        Records.start('S72', 'story.truth.S72.text,story.puzzle.waking.conclusion', 'q' .. quarry.missionId:match('%d+$'):gsub('^0', '') .. '-records')
      end, function()
        check('records-solved', Records.done and #Records.fails == 0 and events.PUZZLE_SOLVED ~= nil, table.concat(Records.fails, ' '))
      end)
    end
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
    if SURVIVAL then
      local st
      for _, l in ipairs(interfaces.DatumPlan.view().debrief or {}) do if l.key == 'report.traps' then st = l.args end end
      check('report-snares', st and st.triggered == quarry.encounter.difficulties.survival.traps,
        'triggered=' .. tostring(st and st.triggered))
    end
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
      -- C6.6: with records to put together, what they mean only once they are.
      local open = PUZZLE and not SOLVES
      local want, other = ENTRY.texts.truthKey, ENTRY.texts.truthOpenKey
      if open then want, other = other, want end
      check('truth-line', lines[want] ~= nil and lines[other or ''] == nil, 'key=' .. tostring(want))
    end
    if quarry.suspicion then
      local su = quarry.suspicion
      local l, p = lines['report.' .. su.kind .. '.length'], lines['report.point.' .. su.kind]
      check('not-filed', lines['report.' .. su.kind .. '.heading'] and p and p.point == su.points[#su.points].id
        and l and math.abs(l.length - su.expectedLengthM) < 0.01 and math.abs(l.ha - su.expectedLandM2 / 10000) < 1e-4
        and l.houses == su.houses and l.wells == su.wells and (debriefRoom or -1) >= 0,
        ('length=%s ha=%s room=%s'):format(tostring(l and l.length), tostring(l and l.ha), tostring(debriefRoom)))
    end
    if OU then
      local has = lines[ENTRY.texts.outsiderKey] ~= nil
      check('outsider-line', has == (outsider.OUTSIDER_TALKED ~= nil) and (HARD or has == TALKS),
        ('line=%s talked=%s'):format(tostring(has), tostring(outsider.OUTSIDER_TALKED)))
    end
  end)
  add(2.0)
end

-- Stands in front of a creature until it gives chase. Returns the step that
-- waits for the pursuit.
local dodgeFor = nil      -- the patrol whose wind-up is to be dodged
local dodged, healthAtDodge = nil, nil
local sidestep = nil      -- how far the dodge out of a leap's way went, in metres
local dodgeTries, DODGE_TRIES = 0, 5
local windupSeen, frames = nil, 0   -- when its wind-up was seen; the frames since the dodge began
-- A bee that has stung is dead: one that came across the Surveyor while they
-- waited for others has nothing left to show.
local function spent(id)
  local o = objects[id]
  return Pe.species(quarry, id) == 'bee' and o ~= nil and o:isValid() and types.Actor.isDead(o)
end
local stepped = nil
local function lureSteps(id, dodge)
  local placed, heardAt = nil, nil
  -- One still backing off from the chase before heeds no lure, and no call
  -- of its pack (Survival, A81b): the pack is let gather first, within the
  -- call's reach of its first one.
  local function gathered()
    for _, p in ipairs(quarry.layout.patrols) do
      if p.id == id or p.pack == id then
        if modes[p.id] == 'retreat' then return false end
        local a, b = objects[id], objects[p.id]
        if a and b and a:isValid() and b:isValid()
            and (a.position - b.position):length() > (require('domain.creature').PACK_CALL_M - 3) * ENU.UNITS_PER_METRE then return false end
      end
    end
    return true
  end
  -- Beyond the cells the engine moves creatures in it would never gather:
  -- it is waited for out of its sight, but within them, and for as long as
  -- the walk to the farthest hiding place takes (the cockroach's: 209 s).
  local from
  local function near()
    from = objects[id].position
    local X = V.enuOf(objects[id], quarry)
    go(retreatFrom(X), X)
  end
  local waited
  add(240.0, function() waited = nil if not gathered() then waited = t near() end end, function()
    if waited then log('gathered id=%s after=%.0f s mode=%s', id, t - waited, tostring(modes[id])) end
  end, function()
    if gathered() then return true end
    if waited and (objects[id].position - from):length() > 50 * ENU.UNITS_PER_METRE then near() end
    return false
  end)
  add(20.0, function()
    if dodge then dodgeFor, dodged, healthAtDodge, windupSeen = id, nil, health(), nil end
    if not spent(id) then core.sendGlobalEvent('DatumM1Lure', { id = id }) end
    stepped = t
  end, function()
    check('lure-' .. id, modes[id] == 'pursue' or modes[id] == 'attack' or spent(id), 'mode=' .. tostring(modes[id]) .. (spent(id) and ' spent' or ''))
    shot('pursued-' .. id:lower())
  end, function()
    poll('lure')
    -- C7.4: one that cannot see comes for a step. It feels one at once, but
    -- stands until the engine has the ground's mesh there: it is given steps
    -- until it is on its way.
    local blind = Pe.stat(quarry, LEVEL, Pe.species(quarry, id), 'touchM')
    if stepped and t - stepped > 0.6 and blind then
      stepped = t
      core.sendGlobalEvent('DatumNoise', { kind = 'run', at = V.enuOf(self, quarry) })
    end
    if not (modes[id] == 'pursue' or modes[id] == 'attack') and t - stepStart > 6 and not placed then
      placed = true
      core.sendGlobalEvent('DatumM1Lure', { id = id })
    end
    local comes = modes[id] == 'pursue' or modes[id] == 'attack'
    if comes and blind and not spent(id) then
      heardAt = heardAt or objects[id].position
      return (objects[id].position - heardAt):length() > ENU.UNITS_PER_METRE
    end
    return comes
  end)
end

-- Back in the refuge: the chase ends. at = 'near': out of its sight, but in
-- the cells the engine moves creatures in. A creature beyond them stops as it
-- stands, and its chase never ends there.
local function refugeSteps(id, at)
  add(1.0, function()
    local to = at == 'near' and retreatFrom(V.enuOf(objects[id], quarry))
    local X = V.enuOf(objects[id], quarry)
    to = to or quarry.checkpointSpawnM
    log('leaves %s at %.0f m', id, math.sqrt((X[1] - to[1]) ^ 2 + (X[2] - to[2]) ^ 2))
    go(to, quarry.clearing.centerM)
  end)
  add(25.0, nil, function()
    local m = modes[id]
    check('lost-' .. id, m ~= 'pursue' and m ~= 'attack' or spent(id), 'mode=' .. tostring(m) .. (spent(id) and ' spent' or ''))
  end, function()
    poll('refuge')
    for _, p in ipairs(quarry.layout.patrols) do
      if p.pack == id and (modes[p.id] == 'pursue' or modes[p.id] == 'attack') then return false end
    end
    local m = modes[id]
    return t - stepStart > 3 and m ~= nil and (m ~= 'pursue' and m ~= 'attack' or spent(id))
  end)
end

local function medium(species)
  for _, p in ipairs(quarry.layout.patrols) do
    if p.minDifficulty == 'medium' and p.species == species then return p.id end
  end
end
local BEE = not medium('winged-mutant') and medium('bee')
local WING, ANT = medium('winged-mutant') or BEE, medium('mutant-ant')
-- Whose blow is dodged on Hard, where one may be taken and tried again: a bee
-- would be dead by then.
local DODGED = medium('winged-mutant') or medium('ladybug') or medium('cockroach')
-- C7.4: at the station, which has no winged mutant, a termite and a cockroach.
local TERMITE, COCKROACH = not WING and medium('termite') or nil, not WING and medium('cockroach') or nil
-- C7.2, BE15: the record a patrol's creature must have, its kind's in its own look.
local function wanted(id)
  local kind = Pe.species(quarry, id)
  local name = 'ds_' .. kind:gsub('-', '_')
  if kind == 'cricket' or kind == 'fly' or kind == 'cockroach' then return name end   -- C7.3, C7.4: one look
  return name .. ({ '', '_b', '_c' })[Pe.look(quarry, id)]
end
-- C7.1c: the patrols that walk with this one, itself first.
local function packOf(id)
  local out = {}
  for _, p in ipairs(quarry.layout.patrols) do
    if p.id == id or p.pack == id then out[#out + 1] = p.id end
  end
  return out
end
local function hunting(m) return m == 'pursue' or m == 'attack' end

-- BE14: after a lure of the pack's first ant, all of it comes; and for a
-- while within its reach, health kept up, no two blows of it begin within the
-- pack's wait of each other.
local PACK_FIGHT_S = 9.0      -- watched from the first blow, once they have come
local function packSteps(first)
  local pack, from, seen, apart = packOf(first), 0, nil, math.huge
  if #pack < 2 then return end
  add(6.0, nil, function()
    local list = {}
    for _, id in ipairs(pack) do list[#list + 1] = id .. ':' .. tostring(modes[id]) end
    local all = true
    for _, id in ipairs(pack) do all = all and called[id] == true end
    check('pack-called-' .. first, all, table.concat(list, ','))
  end, function()
    local all = true
    for _, id in ipairs(pack) do
      if hunting(modes[id]) then called[id] = true end
      all = all and called[id] == true
    end
    return all
  end)
  add(PACK_FIGHT_S + 15, function() from = #blows + 1 end, function()
    keptUp = false
    local who, n, list, gap = {}, 0, {}, math.huge
    for i = from, #blows do
      if not who[blows[i].id] then who[blows[i].id] = true n = n + 1 end
      if i > from then gap = math.min(gap, blows[i].t - blows[i - 1].t) end
      list[#list + 1] = ('%s@%.2f'):format(blows[i].id, blows[i].t)
    end
    local want = Pe.stat(quarry, LEVEL, 'mutant-ant', 'packGapSeconds')
    check('pack-turns-' .. first, n >= 2 and #blows - from >= 3 and gap >= want - 0.1,
      ('gap=%.2f want=%.1f blows=%s'):format(gap, want, table.concat(list, ',')))
    check('pack-sides-' .. first, apart < math.huge and apart > 1.2, ('nearest two=%.2f m'):format(apart))
  end, function()
    keptUp = true
    -- Seen from the side for a while, and back before the Surveyor leaves.
    local s = blows[from] and t - blows[from].t or 0
    if s > 2 and not seen then seen = 'camera' watchFrom(self, 6.5, 2.4) end
    if s > 3.5 and seen == 'camera' then seen = 'shot' shot('pack-' .. first:lower()) end
    if s > 5.5 and seen == 'shot' then seen = 'done' camera.setMode(camera.MODE.ThirdPerson) end
    -- Each on its own side of the Surveyor once they have come round.
    if s > 4 then
      for i, a in ipairs(pack) do
        for j = i + 1, #pack do
          local p, q = objects[a], objects[pack[j]]
          if p and q and p:isValid() and q:isValid() then
            local d = p.position - q.position
            apart = math.min(apart, math.sqrt(d.x * d.x + d.y * d.y) / ENU.UNITS_PER_METRE)
          end
        end
      end
    end
    return seen == 'done' and s > PACK_FIGHT_S
  end)
end

-- C7.3: a creature's voice, playing on it now.
local function heard(id, sound)
  local o = objects[id]
  return o ~= nil and o:isValid() and core.sound.isSoundPlaying(sound, o)
end
local function whole()
  local h = types.Actor.stats.dynamic.health(self)
  h.current = h.base
end
local function dead(id)
  local o = objects[id]
  return o ~= nil and o:isValid() and types.Actor.isDead(o)
end
-- A picture of it from its side.
local function pictureSteps(id, name)
  add(0.6, function()
    local o = objects[id]
    if o and o:isValid() then watchFrom(o, 4.5, 2.0) end
  end, function() shot(name) end)
  add(1.6, nil, function() camera.setMode(camera.MODE.ThirdPerson) end)
end
-- One strike of the facão on it, as the engine tells its script.
local function strikeAt(id)
  objects[id]:sendEvent('Hit', { attacker = self.object, successful = true, strength = 1,
    weapon = types.Actor.inventory(self):find('ds_facao'), sourceType = interfaces.Combat.ATTACK_SOURCE_TYPES.Melee,
    type = interfaces.Combat.ATTACK_TYPES.Chop, damage = {} })
end

-- C7.5, BE08 and BE09: the harmless ones, on Easy from the first mark. Found
-- among the actors here by their record; `quiet` is a list of what the mission
-- and the HUD have said, which nothing about them may add to.
local HARMLESS = quarry.layout.harmless and (not CANDIDATES or BASE == quarry.baseCandidates[1].id) and quarry.layout.harmless or {}
local RECORD_OF = { mantis = 'ds_mantis', butterfly = 'ds_butterfly' }
local function theOne(one)
  for _, a in ipairs(nearby.actors) do
    if a:isValid() and a.recordId == RECORD_OF[one.species] and not types.Actor.isDead(a) then return a end
  end
end
local function said()
  local n = 0
  for _ in pairs(events) do n = n + 1 end
  return n .. ' events, ' .. #interfaces.DatumJournal.view().offered .. ' offered'
end
local function nearest(P, places)
  local best = math.huge
  for _, q in ipairs(places) do best = math.min(best, math.sqrt((P[1] - q[1]) ^ 2 + (P[2] - q[2]) ^ 2)) end
  return best
end
local function playingOn(o, sound) return o ~= nil and o:isValid() and core.sound.isSoundPlaying(sound, o) end
-- A shot of the Surveyor's towards it, as the field tells the world, and the
-- bullet as the engine tells its script.
local function shootAt(id)
  core.sendGlobalEvent('DatumNoise', { kind = 'shot', at = V.enuOf(self, quarry) })
  objects[id]:sendEvent('Hit', { attacker = self.object, successful = true, strength = 1, ammo = 'ds_pistol_round',
    weapon = types.Actor.inventory(self):find('ds_pistol'), sourceType = interfaces.Combat.ATTACK_SOURCE_TYPES.Ranged,
    type = interfaces.Combat.ATTACK_TYPES.Chop, damage = {} })
end
-- By one of its places, dM from it towards the refuge, looking at it.
local function byPlace(p, dM)
  local d = math.sqrt(p[1] ^ 2 + p[2] ^ 2)
  go({ p[1] - p[1] / d * dM, p[2] - p[2] / d * dM, 0 }, p)
end

local function butterflySteps(one)
  local id, before, was = one.id, nil, nil
  local laments, crying, off, fastest, at0, tAt = 0, false, 0, 0, nil, nil
  add(1.5, function() byPlace(one.nodesEN[2], 5) end, function()
    before, was, harmlessLine = health(), said(), nil
    objects[id] = theOne(one)
    check('there-' .. id, objects[id] ~= nil)
  end)
  -- Someone beside it, and a shot: it goes its round all the same.
  add(24.0, function() laments, at0 = 0, nil end, function()
    check('laments-' .. id, laments >= 2, 'laments=' .. laments)
    check('heeds-nobody-' .. id, off < 2.0 and fastest > 0.25 and fastest < 0.9,
      ('off its round=%.2f m, fastest=%.2f m/s'):format(off, fastest))
    core.sendGlobalEvent('DatumNoise', { kind = 'shot', at = V.enuOf(self, quarry) })
  end, function()
    local o = objects[id]
    if not (o and o:isValid()) then return false end
    local now = playingOn(o, 'ds_butterfly_lament')
    if now and not crying then laments = laments + 1 end
    crying = now
    local P = V.enuOf(o, quarry)
    if at0 and t - tAt > 1.0 then
      fastest = math.max(fastest, math.sqrt((P[1] - at0[1]) ^ 2 + (P[2] - at0[2]) ^ 2) / (t - tAt))
      at0 = nil
    end
    if not at0 then at0, tAt = P, t end
    local best = math.huge
    for k, a in ipairs(one.nodesEN) do
      local b = one.nodesEN[k % #one.nodesEN + 1]
      local dx, dy = b[1] - a[1], b[2] - a[2]
      local u = math.max(0, math.min(1, ((P[1] - a[1]) * dx + (P[2] - a[2]) * dy) / (dx * dx + dy * dy)))
      best = math.min(best, math.sqrt((P[1] - a[1] - u * dx) ^ 2 + (P[2] - a[2] - u * dy) ^ 2))
    end
    off = math.max(off, best)
    return false
  end)
  pictureSteps(id, 'butterfly')
  add(0.4, function() strikeAt(id) end, function()
    check('one-blow-' .. id, dead(id) and playingOn(objects[id], 'ds_butterfly_last') and not playingOn(objects[id], 'ds_butterfly_lament'),
      ('dead=%s last=%s lament=%s'):format(tostring(dead(id)), tostring(playingOn(objects[id], 'ds_butterfly_last')),
        tostring(playingOn(objects[id], 'ds_butterfly_lament'))))
  end)
  add(1.2, nil, function() shot('butterfly-falls') end)
  add(9.0, nil, function()
    check('silence-' .. id, not playingOn(objects[id], 'ds_butterfly_last') and not playingOn(objects[id], 'ds_butterfly_lament'))
    check('unsaid-' .. id, harmlessLine == nil and said() == was and health() == before,
      ('line=%s said=%s was=%s'):format(tostring(harmlessLine), said(), was))
  end)
  pictureSteps(id, 'butterfly-lies')
end

local function mantisSteps(one)
  local id, before, was = one.id, nil, nil
  local U = ENU.UNITS_PER_METRE
  local function where() return V.enuOf(objects[id], quarry) end
  local function from() return nearest(where(), { V.enuOf(self, quarry) }) end
  local function mid()
    local e, n = 0, 0
    for _, p in ipairs(one.spotsEN) do e, n = e + p[1] / #one.spotsEN, n + p[2] / #one.spotsEN end
    return { e, n, 0 }
  end
  local marks = {}
  for _, p in ipairs(quarry.points) do marks[#marks + 1] = p.markM end
  for _, c in ipairs(quarry.baseCandidates or { quarry.base }) do marks[#marks + 1] = c.markM end
  -- It comes from spot to spot, and dances.
  add(1.5, function()
    before, was, harmlessLine = health(), said(), nil
    byPlace(mid(), 24)
  end, function()
    objects[id] = theOne(one)
    check('there-' .. id, objects[id] ~= nil)
  end)
  local best, still, aloft = math.huge, nil, false
  add(40.0, nil, function()
    check('dances-' .. id, playingOn(objects[id], 'ds_mantis_whet') and best >= 7.5 and best < 18 and nearest(where(), one.spotsEN) < 1.6,
      ('nearest=%.1f m, off its spot=%.1f m, whets=%s'):format(best, nearest(where(), one.spotsEN), tostring(playingOn(objects[id], 'ds_mantis_whet'))))
  end, function()
    local o = objects[id]
    if not (o and o:isValid()) then return true end
    local d = from()
    if d < best - 0.2 then best, still = d, t end
    return still ~= nil and t - still > 6.0
  end)
  pictureSteps(id, 'mantis')
  -- Its dance from where the Surveyor stands, a moment of it every 1.2 s.
  for k = 1, 3 do
    add(1.2, function() local o = objects[id] if o and o:isValid() then watchFrom(o, 4.2, 1.6, 0) end end, function() shot('mantis-dance-' .. k) end)
  end
  add(0.5, nil, function() camera.setMode(camera.MODE.ThirdPerson) end)
  -- A bullet, and then the facão, find it elsewhere: the facão just as it has
  -- set out again, a step from the spot it left.
  for k, way in ipairs({ { 'shot', shootAt }, { 'strike', strikeAt } }) do
    local P, moved, air
    add(1.0, function() go(V.enuOf(self, quarry), where()) end)
    if k == 2 then add(6.0, nil, nil, function() return nearest(where(), one.spotsEN) > 1.05 end) end
    add(2.6, function() P = where() way[2](id) end, function()
      check(way[1] .. '-elsewhere-' .. id, moved and moved > 3 and air and air < 1.4 and not dead(id)
        and types.Actor.stats.dynamic.health(objects[id]).current == types.Actor.stats.dynamic.health(objects[id]).base,
        ('moved=%.1f m in %.2f s, off a spot=%.1f m'):format(moved or -1, air or -1, nearest(where(), one.spotsEN)))
    end, function()
      local d = nearest(where(), { P })
      if d > (moved or 0) + 0.3 then moved, air = d, t - stepStart end
      if k == 1 and not aloft and d > 2 then aloft = true shot('mantis-leap') end
      return false
    end)
  end
  -- Whoever walks up to it.
  local P, moved
  add(4.0, function()
    P = where()
    local a, b = objects[id].position, self.position
    local dx, dy = a.x - b.x, a.y - b.y
    local l = math.sqrt(dx * dx + dy * dy)
    go({ P[1] - dx / l * 4, P[2] - dy / l * 4, 0 }, P)
  end, function()
    check('not-near-' .. id, moved and moved > 3, ('moved=%.1f m, away=%.1f m'):format(moved or -1, from()))
    check('clear-' .. id, nearest(where(), marks) > 9, ('nearest mark=%.1f m'):format(nearest(where(), marks)))
    check('unsaid-' .. id, harmlessLine == nil and said() == was and health() == before,
      ('line=%s said=%s was=%s health=%s'):format(tostring(harmlessLine), said(), was, tostring(health())))
  end, function() moved = math.max(moved or 0, nearest(where(), { P })) return false end)
end

harmlessSteps = function()
  for _, one in ipairs(HARMLESS) do
    if one.species == 'mantis' then mantisSteps(one) else butterflySteps(one) end
  end
end
-- After a knockout, each is as it was at first, an ended butterfly too.
harmlessAgain = function()
  for _, one in ipairs(HARMLESS) do
    add(1.5, function() byPlace((one.nodesEN or one.spotsEN)[1], 9) end, function()
      check('again-' .. one.id, theOne(one) ~= nil)
    end)
  end
end

-- BE05: a bee's sting, taken.
local function stingSteps(id)
  local want = Pe.stat(quarry, LEVEL, 'bee', 'hitDamage')
  local before, lost, at, fell
  lureSteps(id)
  add(25.0, function() before = health() end, function()
    check('sting-' .. id, lost == want, ('lost=%s want=%s'):format(tostring(lost), tostring(want)))
    check('dies-of-it-' .. id, fell and dead(id) and not heard(id, 'ds_bee_hum'),
      ('fell=%s after=%.1f s'):format(tostring(fell), fell and fell - at or -1))
    whole()
  end, function()
    if not lost and health() < before then lost, at = before - health(), t end
    if lost and not fell and dead(id) then fell = t end
    return fell ~= nil and t - fell > 1.5
  end)
  pictureSteps(id, 'stung')
end

-- To the side that is clear, as a player would: a tree beside the surveyor
-- stops a dodge short of the blow's reach.
local DODGE_CLEAR_M = 3.2
local function clearSide()
  local U = ENU.UNITS_PER_METRE
  for _, side in ipairs({ 1, -1 }) do
    local way = self.rotation:apply(util.vector3(side * DODGE_CLEAR_M * U, 0, 0))
    -- Three rays, as wide as the surveyor.
    local blocked
    for _, off in ipairs({ -0.3, 0, 0.3 }) do
      local from = self.position + self.rotation:apply(util.vector3(0, off * U, 0)) + util.vector3(0, 0, 0.9 * U)
      local r = nearby.castRay(from, from + way, { ignore = self })
      blocked = blocked or r.hit and (('%s at %.1f m'):format(r.hitObject and r.hitObject.recordId or 'ground', (r.hitPos - from):length() / U))
    end
    if not blocked then return side end
    log('dodge %s blocked by %s', side == 1 and 'right' or 'left', blocked)
  end
  return 1
end

-- BE06: the cricket, from the refuge and then before it.
local function leapSteps(id)
  local kind = 'cricket'
  local reach, want = Pe.stat(quarry, LEVEL, kind, 'leapM'), Pe.stat(quarry, LEVEL, kind, 'hitDamage')
  local chirps, was = 0, false
  add(8.0, nil, function()
    check('chirps-' .. id, chirps >= 3 and not hunting(modes[id]), ('chirps=%d mode=%s'):format(chirps, tostring(modes[id])))
  end, function()
    local now = heard(id, 'ds_cricket_chirp')
    if now and not was then chirps = chirps + 1 end
    was = now
    return false
  end)
  lureSteps(id)
  -- Its leaps, each { from, t0, length, quiet, lost, dodge }: the first dodged as it
  -- takes off, the second, from where that left the Surveyor, waited for. It
  -- stands still while it gathers itself, so what moves it then is a leap: a
  -- short one is slow, as every leap takes the same time.
  local leaps, air, at0, tAt = {}, nil, nil, nil
  local LEAP_S = Pe.stat(quarry, LEVEL, kind, 'leapSeconds')
  add(30.0, function() at0, dodgeFor, dodged, sidestep = nil, nil, nil, nil end, function()
    local a, b = leaps[1], leaps[2]
    check('leaps-' .. id, a and b and a.length > 3 and a.length <= reach + 0.6 and b.length > 0.8 and b.length < a.length,
      ('first=%.1f m in %.2f s, second=%.1f m'):format(a and a.length or -1, a and a.t1 or -1, b and b.length or -1))
    check('leap-dodged-' .. id, a and a.dodge and a.dodge > 2 and a.lost == 0, ('dodge=%.2f m lost=%s'):format(a and a.dodge or -1, tostring(a and a.lost)))
    check('leap-lands-' .. id, b and b.lost == want, ('lost=%s want=%s'):format(tostring(b and b.lost), tostring(want)))
    check('silent-' .. id, a and b and a.quiet and b.quiet)
  end, function()
    local o = objects[id]
    if not (o and o:isValid()) then return false end
    local p = o.position
    local speed = at0 and t > tAt and (p - at0):length() / ENU.UNITS_PER_METRE / (t - tAt) or 0
    at0, tAt = p, t
    if not air and modes[id] == 'attack' and speed > (#leaps == 0 and 2 or 1) then
      air = { from = p, t0 = t, quiet = true, health = health() }
      if #leaps == 0 then
        sidestep = 0
        self.controls.movement, self.controls.sideMovement = 0, clearSide()
        input.activateTrigger('Jump')
      end
    end
    if not air then return #leaps >= 2 end
    air.length = (p - air.from):length() / ENU.UNITS_PER_METRE
    -- The first metre was gone when the leap was seen, and it may chirp again as it comes down.
    if t - air.t0 < LEAP_S - 0.35 then air.quiet = air.quiet and not heard(id, 'ds_cricket_chirp') end
    if speed > 0.5 then air.t1 = t - air.t0 end
    if t - air.t0 > LEAP_S + 0.6 then
      air.lost, air.dodge = air.health - health(), sidestep
      leaps[#leaps + 1], air, at0 = air, nil, nil
    end
    return #leaps >= 2
  end)
  add(3.0, function() strikeAt(id) end, function()
    check('one-strike-' .. id, dead(id) and not heard(id, 'ds_cricket_chirp'))
    whole()
  end)
  pictureSteps(id, 'cricket-dead')
end

-- A creature walking a leg of its round with more than leftM of it to go, and
-- the leg's direction: nil at a corner, where it is about to turn.
local function onLeg(id, leftM)
  local c, nodes = creature(id), nil
  for _, p in ipairs(quarry.layout.patrols) do if p.id == id then nodes = p.nodesM end end
  if not c then return end
  for i, b in ipairs(nodes) do
    local a = nodes[(i - 2) % #nodes + 1]
    local lx, ly = b[1] - a[1], b[2] - a[2]
    local l = math.sqrt(lx * lx + ly * ly)
    local ux, uy = lx / l, ly / l
    local on, off = (c.at[1] - a[1]) * ux + (c.at[2] - a[2]) * uy, (c.at[1] - a[1]) * uy - (c.at[2] - a[2]) * ux
    if c.front[1] * ux + c.front[2] * uy > 0.95 and math.abs(off) < 3 and l - on > leftM then return c, ux, uy, l - on end
  end
end

-- BE07: the fly's smell. The Surveyor stands this many metres in front of it,
-- where it sees them and comes: from behind, it would walk its round away. So
-- the steps start while it has FLY_LEG_M of a leg to go: one placed by where
-- it faced before a corner ends up behind it.
local FLY_LEG_M = 8
local function beforeFly(id, dM)
  local a = creature(id)
  if not a then return end
  go({ a.at[1] + a.front[1] * dM, a.at[2] + a.front[2] * dM, a.at[3] }, a.at)
end
local function smellSteps(id)
  local harm, reach = Pe.stat(quarry, LEVEL, 'fly', 'hitDamage'), Pe.stat(quarry, LEVEL, 'fly', 'smellM')
  local Sm = interfaces.DatumSmell
  local before, since
  local function smells() return Sm.view().on and interfaces.DatumHud.view().smell ~= '' end
  add(25.0, nil, function()
    local _, _, _, left = onLeg(id, 0)
    log('fly %s starts with %.1f m of its leg to go', id, left or -1)
  end, function()
    poll('fly')
    return onLeg(id, FLY_LEG_M) ~= nil
  end)
  add(6.0, function() before, since = health(), nil beforeFly(id, reach - 2.5) end, function()
    local lost, s = before - health(), since and t - since or 0
    check('smell-' .. id, smells() and Sm.view().alpha > 0.5 and heard(id, 'ds_fly_buzz'),
      ('on=%s word=%s green=%.2f buzz=%s'):format(tostring(Sm.view().on), interfaces.DatumHud.view().smell, Sm.view().alpha,
        tostring(heard(id, 'ds_fly_buzz'))))
    check('smell-harm-' .. id, lost >= 2 * harm and lost % harm == 0 and lost <= harm * s, ('lost=%s in %.1f s'):format(tostring(lost), s))
  end, function()
    if not since and Sm.view().on then since = t shot('smell') end
    return since ~= nil and t - since > 4.2
  end)
  add(1.5, function() Sm.set('off') end, function()
    check('smell-green-off-' .. id, smells() and Sm.view().alpha == 0, ('word=%s green=%.2f'):format(interfaces.DatumHud.view().smell, Sm.view().alpha))
    shot('smell-off')
  end)
  add(1.2, nil, function()
    Sm.set('full')
    ask('fly')
  end)
  pictureSteps(id, 'fly')
  add(1.2, function() beforeFly(id, reach + 6) end, function() before = health() end)
  add(2.0, nil, function()
    check('smell-reach-' .. id, not Sm.view().on and interfaces.DatumHud.view().smell == '' and health() == before,
      ('on=%s health=%s/%s'):format(tostring(Sm.view().on), tostring(health()), tostring(before)))
    ask('fly')
  end)
  add(0.3)
  add(2.5, function() beforeFly(id, 2.5) end, function()
    check('smell-again-' .. id, smells())
    strikeAt(id)
  end)
  add(1.2, nil, function() before = health() end)
  add(2.5, nil, function()
    check('smell-ends-' .. id, dead(id) and not smells() and health() == before and not heard(id, 'ds_fly_buzz'),
      ('dead=%s on=%s health=%s/%s'):format(tostring(dead(id)), tostring(Sm.view().on), tostring(health()), tostring(before)))
    whole()
  end)
end

-- C7.4, BE04: the termite. A place 9 m ahead of it on its round and 3.5 m to
-- the side, with the leg going on far enough past it.
local PASS_AHEAD_M, PASS_SIDE_M = 9, 3.5
local function wayside(id)
  local c, ux, uy = onLeg(id, PASS_AHEAD_M + 8)
  if not c then return end
  return { c.at[1] + ux * PASS_AHEAD_M + uy * PASS_SIDE_M, c.at[2] + uy * PASS_AHEAD_M - ux * PASS_SIDE_M, c.at[3] }, { ux, uy }
end
local function blowsOf(id)
  local n = 0
  for _, b in ipairs(blows) do if b.id == id then n = n + 1 end end
  return n
end
local function termiteSteps(id)
  local knocks, was, bowed, by, way, nearest, past, before = 0, false, false, nil, nil, math.huge, nil, nil
  add(120.0, nil, function() go(by or { 0, 0, 0 }, creature(id).at) end, function()
    poll('termite')
    by, way = wayside(id)
    return by ~= nil
  end)
  -- It comes past and goes on, knocking as it goes, and never knows.
  add(45.0, nil, function()
    check('passes-' .. id, past ~= nil and past > 6 and nearest < 5.5 and modes[id] == 'patrol',
      ('nearest=%.1f m past=%.1f m mode=%s'):format(nearest, past or -1, tostring(modes[id])))
    check('knocks-' .. id, knocks >= 2 and bowed, ('knocks=%d head=%s'):format(knocks, tostring(bowed)))
  end, function()
    local o = objects[id]
    if not (o and o:isValid()) then return false end
    local now = heard(id, 'ds_termite_knock')
    if now and not was then knocks = knocks + 1 end
    was = now
    bowed = bowed or require('openmw.animation').isPlaying(o, 'knock')
    local X, P = V.enuOf(o, quarry), V.enuOf(self, quarry)
    nearest = math.min(nearest, math.sqrt((X[1] - P[1]) ^ 2 + (X[2] - P[2]) ^ 2))
    past = (X[1] - P[1]) * way[1] + (X[2] - P[2]) * way[2]
    if past > -1.5 and not shotAt then shotAt = { key = 'termite', at = t } shot('termite-passes') end
    return past > 7 and knocks >= 2
  end)
  -- A run, away from it: it answers and comes.
  add(1.4, function()
    before = health()
    interfaces.Controls.overrideMovementControls(true)
    self.controls.movement, self.controls.run = 1, true
  end, function()
    self.controls.movement = 0
    interfaces.Controls.overrideMovementControls(false)
    ask('ran')
  end)
  add(1.0, nil, function()
    local c = cueOf(id, false)
    check('comes-' .. id, modes[id] == 'pursue' and c ~= nil and c.cue == 'ROLL', ('mode=%s cue=%s'):format(tostring(modes[id]), tostring(c and c.cue)))
    -- Aside, without a step.
    local P = V.enuOf(self, quarry)
    by = { P[1] + way[2] * 6, P[2] - way[1] * 6, P[3] }
    go(by, P)
  end)
  add(40.0, nil, function()
    check('gives-up-' .. id, not hunting(modes[id]) and blowsOf(id) == 0 and health() == before,
      ('mode=%s blows=%d health=%s/%s'):format(tostring(modes[id]), blowsOf(id), tostring(health()), tostring(before)))
  end, function() return t - stepStart > 3 and not hunting(modes[id]) end)
end

-- BE10: a cockroach that has seen the Surveyor is led down to the refuge, who
-- keeps farther ahead of it than it can see: LEADS times at least, round the refuge
-- once near it (inside it they would be protected). They wait for it where no
-- other creature is near: a termite on its round walks a dozen metres by then.
local LEAD_BEYOND_M, LEAD_NEAR_M, LEADS, LEAD_CLEAR_M = 7, 20, 3, 18
local function leadSteps(id)
  local leadM = Pe.stat(quarry, LEVEL, 'cockroach', 'sightM') + LEAD_BEYOND_M
  local leads = 0
  local function clear(e, n)
    for other, o in pairs(objects) do
      if other ~= id and o:isValid() and not dead(other) then
        local A = V.enuOf(o, quarry)
        if (A[1] - e) ^ 2 + (A[2] - n) ^ 2 < LEAD_CLEAR_M ^ 2 then return false end
      end
    end
    return true
  end
  local function ahead(X)
    local toward, at = math.atan2(-X[2], -X[1]), nil
    for k = 0, 12 do
      for _, a in ipairs({ toward + k * math.pi / 12, toward - k * math.pi / 12 }) do
        local e, n = X[1] + leadM * math.cos(a), X[2] + leadM * math.sin(a)
        if e * e + n * n > (quarry.clearing.radiusM + 3) ^ 2 then
          at = at or { e, n, 0 }
          if clear(e, n) then return { e, n, 0 } end
        end
      end
    end
    return at
  end
  local lost, farthest, last, before = false, 0, nil, nil
  add(150.0, function() before, last = health(), nil end, function()
    check('follows-' .. id, not lost and farthest > Pe.stat(quarry, LEVEL, 'cockroach', 'sightM') and health() == before,
      ('mode=%s farthest=%.0f m health=%s/%s'):format(tostring(modes[id]), farthest, tostring(health()), tostring(before)))
  end, function()
    local o = objects[id]
    if not (o and o:isValid()) then return false end
    local X, P = V.enuOf(o, quarry), V.enuOf(self, quarry)
    local d, far = math.sqrt((X[1] - P[1]) ^ 2 + (X[2] - P[2]) ^ 2), math.sqrt(X[1] ^ 2 + X[2] ^ 2)
    if t - stepStart > 0.5 and not hunting(modes[id]) then lost = true end
    if last and t - last > 0.5 then farthest = math.max(farthest, d) end
    if lost then return true end
    if not last or (d < LEAD_NEAR_M and t - last > 1) then
      if leads >= LEADS and far < leadM + quarry.clearing.radiusM + 3 then return true end
      last, leads = t, leads + 1
      go(ahead(X), X)
    end
    return false
  end)
  refugeSteps(id)
end

-- C7.6, BE17: the mission's nth hiding place, with a creature behind the
-- Surveyor: in by one gap; in the middle, out of its reach; it comes to that
-- gap, not through it, and gives up (the cockroach waits there, and is at the
-- other gap once the Surveyor is nearer to that one); and out by the other.
local HIDE_LEAD_M, HIDE_WAIT_S, HIDE_GONE_S, HIDE_GONE_M = 12, 25, 45, 6
local Hide = require('domain.hide')
local function hideSteps(id, nth)
  local hide = quarry.layout.hides and quarry.layout.hides[nth or 1]
  if not hide then return end
  local label = hide.id .. '-' .. id
  local stays = Pe.species(quarry, id) == 'cockroach'
  local before, least, way, late, from, noiseAt
  local function here() return V.enuOf(self, quarry) end
  local function apart(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) end
  local function where() return V.enuOf(objects[id], quarry) end
  -- Walks the points of `way` one after another; whether it is at the last. A
  -- point is passed once within 0.25 m of it, or beyond it on the way there: at
  -- the probe's 7 frames per second a running step is longer than that circle.
  local function walk()
    local goal = way[1]
    if not goal then self.controls.movement, self.controls.run = 0, false return true end
    local P = here()
    way.from = way.from or P
    local past = (P[1] - goal[1]) * (goal[1] - way.from[1]) + (P[2] - goal[2]) * (goal[2] - way.from[2]) > 0
    if apart(P, goal) < 0.25 or past and apart(P, goal) < 1 then way.from = goal table.remove(way, 1) return #way == 0 end
    local d = (V.yawTowards(here(), goal) - self.rotation:getYaw() + math.pi) % (2 * math.pi) - math.pi
    self.controls.yawChange = math.max(-0.3, math.min(0.3, d))
    self.controls.movement, self.controls.run = math.abs(d) < 0.3 and 1 or 0, not Hide.inside(hide, here(), 0.3)
    return false
  end
  local function watch()
    poll('hide')
    local d = apart(where(), hide.positionM)
    if t - stepStart > 0.3 then
      local x, y = Hide.toLocal(hide, where())
      least = math.min(least, math.max(math.abs(x) - Hide.LENGTH_M / 2, math.abs(y) - Hide.WIDTH_M / 2))
    end
    return d
  end
  local function outside() return least > 0 end
  -- Its end wall with the first gap, and what stands before it, from without.
  local function fromWithout()
    local eye, gap = Hide.fromLocal(hide, -Hide.LENGTH_M / 2 - 3.8, 2.0), Hide.gap(hide, 1)
    camera.setMode(camera.MODE.Static)
    local e = V.toEngine({ eye[1], eye[2], hide.positionM[3] + 2.2 }, quarry)
    camera.setStaticPosition(util.vector3(e[1], e[2], e[3]))
    camera.setYaw(V.yawTowards(eye, gap))
    camera.setPitch(math.atan2(1.2, apart(eye, gap)))
  end
  local seen = {}
  -- Put down 2 m before the first gap, the creature further back. The engine
  -- lets one stand until it has the ground's mesh there: it is given steps to
  -- hear until it is on its way.
  add(60.0, function()
    interfaces.Controls.overrideMovementControls(true)
    restHealth()
    least, late, from, noiseAt = math.huge, nil, nil, t
    local face = Hide.gap(hide, 1)
    go(Hide.gap(hide, 1, 2), face)
    core.sendGlobalEvent('DatumM1Place', { id = id, at = Hide.gap(hide, 1, 2 + HIDE_LEAD_M), towards = face })
  end, nil, function()
    if t - stepStart < 1.0 then return false end
    from = from or where()
    if t - noiseAt > 1.5 then
      noiseAt = t
      core.sendGlobalEvent('DatumNoise', { kind = 'run', at = here() })
    end
    return hunting(modes[id]) and apart(where(), from) > 1
  end)
  add(12.0, function()
    least = math.huge
    way = { Hide.gap(hide, 1, 0.8), Hide.gap(hide, 1, -0.9), { hide.positionM[1], hide.positionM[2] } }
  end, function()
    check('hide-in-' .. label, Hide.inside(hide, here()) and apart(here(), hide.positionM) < 0.5,
      ('at=%.2f m from the middle mode=%s'):format(apart(here(), hide.positionM), tostring(modes[id])))
  end, function() watch() return walk() end)
  add(HIDE_WAIT_S, function() before = health() self.controls.movement = 0 end, function()
    camera.setMode(camera.MODE.ThirdPerson)
    local d = apart(where(), Hide.gap(hide, 1))
    if stays then
      check('hide-waits-' .. label, hunting(modes[id]) and d < 1.6 and outside() and health() == before,
        ('mode=%s from the gap=%.2f m nearest the inside=%.2f m health=%s/%s'):format(tostring(modes[id]), d, least, tostring(health()), tostring(before)))
    else
      check('hide-out-of-reach-' .. label, late ~= nil and outside() and health() == before,
        ('mode=%s gave up after=%s nearest the inside=%.2f m health=%s/%s'):format(tostring(modes[id]), tostring(late and ('%.1f s'):format(late)), least, tostring(health()), tostring(before)))
    end
  end, function()
    local d = watch()
    if t - stepStart > 1 and d < 4 and not seen.within then seen.within = t shot('hide-' .. label:lower()) end
    if seen.within and t - seen.within > 0.9 and not seen.turned and apart(where(), Hide.gap(hide, 1)) < 1.8 then
      seen.turned = t
      fromWithout()
    end
    if seen.turned and t - seen.turned > 0.5 and not seen.without then
      seen.without = true
      shot('hide-' .. label:lower() .. '-from-without')
    end
    if not stays and least < 2 and not hunting(modes[id]) then late = late or t - stepStart return true end
    return stays and t - stepStart > 12
  end)
  if stays then
    -- Nearer to the other gap, though out of reach there too: it goes round.
    add(6.0, function()
      local x = 1.2
      way = { Hide.fromLocal(hide, x, 0) }
    end, nil, function() watch() return walk() end)
    add(HIDE_WAIT_S, nil, function()
      local d = apart(where(), Hide.gap(hide, 2))
      check('hide-round-' .. label, hunting(modes[id]) and d < 1.6 and outside() and health() == before,
        ('mode=%s from the other gap=%.2f m nearest the inside=%.2f m health=%s/%s'):format(tostring(modes[id]), d, least, tostring(health()), tostring(before)))
    end, function() watch() return apart(where(), Hide.gap(hide, 2)) < 1.3 end)
  end
  if not stays then
    -- It walks off to its patrol. Until then it is by the walls, and comes to
    -- whichever gap the Surveyor shows in.
    add(HIDE_GONE_S, nil, function()
      local d = apart(where(), hide.positionM)
      check('hide-left-alone-' .. label, modes[id] == 'patrol' and d > HIDE_GONE_M and outside() and health() == before,
        ('mode=%s at=%.1f m after=%.1f s nearest the inside=%.2f m'):format(tostring(modes[id]), d, t - stepStart, least))
    end, function() return watch() > HIDE_GONE_M and modes[id] == 'patrol' end)
  end
  -- Out by the gap the creature is not at.
  add(12.0, function()
    local at = stays and 1 or apart(where(), Hide.gap(hide, 1)) > apart(where(), Hide.gap(hide, 2)) and 1 or 2
    way = { Hide.gap(hide, at, -0.9), Hide.gap(hide, at, 0.8), Hide.gap(hide, at, 2.5) }
  end, function()
    self.controls.movement = 0
    interfaces.Controls.overrideMovementControls(false)
    check('hide-out-' .. label, not Hide.inside(hide, here(), 1.5), ('at=%.2f m from the middle'):format(apart(here(), hide.positionM)))
  end, function() watch() return walk() end)
  -- The cockroach gives up only when the refuge protects the Surveyor.
  refugeSteps(id, not stays and 'near' or nil)
end

local function creaturesSteps()
  startSteps()
  baseSteps()
  if HAS_BAGS and not CANDIDATES then supplySteps() end
  -- Their patrols, while the base sets up and after, for the heights: in the
  -- quarry the winged mutant (R1) walks the terraces and the rim and the ant
  -- (F1) the pit floor; on the flats W1 walks the willow ditch and A1 the
  -- reeds, neither in the water.
  if WATCH[MISSION] then add(2.0, function() go(WATCH[MISSION], B) end) end
  -- The engine stands a creature until it has built the navigation mesh under
  -- it, the far ones last, and on a busy machine that has taken over 50 s: the
  -- watch begins once they walk.
  local function walking(ids)
    return function()
      poll('patrols')
      for _, id in ipairs(ids) do
        local c = creature(id)
        if not (c and (c.walked or 0) > 5) then return false end
      end
      return true
    end
  end
  local others = WING and { WING } or { TERMITE, COCKROACH }
  local all = packOf(ANT)
  for _, id in ipairs(others) do all[#all + 1] = id end
  add(120.0, nil, function() ask('watch') end, walking(WATCH_ANT[MISSION] and others or all))
  add(20.0, nil, function() ask('patrols') end, function() poll('patrols') return false end)
  if WATCH_ANT[MISSION] then
    add(2.0, function() go(WATCH_ANT[MISSION], B) end)
    add(120.0, nil, nil, walking(packOf(ANT)))
    add(14.0, nil, function() ask('patrols') end, function() poll('patrols') return false end)
  end
  add(1.0, nil, function()
    local a, g = creature(ANT), GROUND[MISSION]
    check('species', a and a.species == 'mutant-ant' and a.record == wanted(ANT),
      ('%s=%s/%s'):format(ANT, tostring(a and a.species), tostring(a and a.record)))
    check('grounded', a and a.canFly == false, ('%s fly=%s'):format(ANT, tostring(a and a.canFly)))
    for _, id in ipairs(others) do
      local w = creature(id)
      local want = id == TERMITE and 'termite' or id == COCKROACH and 'cockroach' or BEE and 'bee' or 'winged-mutant'
      check('species-' .. id, w and w.species == want and w.record == wanted(id), ('%s/%s'):format(tostring(w and w.species), tostring(w and w.record)))
      check('grounded-' .. id, w and w.canFly == false and w.canWalk == true, ('fly=%s walk=%s'):format(tostring(w and w.canFly), tostring(w and w.canWalk)))
      check('ground-' .. id, w and w.lo and (g[want] or g.wing)(w) and w.walked > 10,
        ('lo=%s hi=%s walked=%s'):format(tostring(w and w.lo), tostring(w and w.hi), tostring(w and w.walked)))
    end
    check('ground-' .. ANT, a and a.hi and g.ant(a) and a.walked > 10,
      ('lo=%s hi=%s walked=%s'):format(tostring(a and a.lo), tostring(a and a.hi), tostring(a and a.walked)))
    -- BE14: the pack kept together on its patrol.
    for _, id in ipairs(packOf(ANT)) do
      if id ~= ANT then
        local m = creature(id)
        check('pack-together-' .. id, m and m.apart and m.apart < 7 and m.walked > 10,
          ('apart=%s walked=%s'):format(tostring(m and m.apart), tostring(m and m.walked)))
        -- BE15: in a look of its own.
        check('pack-look-' .. id, m and m.record == wanted(id) and m.record ~= a.record, 'record=' .. tostring(m and m.record))
      end
    end
    shot('patrols')
  end)
  -- C7.3: every creature of the level, of its kind and its look.
  add(0.1, nil, function()
    for _, id in ipairs(Pe.population(quarry, LEVEL)) do
      local c = creature(id)
      check('kind-' .. id, c and c.species == Pe.species(quarry, id) and c.record == wanted(id) and c.canFly == false
        and c.health == Pe.stat(quarry, LEVEL, c.species, 'creatureHealth'),
        ('%s/%s health=%s'):format(tostring(c and c.species), tostring(c and c.record), tostring(c and c.health)))
    end
  end)
  -- The pack on its patrol, seen from its side.
  add(1.5, function()
    local o = objects[ANT]
    if o and o:isValid() then watchFrom(o, 7, 2.4) end
  end, function() shot('pack-patrol') end)
  add(1.0, nil, function() camera.setMode(camera.MODE.ThirdPerson) end)
  if TERMITE then termiteSteps(TERMITE) end
  -- QU06, RF07: the winged mutant rattles on sighting, rattles in its
  -- wind-up, the blow dodged. The cockroach the same, with its hiss.
  local first, sound = WING or COCKROACH, WING and 'RATTLE' or 'HISS'
  lureSteps(first, true)
  add(1.0, nil, function()
    local c = cueOf(first, false)
    if BEE then check('hums-' .. first, c == nil and heard(first, 'ds_bee_hum'), 'cue=' .. tostring(c and c.cue)) return end
    check(sound:lower() .. '-sighted', c ~= nil and c.cue == sound, 'cue=' .. tostring(c and c.cue))
  end)
  if COCKROACH then
    -- Heard on its way: its legs are still as soon as it draws back for a blow.
    add(3.0, nil, function() check('drags-' .. COCKROACH, heard(COCKROACH, 'ds_cockroach_drag'), 'mode=' .. tostring(modes[COCKROACH])) end,
      function() return heard(COCKROACH, 'ds_cockroach_drag') end)
    pictureSteps(COCKROACH, 'cockroach')
  end
  -- The blow, dodged as it winds up; its health read once it would have landed.
  add(60.0, nil, function()
    local c = cueOf(first, true)
    if not BEE then check(sound:lower() .. '-windup', c ~= nil and c.cue == sound, 'cue=' .. tostring(c and c.cue)) end
    check('dodged', dodged ~= nil and health() == healthAtDodge,
      ('dodged=%s health=%s/%s'):format(tostring(dodged), tostring(health()), tostring(healthAtDodge)))
    dodgeFor = nil
  end, function() return dodged ~= nil and t - dodged > 1.2 and (health() >= healthAtDodge or dodgeTries >= DODGE_TRIES) end)
  -- OR12: E by the outsider while it hunts: her warning, and no window.
  if OU then
    add(0.6, function() go({ OU.positionM[1] - 1.9, OU.positionM[2] - 0.4, OU.positionM[3] }, OU.positionM) end)
    add(1.5, act, function()
      check('outsider-warns', outsider.OUTSIDER_WARNED == 1 and not outsider.TALK_STARTED and not interfaces.DatumTalk.view().open
        and linesShown['story.outsider.' .. OU.id .. '.warning'] == true,
        ('warned=%s started=%s mode=%s'):format(tostring(outsider.OUTSIDER_WARNED), tostring(outsider.TALK_STARTED), tostring(modes[first])))
      shot('dalva-warns')
    end)
  end
  if COCKROACH then leadSteps(COCKROACH) else refugeSteps(WING) end
  -- C7.3: the kinds with a way of their own.
  if BEE then
    stingSteps(BEE)
    add(1.0, function() go(quarry.checkpointSpawnM, quarry.clearing.centerM) end)
  end
  if medium('cricket') and not BEE then
    leapSteps(medium('cricket'))
    add(1.0, function() go(quarry.checkpointSpawnM, quarry.clearing.centerM) end)
  end
  if medium('fly') and MISSION == 'flats-04' then
    smellSteps(medium('fly'))
    add(1.0, function() go(quarry.checkpointSpawnM, quarry.clearing.centerM) end)
  end
  -- QU07, RF07: the ant as Relay Valley's ants, with no cue.
  lureSteps(ANT)
  packSteps(ANT)
  -- A pack is met anywhere on its round, and most of a round lies beyond the
  -- cells in play from the refuge or the watch point.
  refugeSteps(ANT, 'near')
  -- C7.6: into hiding from an ant, and where there is one from the cockroach.
  hideSteps(ANT)
  if COCKROACH then hideSteps(COCKROACH, 2) end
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

restHealth = function()
  local h = types.Actor.stats.dynamic.health(self)
  if HARD then h.current = h.base end
end

-- C6.1: the second pair, out on Hard: its species, record and ground (within
-- 4 m of its patrol's heights, or of the Surveyor's while it hunted them: R1
-- goes down to the quarry's snare T37, 6 m below its patrol, for its catch;
-- or of the place it walked away to once they were in the refuge),
-- and walking once the surveyor is near.
local function rangeOf(p)
  local lo, hi = math.huge, -math.huge
  for _, n in ipairs(p.nodesM) do lo, hi = math.min(lo, n[3]), math.max(hi, n[3]) end
  return lo, hi
end
local function hardCreatureSteps()
  add(1.0, function() ask('hard') end, function()
    for _, p in ipairs(quarry.layout.patrols) do
      local c = creature(p.id)
      check('stats-' .. p.id, c and c.species == p.species and c.health == Pe.stat(quarry, LEVEL, p.species, 'creatureHealth')
        and c.record == wanted(p.id) and c.canFly == false,
        ('species=%s record=%s health=%s'):format(tostring(c and c.species), tostring(c and c.record), tostring(c and c.health)))
    end
  end)
  -- The blow to dodge is the first winged mutant's (in the orchard the first
  -- ladybug's), which comes alone (one of a pack is not all there is to dodge);
  -- a pack comes with its first ant.
  for _, p in ipairs(quarry.layout.patrols) do if not p.pack then
    add(0.2, restHealth)
    lureSteps(p.id, p.id == DODGED)
    if p.id == DODGED then
      add(60.0, nil, function()
        check('dodged', dodged ~= nil and health() == healthAtDodge,
          ('dodged=%s health=%s/%s'):format(tostring(dodged), tostring(health()), tostring(healthAtDodge)))
        dodgeFor = nil
      end, function()
        return dodged ~= nil and t - dodged > 1.2 and (health() >= healthAtDodge or dodgeTries >= DODGE_TRIES)
      end)
    end
    if p.id ~= DODGED then packSteps(p.id) end
    -- One that never loses its prey is led to the refuge.
    if p.species == 'cockroach' then leadSteps(p.id) else refugeSteps(p.id, 'near') end
  end end
  add(1.0, function() ask('hard-end') end, function()
    for _, p in ipairs(quarry.layout.patrols) do
      local c = creature(p.id)
      local lo, hi = rangeOf(p)
      if c and c.preyLo then lo, hi = math.min(lo, c.preyLo), math.max(hi, c.preyHi) end
      check('ground-' .. p.id, c and c.lo and c.walked > 3 and c.lo > lo - 4 and c.hi < hi + 4,
        ('lo=%s hi=%s nodes=%.1f..%.1f walked=%s'):format(tostring(c and c.lo), tostring(c and c.hi), lo, hi,
          tostring(c and c.walked)))
    end
    local tr = report and report.track or {}
    check('kept-out', (tr.samples or 0) > 0 and tr.bright == 0 and (tr.refugeM or 0) > quarry.clearing.radiusM,
      ('samples=%s bright=%s nearest=%s'):format(tostring(tr.samples), tostring(tr.bright), tostring(tr.refugeM)))
    if quarry.story then
      check('crew-clear', tr.crewM ~= nil and tr.crewM > quarry.story.creatureClearM,
        ('nearest=%s clear=%s'):format(tostring(tr.crewM), tostring(quarry.story.creatureClearM)))
    end
  end)
end

-- C6.1: Survival's snares. While one is walked into and its damage read, no
-- creature's blow lands: a bee's sting (60) in the same moment as a snare (40)
-- ends the Surveyor, and the scene is about the snare.
local untouched = false
interfaces.Combat.addOnHitHandler(function(attack)
  if not untouched then return end
  log('blow turned away of=%s', attack.attacker and attack.attacker.recordId or '-')
  return false
end)
local SNARE_FROM_M = 7.0
local function snareSteps()
  local trap = quarry.encounter.trap
  local armed = {}
  -- Every site is ground: put down at it, the surveyor stands at its height.
  for _, s in ipairs(quarry.layout.trapSites) do
    local beside = { s.centerM[1] + 2.5, s.centerM[2], s.centerM[3] }
    add(1.2, function() restHealth() go(beside, s.centerM) end, function() ask('site') end)
    add(0.6, nil, function()
      local h = report and report.here
      check('site-' .. s.id, h and near(h, beside, 0.6) and math.abs(h[3] - s.centerM[3]) < 2.0
        and h[3] > WATER_M - 0.2,
        ('at=%s want=%.1f'):format(h and ('%.1f,%.1f,%.1f'):format(h[1], h[2], h[3]) or '-', s.centerM[3]))
    end)
  end
  add(1.0, function() go(quarry.checkpointSpawnM, B) end)
  add(1.0, function() ask('snares') end, function()
    local s = report and report.snares or { armed = {}, draw = {}, waiting = {} }
    armed = s.armed
    check('snares-drawn', #armed == quarry.encounter.difficulties.survival.traps
      and table.concat(armed, ',') == table.concat(s.draw, ','), ('armed=%s draw=%s'):format(table.concat(armed, ','),
        table.concat(s.draw, ',')))
    check('snares-set', next(s.waiting) == nil and s.triggered == 0, 'triggered=' .. tostring(s.triggered))
  end)
  for k = 1, quarry.encounter.difficulties.survival.traps do
    local c, from, before, at0
    add(1.0, function()
      for _, s in ipairs(quarry.layout.trapSites) do if s.id == armed[k] then c = s.centerM end end
      -- From the side towards the refuge, whichever way the ground lies.
      local d = math.sqrt(c[1] ^ 2 + c[2] ^ 2)
      from = { c[1] - c[1] / d * SNARE_FROM_M, c[2] - c[2] / d * SNARE_FROM_M, c[3] }
      restHealth()
      snared = nil
      hunches[armed[k]] = nil
      go(from, c)
    end)
    add(9.0, function()
      restHealth()
      before = health()
      interfaces.Controls.overrideMovementControls(true)
      self.controls.movement, self.controls.run = 1, false
      untouched = true
    end, function()
      untouched = false
      at0 = V.enuOf(self, quarry)
      local lost = before - (snared and snared.health or before)
      check('hunch-' .. armed[k], hunches[armed[k]] ~= nil and hunches[armed[k]] > 0
        and hunches[armed[k]] <= 5.0,
        's=' .. tostring(hunches[armed[k]]))
      check('snared-' .. armed[k], snared ~= nil and snared.id == armed[k] and lost >= trap.damage - 0.01,
        ('id=%s lost=%.0f'):format(tostring(snared and snared.id), lost))
      if k == 1 then shot('snared') end
    end, function() return snared ~= nil and snared.health ~= nil end)
    -- Held, the walk still pressed.
    add(trap.immobiliseSeconds - 0.6, nil, function()
      local moved = math.sqrt((V.enuOf(self, quarry)[1] - at0[1]) ^ 2 + (V.enuOf(self, quarry)[2] - at0[2]) ^ 2)
      check('held-' .. armed[k], moved < 0.5, ('moved=%.2f'):format(moved))
      self.controls.movement = 0
      interfaces.Controls.overrideMovementControls(false)
      restHealth()
    end)
    add(1.5)
  end
  add(1.0, function() go(quarry.checkpointSpawnM, B) end, function() ask('snares-end') end)
  add(0.6, nil, function()
    local s = report and report.snares or {}
    check('snares-spent', s.triggered == quarry.encounter.difficulties.survival.traps and s.armed and #s.armed == 0,
      ('triggered=%s left=%s'):format(tostring(s.triggered), tostring(s.armed and #s.armed)))
  end)
end

local function hardSteps()
  startSteps()
  baseSteps()
  if SURVIVAL then snareSteps() end
  hardCreatureSteps()
  if CANDIDATES then
    add(0.1, function() surveying = true end)
    surveySteps(true)
  end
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
  if playCheck() or playTalk() or Records.frame() then return end
  if interfaces.UI.getMode() == 'Interface' and submitted then
    if not debriefAt then
      debriefAt = core.getRealTime()
      debriefSeen = true
      shot('debrief-' .. BASE:lower())
    elseif core.getRealTime() - debriefAt > 2.5 then
      debriefRoom = interfaces.DatumPlan.view().debriefRoom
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
  harmlessLine = key or harmlessLine
  if key and (key:find('^story%.outsider%.') or key:find('^story%.puzzle%.') or key:find('^story%.oldline%.')) then linesShown[key] = true end
end

-- The dodge, sideways, as a blow winds up within reach. On Hard the wind-up
-- is so short that on a slow machine's few frames it lands inside a dodge
-- begun at once, past its invulnerable part: begun a moment later (the wind-up
-- is seen a frame or two late too).
-- A frame there may be half that part, and on Medium too the dodge may begin
-- two frames after the key, so a blow taken is tried again, five
-- in all (at 55 frames a second none is: openmw.md, C6.1); the exact moments are tests/creature_spec.lua's and field_spec's.
local function watchDodge()
  if not dodgeFor or dodged then return end
  local o = objects[dodgeFor]
  if modes[dodgeFor] ~= 'attack' then windupSeen = nil end
  if modes[dodgeFor] == 'attack' and o and o:isValid() then
    local d = (o.position - self.position):length() / ENU.UNITS_PER_METRE
    if not windupSeen then windupSeen, healthAtDodge = t, health() end
    local wait = HARD and Pe.stat(quarry, LEVEL, Pe.species(quarry, dodgeFor), 'windupSeconds') - 0.5 or 0
    if d < 4 and t - windupSeen >= wait then
      dodged = t
      frames = 0
      dodgeTries = dodgeTries + 1
      local side = clearSide()
      self.controls.movement, self.controls.sideMovement = 0, side
      input.activateTrigger('Jump')
      log('dodge %s at %.2f m', side == 1 and 'right' or 'left', d)
    end
  end
end

local function onUpdate(dt)
  if dt <= 0 then return end
  t = t + dt
  if not built then
    if t < 1.0 or interfaces.UI.getMode() ~= nil then return end
    built = true
    if HARD then hardSteps() elseif MEDIUM then creaturesSteps() else surveySteps() end
    current, stepStart = 1, t
    if steps[1].start then steps[1].start() end
    return
  end
  if surveying or snared and snared.health then restHealth() end
  if keptUp then
    local h = types.Actor.stats.dynamic.health(self)
    h.current = h.base
  end
  if snared and not snared.health and t - snared.t > 0.1 then snared.health = health() end
  frames = frames + 1
  watchDodge()
  if dodged and t - dodged > 0.6 then self.controls.sideMovement = 0 end
  if dodgeFor and dodged and t - dodged > 1.2 and health() < healthAtDodge and dodgeTries < DODGE_TRIES then
    log('blow %d taken, again', dodgeTries)
    restHealth()
    dodged, windupSeen = nil, nil
    -- The sidestep took it out of the creature's sight: in front of it again.
    core.sendGlobalEvent('DatumM1Lure', { id = dodgeFor })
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
        if ev.outsiderId then outsider[ev.type] = (outsider[ev.type] or 0) + 1 end
        if ev.type == 'SUSPICION_GREW' then
          local ids = {}
          for _, m in ipairs(interfaces.DatumPlan.view().marks) do ids[#ids + 1] = m:match('^[^=]+') end
          marksBefore = table.concat(ids, ' ')
        end
        if ev.type == 'TRUTH_SEEN' then
          truthsSeen[ev.siteId] = (truthsSeen[ev.siteId] or 0) + 1
          -- C6.6: nothing is offered with a record still unseen.
          if ev.n and ev.n < ev.total then offeredEarly = offeredEarly or #interfaces.DatumJournal.view().offered > 0 end
        end
      end
    end,
    DatumCommandResult = function(r) lastResult = r end,
    DatumMissionSet = function(e) missionSet = e.missionId end,
    DatumRestored = function(e) if e.checkpoint then restored = e end end,
    DatumM1Report = function(r) report = r end,
    DatumDodge = function(e)
      if e.phase == 'end' and sidestep then sidestep = (self.position - e.from):length() / ENU.UNITS_PER_METRE end
      if not dodgeFor or e.phase ~= 'end' then return end
      log('dodged %s %.2f m in %.2f s and %d frames, health=%s', e.direction, (self.position - e.from):length() / ENU.UNITS_PER_METRE,
        e.seconds, frames, tostring(health()))
    end,
    DatumM1Mode = function(e)
      modes[e.id], objects[e.id] = e.mode, e.object
      if e.mode == 'attack' then blows[#blows + 1] = { id = e.id, t = t } end
    end,
    DatumHudHunch = function(e)
      for _, f in ipairs(e.fired or {}) do hunches[f.id] = f.s end
    end,
    -- The health read a moment later, once the player script has taken the damage.
    DatumSnared = function(e) snared = { id = e.trapId, t = t } end,
    DatumM1Cue = function(e) cues[#cues + 1] = e end,
  },
}
