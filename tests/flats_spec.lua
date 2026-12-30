-- Mission 4, the reed flats (C2.6, specs/reed-flats.md): its definition, the
-- choice between its three candidate base marks and its texts.
local json = require("dkjson")
local V = require("domain.validate")
local S = require("domain.survey")
local M = require("domain.mission")
local P = require("domain.perils")
local BC = require("domain.basechoice")
local C = require("domain.campaign")
local D = require("domain.debrief")
local U = require("domain.util")
local L = dofile("tools/check_l10n.lua")
local H = require("tests.helpers")

local function flats() return U.deepcopy(require("domain.fixtures.flats_04")) end

local function strings(lang)
  local f = assert(io.open("content/l10n/DS/" .. lang .. ".yaml", "rb"))
  local entries = L.parse(f:read("*a"), lang)
  f:close()
  return entries
end

-- Play a definition through to its filed report: base, every point, submit.
local function complete(def)
  local state = M.new(def)
  local B = def.base.markM
  assert(M.command(state, def, H.cmd(state, "INSTALL"), { X = B }).ok)
  H.run(state, def, def.base.setupSeconds, 30, { X = B })
  for _, p in ipairs(def.points) do
    local r = H.observe(state, def, p.id)
    assert(r.ok, p.id .. " " .. tostring(r.reason))
  end
  local s = M.command(state, def, H.cmd(state, "SUBMIT"), { X = B })
  assert(s.ok, s.reason)
  return state
end

