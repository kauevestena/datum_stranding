-- Mission 1, the measurement tutorial (specs/measurement-tutorial.md).
local json = require("dkjson")
local S = require("domain.survey")
local P = require("domain.perils")
local M = require("domain.mission")
local T = require("domain.teaching")
local V = require("domain.validate")
local D = require("domain.debrief")
local J = require("domain.journal")
local C = require("domain.campaign")
local U = require("domain.util")
local L = dofile("tools/check_l10n.lua")
local H = require("tests.helpers")

local function tutorial() return U.deepcopy(require("domain.fixtures.tutorial_01")) end

local function strings(lang)
  local f = assert(io.open("content/l10n/DS/" .. lang .. ".yaml", "rb"))
  local entries = L.parse(f:read("*a"), lang)
  f:close()
  return entries
end

local function base(def, active)
  return { id = def.base.id, markM = def.base.markM, registeredM = def.base.registeredM,
           rangeM = def.base.rangeM, active = active }
end

describe("mission 1 definition", function()
  local def
  before_each(function() def = tutorial() end)

  it("generated Lua table equals the JSON source exactly", function()
    local f = assert(io.open("specs/fixtures/tutorial-01.json", "rb"))
    local decoded = json.decode(f:read("*a"))
    f:close()
    local ok, why = H.deepEqual(decoded, require("domain.fixtures.tutorial_01"))
    assert.is_true(ok, why)
  end)

  it("passes content validation", function()
    local ok, errs = V.validate(def)
    assert.is_true(ok, errs and table.concat(errs, "\n"))
  end)

  local function expectError(mutate, fragment)
    local d = tutorial()
    mutate(d)
    local ok, errs = V.validate(d)
    assert.is_false(ok)
    local joined = table.concat(errs, "\n")
    assert.is_truthy(joined:find(fragment, 1, true), "missing '" .. fragment .. "' in:\n" .. joined)
  end

  it("rejects bad shade regions and panels before play, naming the field", function()
    expectError(function(d) d.shadeRegions[1].sunLevel = "9" end, "shadeRegions[1].sunLevel")
    expectError(function(d) d.shadeRegions[1].polygonEN = { { 0, 0 }, { 1, 1 } } end, "shadeRegions[1].polygonEN")
    expectError(function(d) d.teaching.panels[2].trigger = "SUNSET" end, "teaching.panels[2].trigger")
    expectError(function(d) d.teaching.panels[5].pointId = "E09" end, "teaching.panels[5].pointId")
    expectError(function(d) d.teaching.panels[3].id = "SATELLITES" end, "teaching.panels[3].id")
    expectError(function(d) d.teaching.nearBaseM = 0 end, "teaching.nearBaseM")
    expectError(function(d) d.defaultSunLevel = "8" end, "defaultSunLevel")
  end)

  it("grades its golden cases: E01 and E02 GOOD, E03 USABLE, its obstructed stance rejected", function()
    for i, c in ipairs(def.goldenCases) do
      local label = c.label or ("goldenCases[" .. i .. "]")
      local r = S.grade({ base(def, c.active) }, c.offsetM, c.coverClass, def.quality)
      assert.are.equal(c.expected, r.status, label)
      if c.expectedMm then
        H.near(r.H, c.expectedMm[1], 0.02, label .. " H")
        H.near(r.V, c.expectedMm[2], 0.02, label .. " V")
      end
    end
    -- The baseline lesson: precision falls from E01 to E02, both still GOOD.
    local e1 = S.grade({ base(def, true) }, H.point(def, "E01").markM, 0, def.quality)
    local e2 = S.grade({ base(def, true) }, H.point(def, "E02").markM, 0, def.quality)
    assert.is_true(e2.H > e1.H + 0.36 and e2.V > e1.V + 0.6)
  end)

  it("reduces E01 through the registered value of B00", function()
    for _, c in ipairs(def.reductionCases) do
      local g = S.reduce(c.markM, c.registeredM, def.base.markM, c.antennaHeightM)
      for k = 1, 3 do H.near(g[k], c.expectedGroundM[k], H.M_TOL, c.label) end
    end
  end)
end)

