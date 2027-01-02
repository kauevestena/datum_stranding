-- Survival traps inside the mission: trigger, spotting and disarming.
local M = require("domain.mission")
local H = require("tests.helpers")

describe("trap disarming", function()
  local def, T03, WALK
  local HZ = 30
  before_each(function()
    def = H.def()
    T03 = def.layout.trapSites[3].centerM   -- armed at epoch 0
    WALK = def.encounter.player.walkMps
  end)

  -- A position `d` metres west of T03's centre.
  local function west(d) return { T03[1] - d, T03[2], T03[3] } end

  local function survival()
    local state = M.new(def, { difficulty = "survival" })
    assert.are.same(def.trapSelectionCases[1].expected, state.armedTraps)
    return state
  end

  -- Walk east toward T03 until the hunch fires; returns the distance then.
  local function spot(state)
    local d = 8
    for _ = 1, 10 * HZ do
      local events = M.update(state, def, { dt = 1 / HZ, X = west(d), velocityEN = { WALK, 0 } })
      if H.hasEvent(events, "HUNCH", "trapId", "T03") then return d end
      d = d - WALK / HZ
    end
    error("hunch never fired")
  end

  local function at(state, d, extra)
    local input = { dt = 1 / HZ, X = west(d) }
    for k, v in pairs(extra or {}) do input[k] = v end
    return M.update(state, def, input)
  end

  local function disarm(state, d, ctx)
    ctx = ctx or {}
    ctx.X = west(d)
    return M.command(state, def, H.cmd(state, "DISARM"), ctx)
  end

  it("cannot target an unspotted trap by hand or by pistol", function()
    local state = survival()
    assert.are.equal("NO_TARGET", disarm(state, 1.8).reason)
    local hit = M.command(state, def, H.cmd(state, "TRAP_HIT", "T03"), {})
    assert.is_true(hit.ignored)
    assert.is_truthy(require("domain.util").indexOf(state.armedTraps, "T03"))
  end)

  it("spots the trap when the hunch fires", function()
    local state = survival()
    local d = spot(state)
    H.near(d - def.encounter.trap.triggerRadiusM, 1.6, WALK / HZ + 1e-9, "hunch distance")
    assert.is_true(state.traps.spotted.T03)
    assert.are.equal("T03", state.traps.shownId)
  end)

  it("is what E does within 2 m of a spotted, armed trap, and nowhere else", function()
    local state = survival()
    assert.is_nil((M.surveyAction(state, def, west(1.5))))     -- not spotted yet
    spot(state)
    assert.are.same({ "DISARM", "T03" }, { M.surveyAction(state, def, west(2.0)) })
    assert.is_nil((M.surveyAction(state, def, west(2.01))))
    disarm(state, 1.8)
    assert.are.same({ "DISARM", "T03" }, { M.surveyAction(state, def, west(1.8)) })   -- again cancels it
    for _ = 1, 5 * HZ do at(state, 1.8) end
    assert.is_nil((M.surveyAction(state, def, west(1.8))))     -- sprung
  end)

  it("says in its own words why it cannot start", function()
    local HUD = require("domain.hud")
    local function said(reason, action) return (HUD.commandMessage(def, { ok = false, reason = reason, action = action })) end
    assert.are.equal("hud.message.disarmHandsBusy", said("HANDS_BUSY", "DISARM"))
    assert.are.equal("hud.message.disarmRunning", said("RUNNING", "DISARM"))
    assert.are.equal("hud.reason.HANDS_BUSY", said("HANDS_BUSY", "OBSERVE"))
  end)

  it("disarms by hand after exactly 5 s, silently and for good", function()
    local state = survival()
    spot(state)
    assert.is_true(disarm(state, 1.8).ok)
    local n
    for i = 1, 10 * HZ do
      if H.hasEvent(at(state, 1.8), "TRAP_DISARMED", "method", "HAND") then n = i break end
    end
    assert.are.equal(5 * HZ, n)
    assert.are.same({ "T07", "T06", "T08" }, state.armedTraps)
    assert.are.equal(1, state.trapStats.disarmedByHand)
    assert.is_nil(H.hasEvent(at(state, 0), "TRAP_TRIGGERED"))
  end)

  it("refuses to start with a weapon drawn or while running", function()
    local state = survival()
    spot(state)
    assert.are.equal("HANDS_BUSY", disarm(state, 1.8, { weaponDrawn = true }).reason)
    assert.are.equal("RUNNING", disarm(state, 1.8, { running = true }).reason)
    assert.are.equal("RUNNING", disarm(state, 1.8, { dodging = true }).reason)
    assert.are.equal("NO_TARGET", disarm(state, 2.01).reason)
  end)

  it("is interrupted at 4.9 s by damage, running, a weapon or leaving reach", function()
    local cases = {
      { { damaged = true }, 1.8, "DAMAGE" },
      { { running = true }, 1.8, "RUNNING" },
      { { dodging = true }, 1.8, "RUNNING" },
      { { weaponDrawn = true }, 1.8, "WEAPON" },
      { {}, 2.01, "LEFT_REACH" },
      { {}, 0, "DAMAGE" },   -- stepping onto the snare triggers it
    }
    for _, c in ipairs(cases) do
      local state = survival()
      spot(state)
      disarm(state, 1.8)
      for _ = 1, 147 do at(state, 1.8) end
      local events = at(state, c[2], c[1])
      local e = H.hasEvent(events, "DISARM_INTERRUPTED")
      assert.are.equal(c[3], e and e.cause, c[3])
      assert.is_nil(state.disarm)
      assert.are.equal(0, state.trapStats.disarmedByHand)
    end
  end)

  it("leaves an interrupted trap armed and spotted", function()
    local state = survival()
    spot(state)
    disarm(state, 1.8)
    for _ = 1, 147 do at(state, 1.8) end
    at(state, 1.8, { running = true })
    assert.is_true(state.traps.spotted.T03)
    assert.is_truthy(require("domain.util").indexOf(state.armedTraps, "T03"))
  end)

  it("freezes while paused and cancels on a second press", function()
    local state = survival()
    spot(state)
    disarm(state, 1.8)
    for _ = 1, 60 do at(state, 1.8) end
    for _ = 1, 300 do at(state, 1.8, { paused = true }) end
    H.near(state.disarm.elapsed, 2, 1e-9, "elapsed after pause")
    local r = disarm(state, 1.8)
    assert.is_true(r.cancelled)
    assert.is_nil(state.disarm)
  end)

  it("disarms at once on one pistol hit, and only once", function()
    local state = survival()
    spot(state)
    disarm(state, 1.8)
    local r = M.command(state, def, H.cmd(state, "TRAP_HIT", "T03"), {})
    assert.is_true(r.ok)
    assert.are.equal("SHOT", H.hasEvent(r.events, "TRAP_DISARMED").method)
    assert.is_nil(state.disarm)
    assert.is_true(M.command(state, def, H.cmd(state, "TRAP_HIT", "T03"), {}).ignored)
    assert.are.equal(1, state.trapStats.disarmedByShot)
  end)

  it("ignores a hit from before a checkpoint restore", function()
    local state = survival()
    spot(state)
    local late = H.cmd(state, "TRAP_HIT", "T03")
    at(state, 3, { incapacitated = true })
    assert.are.same(def.trapSelectionCases[2].expected, state.armedTraps)
    assert.are.same({}, state.traps.spotted)
    assert.are.equal("STALE_EPOCH", M.command(state, def, late, {}).reason)
    assert.are.equal(0, state.trapStats.disarmedByShot)
  end)

  it("keeps the armed and spotted sets through a load, dropping an in-flight disarm", function()
    local state = survival()
    spot(state)
    disarm(state, 1.8)
    for _ = 1, 30 do at(state, 1.8) end
    local loaded, events = M.load(def, M.save(state))
    assert.are.equal("LOAD", H.hasEvent(events, "DISARM_INTERRUPTED").cause)
    assert.is_nil(loaded.disarm)
    assert.are.same(state.armedTraps, loaded.armedTraps)
    assert.is_true(loaded.traps.spotted.T03)
  end)

  it("sets a selected trap only once its site is out of sight", function()
    local state = survival()
    assert.is_true(state.traps.waiting.T03)
    -- Standing on T03 while it is seen: nothing is set, nothing triggers.
    local events = at(state, 0.5, { seenTraps = { T03 = true, T07 = true, T06 = true, T08 = true } })
    assert.is_nil(H.hasEvent(events, "TRAP_SET"))
    assert.is_nil(H.hasEvent(events, "TRAP_TRIGGERED"))
    -- Out of view, T03 is set on the next update; the seen ones keep waiting.
    events = at(state, 0.5, { seenTraps = { T07 = true } })
    assert.is_truthy(H.hasEvent(events, "TRAP_SET", "trapId", "T03"))
    assert.is_truthy(H.hasEvent(events, "TRAP_TRIGGERED", "trapId", "T03"))
    assert.is_true(state.traps.waiting.T07)
    assert.is_nil(state.traps.waiting.T06)
    -- Once set, being seen again does not lift it.
    events = at(state, 8, { seenTraps = { T06 = true, T07 = true } })
    assert.is_nil(H.hasEvent(events, "TRAP_SET"))
    assert.is_nil(state.traps.waiting.T06)
  end)

  it("gives no hunch for a waiting trap", function()
    local state = survival()
    local d = 8
    for _ = 1, 10 * HZ do
      local events = M.update(state, def, { dt = 1 / HZ, X = west(d), velocityEN = { WALK, 0 },
        seenTraps = { T03 = true } })
      assert.is_nil(H.hasEvent(events, "HUNCH", "trapId", "T03"))
      d = math.max(1.2, d - WALK / HZ)
    end
    assert.is_nil(state.traps.spotted.T03)
  end)

  it("keeps the waiting set through a load and reselects it on a restore", function()
    local state = survival()
    at(state, 8, { seenTraps = { T03 = true } })
    local loaded = M.load(def, M.save(state))
    assert.are.same({ T03 = true }, loaded.traps.waiting)
    at(loaded, 8, { incapacitated = true })
    -- The load and the restore each raise the epoch: epoch 2's selection.
    assert.are.same(def.trapSelectionCases[3].expected, loaded.armedTraps)
    for _, id in ipairs(loaded.armedTraps) do
      assert.is_true(loaded.traps.waiting[id], id)
    end
    -- A save from before the waiting set loads with every trap set.
    local old = M.save(state)
    old.traps.waiting = nil
    assert.are.same({}, M.load(def, old).traps.waiting)
  end)

  it("counts a triggered trap and spends it", function()
    local state = survival()
    local events = at(state, 0.5)
    assert.is_truthy(H.hasEvent(events, "TRAP_TRIGGERED", "trapId", "T03"))
    assert.are.equal(1, state.trapStats.triggered)
    assert.is_nil(H.hasEvent(at(state, 0.5), "TRAP_TRIGGERED"))
  end)

  it("clears traps, spotting and any disarm when leaving Survival", function()
    local state = survival()
    spot(state)
    disarm(state, 1.8)
    M.setDifficulty(state, def, "hard")
    assert.are.same({}, state.armedTraps)
    assert.are.same({}, state.traps.spotted)
    assert.is_nil(state.disarm)
  end)

  it("reports the trap counts", function()
    local state = H.surveying(def, { difficulty = "survival" })
    local d = 8
    repeat
      local ev = M.update(state, def, { dt = 1 / HZ, X = west(d), velocityEN = { WALK, 0 } })
      d = d - WALK / HZ
    until H.hasEvent(ev, "HUNCH", "trapId", "T03")
    M.command(state, def, H.cmd(state, "TRAP_HIT", "T03"), {})
    for _, id in ipairs({ "P01", "P02", "P03", "P04", "P05" }) do H.observe(state, def, id) end
    local report = M.command(state, def, H.cmd(state, "SUBMIT"), { X = def.base.markM }).report
    assert.are.same({ triggered = 0, disarmedByHand = 0, disarmedByShot = 1 }, report.traps)
  end)
end)
