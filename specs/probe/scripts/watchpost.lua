-- C3.4 mission 5 probe (tools/omw_probe.sh --watchpost): a new game starts
-- in Relay Valley, then the silent watchpost is started from B51
-- (DatumStartMission), its ground, definition and story in every script
-- (specs/watchpost.md#walkthrough-and-feature-acceptance). On Easy (no
-- creatures):
-- - WP01: the spawn on the cart track at 16:30 under an overcast sky, the
--   base installed on B51 and active after its setup. (The briefing handed
--   over by the basement is the campaign's, tests/watchpost_spec.lua.)
-- - WP02: the five marks, W03 USABLE and the others GOOD, the fence's worst
--   H 1.33 mm, checked in the filed report.
-- - W01 and W02 measured, and WEST_FENCE made the moment both are;
--   a knockout then (the lethal hurt the player script sends) restores the
--   Surveyor at the clearing with W01 and W02 kept (WP05).
-- - WP09 (C5.10): within the planted spoofer's reach the fix is spoofed: W04
--   refused as spoofed, the doubt and then how to check on the HUD, the
--   SPOOFING panel once as the check opens.
-- - WP10 (C5.10): a press off the true peak misses, one on it locks the
--   filter and the HUD says so; W04 then accepted. (C5.11 draws the check.)
-- - WP11 (C5.10): E on the spoofer after the lock finds it, its line on the
--   HUD. C5.11b: the map shows the Surveyor off their true position while
--   spoofed and at it once locked, with the spoofer's mark; the survey
--   action E finds the box by its prop, and its mark reads switched off.
-- - The rest of the fence, W03 to W05; the report refused before the video
--   (STORY_UNFINISHED).
-- - WP03: over the crest, the crew sighted within 15 m; the terminal with
--   nothing to play (NO_DRIVE); each body found as E on it does, its own
--   line on the HUD; the last carries the drive (DRIVE_TAKEN, the DRIVE
--   checkpoint).
-- - WP04: the terminal plays the video: its four frames in order with their
--   subtitles in the language of the moment, Esc refused until it has
--   ended, then closed; the journal gains the flash drive.
-- - WP05: a knockout after DRIVE restores at the clearing with the five
--   points, the drive and the video kept.
-- - The report filed at B51: the debrief's last line is the Surveyor's own.
-- Its lines are DATUM_WP.
local core = require('openmw.core')
local self = require('openmw.self')
local interfaces = require('openmw.interfaces')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local Sky = require('domain.sky')
local Campaign = require('domain.campaign')
local Clip = require('domain.clip')

local MISSION = 'watchpost-05'
local ENTRY
for _, m in ipairs(Campaign.MISSIONS) do if m.id == MISSION then ENTRY = m end end
local wp = require('domain.fixtures.' .. ENTRY.fixture)
local STORY = wp.story
local HOUR = 16.5
local FENCE_WORST_H_MM = 1.33   -- specs/watchpost.md WP02
local L = core.l10n('DS')

local t = 0
local steps, current, stepStart = {}, 0, 0
local events = {}       -- mission events seen, by type
local created = {}      -- checkpoint id -> true, from CHECKPOINT_CREATED
local found = {}        -- body id -> its BODY_FOUND event
local accepted = {}     -- point id -> true
local lastResult = nil
local report = nil      -- the last DatumM1Report
local missionSet = nil
local submitted = false
local debriefSeen = false
local hudLines = {}     -- the HUD's message keys, in order
local restored = nil    -- the last DatumRestored
local frames = {}       -- the video frames seen, in order
local subtitles = {}    -- frame id -> its subtitle as shown
local fails = {}
local walking = false   -- walks to and fro (C5.11)
local dodges, dodging = 0, false   -- dodges started; one under way
local panels = {}       -- the theory panels opened, in order (C5.10)
local counts = {}       -- mission events seen, by type: how many

local function log(fmt, ...) print(('DATUM_WP ' .. fmt):format(...)) end
local function check(label, ok, detail)
  log('check %s ok=%s %s', label, tostring(ok), detail or '')
  if not ok then fails[#fails + 1] = label end
end
local function point(id)
  for _, p in ipairs(wp.points) do if p.id == id then return p.markM end end
end
local B = wp.base.markM
local SPAWN_CELL = { ENU.cellOf(V.toEngine(wp.spawnM, wp)) }
local function ask(label) report = nil core.sendGlobalEvent('DatumM1Ask', { label = label }) end
local function go(at, towards) core.sendGlobalEvent('DatumM1Teleport', { at = at, towards = towards }) end
local function act() lastResult = nil core.sendGlobalEvent('DatumSurveyAction', {}) end
local function send(e) lastResult = nil core.sendGlobalEvent('DatumCommand', e) end
local function activate(at) lastResult = nil core.sendGlobalEvent('DatumM1Activate', { at = at }) end
local function knockout() restored = nil core.sendGlobalEvent('DatumPlayerHurt', { damage = 500, lethal = true }) end
local function shot(name) print('DATUM_SHOT wp-' .. name) end
local function near(a, b, tol) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) <= tol end
local function beside(p, d) return { p[1] - d, p[2] - d * 0.5, p[3] } end
local function count(set) local n = 0 for _ in pairs(set) do n = n + 1 end return n end
local function hasHud(key) for _, k in ipairs(hudLines) do if k == key then return true end end return false end
local function hudAt(key) for i, k in ipairs(hudLines) do if k == key then return i end end return 0 end

local function add(dur, start, finish, until_)
  steps[#steps + 1] = { dur = dur, start = start, finish = finish, until_ = until_ }
end

local function dist2(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) end
-- C5.11b: the map (M) over the paused game, checked and captured, then closed.
local function here() return V.enuOf(self, wp) end
local function mapStep(name, ok)
  add(1.5, function() interfaces.UI.addMode('Interface', { windows = { 'Map' } }) end, function()
    local v = interfaces.DatumPlan.view()
    local you = v.you.markM
    check(name, v.showing == 'map' and ok(v, dist2(you, here())), ('showing=%s off=%.1f you=%s spoofer=%s'):format(
      tostring(v.showing), dist2(you, here()), v.youText, v.spoofer and v.spoofer.id .. ':' .. tostring(v.spoofer.found) or '-'))
    shot(name)
  end)
  add(1.0, nil, function() interfaces.UI.removeMode('Interface') end)
end

local function observeSteps(id)
  add(2.0, function() go(point(id), B) end)
  add(Sky.dwellAt(wp, id) + 2.0, function() act() end, function()
    check('observe-' .. id, accepted[id] == true, 'result=' .. tostring(lastResult and lastResult.reason))
  end, function() return accepted[id] == true and t - stepStart > Sky.dwellAt(wp, id) end)
end

-- A knockout after a checkpoint: restored at the clearing, its points kept.
local function knockoutSteps(name, want)
  add(6.0, function() knockout() end, function()
    check('restored-' .. name, restored ~= nil and restored.checkpoint == name and events.CHECKPOINT_RESTORED ~= nil
      and events.CHECKPOINT_RESTORED.checkpoint == name,
      ('restored=%s event=%s'):format(tostring(restored and restored.checkpoint),
        tostring(events.CHECKPOINT_RESTORED and events.CHECKPOINT_RESTORED.checkpoint)))
    ask('restored-' .. name)
  end, function() return restored ~= nil and t - stepStart > 1.5 end)
  add(1.0, nil, function()
    local r = report or {}
    local st = r.story or {}
    check('kept-' .. name, r.here and near(r.here, wp.checkpointSpawnM, 3.0) and r.observations == want.points
      and st.drive == want.drive and st.watched == want.watched and st.found == want.found,
      ('at=%s points=%s drive=%s watched=%s found=%s'):format(r.here and ('%.1f,%.1f'):format(r.here[1], r.here[2]) or '-',
        tostring(r.observations), tostring(st.drive), tostring(st.watched), tostring(st.found)))
    shot('restored-' .. name:lower())
  end)
end

local function surveySteps()
  add(1.5, function() interfaces.DatumSettings.setLevel('easy') end)
  add(4.0, function() core.sendGlobalEvent('DatumStartMission', { missionId = MISSION }) end)
  -- WP01: the spawn, the hour, no creatures on Easy.
  add(1.5, function() ask('start') end, function()
    local r = report or {}
    check('mission', r.missionId == MISSION and missionSet == MISSION and r.baseId == wp.base.id,
      ('mission=%s set=%s base=%s'):format(tostring(r.missionId), tostring(missionSet), tostring(r.baseId)))
    check('spawn', r.here and near(r.here, wp.spawnM, 3.0) and r.cellX == SPAWN_CELL[1] and r.cellY == SPAWN_CELL[2],
      ('cell=%s,%s'):format(tostring(r.cellX), tostring(r.cellY)))
    check('no-card', interfaces.DatumTitleCard.view().count == 0 and not interfaces.DatumTitleCard.view().open)
    check('satellites', interfaces.DatumHud.view().rtkSats == wp.sky.satellites, 'sats=' .. tostring(interfaces.DatumHud.view().rtkSats))
    check('hour', r.hour and math.abs(r.hour - HOUR) < 0.05, ('hour=%.2f'):format(r.hour or -1))
    check('encounter', r.encounter == MISSION and r.ants == 0 and r.level == 'easy',
      ('encounter=%s creatures=%s level=%s'):format(tostring(r.encounter), tostring(r.ants), tostring(r.level)))
    check('story-new', r.story and r.story.found == 0 and r.story.drive == false and r.checkpoint == 'ENTRY',
      ('found=%s checkpoint=%s'):format(tostring(r.story and r.story.found), tostring(r.checkpoint)))
    shot('spawn')
  end)
  -- The documented keys, pressed for real in a fresh profile
  -- (specs/controls-and-hud.md): the weapons, the dodge, then E at the base.
  local function weapon() return interfaces.DatumHud.view().weaponKey end
  local function keyStep(label, key, want)
    add(4.0, function() print('DATUM_KEY ' .. key) end, function()
      check('key-' .. label, weapon() == want, 'weapon=' .. tostring(weapon()))
    end, function() return weapon() == want end)
    add(0.6)
  end
  keyStep('facao', '1', 'hud.weapon.facao')
  keyStep('pistol', '2', 'hud.weapon.pistol')
  keyStep('stow', 'x', 'hud.weapon.stowed')
  keyStep('unstow', 'x', 'hud.weapon.pistol')
  keyStep('stow-again', 'x', 'hud.weapon.stowed')
  -- Over before the next step: the rest of a dodge carries the Surveyor off the base mark.
  add(4.0, function() lastResult = nil print('DATUM_KEY space') end, function()
    check('key-dodge', dodges == 1 and lastResult == nil, ('dodges=%d'):format(dodges))
  end, function() return dodges > 0 and not dodging end)
  add(2.0, function() go(B, point('W01')) end)
  add(4.0, function() lastResult = nil print('DATUM_KEY e') end, function()
    check('install', events.BASE_DEPLOYED ~= nil and dodges == 1,
      ('result=%s dodges=%d off=%.2f'):format(tostring(lastResult and lastResult.reason), dodges, dist2(here(), B)))
  end, function() return events.BASE_DEPLOYED ~= nil end)
  add(wp.base.setupSeconds + 1.0, nil, function() check('active', events.BASE_ACTIVE ~= nil) end,
    function() return events.BASE_ACTIVE ~= nil end)
  -- WP02: WEST_FENCE the moment W01 and W02 are both accepted.
  observeSteps('W01')
  add(0.5, nil, function() check('no-west-fence-yet', not created.WEST_FENCE) end)
  observeSteps('W02')
  add(0.5, nil, function()
    check('west-fence', created.WEST_FENCE == true)
    shot('w02')
  end)
  add(1.0)
  knockoutSteps('WEST_FENCE', { points = 2, drive = false, watched = false, found = 0 })
  observeSteps('W03')
  -- WP09: the planted spoofer's reach takes in W04.
  add(2.0, function() go(point('W04'), B) end, function()
    check('spoofed', events.SPOOF_STARTED ~= nil and events.SPOOF_STARTED.spoof == 'watchpost',
      'event=' .. tostring(events.SPOOF_STARTED ~= nil))
  end, function() return events.SPOOF_STARTED ~= nil and t - stepStart > 1.0 end)
  add(2.0, function() act() end, function()
    check('w04-spoofed', lastResult and lastResult.reason == 'SPOOFED' and hasHud('story.watchpost.spoofed')
      and not accepted.W04, 'result=' .. tostring(lastResult and lastResult.reason))
  end, function() return lastResult ~= nil and t - stepStart > 1.0 end)
  -- The Surveyor walks about until the line that says how to check has
  -- shown: standing still would open the check before it.
  add(12.0, function() walking = true end, function()
    walking = false
    check('spoof-lines', counts.SPOOF_HINT == 1 and hudAt('story.watchpost.hud.spoofed') > 0
      and hudAt('story.watchpost.hud.spoofed') < hudAt('story.watchpost.hud.check'),
      ('hint=%s at=%d,%d'):format(tostring(counts.SPOOF_HINT), hudAt('story.watchpost.hud.spoofed'),
        hudAt('story.watchpost.hud.check')))
  end, function() return hasHud('story.watchpost.hud.check') end)
  mapStep('map-spoofed', function(v, off) return off > 3.0 and v.youText == L('plan.map.you') and v.spoofer == nil end)
  add(1.0, function() go(point('W04'), B) end, function() check('walking-no-check', counts.CHECK_OPENED == nil) end)
  add(8.0, nil, function()
    local e = events.CHECK_OPENED
    check('check-open', e ~= nil and e.first == true and e.tutorial == true and panels[1] == 'SPOOFING',
      ('open=%s panels=%s'):format(tostring(e ~= nil), table.concat(panels, ',')))
  end, function() return events.CHECK_OPENED ~= nil and #panels > 0 end)
  -- C5.11: its window, after the panel, with the tutorial's steps; the
  -- fix goes on walking away in it.
  local F = STORY.filter
  local firstOffset = nil
  local function view() return interfaces.DatumCheck.view() end
  add(6.0, nil, function()
    local v = view()
    check('check-window', v.open and v.kind == 'watchpost' and v.tutorial == true and v.line == 'check.hint'
      and interfaces.UI.getMode() == 'Interface', ('open=%s line=%s'):format(tostring(v.open), tostring(v.line)))
    firstOffset = v.offsetM
    shot('check')
  end, function() return view().open and t - stepStart > 0.5 end)
  add(1.5, nil, function()
    local v = view()
    check('check-drifts', v.open and firstOffset and v.offsetM > firstOffset + 0.5,
      ('offset=%.1f..%.1f'):format(firstOffset or -1, v.offsetM or -1))
  end)
  -- Esc, the real key: the check closes, the spoof goes on, and standing
  -- still opens it again without the panel.
  add(4.0, function() events.CHECK_OPENED = nil print('DATUM_KEY Escape') end, function()
    check('check-esc', events.CHECK_CLOSED ~= nil and events.FILTER_LOCKED == nil and not view().open,
      'closed=' .. tostring(events.CHECK_CLOSED ~= nil))
  end, function() return events.CHECK_CLOSED ~= nil and not view().open end)
  add(8.0, nil, function()
    check('check-again', view().open and events.CHECK_OPENED ~= nil and events.CHECK_OPENED.first == false and #panels == 1,
      'panels=' .. table.concat(panels, ','))
  end, function() return view().open and t - stepStart > 0.5 end)
  -- WP10: a miss, with the line off the band.
  add(6.0, function() lastResult = nil end, function()
    check('filter-miss', lastResult and lastResult.ok == true and events.FILTER_MISSED ~= nil and events.FILTER_LOCKED == nil
      and view().line == 'check.missed', ('result=%s line=%s'):format(tostring(lastResult and lastResult.reason), tostring(view().line)))
    shot('check-missed')
  end, function()
    local v = view()
    if v.at and not v.missed and not v.inBand then interfaces.DatumCheck.press() end
    return events.FILTER_MISSED ~= nil and lastResult ~= nil and view().line == 'check.missed'
  end)
  -- Then the true peak, with the real Space key, as a player presses it: the
  -- key is asked for ahead of the line by the time the last one took.
  -- One key at a time, the next only once a press has been answered: a key
  -- still on its way when the filter locks would land in the game itself.
  local lead, asked, tries, missed = 0.4, nil, 0, 0
  local sweepS = F.sweepSeconds
  add(40.0, nil, function()
    local e = events.FILTER_LOCKED
    check('filter-locked', e ~= nil and e.misses >= 1 and events.JAM_STARTED == nil,
      ('keys=%d lead=%.2f misses=%s'):format(tries, lead, tostring(e and e.misses)))
    shot('check-locked')
  end, function()
    local v, now = view(), core.getRealTime()
    if events.FILTER_LOCKED then return true end
    if asked then
      if v.pressedAt and v.pressedAt > asked then
        if (counts.FILTER_MISSED or 0) > missed then lead, asked = v.pressedAt - asked, nil end
      elseif now - asked > 4.0 then asked = nil end
    elseif v.at and tries < 8 then
      -- Asked for as the line, `lead` seconds from now, reaches the peak.
      local ahead = (v.at + lead / sweepS) % 1
      if math.abs(ahead - F.truePeak) < 0.04 then
        tries, asked, missed = tries + 1, now, counts.FILTER_MISSED or 0
        print('DATUM_KEY space')
      end
    end
    return false
  end)
  add(4.0, nil, function() check('check-closed', not view().open and interfaces.UI.getMode() == nil) end,
    function() return not view().open end)
  add(4.0, nil, function() check('filter-line', hasHud('story.watchpost.hud.filter')) end,
    function() return hasHud('story.watchpost.hud.filter') end)
  observeSteps('W04')
  -- WP11: the spoofer, found after the lock.
  mapStep('map-locked', function(v, off) return off < 0.5 and v.spoofer and v.spoofer.found == false end)
  -- Two metres from the box, on the side its shrubs leave open, turned aside
  -- from it so the figure does not hide it from the camera.
  add(2.5, function()
    local s, w = STORY.spoofer.positionM, point('W04')
    local d = dist2(s, w)
    local ux, uy = (w[1] - s[1]) / d, (w[2] - s[2]) / d
    local at = { s[1] + ux * 2, s[2] + uy * 2, s[3] }
    local c, k = math.cos(math.rad(35)), math.sin(math.rad(35))
    go(at, { at[1] - (ux * c - uy * k) * 5, at[2] - (ux * k + uy * c) * 5, s[3] })
  end, function() shot('spoofer') end)
  add(2.0)   -- the capture, before E
  add(2.0, function() act() end, function()
    local e = events.SPOOFER_FOUND
    check('spoofer-found', lastResult and lastResult.ok == true and lastResult.action == 'FIND_SPOOFER' and e ~= nil and e.loreId == STORY.spoofer.loreId,
      'result=' .. tostring(lastResult and lastResult.reason))
  end, function() return lastResult ~= nil end)
  add(4.0, nil, function()
    check('spoofer-line', hasHud('story.watchpost.hud.spoofer') and counts.SPOOF_STARTED == 1 and #panels == 1,
      ('starts=%s panels=%s'):format(tostring(counts.SPOOF_STARTED), table.concat(panels, ',')))
  end, function() return hasHud('story.watchpost.hud.spoofer') end)
  mapStep('map-found', function(v, off) return off < 0.5 and v.spoofer and v.spoofer.found == true end)
  observeSteps('W05')
  -- The report waits for the video.
  add(2.0, function() go(B, point('W01')) end)
  add(2.0, function() act() end, function()
    check('unfinished', lastResult and lastResult.reason == 'STORY_UNFINISHED' and events.REPORT_READY == nil
      and hasHud('story.watchpost.unfinished'), 'result=' .. tostring(lastResult and lastResult.reason))
  end)
  -- WP03: the crew sighted from the crest's far side.
  local first = STORY.crew[1].positionM
  add(2.0, function() go({ first[1] - 14, first[2] - 2, first[3] }, first) end)
  add(4.0, nil, function()
    check('sighted', events.CREW_SIGHTED ~= nil and hasHud('story.watchpost.sighted'),
      'event=' .. tostring(events.CREW_SIGHTED and events.CREW_SIGHTED.bodyId))
    shot('crew')
  end, function() return events.CREW_SIGHTED ~= nil and t - stepStart > 1.5 end)
  add(1.0)   -- each capture is taken before the next move
  -- Nothing to play before the drive is taken.
  add(2.0, function() go(beside(STORY.terminalM, 1.0), STORY.terminalM) end)
  add(2.0, function() activate(STORY.terminalM) end, function()
    check('no-drive', lastResult and lastResult.reason == 'NO_DRIVE' and hasHud('story.watchpost.noDrive'),
      'result=' .. tostring(lastResult and lastResult.reason))
  end)
  for i, c in ipairs(STORY.crew) do
    add(2.0, function() go(beside(c.positionM, 1.2), c.positionM) end)
    add(3.0, function() activate(c.positionM) end, function()
      local e = found[c.id]
      check('found-' .. c.id, e ~= nil and e.n == i and e.total == #STORY.crew and hasHud('story.watchpost.crew.' .. e.lineId),
        ('n=%s line=%s'):format(tostring(e and e.n), tostring(e and e.lineId)))
      if i == 1 then shot('body') end
    end, function() return found[c.id] ~= nil and t - stepStart > 1.0 end)
    if i == 1 then add(1.0) end
  end
  -- The drive's line follows the carrier's, once that is read.
  add(6.0, function() ask('drive') end, function()
    local carrier = STORY.driveCarrierId
    check('drive', events.DRIVE_TAKEN ~= nil and events.DRIVE_TAKEN.bodyId == carrier and created.DRIVE == true
      and hasHud('story.watchpost.drive') and found[carrier].lineId == carrier,
      ('carrier=%s checkpoint=%s'):format(tostring(events.DRIVE_TAKEN and events.DRIVE_TAKEN.bodyId), tostring(created.DRIVE)))
    shot('drive')
  end, function() return hasHud('story.watchpost.drive') end)
  add(1.0)
  -- WP04: the video, frame by frame, with its subtitles.
  local refused, videoStart, videoEnd, shotDone = nil, nil, nil, {}
  local SHOTS = { V1 = 40, V2 = 78, V3 = 170, V4 = 250 }   -- pictures counted from the clip's start
  add(2.0, function() go(beside(STORY.terminalM, 1.0), STORY.terminalM) end)
  add(90.0, function() activate(STORY.terminalM) end, function()
    local v = interfaces.DatumVideo.view()
    check('video-started', events.VIDEO_STARTED ~= nil and #events.VIDEO_STARTED.frames == #STORY.videoFrames,
      'frames=' .. tostring(events.VIDEO_STARTED and #events.VIDEO_STARTED.frames))
    check('video-frames', table.concat(frames, ',') == table.concat(STORY.videoFrames, ','), 'seen=' .. table.concat(frames, ','))
    local subs = true
    for _, id in ipairs(STORY.videoFrames) do
      if subtitles[id] ~= L('story.watchpost.video.' .. id) or subtitles[id] == 'story.watchpost.video.' .. id then subs = false end
    end
    check('video-subtitles', subs)
    check('video-esc-refused', refused == true, 'refused=' .. tostring(refused))
    check('video-ended', v.open and v.ended == true, 'ended=' .. tostring(v.ended))
    -- C3.5: the clip plays through on its own clock. A machine that draws the
    -- game slower than the clip skips pictures, but shows most of them.
    local seconds, pictures = 0, 0
    for _, s in ipairs(Clip.CLIPS.watchpost) do seconds, pictures = seconds + s.frames / Clip.FPS, pictures + s.frames end
    local took = videoEnd and videoStart and videoEnd - videoStart or 0
    check('video-clip', v.shown >= 0.5 * pictures and math.abs(took - seconds) < 2.0,
      ('shown=%d of %d seconds=%.1f of %.1f'):format(v.shown, pictures, took, seconds))
    shot('video-end')
  end, function()
    local v = interfaces.DatumVideo.view()
    if v.open then videoStart = videoStart or core.getRealTime() end
    if v.open and v.ended then videoEnd = videoEnd or core.getRealTime() end
    -- The pictures worth keeping: each scene once it is under way.
    for id, at in pairs(SHOTS) do
      if v.open and v.frame == id and v.number >= at and not shotDone[id] then shotDone[id] = true shot('video-' .. id:lower()) end
    end
    if v.open and frames[#frames] ~= v.frame then
      frames[#frames + 1], subtitles[v.frame] = v.frame, v.subtitle
      -- Esc while it plays: the window does not close.
      if v.at == 2 then interfaces.UI.removeMode('Interface') refused = 'pending' end
    elseif refused == 'pending' and t - stepStart > 0 then
      refused = interfaces.DatumVideo.view().open and interfaces.UI.getMode() == 'Interface'
    end
    return v.open and v.ended
  end)
  add(1.5)
  add(3.0, function() interfaces.DatumVideo.close() end, function()
    check('watched', events.VIDEO_ENDED ~= nil and events.VIDEO_ENDED.first == true and events.VIDEO_ENDED.loreId == STORY.loreId
      and not interfaces.DatumVideo.view().open, 'event=' .. tostring(events.VIDEO_ENDED and events.VIDEO_ENDED.loreId))
    local entries = interfaces.DatumJournal.view().entries
    local lore = false
    for _, id in ipairs(entries) do if id == 'lore.' .. STORY.loreId then lore = true end end
    check('journal-lore', lore, 'entries=' .. table.concat(entries, ','))
  end, function() return events.VIDEO_ENDED ~= nil and t - stepStart > 1.0 end)
  -- WP05: a knockout after DRIVE keeps everything.
  knockoutSteps('DRIVE', { points = 5, drive = true, watched = true, found = #STORY.crew })
  -- The report.
  add(2.0, function() go(B, point('W01')) end)
  add(3.0, function() submitted = true act() end, function()
    check('submit', events.REPORT_READY ~= nil, 'result=' .. tostring(lastResult and lastResult.reason))
    ask('report')
  end)
  add(2.0, nil, function()
    local r = report or {}
    check('report', r.completionPct == 100 and r.fenceM and math.abs(r.fenceM - wp.boundaryLine.expectedLengthM) < 0.5
      and r.fenceWorstHMm and math.abs(r.fenceWorstHMm - FENCE_WORST_H_MM) < 0.02,
      ('completion=%s fence=%s worstH=%s'):format(tostring(r.completionPct), tostring(r.fenceM), tostring(r.fenceWorstHMm)))
    -- WP02: W03 on the crest USABLE, the others GOOD.
    local grades, ok = {}, true
    for _, p in ipairs(wp.points) do
      local o = r.points and r.points[p.id]
      local want = p.id == 'W03' and 'USABLE' or 'GOOD'
      grades[#grades + 1] = p.id .. '=' .. tostring(o and o.class)
      if not (o and o.class == want) then ok = false end
    end
    check('grades', ok, table.concat(grades, ' '))
    check('debrief', debriefSeen)
    local pv = interfaces.DatumPlan.view()
    local last = pv.debrief and pv.debrief[#pv.debrief]
    local keys = {}
    for _, l in ipairs(pv.debrief or {}) do keys[#keys + 1] = l.key end
    check('filed', pv.debriefTitleKey == ENTRY.texts.reportTitleKey and last and last.key == ENTRY.texts.storyKey,
      ('title=%s lines=%s'):format(tostring(pv.debriefTitleKey), table.concat(keys, ',')))
  end)
  add(2.0)
end

local built = false
local debriefAt = nil
local walked = false
local function onFrame()
  if walking then
    interfaces.Controls.overrideMovementControls(true)
    self.controls.movement, self.controls.run = core.getRealTime() % 4 < 2 and 1 or -1, false
    walked = true
  elseif walked then
    self.controls.movement, walked = 0, false
    interfaces.Controls.overrideMovementControls(false)
  end
  -- The HUD's message line, each new key in order.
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
  if interfaces.UI.getMode() == 'Journal' then
    -- A theory panel (C5.10: SPOOFING) is recorded, then closed.
    -- Its window is made a frame after the mode: closed once it is open.
    local jv = interfaces.DatumJournal and interfaces.DatumJournal.view()
    if jv and jv.panel and panels[#panels] ~= jv.panel then
      panels[#panels + 1] = jv.panel
      log('panel %d %s', #panels, jv.panel)
    end
    if not jv or jv.open then interfaces.UI.removeMode('Journal') end
  end
end

-- The steps run on the real clock: the video's window pauses the game.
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
    surveySteps()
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
      log('done ok=%s level=easy fails=%s', tostring(#fails == 0), table.concat(fails, ','))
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
        counts[ev.type] = (counts[ev.type] or 0) + 1
        if ev.type == 'OBSERVATION_ACCEPTED' then accepted[ev.pointId] = true end
        if ev.type == 'CHECKPOINT_CREATED' then created[ev.checkpoint] = true log('checkpoint %s', ev.checkpoint) end
        if ev.type == 'BODY_FOUND' then found[ev.bodyId] = ev end
      end
    end,
    DatumCommandResult = function(r) lastResult = r end,
    DatumDodge = function(e)
      dodging = e.phase == 'start'
      if dodging then dodges = dodges + 1 end
    end,
    DatumMissionSet = function(e) missionSet = e.missionId end,
    DatumM1Report = function(r) report = r end,
    DatumRestored = function(e) if e.checkpoint then restored = e end end,
  },
}
