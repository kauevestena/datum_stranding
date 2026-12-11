-- N02 · Repeatability: the same input trace twice, with fixed mission content,
-- gives the same ledger, quality, progress transitions, armed traps and
-- report. The trace holds the difficulty timeline and an incapacitation, so
-- the attempt epoch changes and the Survival traps are drawn again. Numbers
-- are compared to 0.001 m / 0.01 mm (helpers), everything else exactly.
local M = require("domain.mission")
local U = require("domain.util")
local H = require("tests.helpers")

local def = H.def()
local B = def.base.markM
local HZ = 30

-- The trace, as data: each step is a command, a run of updates with a fixed
-- input, a difficulty change or an observation (a command and its dwell).
local function trace()
  local steps = {
    { cmd = "INSTALL", X = B },
    { run = def.base.setupSeconds, X = B },
    { difficulty = "survival" },
    { run = 1, X = B, seenTraps = {} },
    { observe = "P01" },
    { observe = "P02" },
    { run = 1 / HZ, X = H.point(def, "P02").markM, incapacitated = true },
    { run = 1, X = B, seenTraps = {} },
    { difficulty = "hard" },
    -- The obstructed patch beside P04: rejected (specs/fixtures/relay-01.json).
    { cmd = "OBSERVE", X = { 120.5, 90, 8 } },
  }
  for _, id in ipairs({ "P01", "P02", "P03", "P04", "P05" }) do steps[#steps + 1] = { observe = id } end
  steps[#steps + 1] = { difficulty = "medium" }
  steps[#steps + 1] = { run = 2, X = B }
  steps[#steps + 1] = { cmd = "SUBMIT", X = B }
  return steps
end

-- What a step changed: its events and the mission's progress after it.
local function snapshot(state, events, result)
  return {
    events = U.deepcopy(events),
    result = result and { ok = result.ok, reason = result.reason } or nil,
    phase = state.phase, epoch = state.epoch, retries = state.retries,
    base = U.deepcopy(state.base),
    difficulty = state.difficulty,
    difficultyTimeline = U.deepcopy(state.difficultyTimeline),
    observations = U.deepcopy(state.observations),
    observationCount = state.observationCount,
    armedTraps = U.deepcopy(state.armedTraps),
    waiting = U.deepcopy(state.traps.waiting or {}),
    spotted = U.deepcopy(state.traps.spotted),
    trapStats = U.deepcopy(state.trapStats),
  }
end

-- Plays the trace on a new mission; returns the record of every step and the report.
local function play()
  local state = M.new(def, { difficulty = "easy" })
  local record = {}
  for _, s in ipairs(trace()) do
    local events, result = {}, nil
    if s.cmd then
      result = M.command(state, def, H.cmd(state, s.cmd), { X = s.X })
      events = result.events or {}
    elseif s.run then
      events = H.run(state, def, s.run, HZ, { X = s.X, seenTraps = s.seenTraps, incapacitated = s.incapacitated })
    elseif s.difficulty then
      local ok, change = M.setDifficulty(state, def, s.difficulty)
      result = { ok = ok, reason = type(change) == "string" and change or nil }
    elseif s.observe then
      result = H.observe(state, def, s.observe, HZ)
      events = result.events or {}
      local X = H.point(def, s.observe).markM
      for _, e in ipairs(H.run(state, def, 0, HZ, { X = X })) do events[#events + 1] = e end
    end
    record[#record + 1] = snapshot(state, events, result)
  end
  return record, state.report
end

-- Deep equality with numbers to a tolerance: metres and millimetres alike
-- are held to the finer of the two (0.001).
local function same(a, b, path)
  path = path or "root"
  if type(a) == "number" and type(b) == "number" then
    if math.abs(a - b) <= math.min(H.M_TOL, H.MM_TOL) then return true end
    return false, ("%s: %.9f vs %.9f"):format(path, a, b)
  end
  if type(a) ~= type(b) then return false, path .. ": type " .. type(a) .. " vs " .. type(b) end
  if type(a) ~= "table" then
    if a == b then return true end
    return false, path .. ": " .. tostring(a) .. " vs " .. tostring(b)
  end
  for k, v in pairs(a) do
    local ok, why = same(v, b[k], path .. "." .. tostring(k))
    if not ok then return false, why end
  end
  for k in pairs(b) do
    if a[k] == nil then return false, path .. "." .. tostring(k) .. ": missing in the first run" end
  end
  return true
end

describe("repeatability (N02)", function()
  local first, firstReport = play()
  local second, secondReport = play()

  it("exercises the difficulty timeline, a new epoch and both trap draws", function()
    local survival, restored = nil, nil
    for i, r in ipairs(first) do
      if r.difficulty == "survival" and #r.armedTraps > 0 and not survival then survival = i end
      if r.epoch == 1 and not restored then restored = i end
    end
    assert.is_truthy(survival, "no Survival trap draw in the trace")
    assert.is_truthy(restored, "no incapacitation in the trace")
    assert.is_truthy(H.hasEvent(first[restored].events, "CHECKPOINT_RESTORED"), "no checkpoint restore")
    assert.are.equal(def.encounter.difficulties.survival.traps, #first[restored].armedTraps)
    -- Step 10, the obstructed patch: refused for its quality, and kept in the history.
    assert.are.same({ ok = false, reason = "LOW_QUALITY" }, first[10].result)
    assert.are.equal("PATCH_OBSTRUCTION", firstReport.consequences[1])
    assert.are.equal("REPORT", first[#first].phase)
    assert.is_truthy(firstReport, "the trace did not reach the report")
    assert.is_true(firstReport.difficultySeconds.survival > 0)
    assert.is_true(firstReport.difficultySeconds.hard > 0)
    assert.are.equal(1, firstReport.incapacitations)
  end)

  it("gives the same steps: events, ledger, progress and armed traps", function()
    assert.are.equal(#first, #second)
    for i = 1, #first do
      local ok, why = same(first[i], second[i], "step " .. i)
      assert.is_true(ok, why)
    end
  end)

  it("gives the same report", function()
    local ok, why = same(firstReport, secondReport, "report")
    assert.is_true(ok, why)
  end)

  it("would notice a drift past the tolerance, or another trap draw", function()
    local drifted = U.deepcopy(firstReport)
    drifted.longestBaselineM = drifted.longestBaselineM + 0.002
    assert.is_false((same(firstReport, drifted)))
    local within = U.deepcopy(firstReport)
    within.longestBaselineM = within.longestBaselineM + 0.0005
    assert.is_true((same(firstReport, within)))
    local redrawn = U.deepcopy(first[#first])
    redrawn.armedTraps = { "T99" }
    assert.is_false((same(first[#first], redrawn)))
  end)
end)
