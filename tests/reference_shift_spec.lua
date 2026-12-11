-- M5.3: the reference-shift fixture (specs/survey-model.md, "reference
-- bias"; specs/field-mission.md F10). The same survey run twice, once with
-- B01's register as the fixture has it and once with it 2 m out to the east:
-- every reported coordinate moves 2 m east, and nothing the survey measures
-- (baselines, precision, classes, the fence line, the planning comparison,
-- the debrief) changes. A precise survey still inherits its reference.
local M = require("domain.mission")
local D = require("domain.debrief")
local U = require("domain.util")
local H = require("tests.helpers")

local ORDER = { "P01", "P02", "P03", "P04", "P05" }
local SHIFT = { 2, 0, 0 }

-- The fixture with B01 registered SHIFT away.
local function shifted(def)
  local d = U.deepcopy(def)
  for i = 1, 3 do d.base.registeredM[i] = d.base.registeredM[i] + SHIFT[i] end
  return d
end

local function run(def)
  local state = H.surveying(def)
  M.command(state, def, H.cmd(state, "CHOOSE_PROTAGONIST", "fem"), { X = def.base.markM })
  for _, id in ipairs(ORDER) do assert.is_true(H.observe(state, def, id).ok, id) end
  local r = M.command(state, def, H.cmd(state, "SUBMIT"), { X = def.base.markM })
  assert.is_true(r.ok, r.reason)
  return r.report
end

describe("reference shift", function()
  local def, shift, a, b
  setup(function()
    def = H.def()
    shift = shifted(def)
    a, b = run(def), run(shift)
  end)

  it("moves every reported coordinate by the register's shift", function()
    assert.are.equal(#ORDER, #a.observations)
    for i, o in ipairs(a.observations) do
      local s = b.observations[i]
      assert.are.equal(o.pointId, s.pointId)
      for k = 1, 3 do H.near(s.groundM[k] - o.groundM[k], SHIFT[k], 1e-9, o.pointId .. " axis " .. k) end
    end
    -- P01 is the spec's worked example: [1030, 2040, 100] becomes [1032, 2040, 100].
    assert.are.same({ 1032, 2040, 100 }, b.observations[1].groundM)
  end)

  it("keeps every baseline, precision and class", function()
    for i, o in ipairs(a.observations) do
      local s = b.observations[i]
      assert.are.same({ o.baseId, o.baselineM, o.H, o.V, o.class }, { s.baseId, s.baselineM, s.H, s.V, s.class })
    end
    assert.are.same({ a.worstHMm, a.worstVMm, a.longestBaselineM, a.goodCount, a.completionPct },
                    { b.worstHMm, b.worstVMm, b.longestBaselineM, b.goodCount, b.completionPct })
  end)

  it("keeps the fence line, the planning comparison and the consequences", function()
    H.near(b.fenceLine.lengthM, a.fenceLine.lengthM, 1e-9, "fence")
    H.near(b.fenceLine.lengthM, def.boundaryLine.expectedLengthM, H.M_TOL, "fence vs fixture")
    assert.are.equal(a.fenceLine.worstHMm, b.fenceLine.worstHMm)
    assert.are.same(a.planning, b.planning)
    assert.are.same(a.consequences, b.consequences)
    assert.are.equal("REFERENCE_BIAS", b.consequences[2])
  end)

  it("gives the same debrief, which shows no coordinate", function()
    assert.are.same(D.view(a, def), D.view(b, shift))
  end)
end)
