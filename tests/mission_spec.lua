local M = require("domain.mission")
local H = require("tests.helpers")

local ORDER = { "P01", "P02", "P03", "P04", "P05" }

describe("mission", function()
  local def
  before_each(function() def = H.def() end)

  local function B() return def.base.markM end

  local function installed()
    local state = M.new(def)
    local r = M.command(state, def, H.cmd(state, "INSTALL"), { X = B() })
    assert.is_true(r.ok)
    return state
  end

  -- Number of updates until the base turns active, or nil.
  local function stepsToActive(state, hz, X, limit)
    for i = 1, limit do
      local events = M.update(state, def, { dt = 1 / hz, X = X or B() })
      if H.hasEvent(events, "BASE_ACTIVE") then return i end
    end
    return nil
  end

  describe("setup", function()
    it("activates after exactly 30 s at 30 Hz and 120 Hz", function()
      assert.are.equal(900, stepsToActive(installed(), 30, nil, 2000))
      assert.are.equal(3600, stepsToActive(installed(), 120, nil, 8000))
    end)

    it("makes no progress while paused", function()
      local state = installed()
      H.run(state, def, 10, 30, { X = B() })
      H.run(state, def, 20, 30, { X = B(), paused = true })
      H.near(state.base.setupElapsed, 10, 1e-9, "setup after pause")
      assert.are.equal(600, stepsToActive(state, 30, nil, 2000))
    end)

    it("resets on a radius exit at 29.9 s", function()
      local state = installed()
      H.run(state, def, 29.9, 30, { X = B() })
      assert.are.equal("INITIALIZING", state.base.state)
      local events = M.update(state, def, { dt = 1 / 30, X = { 3.01, 0, 0 } })
      assert.is_truthy(H.hasEvent(events, "SETUP_RESET"))
      assert.are.equal("DEPLOYED", state.base.state)
      assert.are.equal(0, state.base.setupElapsed)
      -- Back inside: the full 30 s are needed again.
      assert.are.equal(900, stepsToActive(state, 30, { 3, 0, 0 }, 2000))
    end)

    it("keeps running through a dodge inside the radius; a dodge out of it resets", function()
      local state = installed()
      H.run(state, def, 10, 30, { X = B() })
      local events = M.update(state, def, { dt = 1 / 30, X = { 1.8, 1.2, 0 }, dodging = true })
      assert.is_falsy(H.hasEvent(events, "SETUP_RESET"))
      H.near(state.base.setupElapsed, 10 + 1 / 30, 1e-9, "setup after the dodge")
      events = M.update(state, def, { dt = 1 / 30, X = { 3.2, 0, 0 }, dodging = true })
      assert.is_truthy(H.hasEvent(events, "SETUP_RESET"))
      assert.are.equal("DEPLOYED", state.base.state)
    end)

    it("clamps a single 5 s step", function()
      local state = installed()
      M.update(state, def, { dt = 5, X = B() })
      H.near(state.base.setupElapsed, def.timing.maxStepSeconds, 1e-12, "clamped step")
      assert.are.equal("INITIALIZING", state.base.state)
    end)

    it("survives save/load at 29 s with no duplicate base", function()
      local state = installed()
      H.run(state, def, 29, 30, { X = B() })
      local loaded = assert(M.load(def, M.save(state)))
      assert.are.equal(30, stepsToActive(loaded, 30, nil, 100))
      assert.are.equal("ACTIVE", loaded.base.state)
      assert.are.equal(0, #loaded.extraBases)
      local r = M.command(loaded, def, H.cmd(loaded, "INSTALL"), { X = B() })
      assert.are.equal("ALREADY_INSTALLED", r.reason)
    end)

    it("refuses Install away from the mark and out of phase", function()
      local state = M.new(def)
      assert.are.equal("INSTALL_WRONG_PLACE", M.command(state, def, H.cmd(state, "INSTALL"), { X = { 1.01, 0, 0 } }).reason)
      assert.is_true(M.command(state, def, H.cmd(state, "INSTALL"), { X = { 1, 0, 0 } }).ok)
      assert.are.equal("COMMISSION", state.phase)
    end)

    it("creates the active-base checkpoint on activation", function()
      local state = H.surveying(def)
      assert.are.equal("ACTIVE_BASE", state.checkpointName)
      assert.are.same(def.checkpointSpawnM, state.checkpoint.spawnM)
    end)
  end)

  describe("occupation", function()
    it("grades the five nominal marks GOOD, USABLE, USABLE, GOOD, USABLE", function()
      local state = H.surveying(def)
      local expected = { "GOOD", "USABLE", "USABLE", "GOOD", "USABLE" }
      for i, id in ipairs(ORDER) do
        assert.is_true(H.observe(state, def, id).ok, id)
        assert.are.equal(expected[i], state.observations[id].class, id)
        assert.are.equal("B01", state.observations[id].baseId)
      end
      assert.are.equal("RETURN", state.phase)
    end)

    it("shows the obstructed patch on the panel as the observation grades it", function()
      local state = H.surveying(def)
      local _, onPatch = M.update(state, def, { dt = 0.1, X = def.obstructedPatch.centerM })
      assert.are.equal("LOW_QUALITY", onPatch.status)
      local _, onMark = M.update(state, def, { dt = 0.1, X = H.point(def, "P04").markM })
      assert.are.equal("GOOD", onMark.status)
    end)

    it("prompts the return to the base once, on the fifth acceptance", function()
      local state = H.surveying(def)
      for i = 1, 4 do H.observe(state, def, ORDER[i]) end
      local X = H.point(def, ORDER[5]).markM
      assert.is_true(M.command(state, def, H.cmd(state, "OBSERVE"), { X = X }).ok)
      local prompts = {}
      for _ = 1, 3 * 60 do
        for _, e in ipairs(M.update(state, def, { dt = 1 / 60, X = X })) do
          if e.type == "RETURN_PROMPT" then prompts[#prompts + 1] = e end
        end
      end
      assert.are.equal(1, #prompts)
      assert.are.equal("B01", prompts[1].baseId)
      assert.are.equal("RETURN", state.phase)
    end)

    it("completes on the update that reaches 2 s, at any rate", function()
      for _, hz in ipairs({ 30, 60, 120 }) do
        local state = H.surveying(def)
        local X = H.point(def, "P01").markM
        M.command(state, def, H.cmd(state, "OBSERVE"), { X = X })
        local n = 0
        repeat
          n = n + 1
          local events = M.update(state, def, { dt = 1 / hz, X = X })
          if H.hasEvent(events, "OBSERVATION_ACCEPTED") then break end
        until n > 10 * hz
        assert.are.equal(2 * hz, n, hz .. " Hz")
      end
    end)

    it("rejects the P04 patch, then succeeds back on the mark", function()
      local state = H.surveying(def)
      local r = M.command(state, def, H.cmd(state, "OBSERVE"), { X = { 120.5, 90, 8 } })
      assert.are.equal("LOW_QUALITY", r.reason)
      assert.are.equal("P04", r.pointId)
      assert.is_true(H.observe(state, def, "P04").ok)
      assert.are.equal("GOOD", state.observations.P04.class)
      assert.is_true(state.history.patchRejection)
    end)

    it("aborts on one poor intermediate sample even if the final sample is clear", function()
      local state = H.surveying(def)
      local mark = H.point(def, "P04").markM
      M.command(state, def, H.cmd(state, "OBSERVE"), { X = mark })
      H.run(state, def, 1, 30, { X = mark })
      local events = M.update(state, def, { dt = 1 / 30, X = { 120.5, 90, 8 } })
      local e = H.hasEvent(events, "DWELL_INTERRUPTED")
      assert.are.equal("LOW_QUALITY", e.cause)
      H.run(state, def, 2, 30, { X = mark })
      assert.is_nil(state.observations.P04)
    end)

    it("aborts on damage, running, dodging, a drawn weapon and leaving tolerance", function()
      local mark = H.point(def, "P01").markM
      local cases = {
        { { damaged = true }, "DAMAGE" },
        { { running = true }, "RUNNING" },
        { { dodging = true }, "RUNNING" },
        { { weaponDrawn = true }, "WEAPON" },
        { { X = { 30.76, 40, 0 } }, "LEFT_TOLERANCE" },
      }
      for _, c in ipairs(cases) do
        local state = H.surveying(def)
        M.command(state, def, H.cmd(state, "OBSERVE"), { X = mark })
        H.run(state, def, 1, 30, { X = mark })
        local input = { dt = 1 / 30, X = mark }
        for k, v in pairs(c[1]) do input[k] = v end
        local e = H.hasEvent(M.update(state, def, input), "DWELL_INTERRUPTED")
        assert.are.equal(c[2], e and e.cause, c[2])
        assert.is_nil(state.dwell)
      end
    end)

    it("lets an interruption beat completion on the same update", function()
      local state = H.surveying(def)
      local mark = H.point(def, "P01").markM
      M.command(state, def, H.cmd(state, "OBSERVE"), { X = mark })
      H.run(state, def, 2 - 1 / 30, 30, { X = mark })
      local events = M.update(state, def, { dt = 1 / 30, X = mark, running = true })
      assert.is_truthy(H.hasEvent(events, "DWELL_INTERRUPTED"))
      assert.is_nil(H.hasEvent(events, "OBSERVATION_ACCEPTED"))
      assert.is_nil(state.observations.P01)
    end)

    it("freezes the dwell while paused and cancels on a second Observe", function()
      local state = H.surveying(def)
      local mark = H.point(def, "P01").markM
      M.command(state, def, H.cmd(state, "OBSERVE"), { X = mark })
      H.run(state, def, 1, 30, { X = mark })
      H.run(state, def, 5, 30, { X = mark, paused = true })
      H.near(state.dwell.elapsed, 1, 1e-9, "dwell after pause")
      local r = M.command(state, def, H.cmd(state, "OBSERVE"), { X = mark })
      assert.is_true(r.cancelled)
      assert.is_nil(state.dwell)
    end)

    it("ignores damage inside the refuge", function()
      -- Test-only layout: a mark just inside the refuge edge.
      local d = H.def()
      d.points[1].markM = { 17.5, 0, 0 }
      local state = H.surveying(d)
      local X = d.points[1].markM
      M.command(state, d, H.cmd(state, "OBSERVE"), { X = X })
      H.run(state, d, 1, 30, { X = X })
      local events = M.update(state, d, { dt = 1 / 30, X = { 18, 0, 0 }, damaged = true })
      assert.is_nil(H.hasEvent(events, "DWELL_INTERRUPTED"))
      events = M.update(state, d, { dt = 1 / 30, X = { 18.01, 0, 0 }, damaged = true })
      assert.are.equal("DAMAGE", H.hasEvent(events, "DWELL_INTERRUPTED").cause)
      assert.is_true(M.isProtected(def, { 18, 0, 5 }))
      assert.is_false(M.isProtected(def, { 18.001, 0, 0 }))
    end)
  end)

  describe("observation reasons", function()
    local P01 = { 30, 40, 0 }

    local function reason(state, ctx, d)
      ctx.X = ctx.X or P01
      return (M.observeReason(state, d or def, ctx))
    end

    it("produces each reason from its condition", function()
      local s = H.surveying(def)
      assert.are.equal("INCAPACITATED", reason(s, { incapacitated = true }))
      assert.are.equal("WRONG_PHASE", reason(M.new(def), {}))
      assert.are.equal("WRONG_PHASE", reason(installed(), {}))
      assert.are.equal("NO_TARGET", reason(s, { X = { 34, 40, 0 } }))
      assert.are.equal("HANDS_BUSY", reason(s, { weaponDrawn = true }))
      assert.are.equal("RUNNING", reason(s, { running = true }))
      assert.are.equal("RUNNING", reason(s, { dodging = true }))
      assert.are.equal("OUTSIDE_TOLERANCE", reason(s, { X = { 31, 40, 0 } }))
      assert.are.equal("LOW_QUALITY", reason(s, { X = { 120.5, 90, 8 } }))
      local noBase = H.surveying(def)
      noBase.base.state = "DEPLOYED"
      assert.are.equal("NO_BASE", reason(noBase, {}))
      local short = H.def()
      short.base.rangeM = 100
      local s2 = H.surveying(short)
      assert.are.equal("OUT_OF_RANGE", reason(s2, { X = H.point(short, "P03").markM }, short))
      assert.is_true(H.observe(s, def, "P01").ok)
      assert.are.equal("ALREADY_RECORDED", reason(s, {}))
      assert.is_nil(reason(s, { X = H.point(def, "P02").markM }))
    end)

    it("reports only the first reason when two apply", function()
      local s = H.surveying(def)
      assert.are.equal("INCAPACITATED", reason(M.new(def), { incapacitated = true }))
      assert.are.equal("WRONG_PHASE", reason(M.new(def), { X = { 34, 40, 0 } }))
      assert.are.equal("NO_TARGET", reason(s, { X = { 34, 40, 0 }, weaponDrawn = true }))
      assert.are.equal("HANDS_BUSY", reason(s, { weaponDrawn = true, running = true }))
      assert.are.equal("RUNNING", reason(s, { running = true, X = { 31, 40, 0 } }))
      assert.are.equal("OUTSIDE_TOLERANCE", reason(s, { X = { 121, 90, 8 } }))
      H.observe(s, def, "P01")
      assert.are.equal("ALREADY_RECORDED", reason(s, { weaponDrawn = true }))
    end)
  end)

  describe("commands", function()
    it("accepts points in any order and commits each once", function()
      local state = H.surveying(def)
      for _, id in ipairs({ "P05", "P03", "P01", "P04", "P02" }) do assert.is_true(H.observe(state, def, id).ok) end
      assert.are.equal(5, state.observationCount)
      assert.are.equal("ALREADY_RECORDED", H.observe(state, def, "P03").reason)
      assert.are.equal(5, state.observationCount)
    end)

    it("ignores a replayed command, a stale epoch and another mission", function()
      local state = H.surveying(def)
      local X = H.point(def, "P01").markM
      local c = H.cmd(state, "OBSERVE")
      assert.is_true(M.command(state, def, c, { X = X }).ok)
      local again = M.command(state, def, c, { X = X })
      assert.is_true(again.ignored)
      assert.are.equal("DUPLICATE_COMMAND", again.reason)
      assert.is_truthy(state.dwell) -- the replay did not cancel it
      local stale = H.cmd(state, "OBSERVE"); stale.epoch = state.epoch - 1
      assert.are.equal("STALE_EPOCH", M.command(state, def, stale, { X = X }).reason)
      local other = H.cmd(state, "OBSERVE"); other.missionId = "OTHER"
      assert.are.equal("WRONG_MISSION", M.command(state, def, other, { X = X }).reason)
    end)

    it("refuses Submit away from B01 and lists the missing points", function()
      local state = H.surveying(def)
      H.observe(state, def, "P02")
      H.observe(state, def, "P04")
      assert.are.equal("SUBMIT_WRONG_PLACE", M.command(state, def, H.cmd(state, "SUBMIT"), { X = { 3.01, 0, 0 } }).reason)
      local r = M.command(state, def, H.cmd(state, "SUBMIT"), { X = B() })
      assert.are.equal("MISSING_POINTS", r.reason)
      assert.are.same({ "P01", "P03", "P05" }, r.missing)
      assert.are.equal("WRONG_PHASE", M.command(M.new(def), def, H.cmd(state, "SUBMIT"), { X = B() }).reason)
    end)

    it("builds the report once on a double-tapped Submit", function()
      local state = H.surveying(def)
      for _, id in ipairs(ORDER) do H.observe(state, def, id) end
      local first = M.command(state, def, H.cmd(state, "SUBMIT"), { X = B() })
      local second = M.command(state, def, H.cmd(state, "SUBMIT"), { X = B() })
      assert.is_true(first.ok)
      assert.are.equal("ALREADY_SUBMITTED", second.reason)
      assert.are.equal(first.report, state.report)
      assert.are.equal("REPORT", state.phase)
      assert.is_true(state.progression)
    end)

    it("arbitrates E by place and progress (survey context)", function()
      local state = M.new(def)
      assert.is_nil((M.surveyAction(state, def, { 20, 0, 0 })))
      assert.are.same({ "INSTALL", "B01" }, { M.surveyAction(state, def, { 2.9, 0, 0 }) })
      assert.is_nil((M.surveyAction(state, def, { 3.1, 0, 0 })))
      -- Install from 2 m away is still Install: its reason names the benchmark.
      assert.are.equal("INSTALL_WRONG_PLACE", M.command(state, def, H.cmd(state, "INSTALL"), { X = { 2, 0, 0 } }).reason)
      assert.is_true(M.command(state, def, H.cmd(state, "INSTALL"), { X = B() }).ok)
      assert.are.same({ "SUBMIT", "B01" }, { M.surveyAction(state, def, B()) })
      for _, p in ipairs(def.points) do
        assert.are.same({ "OBSERVE", p.id }, { M.surveyAction(state, def, p.markM) })
        local X = { p.markM[1] + 2.5, p.markM[2], p.markM[3] }
        assert.are.same({ "OBSERVE", p.id }, { M.surveyAction(state, def, X) })
      end
      -- After a valid submission E is the native activation again.
      state.phase = "REPORT"
      assert.is_nil((M.surveyAction(state, def, B())))
    end)

    it("collects clues once", function()
      local state = M.new(def)
      local k = def.clues[1]
      assert.are.equal("NO_TARGET", M.command(state, def, H.cmd(state, "COLLECT_CLUE", k.id), { X = { k.positionM[1] + 4, k.positionM[2], k.positionM[3] } }).reason)
      assert.is_true(M.command(state, def, H.cmd(state, "COLLECT_CLUE", k.id), { X = k.positionM }).ok)
      assert.are.equal("ALREADY_RECORDED", M.command(state, def, H.cmd(state, "COLLECT_CLUE", k.id), { X = k.positionM }).reason)
    end)
  end)

  describe("checkpoints", function()
    it("restores the active-base checkpoint after a failed trip", function()
      local state = H.surveying(def, { difficulty = "survival" })
      local k = def.clues[1]
      M.command(state, def, H.cmd(state, "COLLECT_CLUE", k.id), { X = k.positionM })
      H.observe(state, def, "P01")
      H.observe(state, def, "P02")
      local X = H.point(def, "P03").markM
      local delayed = H.cmd(state, "OBSERVE")
      M.command(state, def, H.cmd(state, "OBSERVE"), { X = X })
      local events = M.update(state, def, { dt = 1 / 30, X = X, incapacitated = true })
      local restored = H.hasEvent(events, "CHECKPOINT_RESTORED")
      assert.are.equal("ACTIVE_BASE", restored.checkpoint)
      assert.are.equal(2, restored.lost)
      assert.are.same(def.checkpointSpawnM, restored.spawnM)
      assert.are.equal("INCAPACITATED", H.hasEvent(events, "DWELL_INTERRUPTED").cause)
      assert.are.equal(0, state.observationCount)
      assert.are.equal("ACTIVE", state.base.state)
      assert.are.equal(1, state.epoch)
      assert.are.equal(1, state.incapacitations)
      assert.are.equal(def.encounter.player.health, state.player.health)
      assert.is_true(state.clues[k.id])
      assert.are.equal("survival", state.difficulty)
      assert.are.same(def.trapSelectionCases[2].expected, state.armedTraps)
      -- A delayed command from the failed attempt adds nothing.
      assert.are.equal("STALE_EPOCH", M.command(state, def, delayed, { X = X }).reason)
      assert.is_nil(state.observations.P03)
    end)

    it("stores the field kit the engine reports and hands it back on a restore", function()
      local state = installed()
      M.syncKit(state, 4, { BR01 = true })
      H.run(state, def, def.base.setupSeconds + 0.1, 30, { X = B() })
      assert.are.equal("ACTIVE", state.base.state)
      assert.are.equal(4, state.checkpoint.ammo)
      assert.are.same({ BR01 = true }, state.checkpoint.brushCleared)
      -- Rounds spent after the checkpoint come back; the brush stays cut.
      M.syncKit(state, 1, { BR01 = true, BR02 = false })
      assert.are.same({ BR01 = true }, state.player.brushCleared)
      local restored = H.hasEvent(M.update(state, def, { dt = 1 / 30, X = B(), incapacitated = true }),
        "CHECKPOINT_RESTORED")
      assert.are.equal(4, restored.ammo)
      assert.are.same({ BR01 = true }, restored.brushCleared)
      assert.are.equal(4, state.player.ammo)
    end)

    it("restores the entry checkpoint with the fixture's rounds and the brush uncut", function()
      local state = M.new(def)
      M.syncKit(state, 0, { BR01 = true })
      local restored = H.hasEvent(M.update(state, def, { dt = 1 / 30, X = def.spawnM, incapacitated = true }),
        "CHECKPOINT_RESTORED")
      assert.are.same({ "ENTRY", 0, def.encounter.pistol.rounds }, { restored.checkpoint, restored.lost, restored.ammo })
      assert.are.same({}, restored.brushCleared)
    end)

    it("restores the entry checkpoint before activation", function()
      local state = installed()
      H.run(state, def, 10, 30, { X = B() })
      local events = M.update(state, def, { dt = 1 / 30, X = B(), incapacitated = true })
      local restored = H.hasEvent(events, "CHECKPOINT_RESTORED")
      assert.are.equal("ENTRY", restored.checkpoint)
      assert.are.same(def.spawnM, restored.spawnM)
      assert.are.equal("CARRIED", state.base.state)
      assert.are.equal("APPROACH", state.phase)
    end)
  end)

  describe("saves", function()
    it("accepts manual saves only inside the refuge", function()
      assert.is_true(M.canSave(def, { 18, 0, 0 }))
      assert.is_false(M.canSave(def, { 18.01, 0, 0 }))
    end)

    it("rejects unknown versions and other missions", function()
      local data = M.save(M.new(def))
      data.saveVersion = 2
      assert.are.same({ nil, "UNSUPPORTED_SAVE" }, { M.load(def, data) })
      data.saveVersion = 1
      data.missionId = "OTHER"
      assert.are.same({ nil, "WRONG_MISSION" }, { M.load(def, data) })
      assert.are.same({ nil, "UNSUPPORTED_SAVE" }, { M.load(def, "garbage") })
    end)

    it("discards an in-flight occupation on load", function()
      local state = H.surveying(def)
      local X = H.point(def, "P01").markM
      M.command(state, def, H.cmd(state, "OBSERVE"), { X = X })
      H.run(state, def, 1.5, 30, { X = X })
      local loaded, events = M.load(def, M.save(state))
      assert.are.equal("LOAD", H.hasEvent(events, "DWELL_INTERRUPTED").cause)
      assert.is_nil(loaded.dwell)
      H.run(loaded, def, 1, 30, { X = X })
      assert.is_nil(loaded.observations.P01)
      assert.are.equal(state.epoch + 1, loaded.epoch)
    end)

    it("reloads a finished mission without a second report or unlock", function()
      local state = H.surveying(def)
      for _, id in ipairs(ORDER) do H.observe(state, def, id) end
      M.command(state, def, H.cmd(state, "SUBMIT"), { X = B() })
      local loaded = assert(M.load(def, M.save(state)))
      assert.are.equal("REPORT", loaded.phase)
      assert.is_true(loaded.progression)
      local ok, why = H.deepEqual(state.report, loaded.report)
      assert.is_true(ok, why)
      assert.are.equal("ALREADY_SUBMITTED", M.command(loaded, def, H.cmd(loaded, "SUBMIT"), { X = B() }).reason)
      assert.are.equal(0, #M.update(loaded, def, { dt = 1 / 30, X = B(), incapacitated = true }))
      assert.are.equal(5, loaded.observationCount)
    end)
  end)

  describe("report", function()
    local function finish(opts, observeOrder)
      local state = H.surveying(def, opts)
      for _, id in ipairs(observeOrder or ORDER) do H.observe(state, def, id) end
      return M.command(state, def, H.cmd(state, "SUBMIT"), { X = B() }).report, state
    end

    it("summarises a nominal run", function()
      local report = finish()
      assert.are.equal(100, report.completionPct)
      assert.are.equal(5, #report.observations)
      assert.are.equal(2, report.goodCount)
      H.near(report.worstHMm, 1.3416492, H.MM_TOL, "worst H")
      H.near(report.worstVMm, 2.2894154, H.MM_TOL, "worst V")
      H.near(report.longestBaselineM, 192.353841, H.M_TOL, "longest")
      assert.are.equal("B01", report.longestBaselineBaseId)
      H.near(report.fenceLine.lengthM, 110, H.M_TOL, "fence line")
      H.near(report.fenceLine.worstHMm, 1.3416492, H.MM_TOL, "fence worst H")
      assert.are.equal(5, report.planning.goodCount)
      H.near(report.planning.longestBaselineM, 96.17692, H.M_TOL, "planning longest")
      assert.are.same({ "LONGEST_BASELINE", "REFERENCE_BIAS" }, report.consequences)
      assert.are.equal("medium", report.lowestDifficulty)
      assert.are.equal(0, report.cluesFound)
      assert.are.equal(4, report.cluesTotal)
      assert.are.same({ triggered = 0, disarmedByHand = 0, disarmedByShot = 0 }, report.traps)
    end)

    it("leads with the patch when P04 was rejected then accepted", function()
      local state = H.surveying(def)
      M.command(state, def, H.cmd(state, "OBSERVE"), { X = { 120.5, 90, 8 } })
      for _, id in ipairs(ORDER) do H.observe(state, def, id) end
      local report = M.command(state, def, H.cmd(state, "SUBMIT"), { X = B() }).report
      assert.are.same({ "PATCH_OBSTRUCTION", "REFERENCE_BIAS" }, report.consequences)
    end)

    it("leads with the footprint after an out-of-range reading", function()
      local state = H.surveying(def)
      M.update(state, def, { dt = 1 / 30, X = def.repeaterM })
      for _, id in ipairs(ORDER) do H.observe(state, def, id) end
      local report = M.command(state, def, H.cmd(state, "SUBMIT"), { X = B() }).report
      assert.are.same({ "OUT_OF_RANGE_FOOTPRINT", "REFERENCE_BIAS" }, report.consequences)
    end)

    it("stays frozen after delivery", function()
      local report, state = finish()
      M.setDifficulty(state, def, "easy")
      H.run(state, def, 5, 30, { X = B() })
      assert.are.equal(report, state.report)
      assert.are.equal(0, report.difficultySeconds.easy)
    end)

    it("is unchanged by difficulty (N05) and repeatable (N02)", function()
      local strip = function(r)
        local c = H.copy(r)
        c.difficultySeconds, c.lowestDifficulty = nil, nil
        return c
      end
      local a = finish({ difficulty = "easy" })
      local b = finish({ difficulty = "survival" })
      local c = finish({ difficulty = "easy" })
      local ok, why = H.deepEqual(strip(a), strip(b))
      assert.is_true(ok, why)
      ok, why = H.deepEqual(a, c)
      assert.is_true(ok, why)
    end)
  end)

  describe("protagonist (L07)", function()
    it("is chosen once, kept through a restore and a load, and signs the report", function()
      local state = M.new(def)
      assert.is_nil(state.protagonist)
      assert.are.equal("NO_TARGET", M.command(state, def, H.cmd(state, "CHOOSE_PROTAGONIST", "other"), { X = B() }).reason)
      local r = M.command(state, def, H.cmd(state, "CHOOSE_PROTAGONIST", "fem"), { X = B() })
      assert.is_true(r.ok)
      assert.are.equal("fem", H.hasEvent(r.events, "PROTAGONIST_CHOSEN").protagonist)
      assert.are.equal("ALREADY_CHOSEN", M.command(state, def, H.cmd(state, "CHOOSE_PROTAGONIST", "masc"), { X = B() }).reason)
      assert.are.equal("fem", state.protagonist)
      M.command(state, def, H.cmd(state, "INSTALL"), { X = B() })
      H.run(state, def, def.base.setupSeconds, 30, { X = B() })
      H.observe(state, def, "P01")
      M.update(state, def, { dt = 1 / 30, X = B(), incapacitated = true })
      assert.are.equal("fem", state.protagonist)
      state = assert(M.load(def, M.save(state)))
      assert.are.equal("fem", state.protagonist)
      for _, id in ipairs(ORDER) do H.observe(state, def, id) end
      local report = M.command(state, def, H.cmd(state, "SUBMIT"), { X = B() }).report
      assert.are.equal("fem", report.protagonist)
    end)

    it("can be chosen on a save from before the choice, once", function()
      local state = M.new(def)
      local data = M.save(state)
      data.protagonist = nil
      state = assert(M.load(def, data))
      assert.is_true(M.command(state, def, H.cmd(state, "CHOOSE_PROTAGONIST", "masc"), { X = B() }).ok)
      assert.are.equal("ALREADY_CHOSEN", M.command(state, def, H.cmd(state, "CHOOSE_PROTAGONIST", "fem"), { X = B() }).reason)
    end)
  end)

  describe("network extension (F12)", function()
    local function withB02(active)
      local tb = def.twoBaseCases.secondBase
      return { { id = tb.id, markM = tb.markM, registeredM = tb.registeredM, rangeM = tb.rangeM, active = active } }
    end

    it("starts a permanent base active, in Survey", function()
      local d = H.def()
      d.base.permanent = true
      local state = M.new(d)
      assert.are.equal("ACTIVE", state.base.state)
      assert.are.equal("SURVEY", state.phase)
      assert.is_nil(M.observeReason(state, d, { X = H.point(d, "P01").markM }))
    end)

    it("extends coverage when a second mark activates; earlier observations keep their base", function()
      local state = H.surveying(def, { extraBases = withB02(false) })
      H.observe(state, def, "P01")
      local before = H.copy(state.observations.P01)
      local _, coverage = M.update(state, def, { dt = 1 / 30, X = { 280, 0, 0 } })
      assert.are.equal("OUT_OF_RANGE", coverage.status)
      state.extraBases[1].active = true
      _, coverage = M.update(state, def, { dt = 1 / 30, X = { 280, 0, 0 } })
      assert.are.equal("B02", coverage.baseId)
      _, coverage = M.update(state, def, { dt = 1 / 30, X = { 150, 0, 0 } })
      assert.are.equal("B01", coverage.baseId)
      local ok, why = H.deepEqual(before, state.observations.P01)
      assert.is_true(ok, why)
      -- A new observation near B02 reduces through B02's registered coordinate.
      local d = H.def()
      d.points[5].markM = { 290, 10, 0 }
      local s2 = H.surveying(d, { extraBases = withB02(true) })
      H.observe(s2, d, "P05")
      assert.are.equal("B02", s2.observations.P05.baseId)
      local g = s2.observations.P05.groundM
      H.near(g[1], 1290, H.M_TOL, "east"); H.near(g[2], 2010, H.M_TOL, "north"); H.near(g[3], 100, H.M_TOL, "up")
    end)
  end)
end)
