-- C5.6: the duel of mission 10 in the domain (domain/duel.lua,
-- specs/divide.md#the-rules-for-the-domain): Kauê's coming, the jam, his
-- lines, the shield, the bash, the wound, the account, the checkpoints and
-- the campaign's end.
local H = require("tests.helpers")
local M = require("domain.mission")
local Du = require("domain.duel")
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

-- A mission with the base active and D01 and D02 accepted: Kauê has come.
local function came(def, opts)
  local state = H.surveying(def, opts)
  assert.is_true(H.observe(state, def, "D01").ok)
  assert.is_false(state.duel.came)
  local r = H.observe(state, def, "D02")
  assert.is_true(r.ok)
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

  it("brings Kauê when D01 and D02 are accepted, with the KAUE checkpoint (DV03)", function()
    local state = H.surveying(def)
    H.observe(state, def, "D01")
    local X = H.point(def, "D02").markM
    M.command(state, def, H.cmd(state, "OBSERVE"), { X = X })
    local events = H.run(state, def, def.rover.dwellSeconds, 30, { X = X })
    local e = H.hasEvent(events, "KAUE_CAME")
    assert.is_truthy(e)
    assert.are.same(def.duel.entryM, e.atM)
    assert.is_truthy(H.hasEvent(events, "CHECKPOINT_CREATED", "checkpoint", "KAUE"))
    assert.are.equal("KAUE", state.checkpointName)
    assert.are.equal("story.divide.hud.approach", (HUD.eventMessage(e)))
    -- Once only.
    assert.is_false(Du.afterObservation(def, state.duel, state.observations, {}))
  end)

  it("does not come for D03 alone", function()
    local state = H.surveying(def)
    H.observe(state, def, "D03")
    H.observe(state, def, "D01")
    assert.is_false(state.duel.came)
  end)

  it("jams the solution within the jam radius while the shield holds (DV04)", function()
    local state = came(def)
    local X = H.point(def, "D03").markM
    local far = { X[1] + def.duel.jamRadiusM + 5, X[2], X[3] }
    local events = M.update(state, def, { dt = 0.1, X = X, kaue = far })
    assert.is_false(M.jammed(state))
    assert.is_nil(H.hasEvent(events, "KAUE_JAMMED"))
    local near = { X[1] + def.duel.jamRadiusM - 1, X[2], X[3] }
    events = M.update(state, def, { dt = 0.1, X = X, kaue = near })
    assert.is_true(M.jammed(state))
    assert.are.equal("KAUE_JAMMED DUEL_OBJECTIVE", types(events))
    assert.are.equal("story.divide.hud.jammed", (HUD.eventMessage(events[1])))
    assert.are.equal("story.divide.hud.objective", (HUD.eventMessage(events[2])))
    -- The panel reads JAMMED, without H/V or a base line.
    local _, coverage = M.update(state, def, { dt = 0.1, X = X, kaue = near })
    local panel = HUD.rtkPanel(state, def, coverage, M.jammed(state))
    assert.are.equal("JAMMED", panel.status)
    assert.are.equal("hud.rtk.JAMMED", panel.key)
    assert.are.same({}, panel.args)
    assert.is_nil(panel.base)
    -- Its line shows once.
    events = H.run(state, def, 2, 10, { X = X, kaue = near })
    assert.is_nil(H.hasEvent(events, "KAUE_JAMMED"))
  end)

  it("refuses observations while jammed and interrupts one in progress", function()
    local state = came(def)
    local X = H.point(def, "D03").markM
    local near = { X[1] + 30, X[2], X[3] }
    M.update(state, def, { dt = 0.1, X = X, kaue = near })
    local r = M.command(state, def, H.cmd(state, "OBSERVE"), { X = X })
    assert.is_false(r.ok)
    assert.are.equal("JAMMED", r.reason)
    assert.are.equal("story.divide.unfinished", (HUD.commandMessage(def, r)))
    -- Out of reach, the occupation starts; his coming interrupts it.
    local away = { X[1] + 200, X[2], X[3] }
    M.update(state, def, { dt = 0.1, X = X, kaue = away })
    assert.is_true(M.command(state, def, H.cmd(state, "OBSERVE"), { X = X }).ok)
    local events = M.update(state, def, { dt = 0.1, X = X, kaue = near })
    local e = H.hasEvent(events, "DWELL_INTERRUPTED")
    assert.is_truthy(e)
    assert.are.equal("JAMMED", e.cause)
    assert.is_nil(state.dwell)
    assert.is_nil(state.observations.D03)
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

  it("restores KAUE before the break: at his way in, the shield whole (DV08)", function()
    local state = came(def)
    hit(state, def, "facao", 2)
    local events = M.update(state, def, { dt = 0.1, X = def.base.markM, incapacitated = true })
    local e = H.hasEvent(events, "KAUE_RESET")
    assert.is_truthy(e)
    assert.are.same(def.duel.entryM, e.atM)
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

  it("walks his way up the valley track, then closes to his hold", function()
    local ks = Du.newKaue(def)
    local P = { -40, 0, 0 }
    local cmd = Du.step(def, "medium", ks, sense(def.duel.entryM, P), 0.1)
    assert.are.same(def.duel.approachM[2], cmd.goal)
    assert.are.equal(def.duel.walkMps, cmd.speed)
    -- At the track's end, he closes on the Surveyor and stops holdM off.
    local last = def.duel.approachM[#def.duel.approachM]
    ks.node = #def.duel.approachM
    cmd = Du.step(def, "medium", ks, sense(last, P), 0.1)
    assert.are.equal("close", ks.phase)
    H.near(S.distH(cmd.goal, P), def.duel.holdM, 1e-9, "hold")
    local hold = Du.holdPoint(def, P, last)
    cmd = Du.step(def, "medium", ks, sense(hold, P), 0.1)
    assert.is_nil(cmd.goal)
    assert.is_nil(cmd.windup)
  end)

  it("joins his way up where he stands, never turning back to a node behind him", function()
    local a = def.duel.approachM
    -- A third of the way from the second node to the third, a little off the track.
    local X = { a[2][1] + (a[3][1] - a[2][1]) / 3, a[2][2] + (a[3][2] - a[2][2]) / 3 + 2, a[2][3] }
    local ks = Du.newKaue(def)
    local cmd = Du.step(def, "medium", ks, sense(X, nil), 0.1)
    assert.are.same(a[3], cmd.goal)
    assert.are.equal(3, ks.node)
    -- Short of a node, and no nearer the next than it is: that node first.
    assert.is_false(Du.pastNode(def, 2, { a[2][1] + 5, a[2][2], a[2][3] }))
    assert.is_true(Du.pastNode(def, 2, { a[2][1] + 0.5, a[2][2], a[2][3] }))
    -- The last node has no next: only arriving passes it.
    assert.is_false(Du.pastNode(def, #a, { a[#a][1] - 3, a[#a][2], a[#a][3] }))
  end)

  it("closes as soon as the Surveyor is within the speaking radius", function()
    local ks = Du.newKaue(def)
    local X = def.duel.entryM
    local P = { X[1] - def.duel.speakRadiusM + 1, X[2], X[3] }
    local cmd = Du.step(def, "medium", ks, sense(X, P), 0.1)
    assert.are.equal("close", ks.phase)
    H.near(S.distH(cmd.goal, P), def.duel.holdM, 1e-9, "hold")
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
