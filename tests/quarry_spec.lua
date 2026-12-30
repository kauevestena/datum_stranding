-- Mission 3, the old quarry (C2.1, specs/quarry.md): its definition, the
-- choice between its two candidate base marks and the rules that follow.
local json = require("dkjson")
local V = require("domain.validate")
local S = require("domain.survey")
local M = require("domain.mission")
local P = require("domain.perils")
local BC = require("domain.basechoice")
local U = require("domain.util")
local H = require("tests.helpers")

local function quarry() return U.deepcopy(require("domain.fixtures.quarry_03")) end

describe("mission 3 definition", function()
  local def
  before_each(function() def = quarry() end)

  it("generated Lua table equals the JSON source exactly", function()
    local f = assert(io.open("specs/fixtures/quarry-03.json", "rb"))
    local decoded = json.decode(f:read("*a"))
    f:close()
    local ok, why = H.deepEqual(decoded, require("domain.fixtures.quarry_03"))
    assert.is_true(ok, why)
  end)

  it("passes content validation", function()
    local ok, errs = V.validate(def)
    assert.is_true(ok, errs and table.concat(errs, "\n"))
  end)

  local function expectError(mutate, fragment)
    local d = quarry()
    mutate(d)
    local ok, errs = V.validate(d)
    assert.is_false(ok)
    local joined = table.concat(errs, "\n")
    assert.is_truthy(joined:find(fragment, 1, true), "missing '" .. fragment .. "' in:\n" .. joined)
  end

  it("rejects bad candidates and unknown species, naming the field", function()
    expectError(function(d) d.baseCandidates[2].id = "B31" end, "baseCandidates[2].id")
    expectError(function(d) d.baseCandidates[2].id = "Q01" end, "baseCandidates[2].id")
    expectError(function(d) d.baseCandidates[2].markM = { 95, 105 } end, "baseCandidates[2].markM")
    expectError(function(d) d.baseCandidates[2].registeredM[1] = 2500 end, "baseCandidates[2]: not in the register frame")
    expectError(function(d) d.baseCandidates[1].markM = { 1, 0, 0 } end, "baseCandidates[1]")
    expectError(function(d) table.remove(d.baseCandidates, 1) end, "must include the definition's base B31")
    expectError(function(d) d.layout.patrols[1].species = "wasp" end, "layout.patrols.R1.species")
    expectError(function(d) d.encounter.creatureCommon.species = "wasp" end, "creatureCommon.species")
  end)

  it("grades its golden cases from the yard mark B31", function()
    for i, c in ipairs(def.goldenCases) do
      local label = c.label or ("goldenCases[" .. i .. "]")
      local base = { id = def.base.id, markM = def.base.markM, rangeM = def.base.rangeM, active = c.active }
      local r = S.grade({ base }, c.offsetM, c.coverClass, def.quality)
      assert.are.equal(c.expected, r.status, label)
    end
  end)

  it("reduces Q01 to the same ground from either candidate", function()
    for _, c in ipairs(def.reductionCases) do
      for _, cand in ipairs(BC.candidates(def)) do
        local g = S.reduce(c.markM, cand.registeredM, cand.markM, c.antennaHeightM)
        for k = 1, 3 do H.near(g[k], c.expectedGroundM[k], H.M_TOL, c.label .. " via " .. cand.id) end
      end
    end
  end)

  it("puts the terraces in cover 1 and the rest of the quarry open", function()
    assert.are.equal(1, S.coverAt(def, H.point(def, "Q02").markM, "Q02"))
    assert.are.equal(1, S.coverAt(def, H.point(def, "Q04").markM, "Q04"))
    assert.are.equal(0, S.coverAt(def, H.point(def, "Q01").markM, "Q01"))
    assert.are.equal(0, S.coverAt(def, H.point(def, "Q03").markM, "Q03"))
  end)

  it("fields packs of ants on the floor, winged mutants on the rim and a cricket, from Medium", function()
    local function species(level)
      local out = {}
      for _, id in ipairs(P.population(def, level)) do out[#out + 1] = P.species(def, id) end
      table.sort(out)
      return table.concat(out, ",")
    end
    assert.are.equal("", species("easy"))
    assert.are.equal("cricket,mutant-ant,mutant-ant,mutant-ant,winged-mutant,winged-mutant", species("medium"))
    assert.are.equal("cricket,mutant-ant,mutant-ant,mutant-ant,mutant-ant,mutant-ant,mutant-ant,winged-mutant,winged-mutant", species("hard"))
    -- Earlier missions name no species of their own: all ants.
    assert.are.equal("mutant-ant", P.species(H.def(), "C1"))
  end)
end)

describe("the choice of base mark", function()
  local def
  before_each(function() def = quarry() end)

  it("offers the yard and the rim, in register order; one-base missions offer none", function()
    local ids = {}
    for i, c in ipairs(BC.candidates(def)) do ids[i] = c.id .. ":" .. c.place end
    assert.are.same({ "B31:yard", "B32:rim" }, ids)
    assert.is_true(BC.offersChoice(def))
    local relay = H.def()
    assert.is_false(BC.offersChoice(relay))
    assert.are.equal(relay.base.id, BC.candidates(relay)[1].id)
  end)

  it("compares the candidates as the fixture's baseChoiceCases say", function()
    local rows = BC.compare(def)
    assert.are.equal(#def.baseChoiceCases, #rows)
    for i, case in ipairs(def.baseChoiceCases) do
      local got = rows[i]
      assert.are.equal(case.baseId, got.id)
      assert.are.equal(case.protected, got.protected, case.baseId .. " protected")
      assert.are.equal(case.protected, M.isProtected(def, BC.find(def, case.baseId).markM))
      assert.are.equal(case.expectedGoodCount, got.goodCount, case.baseId .. " good")
      for j, row in ipairs(case.points) do
        local p = got.points[j]
        assert.are.equal(row.pointId, p.pointId)
        assert.are.equal(row.expected, p.class, case.baseId .. " " .. row.pointId)
        H.near(p.baselineM, row.expectedBaselineM, H.M_TOL, row.pointId .. " baseline")
        H.near(p.H, row.expectedMm[1], H.MM_TOL, row.pointId .. " H")
        H.near(p.V, row.expectedMm[2], H.MM_TOL, row.pointId .. " V")
      end
      H.near(got.fenceWorstHMm, case.expectedFenceWorstHMm, H.MM_TOL, case.baseId .. " fence")
      assert.are.same({}, got.outOfRange)
    end
  end)

  it("trades shelter for sky: the yard is protected, the rim grades better", function()
    local yard, rim = BC.compare(def)[1], BC.compare(def)[2]
    assert.is_true(yard.protected and not rim.protected)
    assert.is_true(rim.goodCount > yard.goodCount)
    assert.is_true(yard.fenceWorstHMm > 1 and rim.fenceWorstHMm <= 1)
    -- The rim is a long walk out of the light.
    assert.is_true(S.distH(BC.find(def, "B32").markM, def.clearing.centerM) > 100)
  end)

  it("runs the mission from the chosen mark, the other one in the debrief", function()
    local run = BC.apply(def, "B32")
    assert.are.equal("B32", run.base.id)
    assert.are.same({ 95, 105, 20 }, run.base.markM)
    assert.are.same({ 2495, 3205, 230 }, run.base.registeredM)
    assert.are.equal(def.base.rangeM, run.base.rangeM)
    assert.are.equal("B32", run.chosenBaseId)
    assert.are.same({ id = "B31", markM = { 0, 0, 0 }, status = "unchosen" }, run.planningAlternative)
    -- The definition itself is untouched, and the run still validates.
    assert.are.equal("B31", def.base.id)
    local ok, errs = V.validate(run)
    assert.is_true(ok, errs and table.concat(errs, "\n"))

    local yard = BC.apply(def, "B31")
    assert.are.equal("B31", yard.base.id)
    assert.are.equal("B32", yard.planningAlternative.id)

    assert.are.same({ nil, "UNKNOWN_BASE" }, { BC.apply(def, "B99") })
  end)

  it("starts a mission state from the chosen mark", function()
    local run = BC.apply(def, "B32")
    local state = M.new(run)
    assert.are.equal("quarry-03", state.missionId)
    -- The base is set up at the rim mark, out of the refuge.
    assert.is_false(M.isProtected(run, run.base.markM))
  end)
end)

describe("the crooked-winged mutants' rattle (C2.4)", function()
  local CR = require("domain.creature")
  local def
  before_each(function() def = quarry() end)

  local function sense(X, Pl, heading)
    return { X = X, heading = heading, player = Pl, clear = true, protected = false }
  end

  it("rattles on sighting and in each wind-up; the ant gives no cue", function()
    for _, case in ipairs({ { id = "R1", cue = "RATTLE" }, { id = "F1", cue = nil } }) do
      local st = CR.new(def, case.id, 1)
      local X = { 100, 118, 20 }
      local Pl = { 100, 108, 20 }
      local cmd = CR.step(def, "medium", st, sense(X, Pl, 180), 0.1)
      assert.are.equal("pursue", st.mode, case.id)
      assert.is_true(cmd.sighted)
      assert.are.equal(case.cue, CR.cue(def, case.id, cmd), case.id .. " on sighting")
      -- Still pursuing: no second cue.
      cmd = CR.step(def, "medium", st, sense({ 100, 112, 20 }, Pl, 180), 0.1)
      assert.is_nil(cmd.sighted)
      assert.is_nil(CR.cue(def, case.id, cmd))
      -- In reach: the wind-up.
      cmd = CR.step(def, "medium", st, sense({ 100, 109.5, 20 }, Pl, 180), 0.1)
      assert.is_true(cmd.windup)
      assert.are.equal(case.cue, CR.cue(def, case.id, cmd), case.id .. " in the wind-up")
    end
  end)

  it("is the only species with a cue, and every species in a definition is known", function()
    for species in pairs(CR.CUES) do assert.is_true(V.SPECIES[species] ~= nil, species) end
    assert.is_nil(CR.CUES["mutant-ant"])
  end)
end)

describe("mission 3's texts (QU09)", function()
  local L = dofile("tools/check_l10n.lua")
  local function strings(lang)
    local f = assert(io.open("content/l10n/DS/" .. lang .. ".yaml", "rb"))
    local entries = L.parse(f:read("*a"), lang)
    f:close()
    return entries
  end
  -- Every text the quarry shows: its name, briefing, closing and report
  -- title, the register's choice window and the three clues.
  local function missionText(key)
    if key:match("^basechoice%.place%.") then return key == "basechoice.place.yard" or key == "basechoice.place.rim" end
    return key:match("%.quarry%.") or key:match("^basechoice%.") or key:match("^story%.clue%.K3%d%.")
  end

  it("names neither the Surveyor nor Kauê, nor explains the Waking or sunlight, in either language", function()
    local banned = { "Luan", "Kauê", "Kaue", "pollut", "poison", "polui", "venen", "envenen", "why sunlight",
                     "por que o sol", "the Waking", "o Despertar" }
    for _, lang in ipairs({ "en", "pt_BR" }) do
      local t, seen = strings(lang), 0
      for key, value in pairs(t) do
        if missionText(key) then
          seen = seen + 1
          for _, word in ipairs(banned) do
            assert.is_falsy(value:lower():find(word:lower(), 1, true), lang .. " " .. key .. " mentions " .. word)
          end
        end
      end
      -- name, briefing, closing, report title, 8 choice-window keys, 6 clue keys
      assert.are.equal(18, seen, lang .. " mission 3 keys")
    end
  end)
end)
