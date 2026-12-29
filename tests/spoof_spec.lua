-- C5.10: the spoof and the anti-spoofing filter (domain/spoof.lua):
-- mission 5's planted spoofer as a tutorial (specs/watchpost.md#the-planted-spoofer,
-- WP09 to WP11) and the checkpoints and loads of both missions (DV13).
local H = require("tests.helpers")
local M = require("domain.mission")
local Sp = require("domain.spoof")
local Du = require("domain.duel")
local HUD = require("domain.hud")
local P = require("domain.plan")
local T = require("domain.teaching")
local V = require("domain.validate")
local C = require("domain.campaign")
local D = require("domain.debrief")
local S = require("domain.survey")
local U = require("domain.util")

local function watchpost() return U.deepcopy(require("domain.fixtures.watchpost_05")) end
local function divide() return U.deepcopy(require("domain.fixtures.divide_10")) end

local function types(events)
  local out = {}
  for _, e in ipairs(events) do out[#out + 1] = e.type end
  return table.concat(out, " ")
end

local function errorsOf(def)
  local ok, errs = V.validate(def)
  assert.is_false(ok)
  return table.concat(errs, "\n")
end

local function press(state, def, at, t)
  local c = H.cmd(state, "FILTER_PRESS")
  c.at, c.t = at, t
  return M.command(state, def, c, { X = def.base.markM })
end

describe("the solution check's window (C5.11)", function()
  local function opened(def, X, before)
    local state = H.surveying(def, { difficulty = "medium" })
    for _, id in ipairs(before or {}) do H.observe(state, def, id) end
    local cfg = (def.story and def.story.spoof) and def.story or def.duel
    H.run(state, def, cfg.spoof.hintSeconds + cfg.spoof.stillSeconds + 0.5, 30, { X = X, velocityEN = { 0, 0 } })
    return state
  end

  it("draws nothing until the check opens, then the fix, the signals and the band by level", function()
    local def = watchpost()
    local state = H.surveying(def, { difficulty = "medium" })
    assert.is_nil(Sp.check(def, state.spoof, "medium"))
    state = opened(def, H.point(def, "W04").markM)
    local v = Sp.check(def, state.spoof, "medium")
    assert.are.same({ "watchpost", true, 0.24, 12, 20 }, { v.kind, v.tutorial, v.band, v.satellites, v.maxOffsetM })
    H.near(v.offsetM, state.spoof.offsetM, 1e-9, "offset")
    assert.is_true(v.offsetM > 0)
    local d = divide()
    state = opened(d, H.point(d, "D02").markM, { "D01", "D02" })
    v = Sp.check(d, state.spoof, "survival")
    assert.are.same({ "divide", false, 0.08, 12, 35 }, { v.kind, v.tutorial, v.band, v.satellites, v.maxOffsetM })
  end)

  it("sweeps the scale in sweepSeconds, over and over", function()
    local def = watchpost()
    H.near(Sp.sweepAt(def, 0), 0, 1e-9)
    H.near(Sp.sweepAt(def, 1.5), 0.5, 1e-9)
    H.near(Sp.sweepAt(def, 3.0 + 0.75), 0.25, 1e-9)
  end)

  it("shows two peaks, the counterfeit's taller and never in the filter's band", function()
    for _, def in ipairs({ watchpost(), divide() }) do
      local f, false_ = Sp.config(def).filter, Sp.falsePeak(def)
      assert.is_true(false_ > 0.1 and false_ < 0.9)
      assert.is_true(Sp.correlation(def, false_) > Sp.correlation(def, f.truePeak))
      assert.is_true(Sp.correlation(def, f.truePeak) > 0.5)
      assert.is_true(Sp.correlation(def, (false_ + f.truePeak) / 2) < 0.05)
      for _, band in pairs(f.band) do assert.is_true(math.abs(false_ - f.truePeak) > band / 2) end
    end
  end)

  it("a save with a miss in it does not hold the next check's presses", function()
    local def = watchpost()
    local state = opened(def, H.point(def, "W04").markM)
    assert.is_true(press(state, def, 0.1, 50).ok)
    assert.are.equal("RETRY", press(state, def, 0.62, 0.5).reason)
    local loaded = M.load(def, M.save(state))
    assert.is_true(loaded.spoof.checkOpen)
    assert.is_true(press(loaded, def, 0.62, 0.5).ok)
    assert.is_true(loaded.spoof.locked)
  end)
end)

describe("mission 5's planted spoofer (data)", function()
  local def
  before_each(function() def = watchpost() end)

  it("waits in the scrub of the ridge's east end, its reach taking in W04 and not W03", function()
    local sf = def.story.spoofer
    assert.are.same({ "S51", { 186, 52, 6.5 }, 45, "PLANTED_SPOOFER" }, { sf.id, sf.positionM, sf.reachM, sf.loreId })
    assert.is_true(Sp.withinReach(def, H.point(def, "W04").markM))
    H.near(S.distH(H.point(def, "W04").markM, sf.positionM), 16.3, 0.1, "W04 to S51")
    assert.is_false(Sp.withinReach(def, H.point(def, "W03").markM))
    assert.is_false(Sp.withinReach(def, def.base.markM))
  end)

  it("drifts and checks as the spec gives it, with a tutorial's wider bands (Q31's defaults)", function()
    local sp, f = def.story.spoof, def.story.filter
    assert.are.same({ 0.8, 20, 3, 2 }, { sp.driftMps, sp.maxOffsetM, sp.hintSeconds, sp.stillSeconds })
    assert.are.same({ 3.0, 1.0 }, { f.sweepSeconds, f.retrySeconds })
    assert.are.same({ 0.30, 0.24, 0.18, 0.14 }, { f.band.easy, f.band.medium, f.band.hard, f.band.survival })
    -- Wider than the divide's on every level.
    local du = divide().duel.filter.band
    for level, b in pairs(f.band) do assert.is_true(b > du[level], level) end
    assert.are.same({ { id = "SPOOFING", trigger = "SPOOF_CHECK" } }, def.teaching.panels)
  end)

  it("refuses a broken spoofer", function()
    local d = watchpost(); d.story.spoofer.reachM = 5
    assert.is_truthy(errorsOf(d):find("story.spoofer.reachM: takes in no survey mark", 1, true))
    d = watchpost(); d.story.spoofer.positionM = { 10, 10, 0 }
    assert.is_truthy(errorsOf(d):find("story.spoofer.reachM: takes in the base mark", 1, true))
    d = watchpost(); d.story.spoofer.id = "W04"
    assert.is_truthy(errorsOf(d):find("story.spoofer.id", 1, true))
    d = watchpost(); d.story.spoofer.loreId = "FLASH_DRIVE"
    assert.is_truthy(errorsOf(d):find("story.spoofer.loreId", 1, true))
    d = watchpost(); d.story.spoofer = nil
    assert.is_truthy(errorsOf(d):find("story.spoofer: required", 1, true))
    d = watchpost(); d.story.filter.truePeak = 1
    assert.is_truthy(errorsOf(d):find("story.filter.truePeak", 1, true))
    d = watchpost(); d.story.spoof.stillMps = 0
    assert.is_truthy(errorsOf(d):find("story.spoof.stillMps", 1, true))
    d = watchpost(); d.teaching.panels[1].trigger = "SPOOFED"
    assert.is_truthy(errorsOf(d):find("teaching.panels[1].trigger: unknown trigger SPOOFED", 1, true))
  end)
end)

describe("mission 5's spoof (WP09 to WP11)", function()
  local def
  before_each(function() def = watchpost() end)

  local function W04() return H.point(def, "W04").markM end

  -- On Easy, the base active, the Surveyor walks to W04: the spoof starts.
  local function spoofed()
    local state = H.surveying(def, { difficulty = "easy" })
    assert.is_false(M.spoofed(state))
    local events = M.update(state, def, { dt = 0.1, X = W04() })
    local e = H.hasEvent(events, "SPOOF_STARTED")
    assert.is_truthy(e)
    assert.are.equal("watchpost", e.spoof)
    assert.is_true(M.spoofed(state))
    return state
  end

  it("does not start before the base is active, nor out of the spoofer's reach", function()
    local state = M.new(def)
    M.update(state, def, { dt = 0.1, X = W04() })
    assert.is_false(M.spoofed(state))
    state = H.surveying(def)
    H.run(state, def, 2, 10, { X = H.point(def, "W03").markM })
    assert.is_false(M.spoofed(state))
  end)

  it("keeps the class while the reported position and the baseline drift; W04 refused (WP09)", function()
    local state = spoofed()
    local _, before = M.update(state, def, { dt = 0.01, X = W04() })
    H.run(state, def, 2, 30, { X = W04(), velocityEN = { 0, 0 } })
    local _, after = M.update(state, def, { dt = 0.01, X = W04() })
    assert.are.equal(before.status, after.status)
    assert.is_true(math.abs(after.d - before.d) > 1, "the base line's length changes standing still")
    local panel = HUD.rtkPanel(state, def, after, M.jammed(state), M.satellites(state, def))
    assert.is_truthy(panel.args.h)
    assert.are.equal("hud.rtk.baseline", panel.base.key)
    local r = M.command(state, def, H.cmd(state, "OBSERVE"), { X = W04() })
    assert.is_false(r.ok)
    assert.are.equal("SPOOFED", r.reason)
    assert.are.equal("story.watchpost.spoofed", (HUD.commandMessage(def, r)))
    -- Walking out of the reach does not end it.
    H.run(state, def, 1, 10, { X = def.base.markM })
    assert.is_true(M.spoofed(state))
  end)

  -- C5.11b: the pack page and the map, as the engine sends them the state.
  local function plan(state, coverage)
    return { phase = state.phase, base = state.base, observations = state.observations,
             observationCount = state.observationCount, coverage = coverage, fix = Sp.fix(def, state.spoof) }
  end

  it("draws the player and the base line at the false position on the map and the pack page (WP09)", function()
    local state = spoofed()
    H.run(state, def, 2, 30, { X = W04(), velocityEN = { 0, 0 } })
    local _, coverage = M.update(state, def, { dt = 0.01, X = W04() })
    local p = plan(state, coverage)
    local map = P.map(p, def, W04())
    assert.is_true(S.distH(map.you.markM, W04()) > 1.5)
    assert.are.same(M.reported(state, def, W04()), map.you.markM)
    assert.are.equal("plan.map.you", map.you.key)
    assert.is_nil(map.spoofer, "nothing says where the counterfeit comes from before the lock")
    H.near(P.pack(p, def, coverage, W04()).baseline.args.d, coverage.d, 1e-9, "the panel's base line")
  end)

  it("marks the spoofer once the filter has locked, then as switched off (WP11)", function()
    local state = spoofed()
    H.beatSpoof(state, def, W04())
    local map = P.map(plan(state), def, W04())
    assert.are.same(W04(), { map.you.markM[1], map.you.markM[2], map.you.markM[3] })
    assert.are.same({ id = "S51", positionM = def.story.spoofer.positionM, found = false }, map.spoofer)
    local c = H.cmd(state, "FIND_SPOOFER")
    c.targetId = "S51"
    assert.is_true(M.command(state, def, c, { X = def.story.spoofer.positionM }).ok)
    assert.is_true(P.map(plan(state), def, W04()).spoofer.found)
  end)

  it("shows the doubt and how to check once each, then the SPOOFING panel and the check (WP09)", function()
    local state = spoofed()
    local events = H.run(state, def, def.story.spoof.hintSeconds + 0.1, 30, { X = W04(), velocityEN = { 0, 0 } })
    assert.are.equal("SPOOF_HINT CHECK_HINT", types(events))
    assert.are.equal("story.watchpost.hud.spoofed", (HUD.eventMessage(events[1])))
    assert.are.equal("story.watchpost.hud.check", (HUD.eventMessage(events[2])))
    events = H.run(state, def, def.story.spoof.stillSeconds + 0.1, 30, { X = W04(), velocityEN = { 0, 0 } })
    local open = H.hasEvent(events, "CHECK_OPENED")
    assert.is_truthy(open)
    assert.is_true(open.tutorial, "the check names its steps")
    assert.is_nil(H.hasEvent(events, "SPOOF_HINT"))
    local teach = T.new()
    assert.are.same({ "SPOOFING" }, T.step(teach, def, { X = W04(), events = events }))
    -- Esc, then standing still again: the check, without the panel.
    assert.is_true(M.command(state, def, H.cmd(state, "CHECK_CLOSED"), { X = W04() }).ok)
    events = H.run(state, def, def.story.spoof.stillSeconds + 0.1, 30, { X = W04(), velocityEN = { 0, 0 } })
    assert.is_truthy(H.hasEvent(events, "CHECK_OPENED"))
    assert.are.same({}, T.step(teach, def, { X = W04(), events = events }))
  end)

  it("misses outside the band, retries after 1 s, locks in it; W04 then accepted (WP10)", function()
    local state = spoofed()
    H.run(state, def, def.story.spoof.hintSeconds + def.story.spoof.stillSeconds + 0.2, 30,
      { X = W04(), velocityEN = { 0, 0 } })
    assert.is_true(state.spoof.checkOpen)
    local f = def.story.filter
    assert.are.equal("NOT_OPEN", (function()
      local s2 = H.surveying(def)
      return press(s2, def, f.truePeak, 0).reason
    end)())
    assert.are.equal("NO_TARGET", press(state, def, 1.5, 0).reason)
    local r = press(state, def, 0.05, 0.2)
    assert.is_true(r.ok)
    assert.are.equal("FILTER_MISSED", types(r.events))
    assert.is_nil(HUD.eventMessage(r.events[1]), "the check says it, not the HUD")
    assert.are.equal("RETRY", press(state, def, f.truePeak, 1.1).reason)
    -- Easy's band is 30 % of the sweep: 0.14 off the peak is in it.
    r = press(state, def, f.truePeak + 0.14, 1.3)
    assert.is_true(r.ok)
    assert.are.equal("FILTER_LOCKED", types(r.events))
    assert.are.equal(1, r.events[1].misses)
    assert.are.equal("story.watchpost.hud.filter", (HUD.eventMessage(r.events[1])))
    assert.is_false(M.spoofed(state))
    assert.is_false(M.jammed(state), "no jam at the watchpost")
    assert.is_true(H.observe(state, def, "W04").ok)
    assert.is_truthy(state.observations.W04)
    -- The spoof does not come back.
    local events = H.run(state, def, 5, 10, { X = W04() })
    assert.is_nil(H.hasEvent(events, "SPOOF_STARTED"))
    assert.are.equal("NOT_OPEN", press(state, def, f.truePeak, 9).reason)
  end)

  it("narrows the band with the level", function()
    local f = def.story.filter
    for _, level in ipairs({ "medium", "hard", "survival" }) do
      local state = H.surveying(def, { difficulty = level })
      M.update(state, def, { dt = 0.1, X = W04() })
      H.run(state, def, def.story.spoof.hintSeconds + def.story.spoof.stillSeconds + 0.2, 30,
        { X = W04(), velocityEN = { 0, 0 } })
      local r = press(state, def, f.truePeak + f.band[level] / 2 + 0.01, 0)
      assert.are.equal("FILTER_MISSED", types(r.events), level)
      r = press(state, def, f.truePeak + f.band[level] / 2 - 0.01, 5)
      assert.are.equal("FILTER_LOCKED", types(r.events), level)
    end
  end)

  it("restores a knockout before the lock without the spoof, which comes back within reach (WP10)", function()
    local state = spoofed()
    H.run(state, def, 1, 10, { X = W04() })
    local events = M.update(state, def, { dt = 0.1, X = W04(), incapacitated = true })
    assert.is_truthy(H.hasEvent(events, "SPOOF_RESET"))
    assert.is_false(M.spoofed(state))
    assert.are.same({ 0, 0, 0 }, Sp.offset(def, state.spoof))
    -- Back within reach, it starts again.
    events = M.update(state, def, { dt = 0.1, X = W04() })
    assert.is_truthy(H.hasEvent(events, "SPOOF_STARTED"))
    -- After the lock, no restore takes it back.
    H.beatSpoof(state, def, W04())
    events = M.update(state, def, { dt = 0.1, X = W04(), incapacitated = true })
    assert.is_nil(H.hasEvent(events, "SPOOF_RESET"))
    assert.is_true(state.spoof.locked)
    events = M.update(state, def, { dt = 0.1, X = W04() })
    assert.is_nil(H.hasEvent(events, "SPOOF_STARTED"))
  end)

  it("keeps the spoof, its offset and the time left over a save and a load", function()
    local state = spoofed()
    H.run(state, def, 2, 30, { X = W04(), velocityEN = { 0, 0 } })
    local offset = state.spoof.offsetM
    local loaded = assert(M.load(def, M.save(state)))
    assert.is_true(M.spoofed(loaded))
    assert.are.equal(offset, loaded.spoof.offsetM)
    local events = H.run(loaded, def, def.story.spoof.hintSeconds - 2 + 0.1, 30, { X = W04(), velocityEN = { 0, 0 } })
    assert.is_truthy(H.hasEvent(events, "SPOOF_HINT"))
  end)

  it("hides the spoofer until the lock, then E on it finds it, once (WP11)", function()
    local state = spoofed()
    local S51 = def.story.spoofer.positionM
    assert.is_nil(M.surveyAction(state, def, S51))
    local r = M.command(state, def, H.cmd(state, "FIND_SPOOFER", "S51"), { X = S51 })
    assert.are.equal("NOT_FOUND", r.reason)
    assert.is_nil(HUD.commandMessage(def, r), "shown as nothing")
    H.beatSpoof(state, def, W04())
    assert.are.same({ "FIND_SPOOFER", "S51" }, { M.surveyAction(state, def, S51) })
    assert.are.equal("NO_TARGET", M.command(state, def, H.cmd(state, "FIND_SPOOFER", "S51"), { X = W04() }).reason)
    r = M.command(state, def, H.cmd(state, "FIND_SPOOFER", "S51"), { X = S51 })
    assert.is_true(r.ok)
    assert.are.equal("SPOOFER_FOUND", types(r.events))
    assert.are.equal("PLANTED_SPOOFER", r.events[1].loreId)
    assert.are.equal("story.watchpost.hud.spoofer", (HUD.eventMessage(r.events[1])))
    assert.are.equal("ALREADY_RECORDED", M.command(state, def, H.cmd(state, "FIND_SPOOFER", "S51"), { X = S51 }).reason)
    assert.is_nil(M.surveyAction(state, def, S51))
    -- A knockout keeps it found.
    M.update(state, def, { dt = 0.1, X = W04(), incapacitated = true })
    assert.is_true(state.spoof.spooferFound)
  end)
end)

describe("mission 5's report and lore with the spoofer (WP11)", function()
  local def
  before_each(function() def = watchpost() end)

  local function complete(findIt)
    local camp = C.new({ startMissionId = "watchpost-05" })
    local state = C.startMission(camp)
    local B = def.base.markM
    assert(M.command(state, def, H.cmd(state, "INSTALL"), { X = B }).ok)
    H.run(state, def, def.base.setupSeconds, 30, { X = B })
    for _, p in ipairs(def.points) do assert(H.observeThrough(state, def, p.id).ok, p.id) end
    if findIt then
      assert(M.command(state, def, H.cmd(state, "FIND_SPOOFER", "S51"), { X = def.story.spoofer.positionM }).ok)
    end
    for _, c in ipairs(def.story.crew) do assert(M.command(state, def, H.cmd(state, "FIND_BODY", c.id), { X = c.positionM }).ok) end
    assert(M.command(state, def, H.cmd(state, "PLAY_DRIVE"), { X = def.story.terminalM }).ok)
    assert(M.command(state, def, H.cmd(state, "VIDEO_ENDED"), { X = def.story.terminalM }).ok)
    local s = M.command(state, def, H.cmd(state, "SUBMIT"), { X = B })
    assert(s.ok, s.reason)
    return camp, state
  end

  local function keys(view)
    local out = {}
    for _, row in ipairs(view.right) do out[row.key] = true end
    return out
  end

  it("names the counterfeit and the spoofer switched off, and adds the lore entry", function()
    local camp, state = complete(true)
    assert.are.same({ locked = true, misses = 0, spooferFound = true, spoofer = true, loreId = "PLANTED_SPOOFER" },
      state.report.spoof)
    local k = keys(D.view(state.report, def, "fem", {}))
    assert.is_true(k["report.watchpost.spoofed"])
    assert.is_true(k["report.watchpost.spoofer"])
    assert.is_nil(k["report.watchpost.spooferLeft"])
    local r = C.deliver(camp, state)
    assert.is_true(r.ok)
    assert.are.same({ "FLASH_DRIVE", "PLANTED_SPOOFER" }, r.events[2].ids)
  end)

  it("says the spoofer was left broadcasting, and the report is still filed", function()
    local camp, state = complete(false)
    local k = keys(D.view(state.report, def, "fem", {}))
    assert.is_true(k["report.watchpost.spoofed"])
    assert.is_true(k["report.watchpost.spooferLeft"])
    local r = C.deliver(camp, state)
    assert.are.same({ "FLASH_DRIVE" }, r.events[2].ids)
  end)
end)

describe("the divide's checkpoints and loads after the jam (DV13)", function()
  local def
  before_each(function() def = divide() end)

  local function came()
    local state = H.surveying(def)
    assert.is_true(H.observe(state, def, "D01").ok)
    assert.is_true(H.observe(state, def, "D02").ok)
    H.beatSpoof(state, def, H.point(def, "D02").markM)
    H.run(state, def, def.duel.jam.lessonSeconds + def.duel.revealSeconds + 0.2, 30, { X = def.base.markM })
    assert.is_true(state.duel.came)
    return state
  end

  it("restores KAUE with the filter locked and the jam on, neither panel again, and no spoof", function()
    local state = came()
    local events = M.update(state, def, { dt = 0.1, X = def.base.markM, incapacitated = true })
    assert.are.equal("KAUE", state.checkpointName)
    assert.is_truthy(H.hasEvent(events, "KAUE_RESET"))
    assert.is_nil(H.hasEvent(events, "SPOOF_RESET"))
    assert.is_true(state.spoof.locked)
    assert.is_true(M.jammed(state))
    assert.are.equal(0, M.satellites(state, def))
    events = H.run(state, def, 10, 10, { X = def.base.markM })
    for _, t in ipairs({ "SPOOF_STARTED", "KAUE_JAMMED", "KAUE_CAME", "JAM_STARTED" }) do
      assert.is_nil(H.hasEvent(events, t), t)
    end
    assert.is_true(state.duel.came)
  end)

  it("a knockout during the jam's lesson, before he comes, keeps the jam and brings him after it", function()
    local state = H.surveying(def)
    H.observe(state, def, "D01")
    H.observe(state, def, "D02")
    H.beatSpoof(state, def, H.point(def, "D02").markM)
    H.run(state, def, def.duel.jam.lessonSeconds + 0.1, 30, { X = def.base.markM })
    assert.is_true(state.duel.jamSeen)
    M.update(state, def, { dt = 0.1, X = def.base.markM, incapacitated = true })
    assert.is_true(M.jammed(state))
    local events = H.run(state, def, def.duel.revealSeconds + 0.2, 30, { X = def.base.markM })
    assert.is_nil(H.hasEvent(events, "KAUE_JAMMED"))
    assert.is_truthy(H.hasEvent(events, "KAUE_CAME"))
  end)

  it("keeps the stage, the false position and the time left over a load", function()
    local state = H.surveying(def)
    H.observe(state, def, "D01")
    H.observe(state, def, "D02")
    H.run(state, def, 1.5, 30, { X = def.base.markM, velocityEN = { 0, 0 } })
    local loaded = assert(M.load(def, M.save(state)))
    assert.is_true(M.spoofed(loaded))
    assert.are.equal(state.spoof.offsetM, loaded.spoof.offsetM)
    assert.are.same(M.reported(state, def, def.base.markM), M.reported(loaded, def, def.base.markM))
    -- In the jam's lesson: the satellites left.
    H.beatSpoof(loaded, def, def.base.markM)
    H.run(loaded, def, 1, 30, { X = def.base.markM })
    local n = M.satellites(loaded, def)
    local again = assert(M.load(def, M.save(loaded)))
    assert.are.equal(n, M.satellites(again, def))
  end)

  it("draws the satellites going out, and the pack page and the map without a fix (C5.11b)", function()
    local state = came()
    local X = def.base.markM
    local _, coverage = M.update(state, def, { dt = 0.01, X = X })
    local panel = HUD.rtkPanel(state, def, coverage, M.jammed(state), M.satellites(state, def))
    assert.are.same({ n = 0, total = 16 }, panel.satellites)
    panel = HUD.rtkPanel(state, def, coverage, false)
    assert.are.same({ n = 12, total = 16 }, panel.satellites)
    local p = { phase = state.phase, base = state.base, observations = state.observations, duel = state.duel,
                observationCount = state.observationCount, coverage = { status = "JAMMED" },
                fix = Sp.fix(def, state.spoof) }
    local pack = P.pack(p, def, p.coverage, X)
    assert.are.equal("plan.corrections.JAMMED", pack.corrections.key)
    assert.is_nil(pack.baseline)
    local map = P.map(p, def, X)
    assert.are.equal("plan.map.youJammed", map.you.key)
    assert.is_nil(map.spoofer, "the divide's counterfeit is in Kauê's shield")
  end)

  it("brings an old save made after his coming into the jam, the spoof beaten", function()
    local state = came()
    local data = M.save(state)
    data.spoof = nil
    for _, k in ipairs({ "spoofed", "jamStarted", "jamClock", "jamSeen", "revealClock" }) do data.duel[k] = nil end
    local loaded = assert(M.load(def, data))
    assert.is_true(loaded.spoof.locked)
    assert.is_true(M.jammed(loaded))
    assert.are.equal(0, M.satellites(loaded, def))
    local events = H.run(loaded, def, 5, 10, { X = def.base.markM })
    assert.is_nil(H.hasEvent(events, "KAUE_CAME"))
    assert.is_nil(H.hasEvent(events, "SPOOF_STARTED"))
  end)

  it("ends the jam when the shield breaks: the satellites come back", function()
    local state = came()
    for _ = 1, Du.level(def, state.difficulty).shieldStrikes do
      M.command(state, def, H.cmd(state, "KAUE_HIT", "facao"), { X = def.base.markM })
    end
    assert.is_false(M.jammed(state))
    assert.is_nil(M.satellites(state, def))
  end)
end)
