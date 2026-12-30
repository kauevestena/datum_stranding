-- C5.8b mission 10 probe (tools/omw_probe.sh --divide B101): a new game
-- starts in Relay Valley, then the divide is started (DatumStartMission), its
-- ground, definition and duel in every script
-- (specs/divide.md#walkthrough-and-feature-acceptance). On Medium:
-- - The spawn on the track at 07:30, no creature and no Kauê; the base
--   installed on B101 and set up.
-- - DV02: D01 and D02 measured, both GOOD.
-- - DV11 (C5.10): the moment D02 is accepted the fix is spoofed, with no
--   Kauê in the world: the panel keeps a valid class while its base line
--   drifts, D03 refused as spoofed, the Surveyor's doubt and then how to
--   check, on the HUD.
-- - DV12 (C5.10): standing still opens the check with no theory panel; a
--   press off the true peak misses, one within the retry is refused, one on
--   it locks the filter and the HUD says so. (C5.11 draws the check.)
-- - DV04: at once the jam: the panel reads RTK JAMMED with no H/V, its base
--   line counting the satellites down to none; D03 refused with the duel's
--   line; the jam's line once and the JAMMING panel once.
-- - DV03: a few seconds after it Kauê comes: KAUE_CAME and its HUD line, then
--   “Defeat Kauê”, the KAUE checkpoint, his figure with the shield 30 m off on
--   the valley's side, and then to the Surveyor, who only waits (C5.12).
-- - DV05: he closes to his hold, 6 m off, and stands there; within 20 m, his
--   three lines in order, 6 s apart; no hit on the Surveyor.
-- - DV07: within reach he bashes after the level's windup, for its damage;
--   stepping out of reach in the window escapes the next one.
-- - DV06 (rounds): each round blocked, with its line, and no strike counted.
-- - DV08 (KAUE): a knockout before the break restores the Surveyor by the
--   pillar with D01 and D02 kept, and Kauê 30 m off it with his shield
--   whole; he comes on again.
-- - DV06 (facão): three strikes counted, the fourth breaks the shield: his
--   figure without it, the halves on the ground, the SHIELD checkpoint, the
--   jam over and the fix back, the break's line, his cry of the name and
--   the Surveyor's question, in that order.
-- - With the shield broken he backs away and never bashes.
-- - DV08 (SHIELD): a knockout after the break restores the Surveyor by the
--   pillar with D01 and D02 kept, and Kauê at his hold, the shield broken.
-- - Three rounds bring him down (75 on Medium): KAUE_DOWN and its line, his
--   figure dead; E by him kneels (KNEEL, ACCOUNT_STARTED with seven pages).
-- - DV09 (C5.8c): his account opens over the paused game, under his name,
--   page 1 of 7; a page cannot be turned before it is read; Esc does not
--   close it; each page in order in the player's language; the last page's
--   close ends it: KAUE_DIED and FINALE. Then the last frame with its line
--   (the Surveyor's gender form), the credits roll of the language's menu
--   directory, skipped, and the title screen: the engine's main menu over
--   the title art, which Return does not close.
-- Its lines are DATUM_DV.
local camera = require('openmw.camera')
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local input = require('openmw.input')
local nearby = require('openmw.nearby')
local interfaces = require('openmw.interfaces')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local Sky = require('domain.sky')
local Campaign = require('domain.campaign')
local Du = require('domain.duel')

local L = core.l10n('DS')
local okRoll, ROLL = pcall(require, 'scripts.datum.credits_roll')

local MISSION = 'divide-10'
local ENTRY
for _, m in ipairs(Campaign.MISSIONS) do if m.id == MISSION then ENTRY = m end end
local dv = require('domain.fixtures.' .. ENTRY.fixture)
local D = dv.duel
-- C6.1: --level hard or survival; Medium unless told.
local okLevel, LEVEL = pcall(require, 'scripts.mission1_level')
if not okLevel then LEVEL = 'medium' end
local LV = D.levels[LEVEL]
-- C6.9: --surveyor fem plays the woman; the man unless told (DV18).
local okWho, WHO = pcall(require, 'scripts.probe_surveyor')
if not okWho then WHO = 'masc' end
local NAME, OTHER = WHO == 'fem' and 'Lua' or 'Luan', WHO == 'fem' and 'Luan' or 'Lua'
local function says(text, word) return text:find('%f[%w]' .. word .. '%f[%W]') ~= nil end
local HOUR = 7.5

local t = 0
local steps, current, stepStart = {}, 0, 0
local cues = {}          -- the soundtrack's cues, in order (S2)
local events = {}       -- mission events seen, by type: the last of each
local counts = {}       -- mission events seen, by type: how many
local spoken = {}       -- { lineId, t } of each KAUE_SPOKE
local created = {}      -- checkpoint id -> true
local accepted = {}     -- point id -> true
local lastResult = nil
local report = nil      -- the last DatumM1Report
local duel = nil        -- the last DatumDivideReport
local missionSet = nil
local hudLines = {}
local restored = nil
local resetAt = nil     -- when the last KAUE_RESET came (probe time)
local charge = { stage = nil, hits = 0, stumbles = 0, dodge = false, dodged = 0 }   -- C6.9: his charge (DatumDivideCharge)
local panels = {}       -- the theory panels opened, in order (C5.10)
local fails = {}

local function log(fmt, ...) print(('DATUM_DV ' .. fmt):format(...)) end
local function check(label, ok, detail)
  log('check %s ok=%s %s', label, tostring(ok), detail or '')
  if not ok then fails[#fails + 1] = label end
end
local function point(id)
  for _, p in ipairs(dv.points) do if p.id == id then return p.markM end end
end
local B = dv.base.markM
local PILLAR = dv.checkpointSpawnM
local OPEN = { 7, -9, B[3] }
local SPAWN_CELL = { ENU.cellOf(V.toEngine(dv.spawnM, dv)) }
local function ask(label) report = nil core.sendGlobalEvent('DatumM1Ask', { label = label }) end
local function askDuel(label) duel = nil core.sendGlobalEvent('DatumDivideAsk', { label = label }) end
local function go(at, towards) core.sendGlobalEvent('DatumM1Teleport', { at = at, towards = towards }) end
local function act() lastResult = nil core.sendGlobalEvent('DatumSurveyAction', {}) end
local function checkView() return interfaces.DatumCheck.view() end
-- C5.10: a filter press sent past the window, the sweep at `at`, `tc` seconds into the check.
local function press(at, tc)
  lastResult = nil
  core.sendGlobalEvent('DatumCommand', { action = 'FILTER_PRESS', at = at, t = tc })
end
local function knockout() restored = nil core.sendGlobalEvent('DatumPlayerHurt', { damage = 500, lethal = true }) end
local function shoot() core.sendGlobalEvent('DatumDivideShoot', {}) end
local function strike() core.sendGlobalEvent('DatumDivideStrike', {}) end
local function place(at) core.sendGlobalEvent('DatumDividePlace', { at = at }) end
local function shot(name) print('DATUM_SHOT dv-' .. name) end
local function dist(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) end
local function near(a, b, tol) return a ~= nil and b ~= nil and dist(a, b) <= tol end
local function fmt2(X) return X and ('%.1f,%.1f'):format(X[1], X[2]) or '-' end
local cameAt, cameD = 0, 0   -- when he came (probe time) and how far off
local function hasHud(key) for _, k in ipairs(hudLines) do if k == key then return true end end return false end
local function hudAt(key) for i, k in ipairs(hudLines) do if k == key then return i end end return 0 end
local function health() return types.Actor.stats.dynamic.health(self).current end
local function hud() return interfaces.DatumHud.view() end
local function kaueAt() return duel and duel.kaue and duel.kaue.at end
-- A point `m` metres from Kauê towards `towards` (default the pillar).
local function offKaue(m, towards)
  local K = kaueAt()
  local to = towards or B
  local dx, dy = to[1] - K[1], to[2] - K[2]
  local len = math.sqrt(dx * dx + dy * dy)
  return { K[1] + dx / len * m, K[2] + dy / len * m, K[3] }
end

-- His figure as the Surveyor sees it, each frame.
local function figure()
  for _, a in ipairs(nearby.actors) do
    if (a.recordId == 'ds_kaue' or a.recordId == 'ds_kaue_bare') and a:isValid() then return a end
  end
end
-- C6.9: a real dodge to the side of his charge: the move key and Space in one
-- frame, forwards, back or to a side, whichever takes the Surveyor furthest
-- from his line as they stand.
local DODGE_AT_M = 5.0
local pace = nil       -- where he was, by simulation time, while he runs
local fastest = {}     -- and his best pace of each kind, m/s
local function trace()
  local k = figure()
  local now = core.getSimulationTime()
  local stage = charge.stage == 'charge' and 'charge' or interfaces.DatumInterference.view().on and 'circle' or nil
  if not (k and stage) or core.isWorldPaused() then pace = nil return end
  -- A restore puts a new figure elsewhere: not a way he ran.
  if pace and pace.who ~= k.id then pace = nil end
  if not pace then pace = { who = k.id, at = k.position, sim = now, m = 0, stage = stage } return end
  local d = k.position - pace.at
  pace.m = pace.m + math.sqrt(d.x * d.x + d.y * d.y) / ENU.UNITS_PER_METRE
  pace.at = k.position
  if now - pace.sim > 0.4 then
    local mps = pace.m / (now - pace.sim)
    fastest[pace.stage] = math.max(fastest[pace.stage] or 0, mps)
    log('pace %s m=%.2f s=%.2f mps=%.2f', pace.stage, pace.m, now - pace.sim, mps)
    pace = nil
  end
end
local function dodgeCharge()
  if not (charge.dodge and charge.stage == 'charge') then return end
  local k = figure()
  if not k then return end
  if (k.position - self.position):length() / ENU.UNITS_PER_METRE <= DODGE_AT_M then
    local d = k.position - self.position
    local off = math.abs(math.sin(math.atan2(d.x, d.y) - self.rotation:getYaw()))
    local sideways = off < math.sin(math.pi / 4)
    self.controls.movement, self.controls.sideMovement = sideways and 0 or 1, sideways and 1 or 0
    input.activateTrigger('Jump')
    self.controls.movement, self.controls.sideMovement = 0, 0
    charge.dodged, charge.stage = charge.dodged + 1, 'dodged'
  end
end
local function setHealth(v) types.Actor.stats.dynamic.health(self).current = v end

local function add(dur, start, finish, until_)
  steps[#steps + 1] = { dur = dur, start = start, finish = finish, until_ = until_ }
end
-- A step that asks for the duel's state each half second until cond holds.
local function waitDuel(dur, label, cond, finish)
  local asked = -1
  add(dur, function() askDuel(label) asked = t end, finish, function()
    if duel and cond(duel) then return true end
    if t - asked > 0.5 then askDuel(label) asked = t end
    return false
  end)
end
local function askStep(label, finish)
  add(1.0, function() askDuel(label) end, finish, function() return duel ~= nil end)
end

-- C5.11b: the map (M) over the paused game, checked and captured, then closed.
local function here() return V.enuOf(self, dv) end
local function mapStep(name, ok)
  add(1.5, function() interfaces.UI.addMode('Interface', { windows = { 'Map' } }) end, function()
    local v = interfaces.DatumPlan.view()
    local you = v.you.markM
    check(name, v.showing == 'map' and ok(v, dist(you, here())), ('showing=%s off=%.1f you=%s spoofer=%s'):format(
      tostring(v.showing), dist(you, here()), v.youText, v.spoofer and v.spoofer.id .. ':' .. tostring(v.spoofer.found) or '-'))
    shot(name)
  end)
  add(1.0, nil, function() interfaces.UI.removeMode('Interface') end)
end

-- C6.3: his first line in close-up: the camera on his face, the Surveyor
-- held, the HUD away; then all of it given back.
local function closeUpSteps()
  local C = types.Player.CONTROL_SWITCH
  local function free() return types.Player.getControlSwitch(self, C.Controls) end
  local function view() return interfaces.DatumCloseUp.view() end
  local from, at0, yaw0
  local function off(a) return math.abs((a - yaw0 + math.pi) % (2 * math.pi) - math.pi) end
  -- Captured from its start: the harness saves one picture at a time, up to a
  -- few seconds behind on a busy machine.
  add(12.0, function() at0, yaw0 = here(), self.rotation:getYaw() end, function()
    from = core.getSimulationTime()
    shot('closeup')
    print('DATUM_KEY Look')
  end, function() return view().open end)
  add(1.5, nil, function()
    local v = view()
    check('closeup', v.open and v.key == 'story.divide.hud.kaue.' .. D.lineIds[1] and #v.text > 0 and not free()
      and camera.getMode() == camera.MODE.Static and not hud().visible and #spoken == 1,
      ('open=%s key=%s mode=%s free=%s hud=%s text=%s'):format(tostring(v.open), tostring(v.key), tostring(camera.getMode()),
        tostring(free()), tostring(hud().visible), tostring(v.text)))
    -- The slice's own keys do nothing meanwhile.
    input.activateTrigger('Jump')
    input.activateTrigger('DatumMap')
  end)
  add(6.0, nil, function()
    local s = core.getSimulationTime() - from
    check('closeup-end', not view().open and math.abs(s - D.closeUpSeconds) < 0.5 and free()
      and camera.getMode() == camera.MODE.ThirdPerson
      and math.abs(camera.getFieldOfView() - camera.getBaseFieldOfView()) < 1e-3 and hud().visible
      and interfaces.UI.getMode() == nil and dist(at0, here()) < 0.3 and off(self.rotation:getYaw()) < 0.02,
      ('seconds=%.2f mode=%s free=%s moved=%.2f'):format(s, tostring(camera.getMode()), tostring(free()), dist(at0, here())))
  end, function() return not view().open end)
  -- The view is behind the Surveyor again, and stays there.
  add(1.0, nil, function()
    local body, eye = self.rotation:getYaw(), camera.getYaw() + camera.getExtraYaw()
    check('closeup-view', off(body) < 0.02 and off(eye) < 0.02,
      ('before=%.3f body=%.3f eye=%.3f yaw=%.3f'):format(yaw0, body, eye, camera.getYaw()))
    shot('closeup-after')
  end)
  -- The same turn of the mouse, answered now.
  add(3.0, nil, function() end)
  add(4.0, function() print('DATUM_KEY Look') end, function()
    check('closeup-look', off(self.rotation:getYaw()) > 0.1, ('before=%.3f body=%.3f'):format(yaw0, self.rotation:getYaw()))
  end, function() return off(self.rotation:getYaw()) > 0.1 end)
end

local function observeSteps(id)
  add(2.0, function() go(point(id), B) end)
  add(Sky.dwellAt(dv, id) + 2.0, function() act() end, function()
    check('observe-' .. id, accepted[id] == true, 'result=' .. tostring(lastResult and lastResult.reason))
  end, function() return accepted[id] == true and t - stepStart > Sky.dwellAt(dv, id) end)
end

-- A knockout: restored by the pillar, with D01 and D02 kept.
local function knockoutSteps(name)
  add(6.0, function() knockout() end, function()
    check('restored-' .. name, restored ~= nil and restored.checkpoint == name,
      'restored=' .. tostring(restored and restored.checkpoint))
    ask('restored-' .. name)
  end, function() return restored ~= nil and t - stepStart > 1.5 end)
  add(1.0, nil, function()
    local r = report or {}
    check('kept-' .. name, r.here and near(r.here, PILLAR, 3.0) and r.observations == 2
      and r.points and r.points.D01 and r.points.D02 and not r.points.D03,
      ('at=%s points=%s'):format(fmt2(r.here), tostring(r.observations)))
  end)
end

local bashes0, windups0, health0 = 0, 0, 0
local accountSteps

-- DV09: the account, the last frame, the credits and the title screen.
local function account() return interfaces.DatumTalk.view() end
local function ending() return interfaces.DatumEnding.view() end
local function mode() return interfaces.UI.getMode() end
local sim0 = 0
accountSteps = function()
  add(4.0, nil, function()
    local a = account()
    check('account-open', a.open and a.at == 1 and a.pages == D.accountPages and a.speaker == L('story.divide.account.speaker')
      and mode() == 'Interface', ('open=%s at=%s pages=%s mode=%s'):format(tostring(a.open), tostring(a.at),
      tostring(a.pages), tostring(mode())))
    check('account-unread', not a.ready and interfaces.DatumTalk.next() == false and account().at == 1,
      'ready=' .. tostring(a.ready))
    sim0 = core.getSimulationTime()
  end, function() return account().open end)
  for k = 1, D.accountPages do
    add(5.0, nil, function()
      local a = account()
      local want = L('story.divide.account.' .. k, { gender = WHO })
      check('account-page-' .. k, a.open and a.at == k and a.ready and a.text == want and not a.text:find('{', 1, true)
        and not says(a.text, OTHER) and says(a.text, NAME) == (k == 1 or k == 7 or k == 10),
        ('at=%s ready=%s text=%s'):format(tostring(a.at), tostring(a.ready), tostring(a.text):sub(1, 40)))
      if k == 1 then
        -- The capture first; the page is turned in the next step.
        shot('account')
      elseif k == 2 then
        -- Esc: the window comes back on the same page.
        interfaces.UI.removeMode('Interface')
      elseif k == D.accountPages then
        check('account-paused', core.getSimulationTime() - sim0 < 0.5,
          ('sim=%.2f'):format(core.getSimulationTime() - sim0))
        interfaces.DatumTalk.next()
      else
        interfaces.DatumTalk.next()
      end
    end, function() return account().ready end)
    if k == 1 then add(1.0, nil, function() interfaces.DatumTalk.next() end) end
    if k == 2 then
      add(3.0, nil, function()
        local a = account()
        check('account-esc', a.open and a.at == 2 and mode() == 'Interface', ('at=%s mode=%s'):format(tostring(a.at),
          tostring(mode())))
        interfaces.DatumTalk.next()
      end, function() return mode() == 'Interface' and t - stepStart > 1.0 end)
    end
  end
  add(4.0, nil, function()
    check('account-ended', not account().open and events.KAUE_DIED ~= nil and events.FINALE ~= nil,
      ('open=%s died=%s finale=%s'):format(tostring(account().open), tostring(events.KAUE_DIED ~= nil),
      tostring(events.FINALE ~= nil)))
  end, function() return events.FINALE ~= nil end)
  add(4.0, nil, function()
    local e = ending()
    local want = L('story.divide.end', { gender = WHO })
    check('end-frame', e.stage == 'frame' and e.open and e.line == want and says(want, NAME) and not says(want, OTHER)
      and not want:find('{', 1, true) and mode() == 'Interface',
      ('stage=%s mode=%s line=%s'):format(tostring(e.stage), tostring(mode()), tostring(e.line):sub(1, 40)))
    shot('end')
  end, function() return ending().stage == 'frame' and t - stepStart > 2.0 end)
  add(14.0, nil, nil, function() return ending().stage == 'credits' end)
  add(4.0, nil, function()
    local e = ending()
    check('credits', e.stage == 'credits' and okRoll and type(ROLL) == 'table' and #ROLL > 10 and e.lines == #ROLL,
      ('stage=%s lines=%s roll=%s'):format(tostring(e.stage), tostring(e.lines), tostring(okRoll and #ROLL)))
    shot('credits')
  end)
  add(1.0, nil, function() check('credits-skip', interfaces.DatumEnding.skip() == true) end)
  add(3.0, nil, function()
    local e = ending()
    check('title', e.stage == 'title' and mode() == 'MainMenu', ('stage=%s mode=%s'):format(tostring(e.stage),
      tostring(mode())))
    shot('title')
    -- Return: the menu opens again.
    interfaces.UI.removeMode('MainMenu')
  end, function() return mode() == 'MainMenu' and t - stepStart > 1.5 end)
  add(2.0, nil, function()
    check('title-return', mode() == 'MainMenu', 'mode=' .. tostring(mode()))
    -- S2: the soundtrack's cues from the field on. The spoof changes nothing.
    local seq = table.concat(cues, ' ')
    check('music', seq:find('field none kaue none account credits$') ~= nil, 'cues=' .. seq)
  end, function() return mode() == 'MainMenu' and t - stepStart > 1.0 end)
end

local function chargeSteps()
  -- DV15: his first charge, met standing: the crouch and its line, the
  -- damage, the knockdown, in which no key answers.
  local at0
  add(12.0, function() health0, at0 = health(), here() end, function()
    askDuel('charged')
    check('charge-hit', charge.hits == 1 and math.abs((health0 - health()) - LV.chargeDamage) < 0.01,
      ('hits=%d lost=%.1f'):format(charge.hits, health0 - health()))
    input.activateTrigger('Jump')
    shot('knocked')
  end, function() return charge.hits > 0 and health() < health0 end)
  add(0.5, nil, function()
    check('knocked', dist(at0, here()) < 1.0 and types.Actor.getCurrentSpeed(self) < 1,
      ('moved=%.2f'):format(dist(at0, here())))
  end)
  add(6.0, nil, function() check('charge-line', hasHud('story.divide.hud.charge')) end,
    function() return hasHud('story.divide.hud.charge') end)
  -- The next one dodged: past the Surveyor, and a stumble. The crouch is captured.
  local crouched, shown = nil, false
  add(20.0, function() charge.dodge, charge.stage, health0 = true, nil, health() end, function()
    check('charge-dodged', charge.dodged == 1 and charge.stumbles == 1 and health() == health0,
      ('dodged=%d stumbles=%d hits=%d lost=%.1f'):format(charge.dodged, charge.stumbles, charge.hits, health0 - health()))
    shot('stumble')
  end, function()
    -- Turned a little aside, so that the Surveyor does not hide him.
    if charge.stage == 'crouch' and not crouched then
      local P, k = here(), figure()
      local K = k and V.enuOf(k, dv) or kaueAt()
      crouched = t
      go(P, { K[1] - 0.45 * (K[2] - P[2]), K[2] + 0.45 * (K[1] - P[1]), K[3] })
    elseif crouched and not shown and t - crouched > 0.5 then
      shown = true
      shot('crouch')
    end
    return charge.stumbles > 0
  end)
  askStep('charged', function()
    local k = duel.kaue
    setHealth(dv.encounter.player.health)
    check('stumble-near', duel.charges.crouch == 2 and duel.lastCharge == LV.chargeDamage and dist(k.at, here()) < D.charge.lengthM,
      ('crouches=%d d=%.1f'):format(duel.charges.crouch, dist(k.at, here())))
  end)
end

local function shieldSteps()
  local BURST = Du.burstStrikes(dv, LEVEL)
  local seen, kinds, from, jam = {}, 0, nil, nil
  local function noise() return interfaces.DatumInterference.view() end
  local function burstSteps(n)
    seen, kinds = {}, 0
    add(D.burst.seconds - 1.2, function()
      if n == 2 then
        interfaces.DatumInterference.set('haze', 'off')
        interfaces.DatumInterference.set('noise', 'off')
      end
      seen, kinds, from, jam = {}, 0, nil, 0
      strike()
    end, function()
      local v, w = hud(), noise()
      local loud = n == 1
      check('burst-' .. n, counts.JAM_BURST == n and w.on and w.count == n and kinds >= 3 and jam == 0
        and (loud and w.alpha > 0.9 and w.noise == 1 or not loud and w.alpha == 0 and w.noise == 0),
        ('bursts=%s alpha=%.2f noise=%.2f kinds=%d rtk=%s'):format(tostring(counts.JAM_BURST), w.alpha, w.noise,
          kinds, tostring(v.rtkText)))
      shot('burst-' .. n)
    end, function()
      -- The panel's numbers, as they change; never RTK JAMMED meanwhile.
      local v = hud()
      if counts.JAM_BURST == n and noise().on and t - stepStart > 0.4 then
        local k = figure()
        from = from or (k and V.enuOf(k, dv))
        if v.rtkStatus == 'JAMMED' then jam = jam + 1 end
        if not seen[v.rtkText .. v.rtkBase] then seen[v.rtkText .. v.rtkBase], kinds = true, kinds + 1 end
      end
      return false
    end)
    if n == 1 then
      add(0.4)
      mapStep('map-burst', function(_, off) return off > 1.0 end)
    end
    -- It ends; he has gone round, and charges from there.
    local stumbled
    add(6.0, function() stumbled = charge.stage end, function()
      local v = hud()
      local k = figure()
      local P, K = here(), k and V.enuOf(k, dv)
      local a = K and from and math.deg(math.abs((math.atan2(K[2] - P[2], K[1] - P[1]) - math.atan2(from[2] - P[2], from[1] - P[1])
        + math.pi) % (2 * math.pi) - math.pi)) or -1
      check('burst-over-' .. n, counts.JAM_BURST_ENDED == n and v.rtkStatus == 'JAMMED' and not noise().on
        and noise().alpha == 0 and a > 35, ('ended=%s rtk=%s round=%.0f'):format(tostring(counts.JAM_BURST_ENDED),
        tostring(v.rtkStatus), a))
    end, function() return counts.JAM_BURST_ENDED == n and t - stepStart > 0.4 end)
    add(8.0, nil, function()
      check('charges-on-' .. n, charge.stage ~= stumbled or charge.stage ~= nil, 'stage=' .. tostring(charge.stage))
    end, function() return charge.stage == 'stumble' end)
  end
  -- In the open, in the light but clear of the pillar.
  add(1.5, function() charge.stage = nil go(OPEN, kaueAt()) end)
  for i = 1, LV.shieldStrikes - 1 do
    if i == BURST[1] then burstSteps(1)
    elseif i == BURST[2] then burstSteps(2)
    else add(0.6, function() strike() end) end
  end
  askStep('paces', function()
    -- He runs as the definition says, whatever the engine makes of a run.
    local c, b = fastest.charge or 0, fastest.circle or 0
    check('paces', c > 0.7 * D.charge.mps and c < 1.3 * D.charge.mps and b > 0.7 * D.burst.circleMps
      and b < 1.3 * D.burst.circleMps, ('charge=%.2f circle=%.2f'):format(c, b))
  end)
end

local function pleaSteps()
  -- DV16: he says his two lines and nothing else, and never attacks again.
  local plea0, charges0 = 0, nil
  askStep('before-pleas', function()
    -- The first of them may have come already.
    for i = 1, #spoken do if spoken[i].lineId == D.pleaIds[1] then plea0 = i - 1 break end end
    if plea0 == 0 then plea0 = #spoken end
    charges0 = duel.charges.crouch setHealth(60) end)
  add(2 * D.pleaSeconds + 8.0, nil, function() askDuel('pleaded') end, function()
    return #spoken >= plea0 + 2 and hasHud('story.divide.hud.kaue.' .. D.pleaIds[2])
  end)
  askStep('pleaded', function()
    local ids = {}
    for i = plea0 + 1, #spoken do ids[#ids + 1] = spoken[i].lineId end
    check('pleas', ids[1] == D.pleaIds[1] and ids[2] == D.pleaIds[2] and hasHud('story.divide.hud.kaue.' .. D.pleaIds[1])
      and hasHud('story.divide.hud.kaue.' .. D.pleaIds[2]) and duel.charges.crouch == charges0,
      ('lines=%s charges=%d'):format(table.concat(ids, ','), duel.charges.crouch - charges0))
    check('rest-again', health() > 90, ('health=%.1f'):format(health()))
    local name = L('story.divide.hud.name', { gender = WHO })
    check('cry', says(name, NAME) and not says(name, OTHER), name)
  end)
end

local function fallSteps()
  -- With the shield broken, he backs away and never bashes.
  askStep('before-back', function() bashes0, windups0 = duel.bashes, duel.windups end)
  add(4.0, function() go(offKaue(2.0), kaueAt()) end, function() askDuel('backed') end)
  askStep('backed', function()
    local d = dist(duel.kaue.at, duel.player)
    check('backs-away', d > D.holdM - Du.ARRIVE_M - 0.5 and duel.windups == windups0 and duel.bashes == bashes0,
      ('d=%.2f windups=%d bashes=%d'):format(d, duel.windups - windups0, duel.bashes - bashes0))
    shot('backed')
  end)
  -- DV08: a knockout after the break.
  knockoutSteps('SHIELD')
  askStep('reset-shield', function()
    local k = duel.kaue or {}
    local hold = Du.holdPoint(dv, PILLAR, D.entryM)
    check('reset-shield', events.KAUE_RESET ~= nil and events.KAUE_RESET.broken == true and k.record == 'ds_kaue_bare'
      and near(k.at, hold, 2.5) and duel.duel.broken and duel.duel.wounds == 0,
      ('record=%s at=%s hold=%s wounds=%s'):format(tostring(k.record), fmt2(k.at), fmt2(hold),
        tostring(duel.duel.wounds)))
    shot('reset-shield')
  end)
  -- His health's worth of rounds brings him down (three on Medium, four on
  -- Hard and Survival); E by him kneels.
  local ROUNDS = math.ceil(LV.health / dv.encounter.pistol.damage)
  for i = 1, ROUNDS do add(0.8, function() shoot() end) end
  waitDuel(3.0, 'down', function(d) return d.kaue and d.kaue.lying end, function()
    -- DV16: on the ground, alive.
    check('down', events.KAUE_DOWN ~= nil and duel.duel.down and duel.kaue.lying and not duel.kaue.dead and counts.KAUE_WOUNDED == ROUNDS,
      ('down=%s lying=%s wounds=%s'):format(tostring(duel.duel.down), tostring(duel.kaue.lying),
        tostring(duel.duel.wounds)))
  end)
  add(20.0, nil, function() check('down-line', hasHud('story.divide.hud.down')) shot('down') end,
    function() return hasHud('story.divide.hud.down') end)
  add(1.5, function() go(offKaue(1.2), kaueAt()) end)
  add(2.0, function() act() end, function()
    check('kneel', lastResult and lastResult.action == 'KNEEL' and lastResult.ok == true
      and events.ACCOUNT_STARTED and events.ACCOUNT_STARTED.pages == D.accountPages,
      ('result=%s pages=%s'):format(tostring(lastResult and lastResult.reason),
        tostring(events.ACCOUNT_STARTED and events.ACCOUNT_STARTED.pages)))
  end, function() return lastResult ~= nil end)
end

local function spoofSteps()
  -- DV11: the spoof, with no Kauê in the world.
  local base0
  add(1.0, function() askDuel('spoofed') end, function()
    local v = hud()
    base0 = v.rtkBase
    check('spoofed', events.SPOOF_STARTED ~= nil and events.SPOOF_STARTED.spoof == 'divide'
      and duel and duel.kaue == nil and duel.spoofed == true and events.KAUE_CAME == nil
      and (v.rtkStatus == 'GOOD' or v.rtkStatus == 'USABLE'),
      ('event=%s kaue=%s rtk=%s'):format(tostring(events.SPOOF_STARTED ~= nil), tostring(duel and duel.kaue ~= nil),
        tostring(v.rtkStatus)))
  end, function() return duel ~= nil end)
  add(2.0, function() go(point('D03'), point('D02')) end, function()
    local v = hud()
    check('spoof-drift', (v.rtkStatus == 'GOOD' or v.rtkStatus == 'USABLE') and (v.rtkText or ''):find('%d')
      and v.rtkBase ~= '' and v.rtkBase ~= base0, ('rtk=%s base=%s was=%s'):format(tostring(v.rtkStatus),
        tostring(v.rtkBase), tostring(base0)))
    shot('spoofed')
  end)
  add(2.0, function() act() end, function()
    check('d03-spoofed', lastResult and lastResult.reason == 'SPOOFED' and hasHud('story.divide.spoofed')
      and not accepted.D03, 'result=' .. tostring(lastResult and lastResult.reason))
  end, function() return lastResult ~= nil and t - stepStart > 1.0 end)
  -- Standing still already, the Surveyor needs no line on how to check: the
  -- check opens over the doubt's (the watchpost's probe walks to see it).
  add(12.0, nil, function()
    check('spoof-lines', counts.SPOOF_HINT == 1 and hasHud('story.divide.hud.spoofed'),
      ('hint=%s at=%d'):format(tostring(counts.SPOOF_HINT), hudAt('story.divide.hud.spoofed')))
  end, function() return hasHud('story.divide.hud.spoofed') end)
  mapStep('map-spoofed', function(v, off) return off > 3.0 and v.youText == L('plan.map.you') and v.spoofer == nil end)
  -- DV12: standing still opens the check, with no theory panel, and its
  -- window (C5.11), without the tutorial's steps.
  add(6.0, nil, function()
    local e = events.CHECK_OPENED
    check('check-open', e ~= nil and e.first == true and e.tutorial == false and #panels == 0,
      ('open=%s panels=%s'):format(tostring(e ~= nil), table.concat(panels, ',')))
  end, function() return events.CHECK_OPENED ~= nil end)
  local F = D.filter
  add(4.0, nil, function()
    local v = checkView()
    check('check-window', v.open and v.kind == 'divide' and v.tutorial == false and v.line == 'check.hint'
      and interfaces.UI.getMode() == 'Interface', ('open=%s kind=%s'):format(tostring(v.open), tostring(v.kind)))
    shot('check')
  end, function() return checkView().open and t - stepStart > 0.5 end)
  add(1.0)
  -- A miss: Space with the line off the band.
  add(6.0, function() lastResult = nil end, function()
    check('filter-miss', lastResult and lastResult.ok == true and events.FILTER_MISSED ~= nil and events.FILTER_LOCKED == nil,
      'result=' .. tostring(lastResult and lastResult.reason))
  end, function()
    local v = checkView()
    if v.at and not v.missed and not v.inBand then interfaces.DatumCheck.press() end
    return events.FILTER_MISSED ~= nil and lastResult ~= nil
  end)
  add(1.0, function() press(F.truePeak, checkView().seconds) end, function()
    check('filter-retry', lastResult and lastResult.reason == 'RETRY', 'result=' .. tostring(lastResult and lastResult.reason))
  end, function() return lastResult ~= nil end)
  -- Space again with the line on the true peak, once it sweeps again.
  add(10.0, nil, function()
    local e = events.FILTER_LOCKED
    local v = checkView()
    check('filter-locked', lastResult and lastResult.ok == true and e ~= nil and e.misses == 1
      and events.JAM_STARTED ~= nil and v.locked and v.line == 'check.locked',
      ('result=%s line=%s'):format(tostring(lastResult and lastResult.reason), tostring(v.line)))
  end, function()
    if checkView().inBand then interfaces.DatumCheck.press() end
    return events.FILTER_LOCKED ~= nil and checkView().line == 'check.locked'
  end)
  add(4.0, nil, function() check('check-closed', not checkView().open and interfaces.UI.getMode() == nil) end,
    function() return not checkView().open end)
  -- DV04: at once the jam, its satellites falling to none.
  add(2.0, nil, function()
    local v = hud()
    check('rtk-jammed', v.rtkStatus == 'JAMMED' and v.rtkIcon == 'jammed' and not (v.rtkText or ''):find('%d')
      and (v.rtkBase or ''):find('%d') ~= nil and v.rtkSats and v.rtkSats > 0 and v.rtkSats < dv.sky.satellites,
      ('rtk=%s text=%s base=%s sats=%s'):format(tostring(v.rtkStatus), tostring(v.rtkText), tostring(v.rtkBase),
        tostring(v.rtkSats)))
    shot('jamming')
  end, function() local n = hud().rtkSats return n ~= nil and n < dv.sky.satellites end)
  -- The filter's line waits behind the story lines on screen.
  add(6.0, nil, function() check('filter-line', hasHud('story.divide.hud.filter')) end,
    function() return hasHud('story.divide.hud.filter') end)
  add(6.0, nil, function()
    local v = hud()
    check('no-satellites', events.KAUE_JAMMED ~= nil and v.rtkStatus == 'JAMMED'
      and v.rtkBase == L('hud.rtk.noSatellites') and v.rtkSats == 0 and panels[1] == 'JAMMING',
      ('jammed=%s base=%s panels=%s'):format(tostring(events.KAUE_JAMMED ~= nil), tostring(v.rtkBase),
        table.concat(panels, ',')))
    shot('jammed')
  end, function() return events.KAUE_JAMMED ~= nil and #panels > 0 end)
end

local function bashSteps()
  -- DV07: the bash, and a dodge out of reach. Beyond the charge's reach
  -- between the two, where its clock stands still.
  add(D.charge.stumbleSeconds + LV.recoverySeconds, function() go(offKaue(D.charge.maxM + 6), kaueAt()) end,
    function() askDuel('before-bash') end)
  askStep('before-bash', function() bashes0, windups0, health0 = duel.bashes, duel.windups, health() end)
  add(LV.windupSeconds + 2.0, function() go(offKaue(1.5), kaueAt()) end, function()
    askDuel('bashed')
  end, function() return health() < health0 end)
  askStep('bashed', function()
    check('bash', duel.windups > windups0 and duel.bashes == bashes0 + 1 and duel.lastBash == LV.bashDamage
      and math.abs((health0 - health()) - LV.bashDamage) < 0.01,
      ('windups=%d bashes=%d damage=%s lost=%.1f'):format(duel.windups - windups0, duel.bashes - bashes0,
        tostring(duel.lastBash), health0 - health()))
    shot('bash')
  end)
  add(LV.recoverySeconds + 1.0, function() go(offKaue(D.charge.maxM + 6), kaueAt()) end)
  askStep('before-dodge', function() bashes0, windups0, health0 = duel.bashes, duel.windups, health() end)
  -- In the windup, out of reach: as a dodge does.
  local asked = -1
  add(3.0, function() go(offKaue(1.5), kaueAt()) end, nil, function()
    if duel ~= nil and duel.windups > windups0 then return true end
    if t - asked > 0.1 then askDuel('windup') asked = t end
    return false
  end)
  add(0.1, function() go(offKaue(D.bashReachM + 3.5), kaueAt()) end)
  add(LV.windupSeconds + 1.0, nil, function() askDuel('dodged') end)
  askStep('dodged', function()
    check('dodge', duel.windups == windups0 + 1 and duel.bashes == bashes0 and health() == health0,
      ('windups=%d bashes=%d health=%s'):format(duel.windups - windups0, duel.bashes - bashes0, tostring(health())))
  end)
  -- DV06: rounds, blocked.
  add(LV.recoverySeconds + 1.0, function() go(offKaue(D.charge.maxM + 6), kaueAt()) end)
  for i = 1, 2 do add(0.8, function() shoot() end) end
  -- Its line can wait behind one of his on screen (the HUD's story queue,
  -- C5.4a): up to a line's time.
  add(3.0 + 1.0, nil, nil, function() return hasHud('story.divide.hud.blocked') end)
  askStep('blocked', function()
    check('blocked', counts.KAUE_BLOCKED == 2 and hasHud('story.divide.hud.blocked') and duel.duel.strikes == 0
      and not duel.duel.broken and duel.kaue.record == 'ds_kaue',
      ('blocked=%s line=%s strikes=%s broken=%s record=%s'):format(tostring(counts.KAUE_BLOCKED),
        tostring(hasHud('story.divide.hud.blocked')), tostring(duel.duel.strikes), tostring(duel.duel.broken),
        tostring(duel.kaue.record)))
  end)
end

local function build()
  add(1.5, function() interfaces.DatumSettings.setLevel(LEVEL) end)
  add(4.0, function() core.sendGlobalEvent('DatumStartMission', { missionId = MISSION }) end)
  add(1.5, function() ask('start') askDuel('start') end, function()
    local r = report or {}
    check('mission', r.missionId == MISSION and missionSet == MISSION and r.baseId == dv.base.id,
      ('mission=%s set=%s'):format(tostring(r.missionId), tostring(missionSet)))
    check('spawn', r.here and near(r.here, dv.spawnM, 3.0) and r.cellX == SPAWN_CELL[1] and r.cellY == SPAWN_CELL[2],
      ('cell=%s,%s'):format(tostring(r.cellX), tostring(r.cellY)))
    check('hour', r.hour and math.abs(r.hour - HOUR) < 0.05, ('hour=%.2f'):format(r.hour or -1))
    check('no-creatures', r.encounter == MISSION and r.ants == 0 and r.level == LEVEL,
      ('ants=%s level=%s'):format(tostring(r.ants), tostring(r.level)))
    check('no-kaue', duel and duel.kaue == nil and duel.duel and not duel.duel.came,
      'kaue=' .. tostring(duel and duel.kaue and duel.kaue.record))
    shot('spawn')
  end)
  add(2.0, function() go(B, point('D01')) end)
  add(2.0, function() act() end, function() check('install', events.BASE_DEPLOYED ~= nil) end)
  add(dv.base.setupSeconds + 1.0, nil, function() check('active', events.BASE_ACTIVE ~= nil) end,
    function() return events.BASE_ACTIVE ~= nil end)
  -- DV02: the crest.
  observeSteps('D01')
  add(0.5, nil, function() check('not-yet', events.KAUE_CAME == nil) end)
  observeSteps('D02')
  spoofSteps()
  -- DV03 (C5.12): he comes, near the Surveyor on the valley's side, and walks
  -- to them where they wait.
  waitDuel(8.0, 'came', function(d) return events.KAUE_CAME ~= nil and d.kaue ~= nil and d.kaue.at ~= nil end, function()
    local k = duel.kaue
    check('came', events.KAUE_CAME ~= nil and created.KAUE == true and k.record == 'ds_kaue'
      and near(k.at, here(), D.comesAtM + 1) and not near(k.at, here(), D.speakRadiusM)
      and dist(k.at, D.entryM) < dist(here(), D.entryM),
      ('event=%s checkpoint=%s record=%s at=%s d=%.1f'):format(tostring(events.KAUE_CAME ~= nil), tostring(created.KAUE),
        tostring(k.record), fmt2(k.at), dist(k.at, here())))
    cameAt, cameD = t, dist(k.at, here())
    shot('came')
  end)
  -- His line waits its turn behind the jam's.
  add(8.0, nil, function() askDuel('walking') end, function()
    return hasHud('story.divide.hud.approach') and t - stepStart > 3.0
  end)
  askStep('walking', function()
    local k = duel.kaue or {}
    check('approach', hasHud('story.divide.hud.approach') and k.active == true and k.at
      and dist(k.at, here()) < cameD - 3.0,
      ('active=%s at=%s d=%.1f line=%s'):format(tostring(k.active), fmt2(k.at), k.at and dist(k.at, here()) or -1,
        tostring(hasHud('story.divide.hud.approach'))))
  end)
  -- Turned to the valley, as his line asks, to see him come: a little to one
  -- side of him, so the figure does not hide him from the camera.
  add(1.0, function()
    local X, K = here(), kaueAt()
    local dx, dy, c, k = K[1] - X[1], K[2] - X[2], math.cos(math.rad(12)), math.sin(math.rad(12))
    go(X, { X[1] + dx * c - dy * k, X[2] + dx * k + dy * c, X[3] })
  end, function() shot('reveal') end)
  closeUpSteps()
  add(4.0, nil, function()
    check('no-stale-line', not hasHud('story.divide.hud.check'))
    check('jam-lines', counts.KAUE_JAMMED == 1 and counts.DUEL_OBJECTIVE == 1 and hasHud('story.divide.hud.jammed')
      and hudAt('story.divide.hud.jammed') < hudAt('story.divide.hud.approach')
      and hudAt('story.divide.hud.approach') < hudAt('story.divide.hud.objective') and #panels == 1,
      ('jammed=%s objective=%s at=%d,%d,%d panels=%s'):format(tostring(counts.KAUE_JAMMED), tostring(counts.DUEL_OBJECTIVE),
        hudAt('story.divide.hud.jammed'), hudAt('story.divide.hud.approach'), hudAt('story.divide.hud.objective'),
        table.concat(panels, ',')))
  end, function() return hudAt('story.divide.hud.objective') > 0 end)
  -- DV05: within 20 m of the Surveyor, who has not moved, he talks, and closes to his hold.
  -- DV04: D03 is refused while the jam holds. After his close-up, so that its
  -- line does not hold back the story's.
  add(2.0, function() act() end, function()
    check('d03-refused', lastResult and lastResult.reason == 'JAMMED' and hasHud('story.divide.unfinished')
      and not accepted.D03, 'result=' .. tostring(lastResult and lastResult.reason))
  end, function() return lastResult ~= nil and t - stepStart > 1.0 end)
  askStep('before-talk', function() health0 = health() end)
  add(3 * D.speakSeconds + 4.0, nil, function()
    local ids, gaps, ok = {}, {}, #spoken >= 3
    for i, s in ipairs(spoken) do
      ids[#ids + 1] = s.lineId
      if i > 1 then gaps[#gaps + 1] = ('%.1f'):format(s.sim - spoken[i - 1].sim) end
      if i <= 3 and s.lineId ~= D.lineIds[i] then ok = false end
      if i > 1 and i <= 3 and math.abs(s.sim - spoken[i - 1].sim - D.speakSeconds) > 0.5 then ok = false end
    end
    -- The first in close-up, the others on the HUD's line.
    check('lines', ok and hasHud('story.divide.hud.kaue.' .. D.lineIds[2]),
      ('lines=%s gaps=%s'):format(table.concat(ids, ','), table.concat(gaps, ',')))
    local wait = spoken[1] and spoken[1].t - cameAt or -1
    check('speaks-soon', wait >= 0 and wait < 12, ('seconds=%.1f'):format(wait))
  end, function() return #spoken >= 3 and t - spoken[3].t > 0.5 end)
  waitDuel(12.0, 'hold', function(d)
    return d.kaue and d.player and dist(d.kaue.at, d.player) <= D.holdM + Du.ARRIVE_M + 0.3
  end, function()
    local k = duel.kaue or {}
    local P = duel.player
    local d = k.at and P and dist(k.at, P) or -1
    -- (C6.9: his first charge is due seconds later.)
    check('hold', math.abs(d - D.holdM) <= Du.ARRIVE_M + 0.3 and health() == health0 and duel.bashes == 0,
      ('d=%.2f health=%s bashes=%s'):format(d, tostring(health()), tostring(duel.bashes)))
    shot('talk')
  end)
  chargeSteps()
  bashSteps()
  -- DV08: a knockout before the break.
  knockoutSteps('KAUE')
  local backAt = Du.comingPoint(dv, PILLAR)
  askStep('reset-kaue', function()
    local k = duel.kaue or {}
    -- Off the pillar on the valley's side when he came back, and since then at most at his walk.
    local tol = 3.0 + D.walkMps * (t - (resetAt or t))
    check('reset-kaue', events.KAUE_RESET ~= nil and events.KAUE_RESET.broken == false and k.record == 'ds_kaue'
      and near(k.at, backAt, tol) and duel.halves == nil and duel.duel.came and not duel.duel.broken
      and duel.duel.strikes == 0, ('record=%s at=%s halves=%s strikes=%s'):format(tostring(k.record), fmt2(k.at),
        tostring(duel.halves ~= nil), tostring(duel.duel.strikes)))
    shot('reset-kaue')
    spoken.before = #spoken
  end)
  -- No rest in the light while his shield holds.
  add(1.5, function() setHealth(60) end, function()
    check('no-rest', math.abs(health() - 60) < 0.01, ('health=%.1f'):format(health()))
    setHealth(dv.encounter.player.health)
  end)
  -- He comes on again to the Surveyor by the pillar.
  waitDuel(20.0, 'coming', function(d) return d.kaue and d.kaue.at and dist(d.kaue.at, backAt) > 8.0 end, function()
    local k = duel.kaue
    check('comes-again', dist(k.at, backAt) > 8.0, ('at=%s active=%s'):format(fmt2(k.at), tostring(k.active)))
  end)
  -- DV06: the facão breaks the shield at the level's strikes; DV15: two
  -- bursts of the jam on the way, the second with the haze and the noise off.
  add(1.0, function() go(offKaue(15), kaueAt()) end)
  waitDuel(25.0, 'closed', function(d) return d.kaue and d.player and dist(d.kaue.at, d.player) < D.holdM + 1.5 end,
    function()
      check('closed', dist(duel.kaue.at, duel.player) < D.holdM + 1.5,
        ('d=%.2f'):format(dist(duel.kaue.at, duel.player)))
      -- DV14: his lines start again after the restore, the close-up does not.
      local v = interfaces.DatumCloseUp.view()
      check('closeup-once', #spoken > spoken.before and spoken[spoken.before + 1].lineId == D.lineIds[1]
        and v.count == 1 and not v.open, ('lines=%d of %d closeups=%d'):format(#spoken - spoken.before, #spoken, v.count))
    end)
  shieldSteps()
  askStep('struck', function()
    check('struck', duel.duel.strikes == LV.shieldStrikes - 1 and not duel.duel.broken and counts.SHIELD_STRUCK
      == LV.shieldStrikes - 1, ('strikes=%s'):format(tostring(duel.duel.strikes)))
  end)
  add(0.6, function() strike() end)
  waitDuel(3.0, 'broken', function(d) return d.kaue and d.kaue.record == 'ds_kaue_bare' and d.halves ~= nil end,
    function()
      local k = duel.kaue
      check('broken', events.SHIELD_BROKEN ~= nil and duel.duel.broken and k.record == 'ds_kaue_bare'
        and duel.halves and near(duel.halves.at, k.at, 1.5) and created.SHIELD == true,
        ('record=%s halves=%s checkpoint=%s'):format(tostring(k.record), fmt2(duel.halves and duel.halves.at),
          tostring(created.SHIELD)))
      shot('broken')
    end)
  add(2.0, nil, function()
    local v = hud()
    check('fix-back', not duel.jammed and v.rtkStatus ~= 'JAMMED' and (v.rtkStatus == 'GOOD' or v.rtkStatus == 'USABLE')
      and v.rtkSats == dv.sky.satellites,
      ('jammed=%s rtk=%s text=%s sats=%s'):format(tostring(duel.jammed), tostring(v.rtkStatus), tostring(v.rtkText), tostring(v.rtkSats)))
  end)
  add(12.0, nil, function()
    local a, b, c = hudAt('story.divide.hud.shield'), hudAt('story.divide.hud.name'), hudAt('story.divide.hud.ask')
    check('name', a > 0 and a < b and b < c and events.NAME_SPOKEN ~= nil and events.NAME_ASKED ~= nil,
      ('at=%d,%d,%d'):format(a, b, c))
  end, function() return hudAt('story.divide.hud.ask') > 0 end)
  pleaSteps()
  fallSteps()
  accountSteps()
  add(1.0)
end

local built = false
local function onFrame()
  trace()
  dodgeCharge()
  local key = interfaces.DatumHud and interfaces.DatumHud.view().messageKey
  if key and key ~= hudLines[#hudLines] then
    hudLines[#hudLines + 1] = key
    log('hud %s', key)
  end
  local P = interfaces.DatumProtagonist
  local v = P and P.view()
  if v and v.open then P.choose(WHO) end
  if interfaces.UI.getMode() == 'Journal' then
    -- A theory panel (C5.10: JAMMING) is recorded, then closed.
    -- Its window is made a frame after the mode: closed once it is open.
    local jv = interfaces.DatumJournal and interfaces.DatumJournal.view()
    if jv and jv.panel and panels[#panels] ~= jv.panel then
      panels[#panels + 1] = jv.panel
      log('panel %d %s', #panels, jv.panel)
    end
    if not jv or jv.open then interfaces.UI.removeMode('Journal') end
  end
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
    DatumMusic = function(e) cues[#cues + 1] = e.cue end,
    DatumMissionEvents = function(e)
      for _, ev in ipairs(e.events) do
        events[ev.type] = ev
        counts[ev.type] = (counts[ev.type] or 0) + 1
        if ev.type == 'OBSERVATION_ACCEPTED' then accepted[ev.pointId] = true end
        if ev.type == 'CHECKPOINT_CREATED' then created[ev.checkpoint] = true log('checkpoint %s', ev.checkpoint) end
        if ev.type == 'KAUE_SPOKE' then
          -- In simulation time, as the duel's clock runs.
          spoken[#spoken + 1] = { lineId = ev.lineId, t = t, sim = core.getSimulationTime() }
          log('spoke %s t=%.1f', ev.lineId, t)
        end
        -- Whatever he was at is over, a charge as well.
        if ev.type == 'KAUE_RESET' then resetAt, charge.stage = t, nil end
      end
    end,
    -- The coordinator's own KAUE_HIT reports are not the probe's commands.
    DatumCommandResult = function(r) if r.action ~= 'KAUE_HIT' then lastResult = r end end,
    DatumMissionSet = function(e) missionSet = e.missionId end,
    DatumDivideCharge = function(e)
      charge.stage = e.stage
      if e.stage == 'hit' then charge.hits = charge.hits + 1 end
      if e.stage == 'stumble' then charge.stumbles = charge.stumbles + 1 end
      log('charge %s t=%.1f', e.stage, t)
    end,
    DatumM1Report = function(r) report = r end,
    DatumDivideReport = function(r) duel = r end,
    DatumRestored = function(e) if e.checkpoint then restored = e end end,
  },
}