describe("mission 4 definition", function()
  local def
  before_each(function() def = flats() end)

  it("generated Lua table equals the JSON source exactly", function()
    local f = assert(io.open("specs/fixtures/flats-04.json", "rb"))
    local decoded = json.decode(f:read("*a"))
    f:close()
    local ok, why = H.deepEqual(decoded, require("domain.fixtures.flats_04"))
    assert.is_true(ok, why)
  end)

  it("passes content validation", function()
    local ok, errs = V.validate(def)
    assert.is_true(ok, errs and table.concat(errs, "\n"))
  end)

  it("grades its golden cases from the hut mark B41", function()
    for i, c in ipairs(def.goldenCases) do
      local label = c.label or ("goldenCases[" .. i .. "]")
      local base = { id = def.base.id, markM = def.base.markM, rangeM = def.base.rangeM, active = c.active }
      local r = S.grade({ base }, c.offsetM, c.coverClass, def.quality)
      assert.are.equal(c.expected, r.status, label)
    end
  end)

  it("reduces M01 to the same ground from every candidate", function()
    for _, c in ipairs(def.reductionCases) do
      for _, cand in ipairs(BC.candidates(def)) do
        local g = S.reduce(c.markM, cand.registeredM, cand.markM, c.antennaHeightM)
        for k = 1, 3 do H.near(g[k], c.expectedGroundM[k], H.M_TOL, c.label .. " via " .. cand.id) end
      end
    end
  end)

  it("puts the fence corners in the willows (cover 1) and the controls and candidates in the open", function()
    for _, id in ipairs({ "M02", "M03", "M04" }) do
      assert.are.equal(1, S.coverAt(def, H.point(def, id).markM, id), id)
    end
    for _, id in ipairs({ "M01", "M05" }) do
      assert.are.equal(0, S.coverAt(def, H.point(def, id).markM, id), id)
    end
    for _, c in ipairs(BC.candidates(def)) do
      assert.are.equal(0, S.coverAt(def, c.markM), c.id)
    end
  end)

  it("fields a pack of ants, a winged mutant, two ladybugs and a fly from Medium, three more from Hard", function()
    local function species(level)
      local out = {}
      for _, id in ipairs(P.population(def, level)) do out[#out + 1] = P.species(def, id) end
      table.sort(out)
      return table.concat(out, ",")
    end
    assert.are.equal("", species("easy"))
    assert.are.equal("fly,ladybug,ladybug,mutant-ant,mutant-ant,mutant-ant,winged-mutant", species("medium"))
    assert.are.equal("fly,ladybug,ladybug,ladybug,mutant-ant,mutant-ant,mutant-ant,mutant-ant,winged-mutant,winged-mutant", species("hard"))
    assert.are.equal(4, def.encounter.difficulties.survival.traps)
  end)

  it("keeps the reed beds on the causeway, clear of every mark", function()
    for _, b in ipairs(def.layout.brushPatches) do
      for _, p in ipairs(def.points) do
        assert.is_true(S.distH(b.centerM, p.markM) > 6, b.id .. " near " .. p.id)
      end
      for _, c in ipairs(BC.candidates(def)) do
        assert.is_true(S.distH(b.centerM, c.markM) > 6, b.id .. " near " .. c.id)
      end
    end
  end)
end)

describe("the reed flats' three base marks", function()
  local def
  before_each(function() def = flats() end)

  it("offers the hut, the pump house and the causeway, in register order", function()
    local ids = {}
    for i, c in ipairs(BC.candidates(def)) do ids[i] = c.id .. ":" .. c.place end
    assert.are.same({ "B41:hut", "B42:pump", "B43:causeway" }, ids)
  end)

  it("compares the candidates as the fixture's baseChoiceCases say", function()
    local rows = BC.compare(def)
    assert.are.equal(3, #rows)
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

  it("is a ladder: each step farther from the light grades one more mark GOOD, and none grades all five", function()
    local rows = BC.compare(def)
    local hut, pump, causeway = rows[1], rows[2], rows[3]
    assert.is_true(hut.protected and not pump.protected and not causeway.protected)
    assert.are.same({ 2, 3, 4 }, { hut.goodCount, pump.goodCount, causeway.goodCount })
    assert.is_true(hut.fenceWorstHMm > pump.fenceWorstHMm and pump.fenceWorstHMm > causeway.fenceWorstHMm)
    for _, r in ipairs(rows) do assert.is_true(r.goodCount < #def.points, r.id) end
    -- The pump house is a short run from the light; the causeway is a long way out.
    local ring = def.clearing.penumbraRadiusM
    local toPump = S.distH(BC.find(def, "B42").markM, def.clearing.centerM) - ring
    local toCauseway = S.distH(BC.find(def, "B43").markM, def.clearing.centerM) - ring
    assert.is_true(toPump > 0 and toPump < 40, "pump house " .. toPump)
    assert.is_true(toCauseway > 150, "causeway " .. toCauseway)
  end)

  it("names the best other mark in the debrief: most GOOD, then the better fence", function()
    assert.are.equal("B43", BC.unchosen(def, "B41").id)
    assert.are.equal("B43", BC.unchosen(def, "B42").id)
    assert.are.equal("B42", BC.unchosen(def, "B43").id)
    for _, id in ipairs({ "B41", "B42", "B43" }) do
      local run = BC.apply(def, id)
      assert.are.equal(id, run.base.id)
      assert.are.equal(BC.unchosen(def, id).id, run.planningAlternative.id)
      assert.are.equal("unchosen", run.planningAlternative.status)
      local ok, errs = V.validate(run)
      assert.is_true(ok, errs and table.concat(errs, "\n"))
    end
    -- On a tie in GOOD count the fence decides, then register order.
    local tie = flats()
    tie.baseCandidates[3].markM = U.deepcopy(tie.baseCandidates[2].markM)
    for k = 1, 3 do
      tie.baseCandidates[3].registeredM[k] = tie.baseCandidates[2].registeredM[k]
    end
    assert.are.equal("B42", BC.unchosen(tie, "B41").id)
  end)

  it("completes from every mark, the debrief naming the other mark with its count", function()
    local campaign
    for _, m in ipairs(C.MISSIONS) do if m.id == "flats-04" then campaign = m end end
    for _, case in ipairs(def.baseChoiceCases) do
      local run = BC.apply(def, case.baseId)
      local state = complete(run)
      assert.are.equal("REPORT", state.phase)
      local good = 0
      for _, o in ipairs(state.report.observations) do
        assert.are.equal(case.baseId, o.baseId)
        if o.class == "GOOD" then good = good + 1 end
      end
      assert.are.equal(case.expectedGoodCount, good, case.baseId)
      local fence = state.report.fenceLine
      H.near(fence.lengthM, def.boundaryLine.expectedLengthM, H.M_TOL, "fence length")
      H.near(fence.worstHMm, case.expectedFenceWorstHMm, H.MM_TOL, case.baseId .. " fence")
      local pl = state.report.planning
      local other = BC.unchosen(def, case.baseId)
      assert.are.same({ "unchosen", other.id, case.baseId }, { pl.status, pl.baseId, pl.chosenBaseId })
      local v = D.view(state.report, run, "masc", campaign.texts)
      assert.are.equal("report.flats.title", v.title.key)
      local line
      for _, l in ipairs(v.right) do
        if l.key == "report.planning.unchosen" then line = l end
      end
      assert.is_table(line, case.baseId)
      assert.are.same({ case.baseId, other.id, case.expectedGoodCount, #def.points },
        { line.args.base, line.args.alt, line.args.good, line.args.count })
    end
  end)
end)

describe("mission 4 in the campaign (C2.6, C2.7b)", function()
  it("is listed after the quarry, built, and handed over after it", function()
    local m = C.MISSIONS[4]
    assert.are.equal("flats-04", m.id)
    assert.are.equal(4, m.number)
    assert.is_nil(m.built)
    assert.are.same({ "SKY_12" }, C.LORE["flats-04"])
    assert.are.equal(m, C.next({ missionIndex = 3 }))
  end)

  it("names the three candidate marks in its briefing, in both languages (RF01)", function()
    for _, lang in ipairs({ "en", "pt_BR" }) do
      local body = strings(lang)["story.flats.briefing.body"]
      for _, id in ipairs({ "B41", "B42", "B43" }) do
        assert.is_truthy(body:find(id, 1, true), lang .. " " .. id)
      end
    end
  end)
end)

describe("mission 4's texts (spoilers)", function()
  local function missionText(key)
    if key:match("^basechoice%.place%.") then
      return key == "basechoice.place.hut" or key == "basechoice.place.pump" or key == "basechoice.place.causeway"
    end
    return key:match("%.flats%.") or key:match("^story%.clue%.K4%d%.")
  end

  it("has every text in both languages, naming neither the Surveyor nor Kauê, nor explaining the Waking or sunlight", function()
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
      -- name, briefing, closing, report title, 3 places, 6 clue keys
      assert.are.equal(13, seen, lang .. " mission 4 keys")
      for _, c in ipairs(require("domain.fixtures.flats_04").clues) do
        assert.is_truthy(t["story.clue." .. c.id .. ".title"], lang .. " " .. c.id)
      end
    end
  end)
end)
