-- Mission 8, the old boundary (C4.6, specs/boundary.md): its definition,
-- the choice between its two candidate base marks, the contradictions it
-- shows and its texts.
local Sky = require("domain.sky")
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
local Su = require("domain.suspicion")

local function boundary() return U.deepcopy(require("domain.fixtures.boundary_08")) end

local function strings(lang)
  local f = assert(io.open("content/l10n/DS/" .. lang .. ".yaml", "rb"))
  local entries = L.parse(f:read("*a"), lang)
  f:close()
  return entries
end

local function entry()
  for _, m in ipairs(C.MISSIONS) do if m.id == "boundary-08" then return m end end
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
  -- C6.7: the old line, which nobody asked for and the report waits for.
  for _, p in ipairs(def.suspicion.points) do
    local r = H.observe(state, def, p.id)
    assert(r.ok, p.id .. " " .. tostring(r.reason))
  end
  local s = M.command(state, def, H.cmd(state, "SUBMIT"), { X = B })
  assert(s.ok, s.reason)
  return state
end

describe("mission 8 definition", function()
  local def
  before_each(function() def = boundary() end)

  it("generated Lua table equals the JSON source exactly", function()
    local f = assert(io.open("specs/fixtures/boundary-08.json", "rb"))
    local decoded = json.decode(f:read("*a"))
    f:close()
    local ok, why = H.deepEqual(decoded, require("domain.fixtures.boundary_08"))
    assert.is_true(ok, why)
  end)

  it("passes content validation", function()
    local ok, errs = V.validate(def)
    assert.is_true(ok, errs and table.concat(errs, "\n"))
  end)

  it("grades its golden cases from the crossroads B81", function()
    for i, c in ipairs(def.goldenCases) do
      local label = c.label or ("goldenCases[" .. i .. "]")
      local base = { id = def.base.id, markM = def.base.markM, rangeM = def.base.rangeM, active = c.active }
      local r = S.grade({ base }, c.offsetM, c.coverClass, def.quality)
      assert.are.equal(c.expected, r.status, label)
    end
  end)

  it("reduces J01 to the same ground from both candidates", function()
    for _, c in ipairs(def.reductionCases) do
      for _, cand in ipairs(BC.candidates(def)) do
        local g = S.reduce(c.markM, cand.registeredM, cand.markM, c.antennaHeightM)
        for k = 1, 3 do H.near(g[k], c.expectedGroundM[k], H.M_TOL, c.label .. " via " .. cand.id) end
      end
    end
  end)

  it("puts the fence corners under the hedgerow (cover 1) and the controls and candidates in the open", function()
    for _, id in ipairs({ "J02", "J03", "J04" }) do
      assert.are.equal(1, S.coverAt(def, H.point(def, id).markM, id), id)
    end
    for _, id in ipairs({ "J01", "J05" }) do
      assert.are.equal(0, S.coverAt(def, H.point(def, id).markM, id), id)
    end
    for _, c in ipairs(BC.candidates(def)) do
      assert.are.equal(0, S.coverAt(def, c.markM), c.id)
    end
  end)

  it("fields two winged mutants, a pack of ants, a fly, two termites and a cockroach from Medium, another pack and a termite from Hard", function()
    local function species(level)
      local out = {}
      for _, id in ipairs(P.population(def, level)) do out[#out + 1] = P.species(def, id) end
      table.sort(out)
      return table.concat(out, ",")
    end
    assert.are.equal("", species("easy"))
    assert.are.equal("cockroach,fly,mutant-ant,mutant-ant,termite,termite,winged-mutant,winged-mutant", species("medium"))
    assert.are.equal("cockroach,fly,mutant-ant,mutant-ant,mutant-ant,mutant-ant,termite,termite,termite,winged-mutant,winged-mutant",
      species("hard"))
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

describe("the old boundary's two base marks", function()
  local def
  before_each(function() def = boundary() end)

  it("offers the crossroads and the old boundary stone, in register order", function()
    local ids = {}
    for i, c in ipairs(BC.candidates(def)) do ids[i] = c.id .. ":" .. c.place end
    assert.are.same({ "B81:crossroads", "B82:boundarystone" }, ids)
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

  it("trades the light for the grades: the stone grades one more mark GOOD, neither grades all five", function()
    local rows = BC.compare(def)
    local cross, stone = rows[1], rows[2]
    assert.is_true(cross.protected and not stone.protected)
    assert.are.same({ 2, 3 }, { cross.goodCount, stone.goodCount })
    assert.is_true(cross.fenceWorstHMm > stone.fenceWorstHMm)
    for _, r in ipairs(rows) do assert.is_true(r.goodCount < #def.points, r.id) end
    local out = S.distH(BC.find(def, "B82").markM, def.clearing.centerM) - def.clearing.penumbraRadiusM
    assert.is_true(out > 100, "stone " .. out)
  end)

  it("completes from both marks, the contradictions seen and the debrief naming the other mark", function()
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
      assert.are.equal(case.baseId == "B81" and "B82" or "B81", other.id)
      local pl = state.report.planning
      assert.are.same({ "unchosen", other.id, case.baseId }, { pl.status, pl.baseId, pl.chosenBaseId })
      assert.are.same({ "S81", "S82", "S83" }, Tr.seenIds(run, state.truths), case.baseId)
      assert.are.same({ seen = 3, total = 3, all = true, loreId = "OLD_LINES" }, state.report.truths)
      local v = D.view(state.report, run, "masc", campaign.texts)
      assert.are.equal("report.boundary.title", v.title.key)
      assert.are.equal("report.boundary.truth", v.right[#v.right].key)
    end
  end)
end)

describe("the old boundary's contradictions", function()
  local def
  before_each(function() def = boundary() end)

  it("puts each contradiction beyond the wall, within sight of a fence corner and clear of the marks", function()
    local tr = def.truths
    assert.are.equal("contradictions", tr.kind)
    assert.are.equal("OLD_LINES", tr.loreId)
    assert.are.equal(3, #tr.sites)
    for _, s in ipairs(tr.sites) do
      local nearest, at = math.huge, nil
      for _, p in ipairs(def.points) do
        local d = S.distH(s.positionM, p.markM)
        if d < nearest then nearest, at = d, p.id end
      end
      assert.is_true(nearest <= tr.sightRadiusM, s.id .. " " .. nearest)
      assert.is_truthy(({ J02 = true, J03 = true, J04 = true })[at], s.id .. " nearest " .. at)
      assert.is_true(s.positionM[1] > H.point(def, at).markM[1], s.id .. " east of " .. at)
      for _, c in ipairs(BC.candidates(def)) do
        assert.is_true(S.dist3(s.positionM, c.markM) >= 4, s.id .. " near " .. c.id)
      end
    end
  end)

  it("sees nothing from the controls, which lie out of sight of every site", function()
    local state = H.surveying(def)
    for _, id in ipairs({ "J01", "J05" }) do assert.is_true(H.observe(state, def, id).ok) end
    assert.are.equal(0, state.truths.count)
  end)

  it("sights nothing while the Surveyor is still indoors, though B82 stands within sight of S81 (C4.7b)", function()
    -- In the basement the engine puts the Surveyor at the base mark; from
    -- B82 that is 22.7 m from S81, inside the sight radius.
    local run = BC.apply(def, "B82")
    local s81 = run.truths.sites[1].positionM
    assert.are.equal("S81", run.truths.sites[1].id)
    assert.is_true(S.distH(run.base.markM, s81) < run.truths.sightRadiusM)
    local state = M.new(run)
    local e = M.update(state, run, { dt = 0.5, X = run.base.markM, indoors = true })
    assert.is_nil(H.hasEvent(e, "TRUTH_SEEN"))
    assert.are.equal(0, state.truths.count)
    e = M.update(state, run, { dt = 0.5, X = run.base.markM })
    assert.are.same({ "contradictions", "S81" }, { H.hasEvent(e, "TRUTH_SEEN").truth, H.hasEvent(e, "TRUTH_SEEN").siteId })
  end)

  it("tells each contradiction with its own HUD line", function()
    local state = H.surveying(def)
    local e = H.hasEvent(H.run(state, def, 0.5, 10, { X = H.point(def, "J03").markM }), "TRUTH_SEEN")
    assert.are.same({ "contradictions", "S81", 1, 3 }, { e.truth, e.siteId, e.n, e.total })
  end)

  it("keeps the creatures' patrols, spawns and traps within the definition's own rules", function()
    for _, id in ipairs({ "B81", "B82" }) do
      local ok, errs = V.validate(BC.apply(def, id))
      assert.is_true(ok, id .. " " .. (errs and table.concat(errs, "\n") or ""))
    end
  end)
end)

describe("mission 8 in the campaign (C4.6)", function()
  it("is listed after the station, built, and keeps the old lines after it (C4.7b)", function()
    local m = C.MISSIONS[8]
    assert.are.equal("boundary-08", m.id)
    assert.are.equal(8, m.number)
    assert.is_nil(m.built)
    assert.are.same({ "OLD_LINES" }, C.LORE["boundary-08"])
    assert.are.equal("boundary-08", C.next({ missionIndex = 7 }).id, "handed over after the station")
    assert.are.equal("breach-09", C.next({ missionIndex = 8 }).id, "C5.4b: the breach follows it")
    assert.are.equal("report.boundary.truth", m.texts.truthKey)
  end)

  it("names both candidate marks and the fence corners in its briefing, in both languages (BD01)", function()
    for _, lang in ipairs({ "en", "pt_BR" }) do
      local body = strings(lang)["story.boundary.briefing.body"]
      for _, id in ipairs({ "B81", "B82", "J02", "J04" }) do
        assert.is_truthy(body:find(id, 1, true), lang .. " " .. id)
      end
    end
  end)

  it("has each site's title, text and HUD line, the lore entry and the debrief line, in both languages", function()
    for _, lang in ipairs({ "en", "pt_BR" }) do
      local t = strings(lang)
      for _, s in ipairs(boundary().truths.sites) do
        for _, part in ipairs({ "title", "text", "seen" }) do
          assert.is_truthy(t["story.truth." .. s.id .. "." .. part], lang .. " " .. s.id .. " " .. part)
        end
      end
      for _, key in ipairs({ "lore.OLD_LINES.title", "lore.OLD_LINES.text", "report.boundary.truth" }) do
        assert.is_truthy(t[key], lang .. " " .. key)
      end
    end
  end)
end)

describe("mission 8's texts (spoilers, BD10)", function()
  local function missionText(key)
    if key:match("^basechoice%.place%.") then
      return key == "basechoice.place.crossroads" or key == "basechoice.place.boundarystone"
    end
    return key:match("%.boundary%.") or key:match("^story%.clue%.K8%d%.") or key:match("^story%.truth%.S8%d%.")
      or key:match("^lore%.OLD_LINES%.") or key:match("%.oldline")
  end

  it("has every text in both languages, naming neither the Surveyor nor a soldier, nor telling of the morning raid", function()
    -- The White Dovers' lines and their earlier attacks are this mission's to
    -- tell; who carried them out, and the morning raid, are mission 10's.
    local banned = { "Luan", "genocid", "soldier", "soldado", "raid", "incurs", "morning", "manhã", "amanhecer", "dawn" }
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
      -- keys, 9 site keys, 2 lore keys, 2 report lines on the drive;
      -- C6.7: the old line's 11 of the story and 3 of the report
      assert.are.equal(38, seen, lang .. " mission 8 keys")
    end
  end)

  it("tells the truth the campaign gives it: the line was moved, the houses left outside, the people driven out", function()
    local words = { en = { "moved the line in", "outside", "driven out" }, pt_BR = { "puxou a linha para dentro", "de fora", "expulsas" } }
    for _, lang in ipairs({ "en", "pt_BR" }) do
      local lore = strings(lang)["lore.OLD_LINES.text"]
      for _, w in ipairs(words[lang]) do assert.is_truthy(lore:find(w, 1, true), lang .. " " .. w) end
    end
  end)
end)

describe("the flea behind the ear (C6.7, BD11, BD12)", function()
  local HUD = require("domain.hud")
  local Pl = require("domain.plan")
  local J = require("domain.journal")
  local def
  before_each(function() def = boundary() end)

  local function observeAll(state, d, list)
    local out = {}
    for _, p in ipairs(list) do
      local r = H.observe(state, d, p.id)
      assert.is_true(r.ok, p.id .. " " .. tostring(r.reason))
      for _, e in ipairs(r.events) do out[#out + 1] = e end
    end
    return out
  end
  local function submit(state, d)
    return M.command(state, d, H.cmd(state, "SUBMIT"), { X = d.base.markM })
  end
  local function markIds(state, d)
    local ids = {}
    for _, m in ipairs(Pl.map(state, d).marks) do ids[#ids + 1] = m.id end
    return table.concat(ids, " ")
  end

  it("grades both old marks GOOD from either base, with the line and the land as the definition says", function()
    for _, case in ipairs(def.suspicion.expected) do
      local run = BC.apply(def, case.baseId)
      for _, row in ipairs(case.points) do
        local p = S.findPoint(run, row.pointId)
        local r = S.grade({ { id = run.base.id, markM = run.base.markM, rangeM = run.base.rangeM, active = true } },
          p.markM, S.coverAt(run, p.markM, p.id), run.quality)
        assert.are.equal(row.expected, r.status, case.baseId .. " " .. p.id)
        H.near(r.H, row.expectedMm[1], H.MM_TOL, p.id .. " H")
        H.near(r.V, row.expectedMm[2], H.MM_TOL, p.id .. " V")
      end
    end
    local length, land = Su.figures(def)
    H.near(length, def.suspicion.expectedLengthM, H.M_TOL, "old line")
    H.near(land, def.suspicion.expectedLandM2, 0.01, "land")
    assert.are.equal("222.20 1.12", ("%.2f %.2f"):format(length, land / 10000))
    -- The land takes in the ditch, the well and the hamlet.
    for _, p in ipairs({ def.truths.sites[1].positionM, def.truths.sites[2].positionM, def.layout.hamletM }) do
      assert.is_true(S.inPolygon(p[1], p[2], def.suspicion.landEN), table.concat(p, ","))
    end
  end)

  it("keeps the holes only holes until the job is done and every site seen", function()
    local state = H.surveying(def)
    local X = S.findPoint(def, "J07").markM
    assert.is_nil(M.surveyAction(state, def, X))
    assert.are.equal("NO_TARGET", H.observe(state, def, "J07").reason)
    assert.are.equal("J01 J02 J03 J04 J05", markIds(state, def))
    observeAll(state, def, { def.points[1], def.points[2], def.points[3], def.points[4] })
    assert.is_false(state.suspicion.raised)
    assert.are.equal(3, state.suspicion.thoughts)
    assert.are.equal("J05", select(2, HUD.pending(state, def)).ids)
  end)

  it("thinks once after each site, whichever comes first, then cannot go home", function()
    local state = H.surveying(def)
    local seen, n = {}, 0
    local function watch(X, seconds)
      for _, e in ipairs(H.run(state, def, seconds, 10, { X = X })) do
        if e.type == "TRUTH_SEEN" then seen[#seen + 1] = e.siteId end
        if e.type == "SUSPICION_GREW" then
          n = n + 1
          assert.are.equal(#seen, e.n, "after its site")
          assert.are.same({ "story.oldline.thought." .. n, {} }, { HUD.eventMessage(e) })
        end
      end
    end
    for _, id in ipairs({ "J04", "J02", "J03", "J04" }) do watch(H.point(def, id).markM, 0.5) end
    assert.are.same({ "S83", "S82", "S81" }, seen)
    assert.are.equal(3, n)
    -- The fifth mark: the job done, the flea, and nothing said of going back.
    local events = {}
    for _, p in ipairs(def.points) do
      local X = p.markM
      assert.is_true(M.command(state, def, H.cmd(state, "OBSERVE", p.id), { X = X }).ok)
      for _, e in ipairs(H.run(state, def, Sky.dwellAt(def, p.id) + 0.1, 30, { X = X })) do events[#events + 1] = e end
    end
    local done, flea = H.hasEvent(events, "SUSPICION_JOB_DONE"), H.hasEvent(events, "SUSPICION_ITCHED")
    assert.are.equal("story.oldline.go", (HUD.eventMessage(H.hasEvent(events, "SUSPICION_RAISED"))))
    assert.are.equal("story.oldline.done", (HUD.eventMessage(done)))
    assert.are.equal("story.oldline.flea", (HUD.eventMessage(flea)))
    assert.is_nil(H.hasEvent(events, "RETURN_PROMPT"))
    assert.are.equal("SURVEY", state.phase)
    -- The marks, the list and the journal have the old line from now.
    assert.are.equal("J01 J02 J03 J04 J05 J06 J07", markIds(state, def))
    assert.are.equal("J06 J07", select(2, HUD.pending(state, def)).ids)
    local keys = {}
    for i, o in ipairs(Pl.objectives(state, def)) do keys[i] = o.key .. ":" .. o.status end
    assert.are.same({ "plan.objective.setup:DONE", "plan.objective.observe:DONE", "story.oldline.objective:CURRENT",
                      "plan.objective.submit:PENDING" }, keys)
    local entry = J.select(J.entries(def, {}, { truths = state.truths, suspicion = true }), J.SUSPICION)
    assert.are.same({ "suspicion", "story.oldline.title" }, { entry.id, entry.titleKey })
    -- The report waits, in the Surveyor's words.
    local r = submit(state, def)
    assert.are.equal("OLD_LINE_UNMEASURED", r.reason)
    assert.are.equal("story.oldline.unfinished", (HUD.commandMessage(def, r)))
  end)

  it("answers once both are measured, in either order, and files the same report", function()
    for _, baseId in ipairs({ "B81", "B82" }) do
      local run = BC.apply(def, baseId)
      local state = H.surveying(run)
      observeAll(state, run, run.points)
      local X = S.findPoint(run, "J07").markM
      assert.is_true(H.observe(state, run, "J07").ok)
      assert.is_false(state.suspicion.answered)
      X = S.findPoint(run, "J06").markM
      assert.is_true(M.command(state, run, H.cmd(state, "OBSERVE", "J06"), { X = X }).ok)
      local events = H.run(state, run, Sky.dwellAt(run, "J06") + 0.1, 30, { X = X })
      assert.are.equal("story.oldline.answer", (HUD.eventMessage(H.hasEvent(events, "SUSPICION_ANSWERED"))))
      assert.is_truthy(H.hasEvent(events, "RETURN_PROMPT"))
      assert.are.equal("RETURN", state.phase)
      local r = submit(state, run)
      assert.is_true(r.ok, r.reason)
      local rep = state.report
      assert.are.same({ 5, 100 }, { #rep.observations, rep.completionPct })
      H.near(rep.fenceLine.lengthM, run.boundaryLine.expectedLengthM, H.M_TOL, "the fence as before")
      assert.are.same({ 4, 1, 2 }, { rep.suspicion.houses, rep.suspicion.wells, #rep.suspicion.observations })
      local keys = {}
      for _, l in ipairs(D.view(rep, run, "masc", entry().texts).left) do keys[l.key] = l.args end
      assert.is_truthy(keys["report.oldline.heading"])
      assert.are.equal("J07", keys["report.point.oldline"].point)
      H.near(keys["report.oldline.length"].length, 222.2015, H.M_TOL, "length")
      H.near(keys["report.oldline.length"].ha, 1.12325, 1e-6, "ha")
      assert.are.equal(5, keys["report.completion"].required)
    end
  end)

  it("keeps the suspicion over a restore and a load, not the marks measured", function()
    local state = H.surveying(def)
    observeAll(state, def, def.points)
    assert.is_true(H.observe(state, def, "J06").ok)
    local loaded = assert(M.load(def, M.save(state)))
    assert.is_true(loaded.suspicion.raised)
    assert.is_truthy(loaded.observations.J06)
    M.restoreCheckpoint(state, def)
    assert.is_true(state.suspicion.raised)
    assert.are.equal("J01 J02 J03 J04 J05 J06 J07", select(2, HUD.pending(state, def)).ids)
    assert.are.equal("MISSING_POINTS", submit(state, def).reason)
    -- The old line first this time: nothing said twice, and the report files.
    for _, id in ipairs({ "J07", "J06" }) do assert.is_true(H.observe(state, def, id).ok) end
    assert.is_nil(H.hasEvent(observeAll(state, def, def.points), "SUSPICION_RAISED"))
    assert.are.equal("RETURN", state.phase)
    assert.is_true(submit(state, def).ok)
  end)

  it("reaches a save from before it whose job was already done", function()
    local state = H.surveying(def)
    observeAll(state, def, def.points)
    local old = M.save(state)
    old.suspicion, old.phase = nil, "RETURN"
    local loaded = assert(M.load(def, old))
    assert.are.same({ 3, false }, { loaded.suspicion.thoughts, loaded.suspicion.raised })
    local events = M.update(loaded, def, { dt = 0.1, X = def.base.markM })
    assert.is_truthy(H.hasEvent(events, "SUSPICION_RAISED"))
    assert.is_nil(H.hasEvent(events, "SUSPICION_GREW"))
    assert.are.equal("SURVEY", loaded.phase)
    -- One already filed keeps its report, without the part it never had.
    assert.is_nil(Su.summary(def, old.suspicion, old.observations))
  end)

  it("is checked in the definition", function()
    local function invalid(change, want)
      local d = boundary()
      change(d.suspicion, d)
      local ok, errs = V.validate(d)
      assert.is_falsy(ok)
      assert.is_truthy(table.concat(errs, "\n"):find(want, 1, true), want .. " in " .. table.concat(errs, "\n"))
    end
    invalid(function(s) s.points[1].id = "J05" end, "suspicion.points[1].id: missing or duplicate")
    invalid(function(s) s.points[2].markM = { 170, -90, 4 } end, "suspicion.points[2]: not on suspicion.lineM")
    invalid(function(s) s.points[1].markM = { 300, 132, 4 } end, "suspicion.points[1]: beyond the base's range")
    invalid(function(_, d) d.truths = nil end, "suspicion: needs truths")
  end)
end)
