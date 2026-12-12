-- N06 · Save integrity, as one matrix: the same run with a save and a load at
-- each of N06's moments (in the refuge before activation, at 29 s of setup,
-- after activation, with a partial ledger, after delivery) ends as the run
-- without them: the same points once each, the same rounds, one report.
-- The cases one at a time are in mission_spec.lua (saves) and traps_spec.lua.
local M = require("domain.mission")
local U = require("domain.util")
local H = require("tests.helpers")

local def = H.def()
local B = def.base.markM
local HZ = 30
local ORDER = { "P01", "P02", "P03", "P04", "P05" }

-- The run, with a { save = name } step at each moment; withSaves false drops them.
local function steps()
  local s = {
    { save = "refuge, before activation" },
    { cmd = "INSTALL", X = B },
    { run = 29, X = B },
    { save = "29 s of setup" },
    { run = 1, X = B },
    { save = "after activation" },
    { difficulty = "survival" },
    { run = 1, X = B, seenTraps = {} },
    { save = "Survival, traps set" },
  }
  for i, id in ipairs(ORDER) do
    s[#s + 1] = { observe = id }
    s[#s + 1] = { run = 1, X = B }
    if i == 2 then s[#s + 1] = { save = "partial ledger (P01, P02)" } end
  end
  s[#s + 1] = { cmd = "SUBMIT", X = B }
  s[#s + 1] = { save = "after delivery" }
  s[#s + 1] = { run = 1, X = B }
  s[#s + 1] = { cmd = "SUBMIT", X = B }
  return s
end

local function play(withSaves)
  local state = M.new(def, { difficulty = "easy" })
  local loads, reports = {}, 0
  for _, s in ipairs(steps()) do
    if s.save then
      if withSaves then
        assert(M.canSave(def, B), s.save .. ": the save point is not in the refuge")
        local data = M.save(state)
        local before = U.deepcopy(state)
        local loaded, events = M.load(def, data)
        assert(loaded, s.save .. ": " .. tostring(events))
        loads[#loads + 1] = { name = s.save, before = before, after = U.deepcopy(loaded), events = events }
        state = loaded
      end
    elseif s.cmd then
      local r = M.command(state, def, H.cmd(state, s.cmd), { X = s.X })
      if r.report then reports = reports + 1 end
    elseif s.run then
      H.run(state, def, s.run, HZ, { X = s.X, seenTraps = s.seenTraps })
    elseif s.difficulty then
      M.setDifficulty(state, def, s.difficulty)
    elseif s.observe then
      H.observe(state, def, s.observe, HZ)
    end
  end
  return state, loads, reports
end

-- The parts of the mission a load must keep: everything but the epoch, which
-- a load increases, and the commands already seen. A save from before any
-- Survival has no waiting set; the load gives it an empty one.
local function kept(state)
  local c = U.deepcopy(state)
  c.epoch, c.seenCommands = nil, nil
  c.traps.waiting = c.traps.waiting or {}
  return c
end

describe("save integrity (N06)", function()
  local plain, _, plainReports = play(false)
  local saved, loads, savedReports = play(true)

  it("saves and loads at each moment, inside the refuge", function()
    local names = {}
    for _, l in ipairs(loads) do names[#names + 1] = l.name end
    assert.are.same({ "refuge, before activation", "29 s of setup", "after activation", "Survival, traps set",
      "partial ledger (P01, P02)", "after delivery" }, names)
  end)

  it("keeps the mission through each load, the epoch moving on", function()
    for _, l in ipairs(loads) do
      local ok, why = H.deepEqual(kept(l.before), kept(l.after), l.name)
      assert.is_true(ok, why)
      assert.are.equal(l.before.epoch + 1, l.after.epoch, l.name)
      assert.are.same({}, l.events, l.name)
    end
    -- At 29 s the setup is still counting, and resumes from there.
    H.near(loads[2].after.base.setupElapsed, 29, 1e-9, "setup after the load")
    assert.are.equal("INITIALIZING", loads[2].after.base.state)
  end)

  it("ends as the run without saves: each point once, the rounds, the traps, one report", function()
    assert.are.equal(1, plainReports)
    assert.are.equal(1, savedReports)
    assert.are.equal(#ORDER, saved.observationCount)
    local ids = {}
    for _, o in ipairs(saved.observations) do
      assert.is_nil(ids[o.pointId], "point " .. o.pointId .. " twice")
      ids[o.pointId] = true
    end
    assert.are.equal(plain.player.ammo, saved.player.ammo)
    -- A load starts a new attempt epoch, and the draw on entering Survival
    -- follows the epoch (specs/difficulty.md): the set may differ from the
    -- run without saves, but each load restores it exactly (above), with no
    -- trap twice and none missing.
    assert.are.equal(#plain.armedTraps, #saved.armedTraps)
    local seen = {}
    for _, id in ipairs(saved.armedTraps) do
      assert.is_nil(seen[id], "trap " .. id .. " twice")
      seen[id] = true
    end
    assert.are.same(plain.trapStats, saved.trapStats)
    local ok, why = H.deepEqual(plain.report, saved.report)
    assert.is_true(ok, why)
  end)
end)
