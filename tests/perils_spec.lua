local P = require("domain.perils")
local S = require("domain.survey")
local M = require("domain.mission")
local H = require("tests.helpers")

describe("perils", function()
  local def
  before_each(function() def = H.def() end)

  describe("trapSelectionCases", function()
    it("gives each epoch its listed set, reproducibly", function()
      for _, c in ipairs(def.trapSelectionCases) do
        assert.are.same(c.expected, P.selectTraps(def, c.epoch, 4), "epoch " .. c.epoch)
        assert.are.same(c.expected, P.selectTraps(def, c.epoch, 4), "repeat epoch " .. c.epoch)
      end
    end)

    it("selects distinct sites", function()
      for epoch = 0, 50 do
        local seen = {}
        for _, id in ipairs(P.selectTraps(def, epoch, 4)) do
          assert.is_nil(seen[id], "duplicate " .. id .. " at epoch " .. epoch)
          seen[id] = true
        end
      end
    end)
  end)

  describe("view cone", function()
    it("takes yaw 0 as north and pi/2 as east, within the half angle", function()
      local eye, half = { 10, 10, 0 }, math.rad(40)
      assert.is_true(P.inViewCone(eye, 0, half, { 10, 30, 0 }))
      assert.is_false(P.inViewCone(eye, 0, half, { 10, -5, 0 }))
      assert.is_true(P.inViewCone(eye, math.pi / 2, half, { 30, 12, 0 }))
      assert.is_false(P.inViewCone(eye, math.pi / 2, half, { 10, 30, 0 }))
      -- The edge: 39 deg in, 41 deg out.
      local function at(deg) return { 10 + 20 * math.sin(math.rad(deg)), 10 + 20 * math.cos(math.rad(deg)), 0 } end
      assert.is_true(P.inViewCone(eye, 0, half, at(39)))
      assert.is_true(P.inViewCone(eye, 0, half, at(-39)))
      assert.is_false(P.inViewCone(eye, 0, half, at(41)))
    end)

    it("always holds a point within the near distance", function()
      assert.is_true(P.inViewCone({ 0, 0, 0 }, 0, math.rad(30), { 0, -2, 0 }, 3))
      assert.is_false(P.inViewCone({ 0, 0, 0 }, 0, math.rad(30), { 0, -4, 0 }, 3))
    end)
  end)

  describe("trap trigger", function()
    it("fires within the horizontal trigger radius only for armed traps", function()
      assert.are.equal("T01", P.trapTriggered(def, { 49, 68, 5 }, { "T01" }))
      assert.is_nil(P.trapTriggered(def, { 49.001, 68, 0 }, { "T01" }))
      assert.is_nil(P.trapTriggered(def, { 48, 68, 0 }, { "T02" }))
    end)
  end)

  describe("hunch", function()
    local HZ = 120
    local centre

    -- Walk along +east toward (speed > 0) or away from (speed < 0) T01,
    -- starting at edge distance s0. Returns the s values at which it fired.
    local function approach(speed, s0, lit, stopS)
      lit = lit or {}
      local r = def.encounter.trap.triggerRadiusM
      local x = centre[1] - r - s0
      local fires = {}
      for _ = 1, 20 * HZ do
        local X = { x, centre[2], 0 }
        local fired = P.hunchUpdate(def, lit, X, { speed, 0 }, { "T01" })
        if #fired > 0 then fires[#fires + 1] = centre[1] - r - x end
        if stopS and (centre[1] - r - x) <= stopS then break end
        x = x + speed / HZ
        if centre[1] - x <= r then break end
      end
      return fires, lit
    end

    before_each(function() centre = def.layout.trapSites[1].centerM end)

    it("warns 1 s ahead at walking and running speed", function()
      for _, v in ipairs({ def.encounter.player.walkMps, def.encounter.player.runMps }) do
        local fires = approach(v, 12)
        assert.are.equal(1, #fires, "speed " .. v)
        local expected = math.max(def.encounter.hunch.minWarnDistanceM, v * def.encounter.hunch.warnSecondsAhead)
        assert.is_true(fires[1] <= expected + 1e-9 and fires[1] > expected - v / HZ - 1e-9,
          string.format("speed %.1f fired at %.4f, expected about %.4f", v, fires[1], expected))
      end
    end)

    it("warns at 1.5 m at a standstill", function()
      local r = def.encounter.trap.triggerRadiusM
      local lit = {}
      local firedAt = nil
      for i = 0, 300 do
        local s = 3 - i * 0.01
        local fired = P.hunchUpdate(def, lit, { centre[1] - r - s, centre[2], 0 }, { 0, 0 }, { "T01" })
        if #fired > 0 and not firedAt then firedAt = s end
      end
      H.near(firedAt, 1.5, 0.01 + 1e-9, "standstill warning distance")
    end)

    it("does not warn while moving away", function()
      local fires = approach(-def.encounter.player.runMps, 1.6)
      assert.are.equal(0, #fires)
    end)

    it("re-arms only beyond 3.0 m and then warns exactly once more", function()
      local walk = def.encounter.player.walkMps
      local r = def.encounter.trap.triggerRadiusM
      local function at(lit, s, v)
        return #P.hunchUpdate(def, lit, { centre[1] - r - s, centre[2], 0 }, { v, 0 }, { "T01" })
      end
      local fires, lit = approach(walk, 6, nil, 1.2)
      assert.are.equal(1, #fires)
      -- Retreat to 2.9 m and come back: still lit, no new warning.
      assert.are.equal(0, at(lit, 2.9, -walk))
      assert.is_true(lit.T01)
      assert.are.equal(0, #approach(walk, 2.9, lit, 1.2))
      -- Retreat beyond 3.0 m: re-armed, exactly one more warning on return.
      assert.are.equal(0, at(lit, 3.1, -walk))
      assert.is_nil(lit.T01)
      assert.are.equal(1, #approach(walk, 3.1, lit, 0.5))
    end)

    it("stays lit through a running approach that fires beyond 3.0 m", function()
      local fires, lit = approach(def.encounter.player.runMps, 12, nil, 0.2)
      assert.are.equal(1, #fires)
      assert.is_true(lit.T01)
    end)

    it("shows the closest lit trap", function()
      local lit = { T01 = true, T04 = true }
      local _, shown = P.hunchUpdate(def, lit, { 75, 82, 2 }, { 0, 0 }, { "T01", "T04" })
      assert.are.equal("T04", shown)
    end)
  end)

  describe("difficulty", function()
    -- Level changes at known active times, with a 5 s pause mid-run.
    local SCHEDULE = { { at = 10, level = "hard" }, { at = 25, level = "easy" }, { at = 40, level = "survival" } }
    local function replay(hz)
      local state = M.new(def, { difficulty = "medium" })
      local X = def.spawnM
      local step, total = 0, 60 * hz
      local nextChange = 1
      while step < total do
        if step == 30 * hz then
          for _ = 1, 5 * hz do M.update(state, def, { dt = 1 / hz, paused = true, X = X }) end
        end
        local change = SCHEDULE[nextChange]
        if change and step == change.at * hz then
          assert.is_true((M.setDifficulty(state, def, change.level)))
          nextChange = nextChange + 1
        end
        M.update(state, def, { dt = 1 / hz, X = X })
        step = step + 1
      end
      return state.difficultyTimeline
    end

    it("records identical per-level seconds at 30 Hz and 120 Hz with a pause", function()
      local a, b = replay(30), replay(120)
      local expected = { medium = 10, hard = 15, easy = 15, survival = 20 }
      for level, seconds in pairs(expected) do
        H.near(a[level], seconds, 1e-6, "30 Hz " .. level)
        H.near(b[level], seconds, 1e-6, "120 Hz " .. level)
      end
      assert.are.equal("easy", P.lowestLevel(a, "survival"))
    end)

    it("matches the patrol population to each level's creature count", function()
      for _, level in ipairs(P.LEVELS) do
        assert.are.equal(def.encounter.difficulties[level].creatures, #P.population(def, level), level)
      end
      assert.are.same({ remove = {}, add = { "C3", "C4", "C4b" } }, P.populationChange(def, "medium", "hard"))
      assert.are.same({ remove = { "C4b", "C4", "C3" }, add = {} }, P.populationChange(def, "survival", "medium"))
      assert.are.same({ remove = { "C4b", "C4", "C3", "C2b", "C2", "C1c", "C1b", "C1" }, add = {} }, P.populationChange(def, "hard", "easy"))
    end)

    it("spawns an added creature at the first node far enough and out of sight", function()
      local nodes = def.layout.spawnNodesM
      local minD = def.encounter.creatureCommon.spawnMinDistanceM
      assert.are.equal(1, P.spawnNode(def, def.clearing.centerM, {}))
      assert.are.equal(2, P.spawnNode(def, def.clearing.centerM, { true }))
      -- Standing on node 1: too near, so node 2.
      assert.are.equal(2, P.spawnNode(def, nodes[1], nil))
      -- Two added together take different nodes.
      assert.are.equal(3, P.spawnNode(def, def.clearing.centerM, { true }, { [2] = true }))
      -- Every node seen or too near: none, retry later.
      assert.is_nil(P.spawnNode(def, def.clearing.centerM, { true, true, true, true }))
      for i, n in ipairs(nodes) do
        local j = P.spawnNode(def, n, {})
        assert.is_true(j ~= i and S.distH(n, nodes[j]) >= minD)
      end
    end)

    it("spawns an added creature at the eligible node nearest its patrol", function()
      local function nodesOf(id)
        for _, p in ipairs(def.layout.patrols) do if p.id == id then return p.nodesM end end
      end
      local X = def.clearing.centerM
      -- C4 patrols the far east (180-210 m): node 4 (215, 175), not node 1.
      assert.are.equal(4, P.spawnNode(def, X, {}, nil, nodesOf("C4")))
      -- Seen there, the next nearest: node 2 (175, 95).
      assert.are.equal(2, P.spawnNode(def, X, { [4] = true }, nil, nodesOf("C4")))
      -- C3 patrols the west: node 3 (20, 120), 22 m from its node at (40, 110).
      assert.are.equal(3, P.spawnNode(def, X, {}, nil, nodesOf("C3")))
      -- Taken or too near still rule a node out.
      assert.are.equal(1, P.spawnNode(def, X, {}, { [3] = true }, nodesOf("C3")))
      assert.is_nil(P.spawnNode(def, X, { true, true, true, true }, nil, nodesOf("C3")))
    end)

    it("arms traps only on Survival", function()
      local state = M.new(def, { difficulty = "hard" })
      assert.are.same({}, state.armedTraps)
      M.setDifficulty(state, def, "survival")
      assert.are.same(def.trapSelectionCases[1].expected, state.armedTraps)
      M.setDifficulty(state, def, "medium")
      assert.are.same({}, state.armedTraps)
      assert.is_false((M.setDifficulty(state, def, "nightmare")))
    end)
  end)

  describe("sunlight", function()
    -- Walk a creature straight toward the refuge centre from 40 m in 1 cm
    -- steps; return the closest horizontal distance it may stand at.
    local function closest(level)
      local last = nil
      for i = 4000, 0, -1 do
        local d = i / 100
        if not P.creatureMayEnter(def, level, { d, 0, 0 }) then break end
        last = d
      end
      return last
    end

    it("orders the scale 0-5 < 6 < 6K < 7", function()
      assert.is_true(P.sunRank(def, "5") < P.sunRank(def, "6"))
      assert.is_true(P.sunRank(def, "6") < P.sunRank(def, "6K"))
      assert.is_true(P.sunRank(def, "6K") < P.sunRank(def, "7"))
    end)

    it("stops Medium ants at the bright ring and Hard ants at the refuge edge", function()
      H.near(closest("medium"), 22.01, 1e-9, "medium")
      H.near(closest("hard"), 18.01, 1e-9, "hard")
      H.near(closest("survival"), 18.01, 1e-9, "survival")
      assert.is_nil(closest("easy"))
    end)

    it("reads the levels of the refuge, ring and valley", function()
      assert.are.equal("7", P.sunLevelAt(def, { 18, 0, 0 }))
      assert.are.equal("6", P.sunLevelAt(def, { 22, 0, 0 }))
      assert.are.equal("5", P.sunLevelAt(def, { 22.001, 0, 0 }))
    end)
  end)
end)
