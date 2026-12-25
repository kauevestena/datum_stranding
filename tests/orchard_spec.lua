-- Mission 6, the far orchard (C4.1, specs/orchard.md): its definition, the
-- choice between its two candidate base marks, the truth sites it shows and
-- its texts.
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
local J = require("domain.journal")
local HUD = require("domain.hud")
local Tr = require("domain.truths")

local function orchard() return U.deepcopy(require("domain.fixtures.orchard_06")) end

local function strings(lang)
  local f = assert(io.open("content/l10n/DS/" .. lang .. ".yaml", "rb"))
  local entries = L.parse(f:read("*a"), lang)
  f:close()
  return entries
end

local function entry()
  for _, m in ipairs(C.MISSIONS) do if m.id == "orchard-06" then return m end end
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

local function invalid(def, pattern)
  local ok, errs = V.validate(def)
  assert.is_false(ok)
  local joined = table.concat(errs, "\n")
  assert.is_truthy(joined:find(pattern, 1, true), joined)
end

describe("mission 6 definition", function()
  local def
  before_each(function() def = orchard() end)

  it("generated Lua table equals the JSON source exactly", function()
    local f = assert(io.open("specs/fixtures/orchard-06.json", "rb"))
    local decoded = json.decode(f:read("*a"))
    f:close()
    local ok, why = H.deepEqual(decoded, require("domain.fixtures.orchard_06"))
    assert.is_true(ok, why)
  end)

  it("passes content validation", function()
    local ok, errs = V.validate(def)
    assert.is_true(ok, errs and table.concat(errs, "\n"))
  end)

  it("grades its golden cases from the gate mark B61", function()
    for i, c in ipairs(def.goldenCases) do
      local label = c.label or ("goldenCases[" .. i .. "]")
      local base = { id = def.base.id, markM = def.base.markM, rangeM = def.base.rangeM, active = c.active }
      local r = S.grade({ base }, c.offsetM, c.coverClass, def.quality)
      assert.are.equal(c.expected, r.status, label)
    end
  end)

  it("reduces G01 to the same ground from both candidates", function()
    for _, c in ipairs(def.reductionCases) do
      for _, cand in ipairs(BC.candidates(def)) do
        local g = S.reduce(c.markM, cand.registeredM, cand.markM, c.antennaHeightM)
        for k = 1, 3 do H.near(g[k], c.expectedGroundM[k], H.M_TOL, c.label .. " via " .. cand.id) end
      end
    end
  end)

  it("puts the fence corners under the east rows (cover 1) and the controls and candidates in the open", function()
    for _, id in ipairs({ "G02", "G03", "G04" }) do
      assert.are.equal(1, S.coverAt(def, H.point(def, id).markM, id), id)
    end
    for _, id in ipairs({ "G01", "G05" }) do
      assert.are.equal(0, S.coverAt(def, H.point(def, id).markM, id), id)
    end
    for _, c in ipairs(BC.candidates(def)) do
      assert.are.equal(0, S.coverAt(def, c.markM), c.id)
    end
  end)

  it("fields a winged mutant in the east rows and an ant along the stream from Medium, two of each from Hard", function()
    local function species(level)
      local out = {}
      for _, id in ipairs(P.population(def, level)) do out[#out + 1] = P.species(def, id) end
      table.sort(out)
      return table.concat(out, ",")
    end
    assert.are.equal("", species("easy"))
    assert.are.equal("mutant-ant,winged-mutant", species("medium"))
    assert.are.equal("mutant-ant,mutant-ant,winged-mutant,winged-mutant", species("hard"))
    assert.are.equal(4, def.encounter.difficulties.survival.traps)
  end)
end)

describe("the far orchard's two base marks", function()
  local def
  before_each(function() def = orchard() end)

  it("offers the gate and the windmill, in register order", function()
    local ids = {}
    for i, c in ipairs(BC.candidates(def)) do ids[i] = c.id .. ":" .. c.place end
    assert.are.same({ "B61:gate", "B62:windmill" }, ids)
  end)

  it("compares the candidates as the fixture's baseChoiceCases say", function()
    local rows = BC.compare(def)
    assert.are.equal(2, #rows)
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

  it("trades the light for the grades: the windmill grades two more marks GOOD, neither grades all five", function()
    local rows = BC.compare(def)
    local gate, windmill = rows[1], rows[2]
    assert.is_true(gate.protected and not windmill.protected)
    assert.are.same({ 2, 4 }, { gate.goodCount, windmill.goodCount })
    assert.is_true(gate.fenceWorstHMm > windmill.fenceWorstHMm)
    for _, r in ipairs(rows) do assert.is_true(r.goodCount < #def.points, r.id) end
    local out = S.distH(BC.find(def, "B62").markM, def.clearing.centerM) - def.clearing.penumbraRadiusM
    assert.is_true(out > 100, "windmill " .. out)
  end)

  it("completes from both marks, the debrief naming the other", function()
    local campaign = entry()
    for _, case in ipairs(def.baseChoiceCases) do
      local run = BC.apply(def, case.baseId)
      local ok, errs = V.validate(run)
      assert.is_true(ok, errs and table.concat(errs, "\n"))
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
      local other = BC.unchosen(def, case.baseId)
      assert.are.equal(case.baseId == "B61" and "B62" or "B61", other.id)
      local pl = state.report.planning
      assert.are.same({ "unchosen", other.id, case.baseId }, { pl.status, pl.baseId, pl.chosenBaseId })
      local v = D.view(state.report, run, "masc", campaign.texts)
      assert.are.equal("report.orchard.title", v.title.key)
    end
  end)
end)

describe("the far orchard's truths", function()
  local def
  before_each(function() def = orchard() end)

  it("puts each truth site beyond the fence, within sight of a fence corner and clear of the marks", function()
    local tr = def.truths
    assert.are.equal("outsiders", tr.kind)
    assert.are.equal("OUTSIDERS", tr.loreId)
    assert.are.equal(3, #tr.sites)
    for _, s in ipairs(tr.sites) do
      local nearest, at = math.huge, nil
      for _, p in ipairs(def.points) do
        local d = S.distH(s.positionM, p.markM)
        if d < nearest then nearest, at = d, p.id end
      end
      assert.is_true(nearest <= tr.sightRadiusM, s.id .. " " .. nearest)
      assert.is_truthy(({ G02 = true, G03 = true, G04 = true })[at], s.id .. " nearest " .. at)
      -- Beyond the fence: east of the line through the corners.
      assert.is_true(s.positionM[1] > H.point(def, at).markM[1], s.id .. " east of " .. at)
      for _, c in ipairs(BC.candidates(def)) do
        assert.is_true(S.dist3(s.positionM, c.markM) >= 4, s.id .. " near " .. c.id)
      end
    end
  end)

  it("refuses a truth site out of sight of every mark, an unknown truth, a reused id or no lore", function()
    local far = orchard()
    far.truths.sites[1].positionM = { 240, 140, 2 }
    invalid(far, "truths.sites[1]: farther than truths.sightRadiusM")
    local kind = orchard()
    kind.truths.kind = "secrets"
    invalid(kind, "truths.kind: unknown truth secrets")
    local dup = orchard()
    dup.truths.sites[2].id = "K61"
    invalid(dup, "truths.sites[2].id: missing, duplicate")
    local point = orchard()
    point.truths.sites[3].id = "G04"
    invalid(point, "truths.sites[3].id: missing, duplicate")
    local lore = orchard()
    lore.truths.loreId = nil
    invalid(lore, "truths.loreId: required")
    local close = orchard()
    close.truths.sites[1].positionM = { 141, 21, 4 }
    invalid(close, "truths.sites[1]: closer than 4 m to a survey mark")
    local trap = orchard()
    trap.truths.sites[1].positionM = U.deepcopy(trap.layout.trapSites[8].centerM)
    trap.truths.sites[1].positionM[1] = trap.truths.sites[1].positionM[1] - 2
    invalid(trap, "truths.sites[1]: closer than 4 m to trap site T68")
  end)

  it("keeps the creatures' patrols, spawns and traps within the definition's own rules", function()
    for _, id in ipairs({ "B61", "B62" }) do
      local ok, errs = V.validate(BC.apply(def, id))
      assert.is_true(ok, id .. " " .. (errs and table.concat(errs, "\n") or ""))
    end
  end)
end)

describe("mission 6 in the campaign (C4.1, C4.3b)", function()
  it("is listed after the watchpost, built, and reveals the outsiders after it", function()
    local m = C.MISSIONS[6]
    assert.are.equal("orchard-06", m.id)
    assert.are.equal(6, m.number)
    assert.is_nil(m.built)
    assert.are.same({ "OUTSIDERS" }, C.LORE["orchard-06"])
    assert.are.equal("orchard-06", C.next({ missionIndex = 5 }).id)
    assert.are.equal("station-07", C.next({ missionIndex = 6 }).id, "C4.5b: the station follows it")
    assert.are.equal("report.orchard.truth", m.texts.truthKey)
  end)

  it("names both candidate marks and the fence corners in its briefing, in both languages (OR01)", function()
    for _, lang in ipairs({ "en", "pt_BR" }) do
      local body = strings(lang)["story.orchard.briefing.body"]
      for _, id in ipairs({ "B61", "B62", "G02", "G04" }) do
        assert.is_truthy(body:find(id, 1, true), lang .. " " .. id)
      end
    end
  end)

  it("has each truth site's title, text and HUD line, the lore entry and the debrief line, in both languages", function()
    for _, lang in ipairs({ "en", "pt_BR" }) do
      local t = strings(lang)
      for _, s in ipairs(orchard().truths.sites) do
        for _, part in ipairs({ "title", "text", "seen" }) do
          assert.is_truthy(t["story.truth." .. s.id .. "." .. part], lang .. " " .. s.id .. " " .. part)
        end
      end
      for _, key in ipairs({ "lore.OUTSIDERS.title", "lore.OUTSIDERS.text", "report.orchard.truth" }) do
        assert.is_truthy(t[key], lang .. " " .. key)
      end
    end
  end)
end)

describe("mission 6's texts (spoilers, OR09)", function()
  local function missionText(key)
    if key:match("^basechoice%.place%.") then
      return key == "basechoice.place.gate" or key == "basechoice.place.windmill"
    end
    return key:match("%.orchard%.") or key:match("^story%.clue%.K6%d%.") or key:match("^story%.truth%.S6%d%.")
      or key:match("^lore%.OUTSIDERS%.")
  end

  it("has every text in both languages, naming neither the Surveyor nor explaining the Waking or sunlight", function()
    -- Kauê may be named after mission 5. The Waking's cause and why sunlight
    -- works are mission 7's; the White Dovers' own lines and attacks are 8's.
    local banned = { "Luan", "pollut", "poison", "polui", "venen", "envenen", "why sunlight", "por que o sol",
                     "the Waking", "o Despertar", "genocid", "soldier", "soldado", "raid", "ataque" }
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
      -- name, briefing, closing, report title, truth line, 2 places, 4 clue
      -- keys, 9 truth-site keys, 2 lore keys, 2 briefing lines on the drive
      assert.are.equal(24, seen, lang .. " mission 6 keys")
    end
  end)

  it("tells the truth the campaign gives it: the outsiders, their fences without Carbolife, and Kauê", function()
    for _, lang in ipairs({ "en", "pt_BR" }) do
      local lore = strings(lang)["lore.OUTSIDERS.text"]
      assert.is_truthy(lore:find("Carbolife", 1, true), lang)
      assert.is_truthy(lore:find("Kauê", 1, true), lang)
      assert.is_truthy(lore:find(lang == "en" and "outsiders" or "forasteiros", 1, true), lang)
    end
  end)
end)

describe("the truths in the domain (C4.2)", function()
  local def
  before_each(function() def = orchard() end)

  local function site(id)
    for _, s in ipairs(def.truths.sites) do if s.id == id then return s.positionM end end
  end
  local function knockout(state)
    return M.update(state, def, { dt = 0.1, X = def.checkpointSpawnM, incapacitated = true })
  end

  it("is there only in a mission with truths", function()
    assert.are.same({ seen = {}, count = 0 }, M.new(def).truths)
    assert.is_nil(M.new(require("domain.fixtures.flats_04")).truths)
    assert.is_nil(M.new(require("domain.fixtures.watchpost_05")).truths)
  end)

  it("sees each site once, within its sight radius, with the site's own HUD line", function()
    local state = H.surveying(def)
    local S61 = site("S61")
    local r = def.truths.sightRadiusM
    local far = { S61[1] + r + 1, S61[2], S61[3] }
    assert.is_nil(H.hasEvent(H.run(state, def, 0.5, 10, { X = far }), "TRUTH_SEEN"))
    local near = { S61[1] + r - 1, S61[2], S61[3] }
    local e = H.hasEvent(H.run(state, def, 0.5, 10, { X = near }), "TRUTH_SEEN")
    assert.are.same({ "outsiders", "S61", 1, 3 }, { e.truth, e.siteId, e.n, e.total })
    assert.is_nil(H.hasEvent(H.run(state, def, 0.5, 10, { X = near }), "TRUTH_SEEN"))
    assert.are.same({ "story.truth.S61.seen", {} }, { HUD.eventMessage(e) })
    assert.are.same({ "S61" }, Tr.seenIds(def, state.truths))
  end)

  it("sees nothing from the controls, which lie out of sight of every site", function()
    local state = H.surveying(def)
    for _, p in ipairs(def.points) do
      if p.id == "G01" or p.id == "G05" then assert.is_true(H.observe(state, def, p.id).ok) end
    end
    assert.are.equal(0, state.truths.count)
    assert.are.equal("GOOD", state.observations.G01.class)
  end)

  it("shows all three on any complete survey, and the report and debrief say so", function()
    local campaign = entry()
    for _, id in ipairs({ "B61", "B62" }) do
      local run = BC.apply(def, id)
      local state = complete(run)
      assert.are.same({ "S61", "S62", "S63" }, Tr.seenIds(run, state.truths), id)
      assert.are.same({ seen = 3, total = 3, all = true, loreId = "OUTSIDERS" }, state.report.truths)
      local v = D.view(state.report, run, "fem", campaign.texts)
      local last = v.right[#v.right]
      assert.are.equal("report.orchard.truth", last.key, id)
      assert.are.equal("fem", last.args.gender)
    end
  end)

  it("leaves the Surveyor's own line out of a debrief before every site is seen", function()
    local state = complete(def)
    local report = U.deepcopy(state.report)
    report.truths.all = false
    local v = D.view(report, def, "masc", entry().texts)
    for _, l in ipairs(v.right) do assert.are_not.equal("report.orchard.truth", l.key) end
  end)

  it("keeps what was seen over a checkpoint's restore and a load", function()
    local state = H.surveying(def)
    H.run(state, def, 0.5, 10, { X = H.point(def, "G03").markM })
    assert.are.same({ "S61" }, Tr.seenIds(def, state.truths))
    knockout(state)
    assert.are.same({ "S61" }, Tr.seenIds(def, state.truths))
    local loaded = M.load(def, M.save(state))
    assert.are.same({ "S61" }, Tr.seenIds(def, loaded.truths))
    assert.is_nil(H.hasEvent(H.run(loaded, def, 0.5, 10, { X = H.point(def, "G03").markM }), "TRUTH_SEEN"))
  end)

  it("adds each seen site to the journal after the clues, in definition order", function()
    local state = H.surveying(def)
    H.run(state, def, 0.5, 10, { X = H.point(def, "G04").markM })
    H.run(state, def, 0.5, 10, { X = H.point(def, "G02").markM })
    local entries = J.entries(def, { K61 = true }, { truths = state.truths })
    local ids, groups = {}, {}
    for _, e in ipairs(entries) do ids[#ids + 1] = e.id groups[e.id] = e.group end
    assert.are.same({ "briefing", "note", "K61", "S62", "S63" }, ids)
    assert.are.equal("truth", groups.S62)
    assert.are.same({ "story.truth.S62.text" }, J.select(entries, "S62").textKeys)
    -- The footer counts clues only.
    local key, args = J.footer(def, entries)
    assert.are.same({ "journal.clues", 1, 2 }, { key, args.n, args.total })
  end)
end)

describe("the truths in the engine's journal (C4.3b)", function()
  it("heads the seen sites' group in both languages", function()
    local want = { en = "What I saw", pt_BR = "O que vi" }
    for _, lang in ipairs({ "en", "pt_BR" }) do
      assert.are.equal(want[lang], strings(lang)["journal.truths"], lang)
    end
  end)
end)
