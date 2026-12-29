-- C5.6: the duel of mission 10 in the domain (domain/duel.lua,
-- specs/divide.md#the-rules-for-the-domain): Kauê's coming, the jam, his
-- lines, the shield, the bash, the wound, the account, the checkpoints and
-- the campaign's end; C6.9: his charge, the jam's bursts into the pack, his
-- pleas and the refuge's light.
local H = require("tests.helpers")
local M = require("domain.mission")
local Du = require("domain.duel")
local Sp = require("domain.spoof")
local HUD = require("domain.hud")
local C = require("domain.campaign")
local S = require("domain.survey")
local U = require("domain.util")

local function divide() return U.deepcopy(require("domain.fixtures.divide_10")) end

local function types(events)
  local out = {}
  for _, e in ipairs(events) do out[#out + 1] = e.type end
  return table.concat(out, " ")
end

-- A mission with the base active and D01 and D02 accepted, the spoof
-- beaten, the jam's lesson over and Kauê come (C5.10).
local function spoofed(def, opts)
  local state = H.surveying(def, opts)
  assert.is_true(H.observe(state, def, "D01").ok)
  assert.is_false(M.spoofed(state))
  assert.is_true(H.observe(state, def, "D02").ok)
  assert.is_truthy(state.observations.D02)
  assert.is_true(M.spoofed(state))
  return state
end

local function came(def, opts)
  local state = spoofed(def, opts)
  local X = H.point(def, "D02").markM
  H.beatSpoof(state, def, X)
  assert.is_false(state.duel.came)
  H.run(state, def, def.duel.jam.lessonSeconds + def.duel.revealSeconds + 0.2, 30, { X = X })
  assert.is_true(state.duel.came)
  return state
end

-- Hit Kauê n times with a tool; returns the events.
local function hit(state, def, tool, n)
  local all = {}
  for _ = 1, n or 1 do
    local r = M.command(state, def, H.cmd(state, "KAUE_HIT", tool), { X = def.base.markM })
    for _, e in ipairs(r.events) do all[#all + 1] = e end
  end
  return all
end

local function breakShield(state, def)
  return hit(state, def, "facao", Du.level(def, state.difficulty).shieldStrikes)
end

local function bringDown(state, def)
  breakShield(state, def)
  local n = math.ceil(Du.level(def, state.difficulty).health / def.encounter.pistol.damage)
  return hit(state, def, "pistol", n)
end

describe("mission 10's duel (C5.6, domain/duel.lua)", function()
  local def
  before_each(function() def = divide() end)

  it("spoofs the fix when D01 and D02 are accepted, with no Kauê in the world (DV11)", function()
    local state = H.surveying(def)
    H.observe(state, def, "D01")
    local X = H.point(def, "D02").markM
    M.command(state, def, H.cmd(state, "OBSERVE"), { X = X })
    local events = H.run(state, def, def.rover.dwellSeconds, 30, { X = X })
    assert.is_truthy(H.hasEvent(events, "OBSERVATION_ACCEPTED", "pointId", "D02"))
    local e = H.hasEvent(events, "SPOOF_STARTED")
    assert.is_truthy(e)
    assert.are.equal("divide", e.spoof)
    assert.is_nil(HUD.eventMessage(e), "a deceived receiver shows nothing")
    assert.is_nil(H.hasEvent(events, "KAUE_CAME"))
    assert.is_true(M.spoofed(state))
    assert.is_false(M.jammed(state))
    assert.is_false(state.duel.came)
    -- Once only.
    assert.is_false(Du.afterObservation(def, state.duel, state.observations, {}))
  end)

  it("does not spoof for D03 alone", function()
    local state = H.surveying(def)
    H.observe(state, def, "D03")
    H.observe(state, def, "D01")
    assert.is_false(M.spoofed(state))
    assert.is_false(state.duel.came)
  end)

  it("drifts the reported position towards the valley while the panel keeps its class (DV11)", function()
    local state = spoofed(def)
    local X = H.point(def, "D02").markM
    local sp = def.duel.spoof
    -- Half the hint's time: no doubt yet, the offset growing at driftMps.
    local events = H.run(state, def, 2, 30, { X = X, velocityEN = { 0, 0 } })
    assert.is_nil(H.hasEvent(events, "SPOOF_HINT"))
    local R = M.reported(state, def, X)
    H.near(S.distH(R, X), 2 * sp.driftMps, 0.05, "offset after 2 s")
    assert.is_true(R[1] > X[1], "towards the valley, east")
    local _, coverage = M.update(state, def, { dt = 0.01, X = X })
    local panel = HUD.rtkPanel(state, def, coverage, M.jammed(state), M.satellites(state, def))
    assert.is_true(panel.status == "GOOD" or panel.status == "USABLE", panel.status)
    assert.is_truthy(panel.args.h)
    H.near(panel.base.args.d, S.dist3(R, def.base.markM), 0.1, "the baseline follows the false position")
    -- The doubt, then how to check it, after hintSeconds.
    events = H.run(state, def, sp.hintSeconds - 2 + 0.1, 30, { X = X, velocityEN = { 0, 0 } })
    local hint = H.hasEvent(events, "SPOOF_HINT")
    assert.is_truthy(hint)
    assert.are.equal("story.divide.hud.spoofed", (HUD.eventMessage(hint)))
    assert.are.equal("story.divide.hud.check", (HUD.eventMessage(H.hasEvent(events, "CHECK_HINT"))))
    -- The check open, the line on how to open it is out of date; closed with
    -- the spoof on, it shows again (C5.11).
    assert.are.equal("story.divide.hud.check", HUD.supersededMessage({ type = "CHECK_OPENED", spoof = "divide" }))
    assert.is_nil(HUD.supersededMessage(hint))
    assert.are.equal("story.divide.hud.check", (HUD.eventMessage({ type = "CHECK_CLOSED", spoof = "divide" })))
    -- Up to maxOffsetM, not beyond.
    H.run(state, def, 60, 10, { X = { X[1], X[2], X[3] }, velocityEN = { 2, 0 } })
    H.near(S.distH(M.reported(state, def, X), X), sp.maxOffsetM, 1e-6, "the most offset")
    -- D03 refused as spoofed.
    local D03 = H.point(def, "D03").markM
    local r = M.command(state, def, H.cmd(state, "OBSERVE"), { X = D03 })
    assert.is_false(r.ok)
    assert.are.equal("SPOOFED", r.reason)
    assert.are.equal("story.divide.spoofed", (HUD.commandMessage(def, r)))
  end)

  it("opens the check standing still, without a panel; a miss waits for the retry; Space in the band locks (DV12)", function()
    local state = spoofed(def)
    local X = H.point(def, "D02").markM
    local sp, f = def.duel.spoof, def.duel.filter
    H.run(state, def, sp.hintSeconds + 0.1, 30, { X = X, velocityEN = { 0, 0 } })
    -- Walking keeps it shut.
    local events = H.run(state, def, sp.stillSeconds + 1, 30, { X = X, velocityEN = { 1.5, 0 } })
    assert.is_nil(H.hasEvent(events, "CHECK_OPENED"))
    events = H.run(state, def, sp.stillSeconds + 0.1, 30, { X = X, velocityEN = { 0, 0 } })
    local open = H.hasEvent(events, "CHECK_OPENED")
    assert.is_truthy(open)
    assert.is_true(open.first)
    assert.is_false(open.tutorial)
    -- No theory panel opens for it: the divide teaches only the jam.
    local T = require("domain.teaching")
    assert.are.same({}, T.step(T.new(), def, { X = X, events = events }))
    -- Esc closes it, the spoof going on; standing still opens it again.
    local r = M.command(state, def, H.cmd(state, "CHECK_CLOSED"), { X = X })
    assert.is_true(r.ok)
    assert.is_true(M.spoofed(state))
    events = H.run(state, def, sp.stillSeconds + 0.1, 30, { X = X, velocityEN = { 0, 0 } })
    open = H.hasEvent(events, "CHECK_OPENED")
    assert.is_truthy(open)
    assert.is_false(open.first)
    -- A miss, outside the level's band.
    local band = f.band[state.difficulty]
    local c = H.cmd(state, "FILTER_PRESS")
    c.at, c.t = f.truePeak + band / 2 + 0.05, 0.4
    r = M.command(state, def, c, { X = X })
    assert.is_true(r.ok)
    assert.is_truthy(H.hasEvent(r.events, "FILTER_MISSED"))
    assert.is_true(M.spoofed(state))
    -- Within the retry time a press is refused, even in the band.
    c = H.cmd(state, "FILTER_PRESS")
    c.at, c.t = f.truePeak, 0.4 + f.retrySeconds - 0.1
    r = M.command(state, def, c, { X = X })
    assert.is_false(r.ok)
    assert.are.equal("RETRY", r.reason)
    -- After it, in the band at its edge: the filter locks and the jam begins.
    c = H.cmd(state, "FILTER_PRESS")
    c.at, c.t = f.truePeak - band / 2 + 0.001, 0.4 + f.retrySeconds + 0.1
    r = M.command(state, def, c, { X = X })
    assert.is_true(r.ok, r.reason)
    assert.are.equal("FILTER_LOCKED JAM_STARTED", types(r.events))
    assert.are.equal("story.divide.hud.filter", (HUD.eventMessage(r.events[1])))
    assert.is_false(M.spoofed(state))
    assert.are.same({ X[1], X[2], X[3] }, M.reported(state, def, X))
    assert.is_true(M.jammed(state))
    assert.are.equal(1, state.spoof.misses)
  end)

  it("drowns every signal from the lock, the satellites falling to none, then Kauê comes (DV03, DV04)", function()
    local state = spoofed(def)
    local X = H.point(def, "D03").markM
    H.beatSpoof(state, def, H.point(def, "D02").markM)
    local j = def.duel.jam
    assert.are.equal(def.sky.satellites, M.satellites(state, def))
    -- Anywhere on the divide, the refuge included.
    local _, coverage = M.update(state, def, { dt = 0.01, X = def.base.markM })
    local panel = HUD.rtkPanel(state, def, coverage, M.jammed(state), M.satellites(state, def))
    assert.are.equal("JAMMED", panel.status)
    assert.are.same({}, panel.args)
    assert.are.equal("hud.rtk.satellites", panel.base.key)
    -- Half the lesson: half the satellites.
    local events = H.run(state, def, j.lessonSeconds / 2, 30, { X = X })
    assert.are.equal(math.ceil(def.sky.satellites / 2), M.satellites(state, def))
    assert.is_nil(H.hasEvent(events, "KAUE_JAMMED"))
    events = H.run(state, def, j.lessonSeconds / 2 + 0.1, 30, { X = X })
    assert.are.equal(0, M.satellites(state, def))
    local e = H.hasEvent(events, "KAUE_JAMMED")
    assert.is_truthy(e)
    assert.are.equal("story.divide.hud.jammed", (HUD.eventMessage(e)))
    -- His figure is put near the Surveyor then, behind the panel (C5.12).
    H.near(S.distH(e.atM, X), def.duel.comesAtM, 1e-9, "comes at")
    assert.is_nil(H.hasEvent(events, "KAUE_CAME"))
    _, coverage = M.update(state, def, { dt = 0.01, X = X })
    panel = HUD.rtkPanel(state, def, coverage, M.jammed(state), M.satellites(state, def))
    assert.are.equal("hud.rtk.noSatellites", panel.base.key)
    -- The JAMMING panel is due on it, once.
    local T = require("domain.teaching")
    local teach = T.new()
    assert.are.same({ "JAMMING" }, T.step(teach, def, { X = X, events = events }))
    assert.are.same({}, T.step(teach, def, { X = X, events = events }))
    -- revealSeconds later he comes, with the objective and the checkpoint.
    events = H.run(state, def, def.duel.revealSeconds + 0.1, 30, { X = X })
    local came_ = H.hasEvent(events, "KAUE_CAME")
    assert.is_truthy(came_)
    -- With no figure told of, from where the jam's end put him.
    assert.are.same(e.atM, came_.atM)
    assert.are.equal("story.divide.hud.approach", (HUD.eventMessage(came_)))
    assert.are.equal("story.divide.hud.objective", (HUD.eventMessage(H.hasEvent(events, "DUEL_OBJECTIVE"))))
    assert.is_truthy(H.hasEvent(events, "CHECKPOINT_CREATED", "checkpoint", "KAUE"))
    assert.are.equal("KAUE", state.checkpointName)
    assert.is_true(M.jammed(state))
  end)

  it("refuses observations while jammed and interrupts one in progress (DV04)", function()
    local state = spoofed(def)
    local X = H.point(def, "D03").markM
    -- An occupation of D03 is refused as spoofed; then the lock jams.
    H.beatSpoof(state, def, H.point(def, "D02").markM)
    local r = M.command(state, def, H.cmd(state, "OBSERVE"), { X = X })
    assert.is_false(r.ok)
    assert.are.equal("JAMMED", r.reason)
    assert.are.equal("story.divide.unfinished", (HUD.commandMessage(def, r)))
    -- One in progress when the jam begins is interrupted.
    local fresh = spoofed(divide())
    local d2 = divide()
    fresh.spoof.locked, fresh.spoof.started = false, false
    fresh.dwell = { pointId = "D03", baseId = d2.base.id, elapsed = 0, worstH = 0.5, worstV = 0.9, lastD = 100 }
    Du.filterLocked(d2, fresh.duel, {})
    local events = M.update(fresh, d2, { dt = 0.1, X = X })
    local e = H.hasEvent(events, "DWELL_INTERRUPTED")
    assert.is_truthy(e)
    assert.are.equal("JAMMED", e.cause)
    assert.is_nil(fresh.dwell)
    assert.is_nil(fresh.observations.D03)
  end)

  it("interrupts an occupation in progress when the spoof takes the fix", function()
    local state = H.surveying(def)
    H.observe(state, def, "D01")
    local X = H.point(def, "D03").markM
    assert.is_true(M.command(state, def, H.cmd(state, "OBSERVE"), { X = X }).ok)
    Sp.start(def, state.spoof, {})
    local events = M.update(state, def, { dt = 0.1, X = X })
    local e = H.hasEvent(events, "DWELL_INTERRUPTED")
    assert.is_truthy(e)
    assert.are.equal("SPOOFED", e.cause)
  end)

  it("says his lines within the speaking radius, in order, every speakSeconds (DV05)", function()
    local state = came(def)
    local X = def.base.markM
    local kaue = { X[1] + def.duel.speakRadiusM - 2, X[2], X[3] }
    local spoken = {}
    local hz = 10
    for _ = 1, math.floor((3 * def.duel.speakSeconds + 0.5) * hz) do
      for _, e in ipairs(M.update(state, def, { dt = 1 / hz, X = X, kaue = kaue })) do
        if e.type == "KAUE_SPOKE" then spoken[#spoken + 1] = e.lineId end
      end
    end
    -- The first at once, then one every speakSeconds, then the first again.
    assert.are.same({ "wait", "look", "help", "wait" }, spoken)
    assert.are.equal("story.divide.hud.kaue.wait",
      (HUD.eventMessage({ type = "KAUE_SPOKE", duel = "divide", lineId = "wait" })))
    -- Beyond the radius he says nothing.
    local far = { X[1] + def.duel.speakRadiusM + 5, X[2], X[3] }
    local events = H.run(state, def, 2 * def.duel.speakSeconds, hz, { X = X, kaue = far })
    assert.is_nil(H.hasEvent(events, "KAUE_SPOKE"))
  end)

  it("shows his face at his first line, once a mission (DV14)", function()
    local state = came(def)
    local X = def.base.markM
    local kaue = { X[1] + def.duel.speakRadiusM - 1, X[2], X[3] }
    local function spoken(seconds)
      local out = {}
      for _, e in ipairs(H.run(state, def, seconds, 10, { X = X, kaue = kaue })) do
        if e.type == "KAUE_SPOKE" then out[#out + 1] = e end
      end
      return out
    end
    local lines = spoken(def.duel.speakSeconds + 0.5)
    assert.are.equal(2, #lines)
    assert.are.equal(def.duel.closeUpSeconds, lines[1].closeUp)
    assert.is_nil(lines[2].closeUp)
    -- The close-up carries the line itself: the HUD does not repeat it.
    assert.is_nil(HUD.eventMessage(lines[1]))
    -- Nor does the line that someone comes outlast it.
    assert.are.equal("story.divide.hud.approach", HUD.supersededMessage(lines[1]))
    assert.is_nil(HUD.supersededMessage(lines[2]))
    assert.are.equal("story.divide.hud.kaue.look", (HUD.eventMessage(lines[2])))
    -- He cannot reach the Surveyor, who stands still, while it lasts.
    local near = def.duel.comesAtM - def.duel.revealSeconds * (def.encounter.player.runMps + def.duel.walkMps)
    assert.is_true(near - def.duel.closeUpSeconds * def.duel.walkMps > def.duel.bashReachM)
    -- A knockout starts his lines again, not the close-up.
    M.update(state, def, { dt = 0.1, X = X, incapacitated = true })
    lines = spoken(1)
    assert.are.equal("wait", lines[1].lineId)
    assert.is_nil(lines[1].closeUp)
    assert.are.equal("story.divide.hud.kaue.wait", (HUD.eventMessage(lines[1])))
  end)

  it("blocks every round and breaks the shield at the level's facão strikes (DV06)", function()
    for _, level in ipairs({ "easy", "medium", "hard", "survival" }) do
      local state = came(def, { difficulty = level })
      local events = hit(state, def, "pistol", 6)
      assert.are.equal(6, #events)
      for _, e in ipairs(events) do assert.are.equal("KAUE_BLOCKED", e.type) end
      assert.are.equal("story.divide.hud.blocked", (HUD.eventMessage(events[1])))
      assert.are.equal(0, state.duel.wounds)
      local n = def.duel.levels[level].shieldStrikes
      events = hit(state, def, "facao", n - 1)
      assert.is_false(state.duel.broken, level)
      events = hit(state, def, "facao", 1)
      assert.is_true(state.duel.broken, level)
      assert.are.equal("SHIELD_STRUCK SHIELD_BROKEN NAME_SPOKEN NAME_ASKED CHECKPOINT_CREATED", types(events))
      assert.are.equal("SHIELD", events[5].checkpoint)
      assert.are.equal("story.divide.hud.shield", (HUD.eventMessage(events[2])))
      assert.are.equal("story.divide.hud.name", (HUD.eventMessage(events[3])))
      assert.are.equal("story.divide.hud.ask", (HUD.eventMessage(events[4])))
    end
  end)

  it("ends the jam when the shield breaks", function()
    local state = came(def)
    local X = H.point(def, "D03").markM
    local near = { X[1] + 10, X[2], X[3] }
    M.update(state, def, { dt = 0.1, X = X, kaue = near })
    assert.is_true(M.jammed(state))
    breakShield(state, def)
    assert.is_false(M.jammed(state))
    M.update(state, def, { dt = 0.1, X = X, kaue = near })
    assert.is_false(M.jammed(state))
    assert.is_true(H.observe(state, def, "D03").ok)
    assert.is_truthy(state.observations.D03)
  end)

  it("takes each hit's damage from his health once the shield is broken, and he falls once", function()
    local state = came(def)
    breakShield(state, def)
    local health = def.duel.levels.medium.health
    local events = hit(state, def, "pistol", 2)
    assert.are.equal(2 * def.encounter.pistol.damage, state.duel.wounds)
    assert.is_false(state.duel.down)
    events = hit(state, def, "facao", 1)
    assert.is_false(state.duel.down)
    events = hit(state, def, "facao", 1)
    -- 25 + 25 + 12.5 + 12.5 = 75: down on Medium.
    assert.are.equal(health, state.duel.wounds)
    assert.is_true(state.duel.down)
    local e = H.hasEvent(events, "KAUE_DOWN")
    assert.is_truthy(e)
    assert.are.equal("story.divide.hud.down", (HUD.eventMessage(e)))
    -- Nothing more lands.
    local r = M.command(state, def, H.cmd(state, "KAUE_HIT", "pistol"), { X = def.base.markM })
    assert.is_false(r.ok)
    assert.is_true(r.ignored)
  end)

  it("ignores hits before he comes, and unknown tools", function()
    local state = H.surveying(def)
    local r = M.command(state, def, H.cmd(state, "KAUE_HIT", "pistol"), { X = def.base.markM })
    assert.is_true(r.ignored)
    state = came(def)
    r = M.command(state, def, H.cmd(state, "KAUE_HIT", "rock"), { X = def.base.markM })
    assert.is_true(r.ignored)
    assert.are.equal(0, state.duel.strikes)
  end)

  it("opens the account by him once he is down, then ends the game (DV09)", function()
    local state = came(def)
    local X = def.base.markM
    local kaue = { X[1] + 1.5, X[2], X[3] }
    -- Before he is down, E by him does nothing.
    assert.are_not.equal("KNEEL", (M.surveyAction(state, def, X, kaue)))
    local r = M.command(state, def, H.cmd(state, "KNEEL", "KAUE"), { X = X, kaue = kaue })
    assert.is_false(r.ok)
    bringDown(state, def)
    -- Beyond the kneel reach, no.
    local far = { X[1] + def.duel.kneelReachM + 1, X[2], X[3] }
    assert.are_not.equal("KNEEL", (M.surveyAction(state, def, X, far)))
    r = M.command(state, def, H.cmd(state, "KNEEL", "KAUE"), { X = X, kaue = far })
    assert.is_false(r.ok)
    assert.are.equal("NO_TARGET", r.reason)
    local action, target = M.surveyAction(state, def, X, kaue)
    assert.are.equal("KNEEL", action)
    assert.are.equal("KAUE", target)
    r = M.command(state, def, H.cmd(state, "KNEEL", "KAUE"), { X = X, kaue = kaue })
    assert.is_true(r.ok)
    local e = H.hasEvent(r.events, "ACCOUNT_STARTED")
    assert.are.equal(def.duel.accountPages, e.pages)
    r = M.command(state, def, H.cmd(state, "KNEEL", "KAUE"), { X = X, kaue = kaue })
    assert.are.equal("ALREADY_RECORDED", r.reason)
    r = M.command(state, def, H.cmd(state, "ACCOUNT_ENDED"), { X = X })
    assert.is_true(r.ok)
    assert.are.equal("KAUE_DIED FINALE", types(r.events))
    assert.are.equal("FINALE", state.phase)
    assert.is_true(state.progression)
    assert.is_nil(state.report)
    assert.are.equal("divide-10", state.finale.missionId)
    assert.is_true(state.finale.duel.ended)
    -- After the end nothing runs, and the panel hides.
    local events, coverage = M.update(state, def, { dt = 0.1, X = X, kaue = kaue })
    assert.are.same({}, events)
    assert.is_nil(HUD.rtkPanel(state, def, coverage or {}, false))
    assert.is_nil(M.surveyAction(state, def, X, kaue))
    r = M.command(state, def, H.cmd(state, "ACCOUNT_ENDED"), { X = X })
    assert.is_true(r.ignored)
  end)

  it("files no report: E at the base never submits, and a submit is refused", function()
    local state = came(def)
    breakShield(state, def)
    H.observe(state, def, "D03")
    assert.are.equal(3, state.observationCount)
    assert.is_nil(M.surveyAction(state, def, def.base.markM))
    local r = M.command(state, def, H.cmd(state, "SUBMIT"), { X = def.base.markM })
    assert.is_false(r.ok)
    assert.are.equal("NO_REPORT", r.reason)
    assert.is_nil(HUD.commandMessage(def, r))
    assert.is_nil(state.report)
  end)

  it("restores KAUE before the break: on the valley's side of the pillar, the shield whole (DV08)", function()
    local state = came(def)
    hit(state, def, "facao", 2)
    local events = M.update(state, def, { dt = 0.1, X = def.base.markM, incapacitated = true })
    local e = H.hasEvent(events, "KAUE_RESET")
    assert.is_truthy(e)
    assert.are.same(Du.comingPoint(def, def.checkpointSpawnM), e.atM)
    H.near(S.distH(e.atM, def.checkpointSpawnM), def.duel.comesAtM, 1e-9, "comes at")
    assert.is_false(e.broken)
    assert.are.equal(0, state.duel.strikes)
    assert.is_true(state.duel.came)
    assert.is_truthy(state.observations.D01)
    assert.is_truthy(state.observations.D02)
    local r = H.hasEvent(events, "CHECKPOINT_RESTORED")
    assert.are.equal("KAUE", r.checkpoint)
    assert.are.equal("hud.message.checkpointRestored.KAUE", (HUD.eventMessage(r)))
  end)

  it("restores SHIELD after the break: at his hold, the shield broken, his health whole (DV08)", function()
    local state = came(def)
    breakShield(state, def)
    hit(state, def, "pistol", 1)
    assert.are.equal(def.encounter.pistol.damage, state.duel.wounds)
    local events = M.update(state, def, { dt = 0.1, X = def.base.markM, incapacitated = true })
    local e = H.hasEvent(events, "KAUE_RESET")
    assert.is_true(e.broken)
    assert.are.equal(0, state.duel.wounds)
    assert.is_true(state.duel.broken)
    H.near(S.distH(e.atM, def.checkpointSpawnM), def.duel.holdM, 1e-9, "hold")
    assert.are.equal("SHIELD", H.hasEvent(events, "CHECKPOINT_RESTORED").checkpoint)
    -- Each checkpoint is made once.
    assert.are.same({}, Du.dueCheckpoints(def, state.duel, state.observations))
  end)

  it("keeps the duel over a save and a load", function()
    local state = came(def)
    breakShield(state, def)
    hit(state, def, "pistol", 1)
    local loaded = M.load(def, M.save(state))
    assert.is_true(loaded.duel.broken)
    assert.are.equal(state.duel.wounds, loaded.duel.wounds)
    assert.is_true(loaded.duel.checkpoints.SHIELD)
    assert.are.equal("SHIELD", loaded.checkpointName)
  end)

  it("sends him away when a checkpoint made before he came is restored", function()
    local state = H.surveying(def)
    local du = state.duel
    du.came = true
    local events = {}
    Du.restore(def, du, { came = false, broken = false }, events)
    assert.is_false(du.came)
    assert.are.equal("KAUE_WITHDRAWN", events[1].type)
    -- In the moments after the jam's lesson his figure is there already (C5.12).
    du.jamSeen, events = true, {}
    Du.restore(def, du, { came = false, broken = false }, events)
    assert.are.equal("KAUE_WITHDRAWN", events[1].type)
  end)
end)

describe("the harder fight (C6.9)", function()
  local def
  before_each(function() def = divide() end)

  it("bursts into the pack twice, each time a third of the shield is gone (DV15)", function()
    assert.are.same({ 2, 4 }, Du.burstStrikes(def, "easy"))
    assert.are.same({ 3, 6 }, Du.burstStrikes(def, "medium"))
    assert.are.same({ 4, 7 }, Du.burstStrikes(def, "hard"))
    assert.are.same({ 4, 8 }, Du.burstStrikes(def, "survival"))
    for _, level in ipairs({ "easy", "medium", "hard", "survival" }) do
      local state = came(def, { difficulty = level })
      local bursts = 0
      for _ = 1, def.duel.levels[level].shieldStrikes do
        local e = H.hasEvent(hit(state, def, "facao", 1), "JAM_BURST")
        if e then
          bursts = bursts + 1
          assert.are.equal(bursts, e.n)
          assert.are.equal(3, e.seconds)
          assert.are.equal("story.divide.hud.burst", (HUD.eventMessage(e)))
          -- It runs out by itself.
          local X = def.base.markM
          assert.is_nil(H.hasEvent(H.run(state, def, 2.8, 30, { X = X }), "JAM_BURST_ENDED"))
          assert.is_truthy(H.hasEvent(H.run(state, def, 0.4, 30, { X = X }), "JAM_BURST_ENDED"))
          assert.are.equal(0, state.duel.burstLeft)
        end
      end
      assert.are.equal(2, bursts, level)
      assert.is_true(state.duel.broken)
    end
  end)

  it("makes the panel read nonsense while a burst lasts, then RTK JAMMED again", function()
    local state = came(def)
    local X = def.base.markM
    local function panel()
      local _, coverage = M.update(state, def, { dt = 0.05, X = X })
      return HUD.rtkPanel(state, def, coverage, M.jammed(state), M.satellites(state, def))
    end
    assert.are.equal("JAMMED", panel().status)
    assert.is_nil(Du.nonsense(def, state.duel))
    hit(state, def, "facao", 3)
    local seen, kinds = {}, 0
    for _ = 1, 50 do
      local p = panel()
      assert.is_true(p.nonsense)
      assert.is_true(p.status == "GOOD" or p.status == "USABLE")
      assert.are.equal("hud.rtk.baseline", p.base.key)
      assert.is_true(p.satellites.n >= 0 and p.satellites.n <= p.satellites.total)
      local k = p.args.h .. "|" .. p.base.args.d
      if not seen[k] then seen[k], kinds = true, kinds + 1 end
    end
    assert.is_true(kinds >= 10, "new numbers as it goes: " .. kinds)
    -- The map puts them anywhere, and nothing can be measured.
    local off = Du.nonsense(def, state.duel).offsetM
    assert.is_true(math.abs(off[1]) <= Du.NONSENSE_OFFSET_M and math.abs(off[2]) <= Du.NONSENSE_OFFSET_M)
    local r = M.command(state, def, H.cmd(state, "OBSERVE"), { X = H.point(def, "D03").markM })
    assert.are.equal("JAMMED", r.reason)
    H.run(state, def, 1, 30, { X = X })
    assert.are.equal("JAMMED", panel().status)
    -- The break ends a burst with the jam.
    hit(state, def, "facao", 3)
    assert.is_truthy(Du.nonsense(def, state.duel))
    hit(state, def, "facao", 2)
    assert.is_true(state.duel.broken)
    assert.is_nil(Du.nonsense(def, state.duel))
  end)

  it("forgets the bursts at a knockout, with the strikes", function()
    local state = came(def)
    hit(state, def, "facao", 3)
    M.update(state, def, { dt = 0.1, X = def.base.markM, incapacitated = true })
    assert.are.same({ 0, 0, 0 }, { state.duel.strikes, state.duel.bursts, state.duel.burstLeft })
    assert.is_truthy(H.hasEvent(hit(state, def, "facao", 3), "JAM_BURST"))
  end)

  it("says his two pleas once the shield is broken, now and then, and nothing else (DV16)", function()
    local state = came(def)
    local X = def.base.markM
    local kaue = { X[1] + 5, X[2], X[3] }
    H.run(state, def, 3, 10, { X = X, kaue = kaue })
    breakShield(state, def)
    local spoken = {}
    for _, e in ipairs(H.run(state, def, 3 * def.duel.pleaSeconds + 0.5, 10, { X = X, kaue = kaue })) do
      if e.type == "KAUE_SPOKE" then
        spoken[#spoken + 1] = e.lineId
        assert.is_nil(e.closeUp)
        assert.are.equal("story.divide.hud.kaue." .. e.lineId, (HUD.eventMessage(e)))
      end
    end
    assert.are.same({ "fought", "held", "fought" }, spoken)
    -- Down, he says no more until the Surveyor kneels.
    hit(state, def, "pistol", 3)
    assert.is_true(state.duel.down)
    assert.is_nil(H.hasEvent(H.run(state, def, 20, 10, { X = X, kaue = kaue }), "KAUE_SPOKE"))
  end)

  it("leaves him breathing whatever the last blow is, until the account ends (DV16)", function()
    for _, tool in ipairs({ "pistol", "facao" }) do
      local state = came(def)
      breakShield(state, def)
      local n = math.ceil(def.duel.levels.medium.health / def.encounter[tool].damage)
      assert.is_truthy(H.hasEvent(hit(state, def, tool, n), "KAUE_DOWN"), tool)
      assert.is_nil(H.hasEvent(H.run(state, def, 60, 5, { X = def.base.markM, kaue = def.base.markM }), "KAUE_DIED"))
      assert.is_false(state.duel.ended)
      assert.is_true(M.command(state, def, H.cmd(state, "KNEEL", "KAUE"), { X = def.base.markM, kaue = def.base.markM }).ok)
      local r = M.command(state, def, H.cmd(state, "ACCOUNT_ENDED"), { X = def.base.markM })
      assert.is_truthy(H.hasEvent(r.events, "KAUE_DIED"))
    end
  end)

  it("has no rest in the light while the shield holds", function()
    local X = def.base.markM
    local state = H.surveying(def)
    assert.is_true(M.heals(state, def, X))
    assert.is_false(M.heals(state, def, H.point(def, "D02").markM), "only in the refuge")
    state = came(def)
    assert.is_true(M.protects(state, def, X))
    assert.is_false(M.heals(state, def, X))
    breakShield(state, def)
    assert.is_true(M.heals(state, def, X))
  end)
end)

describe("Kauê's conduct (Du.step)", function()
  local def
  before_each(function() def = divide() end)

  local function sense(X, P, extra)
    local s = { X = X, player = P, broken = false, down = false }
    for k, v in pairs(extra or {}) do s[k] = v end
    return s
  end

  it("comes from near the Surveyor, on the valley's side, wherever they are (C5.12)", function()
    local d = def.duel
    for _, id in ipairs({ "D01", "D02", "D03" }) do
      local P = H.point(def, id).markM
      local at = Du.comingPoint(def, P)
      H.near(S.distH(at, P), d.comesAtM, 1e-9, id)
      assert.is_true(S.distH(at, d.entryM) < S.distH(P, d.entryM), id)
      -- Near enough to speak within seconds, too far to speak at once.
      assert.is_true(d.comesAtM > d.speakRadiusM)
      assert.is_true((d.comesAtM - d.speakRadiusM) / d.walkMps < 10)
    end
    -- By his way in, no further than it.
    assert.are.same(d.entryM, Du.comingPoint(def, { d.entryM[1] - 5, d.entryM[2], d.entryM[3] }))
  end)

  it("closes on the Surveyor to his hold, however far they are", function()
    local ks = Du.newKaue(def)
    local P = { -40, 0, 0 }
    local X = def.duel.entryM
    local cmd = Du.step(def, "medium", ks, sense(X, P), 0.1)
    H.near(S.distH(cmd.goal, P), def.duel.holdM, 1e-9, "hold")
    assert.are.equal(def.duel.walkMps, cmd.speed)
    local hold = Du.holdPoint(def, P, X)
    cmd = Du.step(def, "medium", ks, sense(hold, P), 0.1)
    assert.is_nil(cmd.goal)
    assert.is_nil(cmd.windup)
    -- Nobody near: he stands.
    assert.is_nil(Du.step(def, "medium", ks, sense(X, nil), 0.1).goal)
  end)

  it("bashes within reach after the level's windup, and a dodge out of reach escapes it (DV07)", function()
    for _, level in ipairs({ "easy", "medium", "hard", "survival" }) do
      local lv = def.duel.levels[level]
      local X = { 0, 0, 0 }
      local P = { def.duel.bashReachM - 0.5, 0, 0 }
      local ks = Du.newKaue(def)
      ks.phase = "close"
      local cmd = Du.step(def, level, ks, sense(X, P), 0.1)
      assert.is_true(cmd.windup)
      local t, landed = 0, nil
      while t < lv.windupSeconds + 0.05 do
        cmd = Du.step(def, level, ks, sense(X, P), 0.05)
        t = t + 0.05
        if cmd.strike ~= nil then landed = cmd break end
      end
      assert.is_true(landed.strike, level)
      assert.are.equal(lv.bashDamage, landed.damage)
      H.near(t, lv.windupSeconds, 0.051, level .. " windup")
      -- He steps back to his hold for the recovery, then may bash again.
      cmd = Du.step(def, level, ks, sense(X, P), 0.1)
      assert.are.equal("recover", ks.phase)
      H.near(S.distH(cmd.goal, P), def.duel.holdM, 1e-9, "step back")
      cmd = Du.step(def, level, ks, sense(X, P), lv.recoverySeconds)
      assert.are.equal("close", ks.phase)
      -- A dodge: the Surveyor out of reach when the windup ends.
      ks = Du.newKaue(def)
      ks.phase = "close"
      Du.step(def, level, ks, sense(X, P), 0.1)
      cmd = Du.step(def, level, ks, sense(X, { def.duel.bashReachM + 1, 0, 0 }), lv.windupSeconds)
      assert.is_false(cmd.strike, level)
      assert.is_nil(cmd.damage)
    end
  end)

  it("never bashes once the shield is broken: he backs away to his hold", function()
    local ks = Du.newKaue(def)
    ks.phase = "close"
    local X, P = { 0, 0, 0 }, { 1, 0, 0 }
    local cmd = Du.step(def, "survival", ks, sense(X, P, { broken = true }), 0.1)
    assert.is_nil(cmd.windup)
    assert.is_nil(cmd.strike)
    H.near(S.distH(cmd.goal, P), def.duel.holdM, 1e-9, "back away")
    -- Once down he does nothing.
    cmd = Du.step(def, "survival", ks, sense(X, P, { broken = true, down = true }), 0.1)
    assert.is_nil(cmd.goal)
    assert.is_nil(cmd.strike)
  end)

  -- Run his conduct against a Surveyor whose move(t, X, P, cmd) gives where
  -- they are next and whether they are in a dodge; returns the commands' steps.
  local function fight(level, ks, X, P, seconds, move)
    local dt, seen = 1 / 60, {}
    X, P = { X[1], X[2], X[3] or 0 }, { P[1], P[2], P[3] or 0 }
    local dodging = false
    for i = 1, math.floor(seconds / dt) do
      local cmd = Du.step(def, level, ks, sense(X, P, { dodging = dodging }), dt)
      for _, k in ipairs({ "windup", "crouch", "charge", "stumble", "strike" }) do
        if cmd[k] then seen[#seen + 1] = { kind = k, t = i * dt, X = { X[1], X[2], 0 }, P = { P[1], P[2], 0 }, cmd = cmd } end
      end
      if cmd.goal then
        local dx, dy = cmd.goal[1] - X[1], cmd.goal[2] - X[2]
        local len = math.sqrt(dx * dx + dy * dy)
        local k = len > 1e-9 and math.min(1, cmd.speed * dt / len) or 0
        X = { X[1] + dx * k, X[2] + dy * k, 0 }
      end
      if move then P, dodging = move(i * dt, X, P, cmd, dt, ks) end
    end
    return seen, X, P
  end
  local function kinds(seen)
    local out = {}
    for _, s in ipairs(seen) do out[#out + 1] = s.kind end
    return table.concat(out, " ")
  end

  it("charges from his hold about every seven seconds, after a crouch that can be read (DV15)", function()
    local P = { 0, 0, 0 }
    for _, level in ipairs({ "easy", "medium", "hard", "survival" }) do
      local lv = def.duel.levels[level]
      local seen = fight(level, Du.newKaue(def), { def.duel.holdM, 0, 0 }, P, 9.5)
      assert.are.equal("crouch charge strike", kinds(seen), level)
      H.near(seen[1].t, def.duel.charge.everySeconds, 0.05, level .. " first crouch")
      H.near(seen[2].t - seen[1].t, lv.windupSeconds, 0.05, level .. " crouch")
      -- It lands at once on a Surveyor who stands: damage and the knockdown.
      assert.is_true(seen[3].t - seen[2].t < 1.1, level)
      assert.are.equal(lv.chargeDamage, seen[3].cmd.damage)
      assert.are.equal(1, seen[3].cmd.knock)
      assert.is_true(S.distH(seen[3].X, P) <= def.duel.charge.hitM)
    end
  end)

  it("runs straight on past a dodge to the side, and stumbles with his side open (DV15)", function()
    -- The Surveyor dodges to the side as he comes near, 2.5 m in 0.35 s.
    local dodge
    local function move(_, X, P, cmd, dt, ks)
      if ks.phase == "charge" and not dodge and S.distH(X, P) < 3.5 then dodge = 0 end
      if dodge and dodge < 0.35 then
        dodge = dodge + dt
        return { P[1], P[2] + 2.5 / 0.35 * dt, 0 }, true
      end
      return P, false
    end
    local seen, X = fight("survival", Du.newKaue(def), { def.duel.holdM, 0, 0 }, { 0, 0, 0 }, 9.5, move)
    assert.are.equal("crouch charge stumble", kinds(seen))
    H.near(X[2], 0, 1e-6, "a straight line")
    -- pastM beyond where they stood, near enough to reach while he stumbles.
    H.near(seen[3].X[1], -def.duel.charge.pastM, 0.2, "past them")
    local reach = S.distH(seen[3].X, { 0, 2.5, 0 }) - 2
    assert.is_true(reach / def.encounter.player.runMps < def.duel.charge.stumbleSeconds, "time to strike")
    -- Too near or too far, he does not charge.
    assert.are.equal("", kinds(fight("easy", Du.newKaue(def), { 60, 0, 0 }, { 0, 0, 0 }, 9.5)))
    -- Never further than lengthM.
    local ks = Du.newKaue(def)
    ks.untilCharge = 0
    local far
    fight("easy", ks, { 11.5, 0, 0 }, { 0, 0, 0 }, 1.6, function(_, _, P) far = ks.length return P, true end)
    assert.are.equal(def.duel.charge.lengthM, far)
  end)

  it("stops a charge that something blocks", function()
    local ks = Du.newKaue(def)
    ks.untilCharge = 0
    local X, P, stumbled = { 6, 0, 0 }, { 0, 0, 0 }, nil
    for i = 1, 300 do
      if Du.step(def, "medium", ks, sense(X, P), 0.02).stumble then stumbled = i * 0.02 break end
    end
    assert.is_truthy(stumbled)
    assert.is_true(stumbled < 1.1 + 10 / 5.5 + 0.5)
  end)

  it("runs round the Surveyor while the jam bursts, then charges from there (DV15)", function()
    local ks = Du.newKaue(def)
    Du.burstKaue(ks, def.duel.burst.seconds)
    local P = { 0, 0, 0 }
    local from = { def.duel.holdM, 0, 0 }
    local seen = fight("medium", ks, from, P, 6)
    assert.are.equal("crouch", seen[1].kind)
    H.near(seen[1].t, def.duel.burst.seconds, 0.1, "as soon as it ends")
    local a = math.deg(math.acos((seen[1].X[1] * from[1]) / (S.distH(seen[1].X, P) * from[1])))
    assert.is_true(a > 60, ("from another side: %.0f degrees"):format(a))
    -- The other way round the next time.
    local side = ks.side
    Du.burstKaue(ks, 3)
    assert.are.equal(-side, ks.side)
  end)

  it("turns back when something stops him on his way round (DV15)", function()
    local ks = Du.newKaue(def)
    Du.burstKaue(ks, 3)
    local side = ks.side
    local X, P = { 6, 0, 0 }, { 0, 0, 0 }
    for _ = 1, 20 do Du.step(def, "medium", ks, sense(X, P), 0.05) end
    assert.are.equal(-side, ks.side)
  end)

  it("lets the Surveyor's own word stand on a dodge he saw too late (DV15)", function()
    local ks = Du.newKaue(def)
    ks.untilCharge = 0
    local X, P, struck = { 6, 0, 0 }, { 0, 0, 0 }, nil
    for _ = 1, 100 do
      local cmd = Du.step(def, "medium", ks, sense(X, P), 0.05)
      if cmd.charge then X = { 1.2, 0, 0 } end
      if cmd.strike then struck = cmd break end
    end
    assert.is_truthy(struck and struck.knock)
    Du.slipped(ks)
    assert.is_nil(Du.step(def, "medium", ks, sense(X, P), 0.05).strike)
    assert.are.equal("stumble", ks.phase)
  end)

  it("never attacks once the shield is broken, however long the player waits (DV16)", function()
    local ks = Du.newKaue(def)
    ks.phase, ks.untilCharge = "crouch", 0
    local dt, X, P = 0.05, { 6, 0, 0 }, { 0, 0, 0 }
    for _ = 1, 60 / dt do
      local cmd = Du.step(def, "survival", ks, sense(X, P, { broken = true }), dt)
      assert.is_nil(cmd.windup or cmd.crouch or cmd.charge or cmd.strike)
    end
  end)

  it("has a way through on every level: dodge the charge, strike while he stumbles (DV15)", function()
    for _, level in ipairs({ "easy", "medium", "hard", "survival" }) do
      local need = def.duel.levels[level].shieldStrikes
      local ks, strikes, swing, dodge, cooldown = Du.newKaue(def), 0, 0, nil, 0
      local bursts = Du.burstStrikes(def, level)
      local took, doneAt = 0, nil
      local seen = fight(level, ks, { def.duel.holdM, 0, 0 }, { 0, 0, 0 }, 180, function(t, X, P, cmd, dt)
        if doneAt then return P, true end
        swing, cooldown = math.max(0, swing - dt), math.max(0, cooldown - dt)
        if ks.phase == "charge" and cooldown == 0 and not dodge and S.distH(X, P) < 3.5 then dodge = { t = 0, d = { -ks.dir[2], ks.dir[1] } } end
        if dodge then
          dodge.t = dodge.t + dt
          local to = { P[1] + dodge.d[1] * 2.5 / 0.35 * dt, P[2] + dodge.d[2] * 2.5 / 0.35 * dt, 0 }
          if dodge.t >= 0.35 then dodge, cooldown = nil, 1 end
          return to, true
        end
        if ks.phase == "stumble" then
          local gap = S.distH(X, P)
          if gap > 1.8 then
            local k = 5 * dt / gap
            return { P[1] + (X[1] - P[1]) * k, P[2] + (X[2] - P[2]) * k, 0 }, false
          elseif swing == 0 then
            strikes, swing = strikes + 1, 1.2      -- a facão swing
            for _, at in ipairs(bursts) do if strikes == at then Du.burstKaue(ks, 3) end end
            if strikes == need then doneAt = t end
          end
        end
        return P, false
      end)
      for _, s in ipairs(seen) do if s.kind == "strike" and s.cmd.strike then took = took + s.cmd.damage end end
      assert.is_truthy(doneAt, level .. ": the shield broken")
      assert.are.equal(0, took, level .. " damage taken by a Surveyor who reads him")
      assert.is_true(doneAt > 15, ("%s: a fight, not a moment: %.0f s"):format(level, doneAt))
    end
  end)

  it("needs three bashes in a row to bring the Surveyor down on Survival, never one", function()
    local health = def.encounter.player.health
    for level, lv in pairs(def.duel.levels) do
      assert.is_true(lv.bashDamage < health, level)
    end
    assert.is_true(3 * def.duel.levels.survival.bashDamage >= health)
    assert.is_true(3 * def.duel.levels.hard.bashDamage < health)
  end)
end)

describe("the campaign's end (C5.6)", function()
  it("ends the campaign once the finale is reached, once, and keeps it over a save", function()
    local def = divide()
    local camp = C.new()
    camp.missionIndex = 10
    local state = came(def)
    local r = C.finish(camp, state)
    assert.is_false(r.ok)
    assert.are.equal("NOT_COMPLETE", r.reason)
    bringDown(state, def)
    M.command(state, def, H.cmd(state, "KNEEL", "KAUE"), { X = def.base.markM, kaue = def.base.markM })
    M.command(state, def, H.cmd(state, "ACCOUNT_ENDED"), { X = def.base.markM })
    -- No report: delivery refuses it; the finale ends the campaign.
    assert.are.equal("NOT_COMPLETE", C.deliver(camp, state).reason)
    r = C.finish(camp, state)
    assert.is_true(r.ok)
    assert.are.equal("CAMPAIGN_ENDED", r.events[1].type)
    assert.are.equal("ENDED", camp.stage)
    assert.are.equal("divide-10", camp.completed[#camp.completed].missionId)
    assert.is_true(camp.completed[#camp.completed].finale.duel.ended)
    assert.is_nil(C.basement(camp))
    assert.are.equal("ALREADY_DELIVERED", C.finish(camp, state).reason)
    local loaded = C.load(C.save(camp))
    assert.are.equal("ENDED", loaded.stage)
  end)
end)

describe("the final mission's objectives (C5.6)", function()
  local Plan = require("domain.plan")
  it("puts Defeat Kauê before the points left once he has come, and no submit", function()
    local def = divide()
    local state = H.surveying(def)
    local list = Plan.objectives(state, def)
    assert.are.equal(2, #list)
    assert.are.equal("plan.objective.observe", list[2].key)
    assert.are.equal("CURRENT", list[2].status)
    state = came(def)
    list = Plan.objectives(state, def)
    assert.are.equal(3, #list)
    assert.are.equal("story.divide.hud.objective", list[2].key)
    assert.are.equal("CURRENT", list[2].status)
    assert.are.equal("PENDING", list[3].status)
    bringDown(state, def)
    list = Plan.objectives(state, def)
    assert.are.equal("DONE", list[2].status)
    assert.are.equal("CURRENT", list[3].status)
  end)
end)
