-- The open job (C7.7, specs/sawmill.md): the side mission's definition, the
-- uncle's things on his mark (domain/lastjob.lua), and what the first reading
-- wakes. The unnoticed way through it is in tests/hard_routes_spec.lua.
local json = require("dkjson")
local C = require("domain.creature")
local D = require("domain.debrief")
local H = require("tests.helpers")
local Hide = require("domain.hide")
local Hud = require("domain.hud")
local M = require("domain.mission")
local P = require("domain.perils")
local S = require("domain.survey")
local U = require("domain.util")
local V = require("domain.validate")

local LEVELS = { "easy", "medium", "hard", "survival" }

describe("the open job's definition", function()
  local def
  before_each(function() def = U.deepcopy(require("domain.fixtures.sawmill_11")) end)

  it("is the JSON source exactly, and valid", function()
    local f = assert(io.open("specs/fixtures/sawmill-11.json", "rb"))
    local decoded = json.decode(f:read("*a"))
    f:close()
    local same, why = H.deepEqual(decoded, require("domain.fixtures.sawmill_11"))
    assert.is_true(same, why)
    local ok, errs = V.validate(def)
    assert.is_true(ok, errs and table.concat(errs, "\n"))
  end)

  it("grades its golden cases from the gate's mark B111", function()
    for i, c in ipairs(def.goldenCases) do
      local label = c.label or ("goldenCases[" .. i .. "]")
      local base = { id = def.base.id, markM = def.base.markM, rangeM = def.base.rangeM, active = c.active }
      local r = S.grade({ base }, c.offsetM, c.coverClass, def.quality)
      assert.are.equal(c.expected, r.status, label)
      if c.expectedMm then
        H.near(r.d, c.expectedBaselineM, H.M_TOL, label .. " baseline")
        H.near(r.H, c.expectedMm[1], H.MM_TOL, label .. " H")
        H.near(r.V, c.expectedMm[2], H.MM_TOL, label .. " V")
      end
    end
    for _, c in ipairs(def.reductionCases) do
      local g = S.reduce(c.markM, c.registeredM, def.base.markM, c.antennaHeightM)
      for k = 1, 3 do H.near(g[k], c.expectedGroundM[k], H.M_TOL, c.label) end
    end
  end)

  it("has only V03 under the last standing rows", function()
    for _, p in ipairs(def.points) do assert.are.equal(p.id == "V03" and 1 or 0, S.coverAt(def, p.markM, p.id), p.id) end
    assert.are.equal(0, S.coverAt(def, def.base.markM))
  end)

  it("fields the one creature on every level, and no snares", function()
    for _, level in ipairs(LEVELS) do
      assert.are.same({ "N111" }, P.population(def, level))
      assert.are.equal("rhinoceros-bug", P.species(def, "N111"))
      assert.are.equal(0, def.encounter.difficulties[level].traps)
    end
    assert.are.same({}, P.populationChange(def, "easy", "survival").add)
    assert.are.equal(0, #def.layout.trapSites)
  end)

  it("offers six hiding places clear of its round, three of them log stacks", function()
    local logs, nodes = 0, def.layout.patrols[1].nodesM
    assert.are.equal(6, #def.layout.hides)
    for _, z in ipairs(def.layout.hides) do
      if z.model == "logs" then logs = logs + 1 end
      for j, n in ipairs(nodes) do
        assert.is_true(S.distToSegment(z.positionM, n, nodes[j % #nodes + 1]) >= Hide.CLEAR_M, z.id .. " leg " .. j)
      end
    end
    assert.are.equal(3, logs)
    -- And from every mark there is one within 25 m.
    for _, p in ipairs(def.points) do
      local best = math.huge
      for _, z in ipairs(def.layout.hides) do best = math.min(best, S.distH(z.positionM, p.markM)) end
      assert.is_true(best <= 25, p.id .. " " .. best)
    end
  end)

  it("refuses a last job without its mark, its pouch, its bullets or its sleeper", function()
    local function refused(change, what)
      local d = U.deepcopy(def)
      change(d)
      local ok, errs = V.validate(d)
      assert.is_false(ok, what)
      assert.is_truthy(table.concat(errs, "\n"):find(what, 1, true), what .. " not in\n" .. table.concat(errs, "\n"))
    end
    refused(function(d) d.lastjob.pointId = "V09" end, "lastjob.pointId")
    refused(function(d) d.lastjob.pouchM = { 0, 0, 0 } end, "lastjob.pouchM")
    refused(function(d) d.lastjob.rounds = 0 end, "lastjob.rounds")
    refused(function(d) d.lastjob.edgeRounds = 1.5 end, "lastjob.edgeRounds")
    refused(function(d) d.lastjob.kind = nil end, "lastjob.kind")
    refused(function(d) d.lastjob.loreId = "" end, "lastjob.loreId")
    refused(function(d) d.lastjob.seenRadiusM = -1 end, "lastjob.seenRadiusM")
    refused(function(d) d.layout.patrols[1].asleepM = nil end, "no patrol with asleepM")
    refused(function(d) d.lastjob = nil end, "nothing wakes it")
    refused(function(d) d.layout.patrols[1].asleepM = { 5, 5, 0 } end, "inside the bright ring")
  end)
end)

describe("the uncle's things on V01", function()
  local def, state
  before_each(function()
    def = U.deepcopy(require("domain.fixtures.sawmill_11"))
    state = H.surveying(def)
  end)

  local function measure(id)
    local X = H.point(def, id).markM
    local r = M.command(state, def, H.cmd(state, "OBSERVE"), { X = X })
    assert(r.ok, r.reason)
    return H.run(state, def, 6, 30, { X = X })
  end
  local function count(events, kind)
    local n = 0
    for _, e in ipairs(events) do if e.type == kind then n = n + 1 end end
    return n
  end

  it("are seen from eight metres, once", function()
    local at = H.point(def, "V01").markM
    assert.are.equal(0, count(H.run(state, def, 1, 10, { X = { at[1] + 8.5, at[2], at[3] } }), "TRIPOD_SEEN"))
    local events = H.run(state, def, 2, 10, { X = { at[1] + 7.5, at[2], at[3] } })
    assert.are.equal(1, count(events, "TRIPOD_SEEN"))
    assert.are.same({ "story.sawmill.hud.tripod", {} }, { Hud.eventMessage(H.hasEvent(events, "TRIPOD_SEEN")) })
    H.run(state, def, 1, 10, { X = { 0, 0, 0 } })
    assert.are.equal(0, count(H.run(state, def, 1, 10, { X = at }), "TRIPOD_SEEN"))
  end)

  it("go in the pack with its reading, and the pouch's two bullets with them, once", function()
    assert.are.equal(4, state.player.ammo)
    local events = measure("V01")
    local e = H.hasEvent(events, "KEEPSAKE_TAKEN")
    assert.are.same({ 2, 6 }, { e.found, e.rounds })
    assert.are.equal(6, state.player.ammo)
    assert.is_true(state.lastjob.taken)
    assert.are.equal("story.sawmill.hud.taken", (Hud.eventMessage(e)))
    assert.are.equal("story.sawmill.hud.kept", (Hud.eventMessage(H.hasEvent(events, "KEEPSAKE_KEPT"))), "and the line after it")
    assert.are.equal(0, count(measure("V02"), "KEEPSAKE_TAKEN"))
    assert.are.equal(6, state.player.ammo)
  end)

  it("are on the mark again after a restore, and the line about them is not said twice", function()
    measure("V01")
    local events = M.restoreCheckpoint(state, def)
    assert.is_false(state.lastjob.taken)
    assert.are.equal(4, H.hasEvent(events, "CHECKPOINT_RESTORED").ammo)
    assert.are.equal(4, state.player.ammo)
    events = measure("V01")
    assert.are.equal(6, state.player.ammo)
    assert.is_nil(Hud.eventMessage(H.hasEvent(events, "KEEPSAKE_TAKEN")))
    assert.is_nil(Hud.eventMessage(H.hasEvent(events, "KEEPSAKE_KEPT")))
    assert.are.equal(0, count(events, "TRIPOD_SEEN"))
  end)

  it("are kept by a save", function()
    measure("V01")
    local loaded = M.load(def, M.save(state))
    assert.is_true(loaded.lastjob.taken)
    assert.are.equal(6, loaded.player.ammo)
  end)

  it("are not in the way of the other marks: the first reading of any wakes it, once", function()
    for _, first in ipairs({ "V01", "V02", "V03", "V04" }) do
      state = H.surveying(def)
      local events = measure(first)
      local e = H.hasEvent(events, "SLEEPER_CALLED")
      assert.are.equal(1, count(events, "SLEEPER_CALLED"), first)
      assert.are.same(H.point(def, first).markM, e.at)
      assert.are.equal("story.sawmill.hud.comes", (Hud.eventMessage(e)))
      assert.are.equal(0, count(measure(first == "V02" and "V03" or "V02"), "SLEEPER_CALLED"))
      -- From there it comes to the mark by its road.
      local bed = C.sleeps(def, "N111")
      local way = C.wayRound(def, "N111", bed, e.at)
      assert.are.same(def.layout.patrols[1].nodesM[8], way[1])
      assert.is_true(S.distH(way[#way], e.at) <= 40, first)
    end
  end)

  it("make the report the job's own", function()
    for _, p in ipairs(def.points) do assert(H.observe(state, def, p.id).ok) end
    local r = M.command(state, def, H.cmd(state, "SUBMIT"), { X = def.base.markM })
    assert.is_true(r.ok)
    assert.are.same({ kind = "sawmill", edgeRounds = 2, loreId = "LINE_CLOSED" }, r.report.lastjob)
    H.near(r.report.fenceLine.lengthM, def.boundaryLine.expectedLengthM, H.M_TOL, "fence")
    local view = D.view(r.report, def, "fem", { reportTitleKey = "t", closingKey = "c", storyKey = "s", keepsakeKey = "k" })
    local n = #view.right
    assert.are.same({ "c", "s", "k" }, { view.right[n - 2].key, view.right[n - 1].key, view.right[n].key })
    assert.are.equal(2, view.right[n].args.n)
    for _, row in ipairs(view.left) do assert.are_not.equal("report.traps", row.key) end
  end)

  it("puts the extra bullets of a closed job in the pack a mission starts with", function()
    local other = U.deepcopy(require("domain.fixtures.boundary_08"))
    local s = M.new(other, { extraRounds = 2 })
    assert.are.same({ 6, 6 }, { s.player.ammo, s.checkpoint.ammo })
    assert.is_nil(s.lastjob)
  end)
end)
