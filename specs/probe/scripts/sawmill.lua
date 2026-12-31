-- C7.7 the open job's probe (tools/omw_probe.sh --sawmill B111): a new game
-- starts in Relay Valley, then the open job is started from B111
-- (DatumStartMission) on the level asked for, Medium by default; the one
-- creature is there on each (specs/sawmill.md#walkthrough-and-feature-acceptance).
-- - The spawn at 17:00 under an overcast sky, the base installed and active,
--   and the sawmill's views captured.
-- - OJ02: the creature asleep in its hollow, breathing; a walk by it does not
--   wake it.
-- - OJ03: from eight metres the tripod's line; with V01's reading the pouch's
--   two bullets, the two lines after each other, and the things gone.
-- - OJ04: that reading's roar and line; it reaches where the reading was
--   taken, and then walks its round.
-- - OJ05: shots and strikes leave its health as it was and set it after the
--   Surveyor. OJ06: a dodge in its wind-up escapes; its blow, taken, brings
--   the Surveyor down from full health, back to the checkpoint, where it
--   sleeps again and the things stand on the mark (OJ03).
-- - OJ07: in each kind of hiding place: it comes to a gap, never reaches the
--   middle, gives up and goes.
-- - OJ08: the four marks measured with it on its round, the report filed, and
--   the debrief with the job's own lines.
-- Its lines are DATUM_OJ.
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local input = require('openmw.input')
local camera = require('openmw.camera')
local nearby = require('openmw.nearby')
local util = require('openmw.util')
local interfaces = require('openmw.interfaces')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local Campaign = require('domain.campaign')
local Hide = require('domain.hide')
local S = require('domain.survey')
local Sky = require('domain.sky')

local okConf, LEVEL = pcall(require, 'scripts.mission1_level')
if not okConf then LEVEL = 'medium' end
local MISSION, ID = 'sawmill-11', 'N111'
local ENTRY = Campaign.entry(MISSION)
local job = require('domain.fixtures.' .. ENTRY.fixture)
local J = job.lastjob
local B, HOUR = job.base.markM, 17.0
local BED = job.layout.patrols[1].asleepM
local NODES = job.layout.patrols[1].nodesM
local ROUNDS = job.encounter.pistol.rounds
local U = ENU.UNITS_PER_METRE

local t = 0
local steps, current, stepStart = {}, 0, 0
local events, accepted, clues = {}, {}, {}
local lastResult, report, missionSet, restored = nil, nil, nil, nil
local hudLines = {}
local modes = {}
local bug = nil
local roared = false      -- heard as it rose from its sleep
local dodge = nil         -- the last dodge: { from, at, metres }
local submitted, debriefAt, debriefSeen, debriefRoom = false, nil, false, nil
local keptUp = true
local fails = {}
local built = false

local function log(fmt, ...) print(('DATUM_OJ ' .. fmt):format(...)) end
local function check(label, ok, detail)
  log('check %s ok=%s %s', label, tostring(ok), detail or '')
  if not ok then fails[#fails + 1] = label end
end
local function point(id) return S.findPoint(job, id).markM end
local function ask(label) report = nil core.sendGlobalEvent('DatumM1Ask', { label = label }) end
local function go(at, towards) core.sendGlobalEvent('DatumM1Teleport', { at = at, towards = towards }) end
local function act() lastResult = nil core.sendGlobalEvent('DatumSurveyAction', {}) end
local function shot(name) print('DATUM_SHOT oj-' .. name) end
local HOLD_S = 1.0       -- nothing moves while the wrapper takes the picture
local function dist(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) end
local function here() return V.enuOf(self, job) end
local function health() return types.Actor.stats.dynamic.health(self).current end
local function whole() local h = types.Actor.stats.dynamic.health(self) h.current = h.base end
local function rounds() return types.Actor.inventory(self):countOf('ds_pistol_round') end
local function hudCount(key) local n = 0 for _, k in ipairs(hudLines) do if k == key then n = n + 1 end end return n end
local function hudAt(key) for i, k in ipairs(hudLines) do if k == key then return i end end return 0 end
local function line(name) return 'story.' .. J.kind .. '.hud.' .. name end
local function hunting() return modes[ID] == 'pursue' or modes[ID] == 'attack' or modes[ID] == 'roar' end
local function add(dur, start, finish, until_)
  steps[#steps + 1] = { dur = dur, start = start, finish = finish, until_ = until_ }
end
local polled = 0
local function poll() if t - polled >= 0.5 then polled = t core.sendGlobalEvent('DatumM1Ask', { label = 'poll' }) end end
local function it() return report and report.antList and report.antList[1] end
local function creature()
  if bug and bug:isValid() then return bug end
  for _, a in ipairs(nearby.actors) do
    if a:isValid() and a.recordId:find('^ds_rhinoceros') then bug = a return a end
  end
end
local function where() local o = creature() return o and V.enuOf(o, job) end
local function put(at, towards) core.sendGlobalEvent('DatumM1Place', { id = ID, at = at, towards = towards }) end
local function noise(kind) core.sendGlobalEvent('DatumNoise', { kind = kind, at = here() }) end

-- A picture from `eye` (ENU, its height over the ground of the place looked at) towards `at`.
local function look(eye, at, upM)
  camera.setMode(camera.MODE.Static)
  local e = V.toEngine({ eye[1], eye[2], eye[3] }, job)
  camera.setStaticPosition(util.vector3(e[1], e[2], e[3]))
  camera.setYaw(V.yawTowards(eye, at))
  camera.setPitch(math.atan2(eye[3] - (at[3] + (upM or 0)), dist(eye, at)))
end
local function lookBack() camera.setMode(camera.MODE.ThirdPerson) end

-- On its round, and none of it within `m` of a place.
local function away(at, m)
  poll()
  local a = it()
  return a ~= nil and dist(a.at, at) > m and (a.now == 'patrol' or a.now == 'sleep')
end

local function startSteps()
  add(1.5, function() interfaces.DatumSettings.setLevel(LEVEL) end)
  add(4.0, function() core.sendGlobalEvent('DatumStartMission', { missionId = MISSION }) end)
  add(1.5, function() ask('start') end, function()
    local r = report or {}
    check('mission', r.missionId == MISSION and missionSet == MISSION and r.baseId == job.base.id and r.frameId == 'sawmill-enu',
      ('mission=%s base=%s'):format(tostring(r.missionId), tostring(r.baseId)))
    check('spawn', r.here and dist(r.here, job.spawnM) < 3.0)
    check('hour', r.hour and math.abs(r.hour - HOUR) < 0.05, ('hour=%.2f'):format(r.hour or -1))
    check('encounter', r.encounter == MISSION and r.ants == 1 and r.level == LEVEL,
      ('creatures=%s level=%s'):format(tostring(r.ants), tostring(r.level)))
    check('rounds', rounds() == ROUNDS, 'rounds=' .. rounds())
    local title = core.l10n('DS')('plan.map.title', { name = core.l10n('DS')(ENTRY.nameKey) })
    check('map-title', interfaces.DatumPlan.view().mapTitle == title, tostring(interfaces.DatumPlan.view().mapTitle))
    shot('spawn')
  end)
  for _, v in ipairs(V.views(job)) do
    add(3.0, function() go(v.at, v.towards) end, function() shot(v.id) end)
    add(1.0)
  end
end

local function baseSteps()
  add(2.0, function() go(B, point('V01')) end)
  add(2.0, function() act() end, function()
    check('install', events.BASE_DEPLOYED ~= nil, 'result=' .. tostring(lastResult and lastResult.reason))
  end)
  add(job.base.setupSeconds + 2.0, nil, function() check('active', events.BASE_ACTIVE ~= nil) end,
    function() return events.BASE_ACTIVE ~= nil end)
end

-- OJ02: from the mouth of the hollow, and a walk past it.
local function asleepSteps()
  local walkAt = { BED[1] - 11, BED[2] + 4, BED[3] }
  add(3.0, function() go(walkAt, BED) ask('asleep') end, function()
    local a = it()
    check('asleep', a and a.now == 'sleep' and dist(a.at, BED) < 1.5 and a.left == a.health,
      ('mode=%s off=%.2f m'):format(tostring(a and a.now), a and dist(a.at, BED) or -1))
    local o = creature()
    check('breathes', o ~= nil and core.sound.isSoundPlaying('ds_rhino_breath', o))
    shot('asleep')
  end)
  add(4.0, function()
    interfaces.Controls.overrideMovementControls(true)
    self.controls.movement, self.controls.run = 0.6, false
  end, function()
    self.controls.movement = 0
    interfaces.Controls.overrideMovementControls(false)
    ask('walked')
  end, function() return dist(here(), BED) < 6 end)
  add(1.0, nil, function()
    local a = it()
    check('walk-does-not-wake', a and a.now == 'sleep', ('mode=%s from=%.1f m'):format(tostring(a and a.now), dist(here(), BED)))
    look({ BED[1] - 7.5, BED[2] - 3.5, BED[3] + 2.6 }, BED, 1.2)
  end)
  add(1.0, nil, function() shot('asleep-near') end)
  add(1.5, nil, lookBack)
end

local function measure(id)
  add(2.0, function() go(point(id), B) end)
  add(Sky.dwellAt(job, id) + 3.0, function() if not accepted[id] then act() end end, function()
    check('observe-' .. id, accepted[id] == true, 'result=' .. tostring(lastResult and lastResult.reason))
  end, function() return accepted[id] == true end)
end

-- OJ03 and OJ04: his mark, and what comes for the reading.
local function hisMarkSteps(again)
  local V01 = point('V01')
  local tag = again and '-again' or ''
  if not again then
    add(2.5, function() go({ V01[1] + J.seenRadiusM + 2.5, V01[2] - 1, V01[3] }, V01) ask('before') end, function()
      check('tripod-not-seen-yet', events.TRIPOD_SEEN == nil and hudCount(line('tripod')) == 0)
    end)
  end
  add(4.0, function() go({ V01[1] + 4.2, V01[2] - 2.4, V01[3] }, V01) ask('things' .. tag) end, function()
    local lj = report and report.lastjob or { things = {} }
    local tr, po = lj.things.tripod, lj.things.pouch
    check('things' .. tag, tr and po and dist(tr.at, V01) < 0.05 and dist(po.at, J.pouchM) < 0.05 and not lj.taken and rounds() == ROUNDS,
      ('tripod=%s pouch=%s rounds=%d'):format(tostring(tr and tr.record), tostring(po and po.record), rounds()))
    check('tripod-line' .. tag, hudCount(line('tripod')) == 1, 'lines=' .. table.concat(hudLines, ','))
    look({ V01[1] + 2.1, V01[2] - 2.0, V01[3] + 1.7 }, V01, 0.9)
  end)
  if not again then
    add(1.0, nil, function() shot('tripod') end)
  end
  add(1.0, nil, lookBack)
  measure('V01')
  add(1.0, function() go(B, V01) ask('taken') end, function()
    local lj = report and report.lastjob or { things = {} }
    check('taken' .. tag, lj.taken == true and lj.things.tripod == nil and lj.things.pouch == nil and rounds() == ROUNDS + J.rounds,
      ('taken=%s rounds=%d'):format(tostring(lj.taken), rounds()))
  end)
  add(20.0, nil, function()
    local a, b, c = hudAt(line('taken')), hudAt(line('kept')), hudAt(line('comes'))
    check('lines' .. tag, a > 0 and b == a + 1 and c > b and hudCount(line('taken')) == 1 and hudCount(line('kept')) == 1
      and hudCount(line('comes')) == (again and 2 or 1), table.concat(hudLines, ','))
  end, function() return hudCount(line('comes')) == (again and 2 or 1) end)
  if not again then
    -- From the refuge: it rises, roars, and comes to the mark by its road.
    local nearest = math.huge
    add(150.0, nil, function()
      check('comes-to-the-mark', roared and nearest < 5.0, ('roar=%s nearest=%.1f m after=%.0f s'):format(tostring(roared),
        nearest, t - stepStart))
      shot('at-his-mark')
    end, function()
      poll()
      local a = it()
      if a then nearest = math.min(nearest, dist(a.at, V01)) end
      return nearest < 5.0
    end)
    add(HOLD_S)
    local walked, off = 0, 0
    local last = nil
    add(120.0, nil, function()
      check('on-its-round', walked > 25 and off < 6, ('walked=%.0f m off its road=%.1f m'):format(walked, off))
    end, function()
      poll()
      local a = it()
      if a and a.now == 'patrol' then
        local best = math.huge
        for i, n in ipairs(NODES) do best = math.min(best, S.distToSegment(a.at, n, NODES[i % #NODES + 1])) end
        if best < 4 or walked > 0 then
          walked, off = walked + (last and dist(a.at, last) or 0), math.max(off, best)
          last = a.at
        end
      end
      return walked > 25
    end)
  end
end

-- On the haul road, `m` in front of it, the creature set down there facing the
-- Surveyor; given shots to hear until it is after them (the engine lets one
-- stand until it has the ground's mesh there).
local SPOT, AHEAD = { 12, 62, 1.6 }, { 1, 0 }
local function meetSteps(label, m)
  local from, noiseAt
  add(60.0, function()
    whole()
    from, noiseAt = nil, t
    local at = { SPOT[1] + AHEAD[1] * m, SPOT[2] + AHEAD[2] * m, SPOT[3] }
    go(at, SPOT)
    put(SPOT, at)
  end, function() check('meets-' .. label, hunting(), 'mode=' .. tostring(modes[ID])) end, function()
    if t - stepStart < 1.0 or not where() then return false end
    from = from or where()
    if t - noiseAt > 1.5 then noiseAt = t noise('run') end
    return hunting() and (dist(where(), from) > 1 or modes[ID] == 'attack')
  end)
end
local function loseSteps(label)
  add(1.0, function() keptUp = true go(job.checkpointSpawnM, job.clearing.centerM) end)
  add(40.0, nil, function() check('lost-' .. label, not hunting(), 'mode=' .. tostring(modes[ID])) end,
    function() return t - stepStart > 3 and not hunting() end)
end

-- OJ05: what the Surveyor carries does nothing to it.
local function noHarmSteps()
  meetSteps('shots', 16)
  local before
  add(0.5, function() keptUp = true ask('before') end, function() before = it() and it().left end)
  for k = 1, 4 do
    add(0.4, function()
      local melee = k > 2
      creature():sendEvent('Hit', { attacker = self.object, successful = true, strength = 1, ammo = not melee and 'ds_pistol_round' or nil,
        weapon = types.Actor.inventory(self):find(melee and 'ds_facao' or 'ds_pistol'),
        sourceType = interfaces.Combat.ATTACK_SOURCE_TYPES[melee and 'Melee' or 'Ranged'],
        type = interfaces.Combat.ATTACK_TYPES.Chop, damage = { health = 25 } })
    end)
  end
  add(0.5, function() ask('after') end, function()
    local a = it()
    check('no-harm', before and a and a.left == before and a.left == a.health and hunting(),
      ('health=%s of %s mode=%s'):format(tostring(a and a.left), tostring(before), tostring(modes[ID])))
    look({ here()[1] + 2.5, here()[2] - 6.5, SPOT[3] + 1.6 }, where() or SPOT, 1.4)
  end)
  add(0.6, nil, function() shot('chase') end)
  add(0.6, nil, lookBack)
end

-- OJ06: the dodge as it winds up, to the side with room; then its blow.
local function dodgeSteps()
  local dodgedAt, before = nil, nil
  meetSteps('dodge', 7)
  add(60.0, function() keptUp = false whole() before = health() restored = nil end, function()
    keptUp = true
    check('dodged', dodgedAt ~= nil and dodge ~= nil and restored == nil and health() == before,
      ('dodge=%.2f m struck down=%s health=%s/%s'):format(dodge and dodge.metres or -1, tostring(restored ~= nil),
        tostring(health()), tostring(before)))
  end, function()
    local o = creature()
    if dodgedAt then
      if t - dodgedAt > 0.6 then self.controls.sideMovement = 0 end
      if t - dodgedAt < 1.6 then return false end
      return true
    end
    if modes[ID] ~= 'attack' or not o then return false end
    -- At once: a frame is a seventh of a second here, and the word of its
    -- wind-up comes a frame late. When in it a dodge escapes is the domain's
    -- test (tests/rhinoceros_spec.lua).
    dodgedAt = t
    self.controls.movement, self.controls.sideMovement = 0, 1
    input.activateTrigger('Jump')
    return false
  end)
  add(0.5, function() self.controls.sideMovement = 0 end)
end
local function blowSteps()
  local before
  meetSteps('blow', 7)
  add(60.0, function() keptUp = false whole() before = health() restored = nil end, function()
    check('one-blow', restored ~= nil and restored.checkpoint == 'ACTIVE_BASE',
      ('from health=%s checkpoint=%s'):format(tostring(before), tostring(restored and restored.checkpoint)))
    keptUp = true
  end, function() return restored ~= nil end)
  add(2.0, nil, function() ask('restored') end)
  add(1.0, nil, function()
    local a = it()
    check('asleep-again', a and a.now == 'sleep' and dist(a.at, BED) < 1.5, ('mode=%s'):format(tostring(a and a.now)))
    check('rounds-back', rounds() == ROUNDS, 'rounds=' .. rounds())
    accepted = {}
  end)
end

-- OJ07: in by a hiding place's gap with it behind, and out once it has gone.
local LEAD_M, INSIDE_S, GONE_S, GONE_M = 12, 30, 60, 7
local function hideSteps(hide)
  local label = hide.id
  local least, way, late, from, noiseAt, came, before = math.huge, nil, nil, nil, nil, math.huge, nil
  local seen = {}
  -- Walks the points of `way` one after another; whether it is at the last. A
  -- point is passed once within 0.25 m of it, or beyond it on the way there: at
  -- the probe's 7 frames per second a running step is longer than that circle.
  local function walk()
    local goal = way[1]
    if not goal then self.controls.movement, self.controls.run = 0, false return true end
    local P = here()
    way.from = way.from or P
    local past = (P[1] - goal[1]) * (goal[1] - way.from[1]) + (P[2] - goal[2]) * (goal[2] - way.from[2]) > 0
    if dist(P, goal) < 0.25 or past and dist(P, goal) < 1 then way.from = goal table.remove(way, 1) return #way == 0 end
    local d = (V.yawTowards(here(), goal) - self.rotation:getYaw() + math.pi) % (2 * math.pi) - math.pi
    self.controls.yawChange = math.max(-0.3, math.min(0.3, d))
    self.controls.movement, self.controls.run = math.abs(d) < 0.3 and 1 or 0, not Hide.inside(hide, here(), 0.3)
    return false
  end
  local function watch()
    local X = where()
    if not X then return math.huge end
    if t - stepStart > 0.3 then
      local x, y = Hide.toLocal(hide, X)
      least = math.min(least, math.max(math.abs(x) - Hide.LENGTH_M / 2, math.abs(y) - Hide.WIDTH_M / 2))
    end
    return dist(X, hide.positionM)
  end
  add(60.0, function()
    interfaces.Controls.overrideMovementControls(true)
    whole()
    noiseAt = t
    local face = Hide.gap(hide, 1)
    go(Hide.gap(hide, 1, 2), face)
    put(Hide.gap(hide, 1, 2 + LEAD_M), face)
  end, nil, function()
    if t - stepStart < 1.0 or not where() then return false end
    from = from or where()
    if t - noiseAt > 1.5 then noiseAt = t noise('run') end
    return hunting() and dist(where(), from) > 1
  end)
  add(12.0, function()
    least = math.huge
    way = { Hide.gap(hide, 1, 0.8), Hide.gap(hide, 1, -0.9), { hide.positionM[1], hide.positionM[2] } }
  end, function()
    check('hide-in-' .. label, Hide.inside(hide, here()) and dist(here(), hide.positionM) < 0.5,
      ('at=%.2f m from the middle mode=%s'):format(dist(here(), hide.positionM), tostring(modes[ID])))
  end, function() watch() return walk() end)
  add(INSIDE_S, function() before = health() keptUp = false self.controls.movement = 0 end, function()
    lookBack()
    check('hide-out-of-reach-' .. label, late ~= nil and came < 3.2 and least > 0 and health() == before,
      ('came=%.2f m from the gap, gave up after=%s nearest the inside=%.2f m health=%s/%s'):format(came,
        tostring(late and ('%.1f s'):format(late)), least, tostring(health()), tostring(before)))
  end, function()
    watch()
    local g = where() and dist(where(), Hide.gap(hide, 1)) or math.huge
    came = math.min(came, g)
    if g < 3.4 and not seen.within then
      seen.within = t
      shot('hide-' .. label:lower())
    end
    if seen.within and t - seen.within > 1.5 and not seen.turned then
      seen.turned = t
      local eye, at = Hide.fromLocal(hide, -Hide.LENGTH_M / 2 - 3.0, 6.5), Hide.fromLocal(hide, -Hide.LENGTH_M / 2 - 1.0, 0)
      look({ eye[1], eye[2], hide.positionM[3] + 2.4 }, { at[1], at[2], hide.positionM[3] }, 1.2)
    end
    if seen.turned and t - seen.turned > 0.8 and not seen.without then
      seen.without = true
      shot('hide-' .. label:lower() .. '-from-without')
    end
    if came < 3.4 and not hunting() and t - stepStart > 2 then late = late or t - stepStart return seen.without end
    return false
  end)
  add(GONE_S, nil, function()
    keptUp = true
    check('hide-left-alone-' .. label, modes[ID] == 'patrol' and watch() > GONE_M and least > 0 and health() == before,
      ('mode=%s after=%.1f s nearest the inside=%.2f m'):format(tostring(modes[ID]), t - stepStart, least))
  end, function() return watch() > GONE_M and modes[ID] == 'patrol' end)
  add(0.5, function() self.controls.movement = 0 interfaces.Controls.overrideMovementControls(false) end)
  loseSteps('hide-' .. label)
end

-- OJ08: the rest of the marks, each reached while it is elsewhere on its
-- round, without a shot and unhurt; the clues, the report.
local function surveySteps()
  local hurt = false
  hisMarkSteps(true)
  for _, id in ipairs({ 'V02', 'V03', 'V04' }) do
    add(180.0, function() keptUp = false whole() go(B, point(id)) end, nil, function()
      if t - stepStart < 2 then return false end
      return away(point(id), 45)
    end)
    measure(id)
    add(0.5, function() if health() < types.Actor.stats.dynamic.health(self).base then hurt = true end end, function() shot(id:lower()) end)
    add(HOLD_S)
    add(1.0, function() go(B, point(id)) end)
  end
  add(0.5, nil, function()
    check('unhurt', not hurt and rounds() == ROUNDS + J.rounds, ('hurt=%s rounds=%d'):format(tostring(hurt), rounds()))
    keptUp = true
  end)
  for _, k in ipairs(job.clues) do
    add(2.5, function()
      local d = dist(k.positionM, B)
      local f = (d - 2.2) / d
      go({ k.positionM[1] * f, k.positionM[2] * f, k.positionM[3] }, k.positionM)
    end, function() shot('clue-' .. k.id:lower()) end)
    add(HOLD_S)
    add(3.0, function() core.sendGlobalEvent('DatumM1Activate', { clueId = k.id }) end, function()
      check('clue-' .. k.id, clues[k.id] == true)
    end, function() return clues[k.id] == true end)
  end
  add(2.0, function() go(B, point('V01')) end)
  add(4.0, function() submitted = true act() end, function()
    check('submit', events.REPORT_READY ~= nil, 'result=' .. tostring(lastResult and lastResult.reason))
    ask('report')
  end)
  add(2.0, nil, function()
    local r = report or {}
    check('report', r.completionPct == 100 and r.fenceM and math.abs(r.fenceM - job.boundaryLine.expectedLengthM) < 0.5
      and r.cluesFound == #job.clues, ('completion=%s fence=%s clues=%s'):format(tostring(r.completionPct), tostring(r.fenceM), tostring(r.cluesFound)))
    local grades, ok = {}, true
    for _, p in ipairs(job.points) do
      local o = r.points and r.points[p.id]
      local want = p.coverClass > 0 and 'USABLE' or 'GOOD'
      grades[#grades + 1] = p.id .. '=' .. tostring(o and o.class)
      if not (o and o.class == want) then ok = false end
    end
    check('grades', ok, table.concat(grades, ' '))
    local pv = interfaces.DatumPlan.view()
    local keys, n = {}, #(pv.debrief or {})
    for _, l in ipairs(pv.debrief or {}) do keys[#keys + 1] = l.key end
    check('debrief', debriefSeen and pv.debriefTitleKey == ENTRY.texts.reportTitleKey and keys[n - 2] == ENTRY.texts.closingKey
      and keys[n - 1] == ENTRY.texts.storyKey and keys[n] == ENTRY.texts.keepsakeKey and (debriefRoom or 0) >= 0,
      ('title=%s room=%s lines=%s'):format(tostring(pv.debriefTitleKey), tostring(debriefRoom), table.concat(keys, ',')))
  end)
  add(2.0)
end

local function allSteps()
  startSteps()
  baseSteps()
  asleepSteps()
  hisMarkSteps(false)
  noHarmSteps()
  loseSteps('shots')
  dodgeSteps()
  loseSteps('dodge')
  local done = {}
  for _, h in ipairs(job.layout.hides) do
    if not done[h.model] then done[h.model] = true hideSteps(h) end
  end
  blowSteps()
  surveySteps()
end

local function onFrame()
  local H = interfaces.DatumHud
  local key = H and H.view().messageKey
  if key and key ~= hudLines[#hudLines] then hudLines[#hudLines + 1] = key log('hud %s', key) end
  if interfaces.UI.getMode() == 'Interface' and submitted then
    if not debriefAt then
      debriefAt = core.getRealTime()
      debriefSeen = true
      shot('debrief')
    elseif core.getRealTime() - debriefAt > 2.5 then
      debriefRoom = interfaces.DatumPlan.view().debriefRoom
      interfaces.UI.removeMode('Interface')
    end
  end
  local P = interfaces.DatumProtagonist
  local v = P and P.view()
  if v and v.open then P.choose('fem') end
  if interfaces.UI.getMode() == 'Journal' then interfaces.UI.removeMode('Journal') end
end

local function onUpdate(dt)
  if dt <= 0 then return end
  t = t + dt
  if not built then
    if t < 1.0 or interfaces.UI.getMode() ~= nil then return end
    built = true
    allSteps()
    current, stepStart = 1, t
    if steps[1].start then steps[1].start() end
    return
  end
  if keptUp then whole() end
  if modes[ID] == 'wake' and bug and bug:isValid() and core.sound.isSoundPlaying('ds_rhino_roar', bug) then roared = true end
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
    DatumRestored = function(e) if e.checkpoint then restored = e end end,
    DatumM1Report = function(r) report = r end,
    DatumM1Mode = function(e)
      modes[e.id], bug = e.mode, e.object
      log('mode %s at=%.0f s', e.mode, t)
    end,
    DatumDodge = function(e)
      if e.phase == 'end' then dodge = { metres = (self.position - e.from):length() / U } log('dodged %s %.2f m in %.2f s', e.direction, dodge.metres, e.seconds) end
    end,
  },
}