describe("mission 1 perils", function()
  local def
  before_each(function() def = tutorial() end)

  it("is sunlit: refuge 7, the meadow 6, the woodlot shade 5", function()
    assert.are.equal("7", P.sunLevelAt(def, { 0, 0, 0 }))
    assert.are.equal("6", P.sunLevelAt(def, { 20, 0, 0 }))
    assert.are.equal("6", P.sunLevelAt(def, def.spawnM))
    assert.are.equal("6", P.sunLevelAt(def, H.point(def, "E02").markM))
    assert.are.equal("5", P.sunLevelAt(def, H.point(def, "E03").markM))
    assert.are.equal("5", P.sunLevelAt(def, { 150, 200, 0 }))
  end)

  it("keeps the few creatures to the shade at every level", function()
    for _, level in ipairs(P.LEVELS) do
      if def.encounter.difficulties[level].creatures > 0 then
        assert.is_false(P.creatureMayEnter(def, level, def.spawnM), level .. " meadow")
        assert.is_false(P.creatureMayEnter(def, level, H.point(def, "E01").markM), level .. " E01")
        assert.is_false(P.creatureMayEnter(def, level, H.point(def, "E02").markM), level .. " E02")
        assert.is_true(P.creatureMayEnter(def, level, H.point(def, "E03").markM), level .. " E03")
        for _, patrol in ipairs(def.layout.patrols) do
          for j, n in ipairs(patrol.nodesM) do
            assert.is_true(P.creatureMayEnter(def, level, n), level .. " " .. patrol.id .. "[" .. j .. "]")
          end
        end
      end
    end
  end)

  it("has very few creatures, all easy to outrun, and no snares (Q19)", function()
    local d = def.encounter.difficulties
    assert.are.equal(0, d.easy.creatures)
    local run = def.encounter.player.runMps
    for _, level in ipairs(P.LEVELS) do
      assert.is_true(d[level].creatures <= 2, level)
      assert.are.equal(0, d[level].traps, level)
      if d[level].creatures > 0 then
        local pace = P.stat(def, level, "mutant-ant", "pursueMps")
        assert.is_true(pace <= 3.0, level .. " pursues at most 3.0 m/s")
        assert.is_true(run - pace >= 2.0, level .. " leaves the run 2 m/s ahead")
        assert.are.equal(d[level].creatures, #P.population(def, level), level)
      end
    end
  end)
end)

describe("mission 1 teaching panels", function()
  local def
  before_each(function() def = tutorial() end)

  it("shows each panel once, at its trigger, in a whole scripted run", function()
    local state = M.new(def)
    local teach = T.new()
    local shown = {}
    local function step(X, events, rejections)
      for _, id in ipairs(T.step(teach, def, { X = X, events = events, rejections = rejections })) do
        shown[#shown + 1] = id
      end
    end
    step(def.spawnM, {})
    assert.are.same({ "SATELLITES" }, shown)
    step(def.spawnM, {})
    assert.are.same({ "SATELLITES" }, shown, "nothing new while nothing happens")

    local B = def.base.markM
    step({ B[1] + 7, B[2], 0 }, {})
    assert.are.equal(1, #shown, "7 m from the base is not yet near it")
    step({ B[1] + 5, B[2], 0 }, {})
    assert.are.equal("BASE_ROVER", shown[2])

    local r = M.command(state, def, H.cmd(state, "INSTALL"), { X = B })
    assert.is_true(r.ok, r.reason)
    step(B, r.events)
    assert.are.equal("INITIALIZATION", shown[3])
    step(B, H.run(state, def, def.base.setupSeconds, 30, { X = B }))
    assert.are.equal("SURVEY", state.phase)

    local function observe(id)
      local X = H.point(def, id).markM
      local c = M.command(state, def, H.cmd(state, "OBSERVE"), { X = X })
      assert.is_true(c.ok, id .. " " .. tostring(c.reason))
      step(X, H.run(state, def, def.rover.dwellSeconds, 30, { X = X }))
    end
    observe("E01")
    assert.are.equal("BASELINE", shown[4])
    observe("E02")
    assert.are.equal(4, #shown, "E02 shows nothing new")

    -- E03: the obstructed stance is rejected, one step aside is accepted.
    local patch = def.obstructedPatch.centerM
    local c = M.command(state, def, H.cmd(state, "OBSERVE"), { X = patch })
    step(patch, c.events or {}, { c.reason })
    assert.are.equal("CANOPY", shown[5])
    assert.is_false(c.ok)
    assert.are.equal("LOW_QUALITY", c.reason)
    observe("E03")
    assert.are.equal("RETURN", state.phase)

    local s = M.command(state, def, H.cmd(state, "SUBMIT"), { X = B })
    assert.is_true(s.ok, s.reason)
    step(B, s.events)
    assert.are.same({ "SATELLITES", "BASE_ROVER", "INITIALIZATION", "BASELINE", "CANOPY", "REPORT" }, shown)
    assert.are.same(shown, T.shownIds(teach, def))

    -- The filed report: three points, the garden fence, no planning comparison.
    local report = state.report
    assert.are.equal(100, report.completionPct)
    H.near(report.fenceLine.lengthM, def.boundaryLine.expectedLengthM, H.M_TOL, "fence line")
    assert.is_nil(report.planning)
    local view = D.view(report, def, "masc")
    for _, line in ipairs(view.right) do
      assert.are_not.equal("report.planning", line.key)
    end

    -- Filed in the mission's own words (C1.4): its title, its fence, the
    -- canopy lesson and its closing; no snare or clue rows.
    local filed = D.view(report, def, "fem", C.MISSIONS[1].texts)
    assert.are.equal("report.tutorial.title", filed.title.key)
    local lines = {}
    for _, side in ipairs({ filed.left, filed.right }) do
      for _, line in ipairs(side) do lines[line.key] = line end
    end
    assert.are.equal("E02–E03", lines["report.fenceLine"].args.line)
    assert.is_nil(lines["report.traps"])
    assert.is_nil(lines["report.clues"])
    assert.is_nil(lines["report.consequence.PATCH_OBSTRUCTION"])
    assert.are.equal("E03", lines["report.tutorial.consequence.PATCH_OBSTRUCTION"].args.point)
    assert.is_truthy(lines["report.consequence.REFERENCE_BIAS"])
    assert.are.equal("fem", lines["story.tutorial.closing"].args.gender)
    for _, lang in ipairs({ "en", "pt_BR" }) do
      local t = strings(lang)
      assert.is_truthy(t[filed.title.key], lang .. " " .. filed.title.key)
      for key in pairs(lines) do assert.is_truthy(t[key], lang .. " " .. key) end
    end
  end)

  it("keeps the briefing, the sample report and the panels shown in the journal", function()
    local entry = C.MISSIONS[1]
    local e = J.entries(def, {}, { briefingKeys = entry.briefingKeys })
    local ids = {}
    for i, x in ipairs(e) do ids[i] = x.id end
    assert.are.same({ J.BRIEFING, J.FIELD_NOTE, "report.sample.SAMPLE_EAST_WELL" }, ids, "the sample report from the start")
    assert.are.same(entry.briefingKeys, e[1].textKeys)
    assert.are.same({ "report.sample.SAMPLE_EAST_WELL.title", "report.sample.SAMPLE_EAST_WELL.body" }, e[3].textKeys)
    assert.is_nil(J.footer(def, e), "no clue count without clues")

    e = J.entries(def, {}, { briefingKeys = entry.briefingKeys, theory = { "SATELLITES", "BASE_ROVER" } })
    assert.are.equal("theory.SATELLITES", e[4].id)
    assert.are.equal("theory.BASE_ROVER", e[5].id)
    assert.are.same({ "theory.SATELLITES.real", "theory.SATELLITES.fiction", "theory.SATELLITES.sources" }, e[4].textKeys)
    assert.are.same({ "theory.label.real", "theory.label.fiction", "theory.label.sources" }, e[4].labelKeys)
    assert.are.same(J.panel("SATELLITES"), e[4])
    for _, lang in ipairs({ "en", "pt_BR" }) do
      local t = strings(lang)
      for _, k in ipairs({ "journal.theory", "journal.sampleReport", "theory.close" }) do
        assert.is_truthy(t[k], lang .. " " .. k)
      end
    end
  end)

  it("fires a REJECTED trigger only for its reason", function()
    def.teaching.panels = { { id = "OBSTRUCTED", trigger = "REJECTED", reason = "LOW_QUALITY" } }
    local teach = T.new()
    assert.are.same({}, T.step(teach, def, { X = def.spawnM, rejections = { "NO_BASE" } }))
    assert.are.same({ "OBSTRUCTED" }, T.step(teach, def, { X = def.spawnM, rejections = { "LOW_QUALITY" } }))
  end)

  it("is absent from a definition without panels", function()
    local relay = H.def()
    assert.are.same({}, T.step(T.new(), relay, { X = relay.spawnM, events = {} }))
  end)

  it("has every panel, the briefing and the sample report in both languages", function()
    for _, lang in ipairs({ "en", "pt_BR" }) do
      local t = strings(lang)
      for _, panel in ipairs(def.teaching.panels) do
        for _, part in ipairs({ "title", "real", "fiction", "sources" }) do
          local key = "theory." .. panel.id .. "." .. part
          assert.is_truthy(t[key], lang .. " " .. key)
        end
      end
      local sample = "report.sample." .. def.teaching.sampleReport
      assert.is_truthy(t[sample .. ".title"], lang .. " sample title")
      assert.is_truthy(t[sample .. ".body"], lang .. " sample body")
      assert.is_truthy(t["story.tutorial.briefing.body"], lang .. " briefing")
      -- No early spoilers (world-and-story.md, opening acceptance).
      for key, value in pairs(t) do
        if key:match("^theory%.") or key:match("^report%.sample%.") or key:match("^story%.tutorial%.")
          or key:match("^report%.tutorial%.") then
          assert.is_falsy(value:find("Luan", 1, true), lang .. " " .. key .. " names the Surveyor")
          assert.is_falsy(value:find("Kauê", 1, true), lang .. " " .. key .. " names Kauê")
        end
      end
    end
  end)
end)
