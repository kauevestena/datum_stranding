local D = require("domain.debrief")
local M = require("domain.mission")
local H = require("tests.helpers")
local L = dofile("tools/check_l10n.lua")

local ORDER = { "P01", "P02", "P03", "P04", "P05" }

local function strings(lang)
  local f = assert(io.open("content/l10n/DS/" .. lang .. ".yaml", "rb"))
  local entries = L.parse(f:read("*a"), lang)
  f:close()
  return entries
end

describe("debrief", function()
  local def
  before_each(function() def = H.def() end)

  local function finish(opts, prepare)
    local state = H.surveying(def, opts)
    if prepare then prepare(state) end
    for _, id in ipairs(ORDER) do H.observe(state, def, id) end
    return M.command(state, def, H.cmd(state, "SUBMIT"), { X = def.base.markM }).report
  end

  local function find(lines, key)
    for _, l in ipairs(lines) do if l.key == key then return l end end
  end

  it("shows each accepted point with its kind, class, precision and baseline", function()
    local v = D.view(finish(), def)
    local rows = {}
    for _, l in ipairs(v.left) do
      if l.key:find("^report%.point%.") then rows[#rows + 1] = l end
    end
    assert.are.equal(5, #rows)
    for i, r in ipairs(rows) do
      local p = def.points[i]
      assert.are.equal("report.point." .. p.kind, r.key)
      assert.are.equal(p.id, r.args.point)
      assert.are.equal("B01", r.args.base)
      assert.is_truthy(r.sub.class:find("^plan%.class%."))
    end
    local c = find(v.left, "report.completion")
    assert.are.same({ accepted = 5, required = 5, pct = 100 }, c.args)
  end)

  it("shows the fence line, the worst values and the longest baseline from the report", function()
    local report = finish()
    local v = D.view(report, def)
    local fence = find(v.left, "report.fenceLine")
    assert.are.equal("P02–P03–P05", fence.args.line)
    H.near(fence.args.length, 110, H.M_TOL, "fence")
    H.near(fence.args.worstH, report.fenceLine.worstHMm, H.MM_TOL, "fence worst H")
    assert.are.same({ h = report.worstHMm, v = report.worstVMm }, find(v.left, "report.worst").args)
    local longest = find(v.left, "report.longest")
    H.near(longest.args.d, 192.353841, H.M_TOL, "longest")
    assert.are.equal("B01", longest.args.base)
  end)

  it("keeps time, difficulty and survival apart from precision", function()
    local report = finish({ difficulty = "hard" })
    report.activeSeconds, report.incapacitations = 754.6, 2
    report.difficultySeconds = { easy = 0.3, medium = 61, hard = 693.6, survival = 0 }
    report.lowestDifficulty = "medium"
    report.traps = { triggered = 1, disarmedByHand = 2, disarmedByShot = 3 }
    local v = D.view(report, def)
    assert.are.same({ min = 12, sec = 35 }, find(v.left, "report.time").args)
    assert.are.same({ n = 2 }, find(v.left, "report.incapacitations").args)
    local levels = {}
    for _, l in ipairs(v.left) do
      if l.key == "report.difficulty.row" then levels[#levels + 1] = l.sub.level .. "=" .. l.args.min .. ":" .. l.args.sec end
    end
    assert.are.same({ "difficulty.medium=1:1", "difficulty.hard=11:34" }, levels)
    assert.are.equal("difficulty.medium", find(v.left, "report.difficulty.lowest").sub.level)
    assert.are.same({ triggered = 1, hand = 2, shot = 3 }, find(v.left, "report.traps").args)
    assert.are.same({ rover = "report.yes", base = "report.yes" }, find(v.left, "report.kit").sub)
    assert.are.same({ found = 0, total = 4 }, find(v.left, "report.clues").args)
  end)

  it("explains the run's consequence first, then the reference bias", function()
    local v = D.view(finish(), def)
    local keys = {}
    for _, l in ipairs(v.right) do keys[#keys + 1] = l.key end
    assert.are.same({ "report.lesson", "report.consequence.LONGEST_BASELINE", "report.consequence.REFERENCE_BIAS",
      "report.planning", "report.closing", "story.closing" }, keys)
    local c = v.right[2].args
    assert.are.equal("P05", c.point)
    H.near(c.d, 192.353841, H.M_TOL, "far")
    assert.are.equal("P01", c.near)
    H.near(c.dNear, 50, H.M_TOL, "near")
    assert.is_true(c.h > c.hNear)

    local patch = D.view(finish(nil, function(s)
      M.command(s, def, H.cmd(s, "OBSERVE"), { X = { 120.5, 90, 8 } })
    end), def)
    assert.are.same({ point = "P04" }, patch.right[2].args)
    assert.are.equal("report.consequence.PATCH_OBSTRUCTION", patch.right[2].key)
    local range = D.view(finish(nil, function(s) M.update(s, def, { dt = 1 / 30, X = def.repeaterM }) end), def)
    assert.are.equal("report.consequence.OUT_OF_RANGE_FOOTPRINT", range.right[2].key)
    assert.are.same({ base = "B01", range = def.base.rangeM }, range.right[2].args)
  end)

  it("compares the run with the lost mark A01 as the fixture's planning case says", function()
    local v = D.view(finish(), def)
    local p = find(v.right, "report.planning").args
    local case = def.planningCases
    assert.are.equal(case.baseId, p.alt)
    assert.are.equal(case.expectedGoodCount, p.altGood)
    H.near(p.altLongest, case.expectedLongestBaselineM, H.M_TOL, "A01 longest")
    H.near(p.longest, case.fromRealBase.expectedLongestBaselineM, H.M_TOL, "B01 longest")
  end)

  it("closes with the White Dovers' message in the protagonist's form", function()
    local v = D.view(finish(), def, "fem")
    local c = find(v.right, "story.closing").args
    H.near(c.length, 110, H.M_TOL, "wire")
    assert.are.equal("fem", c.gender)
    assert.are.equal("other", find(D.view(finish(), def).right, "story.closing").args.gender)
    -- By default, the protagonist who delivered the report.
    local signed = finish()
    signed.protagonist = "masc"
    assert.are.equal("masc", find(D.view(signed, def).right, "story.closing").args.gender)
  end)

  it("uses only keys both string tables have", function()
    local tables = { en = strings("en"), pt_BR = strings("pt_BR") }
    local report = finish()
    local views = { D.view(report, def) }
    report.consequences = { "PATCH_OBSTRUCTION", "REFERENCE_BIAS" }
    views[#views + 1] = D.view(report, def)
    report.consequences = { "OUT_OF_RANGE_FOOTPRINT", "REFERENCE_BIAS" }
    report.kit = { roverReturned = false, baseOperational = false }
    for _, level in ipairs({ "easy", "medium", "hard", "survival" }) do report.difficultySeconds[level] = 1 end
    views[#views + 1] = D.view(report, def)
    for _, v in ipairs(views) do
      for _, list in ipairs({ { v.title }, v.left, v.right }) do
        for _, l in ipairs(list) do
          for lang, t in pairs(tables) do
            assert.is_not_nil(t[l.key], lang .. " " .. l.key)
            for _, k in pairs(l.sub or {}) do assert.is_not_nil(t[k], lang .. " " .. k) end
          end
        end
      end
    end
  end)
end)
