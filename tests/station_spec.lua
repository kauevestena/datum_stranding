-- Mission 7, the monitor station (C4.4, specs/station.md): its definition,
-- the choice between its two candidate base marks, the records it shows and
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
local Tr = require("domain.truths")

local function station() return U.deepcopy(require("domain.fixtures.station_07")) end

local function strings(lang)
  local f = assert(io.open("content/l10n/DS/" .. lang .. ".yaml", "rb"))
  local entries = L.parse(f:read("*a"), lang)
  f:close()
  return entries
end

local function entry()
  for _, m in ipairs(C.MISSIONS) do if m.id == "station-07" then return m end end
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

describe("mission 7 definition", function()
  local def
  before_each(function() def = station() end)

  it("generated Lua table equals the JSON source exactly", function()
    local f = assert(io.open("specs/fixtures/station-07.json", "rb"))
    local decoded = json.decode(f:read("*a"))
    f:close()
    local ok, why = H.deepEqual(decoded, require("domain.fixtures.station_07"))
    assert.is_true(ok, why)
  end)

  it("passes content validation", function()
    local ok, errs = V.validate(def)
    assert.is_true(ok, errs and table.concat(errs, "\n"))
  end)

  it("grades its golden cases from the lower gate B71", function()
    for i, c in ipairs(def.goldenCases) do
      local label = c.label or ("goldenCases[" .. i .. "]")
      local base = { id = def.base.id, markM = def.base.markM, rangeM = def.base.rangeM, active = c.active }
      local r = S.grade({ base }, c.offsetM, c.coverClass, def.quality)
      assert.are.equal(c.expected, r.status, label)
    end
  end)

  it("reduces H01 to the same ground from both candidates", function()
    for _, c in ipairs(def.reductionCases) do
      for _, cand in ipairs(BC.candidates(def)) do
        local g = S.reduce(c.markM, cand.registeredM, cand.markM, c.antennaHeightM)
        for k = 1, 3 do H.near(g[k], c.expectedGroundM[k], H.M_TOL, c.label .. " via " .. cand.id) end
      end
    end
  end)

  it("puts the fence corners under the windbreak (cover 1) and the controls and candidates in the open", function()
    for _, id in ipairs({ "H02", "H03", "H04" }) do
      assert.are.equal(1, S.coverAt(def, H.point(def, id).markM, id), id)
    end
    for _, id in ipairs({ "H01", "H05" }) do
      assert.are.equal(0, S.coverAt(def, H.point(def, id).markM, id), id)
    end
    for _, c in ipairs(BC.candidates(def)) do
      assert.are.equal(0, S.coverAt(def, c.markM), c.id)
    end
  end)

  it("fields a pack of ants on the crest, three termites and a cockroach from Medium, an ant and two termites more from Hard", function()
    local function species(level)
      local out = {}
      for _, id in ipairs(P.population(def, level)) do out[#out + 1] = P.species(def, id) end
      table.sort(out)
      return table.concat(out, ",")
    end
    assert.are.equal("", species("easy"))
    assert.are.equal("cockroach,mutant-ant,mutant-ant,mutant-ant,termite,termite,termite", species("medium"))
    assert.are.equal("cockroach,mutant-ant,mutant-ant,mutant-ant,mutant-ant,termite,termite,termite,termite,termite", species("hard"))
    assert.are.equal(4, def.encounter.difficulties.survival.traps)
  end)

  it("keeps every patrol node within a cell of the refuge's, so the engine moves them while the Surveyor is home", function()
    -- An exterior cell is 8192 units, 117.04 m; the refuge stands mid-cell.
    local half = 8192 / 69.99125109 / 2
    for _, p in ipairs(def.layout.patrols) do
      for j, n in ipairs(p.nodesM) do
        assert.is_true(math.abs(n[1]) < 3 * half and math.abs(n[2]) < 3 * half, p.id .. " node " .. j)
      end
    end
  end)
end)

describe("the monitor station's two base marks", function()
  local def
  before_each(function() def = station() end)

  it("offers the lower gate and the station's pillar, in register order", function()
    local ids = {}
    for i, c in ipairs(BC.candidates(def)) do ids[i] = c.id .. ":" .. c.place end
    assert.are.same({ "B71:lowergate", "B72:pillar" }, ids)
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

  it("trades the light for the grades: the pillar grades one more mark GOOD, neither grades all five", function()
    local rows = BC.compare(def)
    local gate, pillar = rows[1], rows[2]
    assert.is_true(gate.protected and not pillar.protected)
    assert.are.same({ 2, 3 }, { gate.goodCount, pillar.goodCount })
    assert.is_true(gate.fenceWorstHMm > pillar.fenceWorstHMm)
    for _, r in ipairs(rows) do assert.is_true(r.goodCount < #def.points, r.id) end
    local out = S.distH(BC.find(def, "B72").markM, def.clearing.centerM) - def.clearing.penumbraRadiusM
    assert.is_true(out > 100, "pillar " .. out)
  end)

  it("completes from both marks, the records seen and the debrief naming the other mark", function()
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
      assert.are.equal(case.baseId == "B71" and "B72" or "B71", other.id)
      local pl = state.report.planning
      assert.are.same({ "unchosen", other.id, case.baseId }, { pl.status, pl.baseId, pl.chosenBaseId })
      assert.are.same({ "S71", "S72", "S73" }, Tr.seenIds(run, state.truths), case.baseId)
      assert.are.same({ seen = 3, total = 3, all = true, loreId = "STATION_RECORDS", puzzle = true, solved = false },
        state.report.truths)
      local v = D.view(state.report, run, "masc", campaign.texts)
      assert.are.equal("report.station.title", v.title.key)
      -- C6.6: what they mean is not said until the player has worked it out.
      assert.are.equal("report.station.open", v.right[#v.right].key)
    end
  end)
end)

describe("the monitor station's records", function()
  local def
  before_each(function() def = station() end)

  it("puts each record beyond the fence, within sight of a fence corner and clear of the marks", function()
    local tr = def.truths
    assert.are.equal("waking", tr.kind)
    assert.are.equal("STATION_RECORDS", tr.loreId)
    assert.are.equal(3, #tr.sites)
    for _, s in ipairs(tr.sites) do
      local nearest, at = math.huge, nil
      for _, p in ipairs(def.points) do
        local d = S.distH(s.positionM, p.markM)
        if d < nearest then nearest, at = d, p.id end
      end
      assert.is_true(nearest <= tr.sightRadiusM, s.id .. " " .. nearest)
      assert.is_truthy(({ H02 = true, H03 = true, H04 = true })[at], s.id .. " nearest " .. at)
      assert.is_true(s.positionM[1] > H.point(def, at).markM[1], s.id .. " east of " .. at)
      for _, c in ipairs(BC.candidates(def)) do
        assert.is_true(S.dist3(s.positionM, c.markM) >= 4, s.id .. " near " .. c.id)
      end
    end
  end)

  it("sees nothing from the controls, which lie out of sight of every record", function()
    local state = H.surveying(def)
    for _, id in ipairs({ "H01", "H05" }) do assert.is_true(H.observe(state, def, id).ok) end
    assert.are.equal(0, state.truths.count)
  end)

  it("tells each record with its own HUD line", function()
    local state = H.surveying(def)
    local e = H.hasEvent(H.run(state, def, 0.5, 10, { X = H.point(def, "H03").markM }), "TRUTH_SEEN")
    assert.are.same({ "waking", "S71", 1, 3 }, { e.truth, e.siteId, e.n, e.total })
  end)

  it("keeps the creatures' patrols, spawns and traps within the definition's own rules", function()
    for _, id in ipairs({ "B71", "B72" }) do
      local ok, errs = V.validate(BC.apply(def, id))
      assert.is_true(ok, id .. " " .. (errs and table.concat(errs, "\n") or ""))
    end
  end)
end)

describe("mission 7 in the campaign (C4.4)", function()
  it("is listed after the orchard, built, and keeps the station's records after it (C4.5b)", function()
    local m = C.MISSIONS[7]
    assert.are.equal("station-07", m.id)
    assert.are.equal(7, m.number)
    assert.is_nil(m.built)
    assert.are.same({ "STATION_RECORDS", "UNCLES_JOB" }, C.LORE["station-07"])
    assert.are.equal("station-07", C.next({ missionIndex = 6 }).id, "handed over after the orchard")
    assert.are.equal("boundary-08", C.next({ missionIndex = 7 }).id, "C4.7b: the old boundary follows it")
    assert.are.equal("report.station.truth", m.texts.truthKey)
  end)

  it("names both candidate marks and the fence corners in its briefing, in both languages (MS01)", function()
    for _, lang in ipairs({ "en", "pt_BR" }) do
      local body = strings(lang)["story.station.briefing.body"]
      for _, id in ipairs({ "B71", "B72", "H02", "H04" }) do
        assert.is_truthy(body:find(id, 1, true), lang .. " " .. id)
      end
    end
  end)

  it("has each record's title, text and HUD line, the lore entry and the debrief line, in both languages", function()
    for _, lang in ipairs({ "en", "pt_BR" }) do
      local t = strings(lang)
      for _, s in ipairs(station().truths.sites) do
        for _, part in ipairs({ "title", "text", "seen" }) do
          assert.is_truthy(t["story.truth." .. s.id .. "." .. part], lang .. " " .. s.id .. " " .. part)
        end
      end
      for _, key in ipairs({ "lore.STATION_RECORDS.title", "lore.STATION_RECORDS.text", "report.station.truth" }) do
        assert.is_truthy(t[key], lang .. " " .. key)
      end
    end
  end)
end)

describe("mission 7's texts (spoilers, MS10)", function()
  local function missionText(key)
    if key:match("^basechoice%.place%.") then
      return key == "basechoice.place.lowergate" or key == "basechoice.place.pillar"
    end
    return key:match("%.station%.") or key:match("^story%.clue%.K7%d%.") or key:match("^story%.truth%.S7%d%.")
      or key:match("^story%.puzzle%.")
      or key:match("^lore%.STATION_RECORDS%.")
  end

  it("has every text in both languages, naming neither the Surveyor nor telling of White Dover attacks", function()
    -- The Waking's cause is this mission's to tell; the White Dovers' own
    -- lines and earlier attacks are mission 8's; the rest is mission 10's.
    local banned = { "Luan", "genocid", "soldier", "soldado", "raid", "ataque", "attack", "outsider", "forasteir" }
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
      -- name, briefing, closing, report title, truth line, 2 places, 6 clue
      -- keys (K73, C7.7), 9 record keys, 3 lore keys, the open truth line, the puzzle's 11
      assert.are.equal(37, seen, lang .. " mission 7 keys")
    end
  end)

  it("tells the truth the campaign gives it: pollution killed them, they are still dead, and the sun", function()
    local words = { en = { "Pollution", "still dead", "sun" }, pt_BR = { "poluição", "Continuam mortos", "sol" } }
    for _, lang in ipairs({ "en", "pt_BR" }) do
      local lore = strings(lang)["lore.STATION_RECORDS.solved"]
      for _, w in ipairs(words[lang]) do assert.is_truthy(lore:find(w, 1, true), lang .. " " .. w) end
    end
  end)
end)

describe("the records put together (C6.6, MS11, MS12)", function()
  local Pz = require("domain.puzzle")
  local J = require("domain.journal")
  local HUD = require("domain.hud")
  local RIGHT = { "S71", "S72", "S73" }
  local def, X
  before_each(function() def = station() X = def.base.markM end)

  local n = 0
  local function solve(state, order)
    n = n + 1
    return M.command(state, def, { missionId = def.missionId, epoch = state.epoch, id = "solve" .. n, action = "SOLVE",
                                   order = order }, { X = X })
  end
  local function see(state, count)
    local events = {}
    for i = 1, count do
      local s = def.truths.sites[i].positionM
      for _, e in ipairs(M.update(state, def, { dt = 0.1, X = { s[1] - 5, s[2], s[3] } })) do events[#events + 1] = e end
    end
    return events
  end
  local function entryOf(state, id, solved)
    local list = J.entries(def, {}, { truths = state.truths, solved = solved, lore = { "STATION_RECORDS" } })
    return J.select(list, id)
  end

  it("offers them once the third is seen, and says so once", function()
    local state = M.new(def)
    see(state, 2)
    assert.is_false(Pz.offered(def, state.truths))
    assert.is_nil(entryOf(state, "S71").puzzle)
    assert.are.equal("NOT_OFFERED", solve(state, RIGHT).reason)
    local e = H.hasEvent(see(state, 3), "PUZZLE_READY")
    assert.are.same({ "story.puzzle.waking.ready", {} }, { HUD.eventMessage(e) })
    assert.is_falsy(H.hasEvent(see(state, 3), "PUZZLE_READY"))
    for _, id in ipairs(RIGHT) do
      assert.is_truthy(entryOf(state, id).puzzle, id)
      assert.are.same({ "story.truth." .. id .. ".text" }, entryOf(state, id).textKeys)
    end
  end)

  it("keeps the right cards of a wrong order, returns the others and gives one hint", function()
    local p = Pz.start(def)
    assert.are.same({ "S73", "S71", "S72" }, p.cards)
    -- S71, S73, S72: the first is right.
    assert.is_nil(Pz.put(p, 2))
    assert.is_nil(Pz.put(p, 2), "the same card twice")
    assert.is_nil(Pz.put(p, 1))
    assert.is_false(Pz.put(p, 3))
    assert.are.same({ "S71" }, p.placed)
    assert.are.equal("S72", p.hint)
    assert.is_false(Pz.back(p), "the right card stays")
    -- One put down and taken back; then the right order.
    assert.is_nil(Pz.put(p, 1))
    assert.is_nil(p.hint)
    assert.is_true(Pz.back(p))
    assert.is_nil(Pz.put(p, 3))
    assert.is_true(Pz.put(p, 1))
    assert.are.same(RIGHT, p.placed)
    assert.is_true(p.solved)
    assert.is_nil(Pz.put(p, 1))
    assert.is_false(Pz.back(p))
    -- Every other order gives a hint, and every order ends in the right one.
    for _, order in ipairs({ { 1, 2, 3 }, { 1, 3, 2 }, { 3, 1, 2 }, { 3, 2, 1 }, { 2, 1, 3 } }) do
      local q = Pz.start(def)
      for _, c in ipairs(order) do Pz.put(q, c) end
      assert.is_false(q.solved)
      assert.is_truthy(q.hint)
      for _, c in ipairs({ 2, 3, 1 }) do Pz.put(q, c) end
      assert.is_true(q.solved)
    end
  end)

  it("says what they mean once solved: the records, the debrief and the lore entry, over a restore and a load", function()
    local state = complete(def)
    assert.are.equal("WRONG_ORDER", solve(state, { "S73", "S71", "S72" }).reason)
    local r = solve(state, RIGHT)
    assert.is_true(r.ok)
    assert.is_truthy(H.hasEvent(r.events, "PUZZLE_SOLVED", "truth", "waking"))
    assert.are.equal("ALREADY_SOLVED", solve(state, RIGHT).reason)
    local v = D.view(state.report, def, "masc", entry().texts)
    assert.are.equal("report.station.truth", v.right[#v.right].key)
    assert.are.same({ "story.truth.S72.text", "story.puzzle.waking.conclusion" }, entryOf(state, "S72").textKeys)
    assert.is_nil(entryOf(state, "S72").puzzle)
    M.restoreCheckpoint(state, def)
    assert.is_true(state.truths.solved)
    assert.is_true(assert(M.load(def, M.save(state))).truths.solved)
  end)

  local function delivered(solved)
    local camp = C.new({ startMissionId = "station-07", resume = true })
    local state = complete(def)
    if solved then assert.is_true(solve(state, RIGHT).ok) end
    assert.is_true(C.deliver(camp, state).ok)
    return camp
  end

  it("can be left undone, and done later in the basement or on another mission", function()
    local camp = delivered(false)
    local lore = J.lore("STATION_RECORDS", camp.solved)
    assert.are.same({ "lore.STATION_RECORDS.text" }, lore.textKeys)
    assert.are.equal("station-07", lore.puzzle.missionId)
    assert.are.equal("WRONG_ORDER", C.solve(camp, "STATION_RECORDS", { "S72", "S71", "S73" }).reason)
    assert.are.equal("NOT_OFFERED", C.solve(camp, "OLD_LINES", RIGHT).reason)
    camp = assert(C.load(C.save(camp)))
    assert.is_nil(camp.solved.STATION_RECORDS)
    assert.is_true(C.solve(camp, "STATION_RECORDS", RIGHT).ok)
    assert.are.equal("ALREADY_SOLVED", C.solve(camp, "STATION_RECORDS", RIGHT).reason)
    camp = assert(C.load(C.save(camp)))
    lore = J.lore("STATION_RECORDS", camp.solved)
    assert.are.same({ "lore.STATION_RECORDS.solved" }, lore.textKeys)
    assert.is_nil(lore.puzzle)
    local inJournal = {}
    for _, e in ipairs(C.journal(camp)) do inJournal[e.id] = e.textKeys end
    assert.are.same({ "lore.STATION_RECORDS.solved" }, inJournal["lore.STATION_RECORDS"])
  end)

  it("stays solved from the mission to the campaign; a save from before it has read the conclusion", function()
    assert.is_true(delivered(true).solved.STATION_RECORDS)
    local old = C.save(delivered(false))
    old.solved = nil
    assert.is_true(assert(C.load(old)).solved.STATION_RECORDS)
    old.lore = {}
    old.solved = nil
    assert.are.same({}, assert(C.load(old)).solved)
  end)

  it("never states the conclusion before it is worked out (MS12)", function()
    local banned = { en = { "still dead", "not alive", "dead insects", "killed", "pollution", "finishes" },
                     pt_BR = { "continuam mortos", "não estão vivos", "insetos mortos", "matou", "poluição", "termina" } }
    for lang, words in pairs(banned) do
      local t = strings(lang)
      local keys = { "report.station.open", "lore.STATION_RECORDS.text", "story.puzzle.waking.ready" }
      for _, id in ipairs(RIGHT) do
        for _, part in ipairs({ "title", "text", "seen" }) do keys[#keys + 1] = "story.truth." .. id .. "." .. part end
      end
      for _, k in ipairs(keys) do
        for _, w in ipairs(words) do assert.is_falsy(t[k]:lower():find(w, 1, true), lang .. " " .. k .. " says " .. w) end
      end
    end
  end)

  it("is checked in the definition: every site once, the cards not in order", function()
    for _, c in ipairs({ { "cards", { "S71", "S72" }, "truths.puzzle.cards: every site once" },
                         { "order", { "S71", "S72", "S72" }, "truths.puzzle.order: every site once" },
                         { "cards", RIGHT, "truths.puzzle.cards: already in order" } }) do
      local bad = station()
      bad.truths.puzzle[c[1]] = c[2]
      local ok, errs = V.validate(bad)
      assert.is_falsy(ok)
      assert.is_truthy(table.concat(errs, "\n"):find(c[3], 1, true), c[3])
    end
  end)
end)
