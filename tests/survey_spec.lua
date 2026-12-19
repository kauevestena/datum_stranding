local S = require("domain.survey")
local H = require("tests.helpers")

local function b01(def, active)
  return { id = def.base.id, markM = def.base.markM, registeredM = def.base.registeredM,
           rangeM = def.base.rangeM, active = active }
end

describe("survey rules", function()
  local def
  before_each(function() def = H.def() end)

  describe("goldenCases", function()
    it("replays every case within 0.001 m and 0.01 mm", function()
      for i, c in ipairs(def.goldenCases) do
        local label = c.label or ("goldenCases[" .. i .. "]")
        local r = S.grade({ b01(def, c.active) }, c.offsetM, c.coverClass, def.quality)
        assert.are.equal(c.expected, r.status, label)
        if c.expectedMm then
          H.near(r.H, c.expectedMm[1], H.MM_TOL, label .. " H")
          H.near(r.V, c.expectedMm[2], H.MM_TOL, label .. " V")
        end
        if c.expectedBaselineM then
          H.near(S.dist3(c.offsetM, def.base.markM), c.expectedBaselineM, H.M_TOL, label .. " baseline")
        end
      end
    end)

    it("passes exact boundaries and fails an epsilon beyond them", function()
      local q = def.quality
      assert.are.equal("GOOD", S.classify(1, 1.8, q))
      assert.are.equal("USABLE", S.classify(1 + 1e-9, 1.8, q))
      assert.are.equal("USABLE", S.classify(1, 1.8 + 1e-9, q))
      assert.are.equal("USABLE", S.classify(1.6, 2.8, q))
      assert.are.equal("LOW_QUALITY", S.classify(1.6 + 1e-9, 2.8, q))
      assert.are.equal("LOW_QUALITY", S.classify(1.6, 2.8 + 1e-9, q))
      local base = { b01(def, true) }
      assert.are.equal("GOOD", S.grade(base, { 250, 0, 0 }, 0, q).status)
      assert.are.equal("OUT_OF_RANGE", S.grade(base, { 250 + 1e-9, 0, 0 }, 0, q).status)
    end)

    it("counts a purely vertical baseline toward range", function()
      local base = { b01(def, true) }
      assert.are_not.equal("OUT_OF_RANGE", S.grade(base, { 0, 0, 250 }, 0, def.quality).status)
      assert.are.equal("OUT_OF_RANGE", S.grade(base, { 0, 0, 250.001 }, 0, def.quality).status)
    end)
  end)

  describe("cover", function()
    it("uses the last listed region, open by default", function()
      assert.are.equal(0, S.regionCover(def, { 0, 0, 0 }))          -- untagged
      assert.are.equal(1, S.regionCover(def, { 150, 130, 0 }))      -- forest
      assert.are.equal(0, S.regionCover(def, { 80, 85, 0 }))        -- weed-cut inside forest
      assert.are.equal(0, S.regionCover(def, { 125, 92, 0 }))       -- pump yard inside forest
    end)

    it("uses the point class within tolerance and the patch override", function()
      local p04 = H.point(def, "P04").markM
      assert.are.equal(0, S.coverAt(def, p04, "P04"))
      assert.are.equal(2, S.coverAt(def, { 120.5, 90, 8 }, "P04"))
      assert.are.equal(2, S.coverAt(def, { 120.6999, 90, 8 }, "P04"))
      assert.are.equal(0, S.coverAt(def, { 120.7001, 90, 8 }, "P04"))
      -- Exact boundary included: a patch radius equal to the distance.
      local patched = H.def()
      patched.obstructedPatch.centerM = { 120, 90, 8 }
      patched.obstructedPatch.radiusM = 0.5
      assert.are.equal(2, S.coverAt(patched, { 120.5, 90, 8 }, "P04"))
      assert.are.equal(1, S.coverAt(def, H.point(def, "P03").markM, "P03"))
    end)
  end)

  describe("reductionCases", function()
    it("replays every case", function()
      for _, c in ipairs(def.reductionCases) do
        local g = S.reduce(c.markM, c.registeredM, def.base.markM, c.antennaHeightM)
        for k = 1, 3 do H.near(g[k], c.expectedGroundM[k], H.M_TOL, c.label .. " [" .. k .. "]") end
      end
    end)

    it("leaves the ground result unchanged when antenna height changes consistently", function()
      local a = S.reduce({ 30, 40, 0 }, def.base.registeredM, def.base.markM, 1.8)
      local b = S.reduce({ 30, 40, 0 }, def.base.registeredM, def.base.markM, 2.1)
      for k = 1, 3 do H.near(a[k], b[k], H.M_TOL, "component " .. k) end
    end)
  end)

  describe("twoBaseCases", function()
    it("selects the shortest eligible baseline, ties by ascending ID", function()
      local tb = def.twoBaseCases
      local second = tb.secondBase
      local bases = { b01(def, true),
        { id = second.id, markM = second.markM, registeredM = second.registeredM, rangeM = second.rangeM, active = true } }
      for _, c in ipairs(tb.cases) do
        local base = S.selectBase(bases, c.positionM)
        assert.are.equal(c.expectedBase, base.id, table.concat(c.positionM, ","))
      end
      -- At [280,0,0] B01 is out of range: only B02 qualifies.
      assert.are.equal("OUT_OF_RANGE", S.grade({ bases[1] }, { 280, 0, 0 }, 0, def.quality).status)
      -- Listing order does not change the tie-break.
      local reversed = { bases[2], bases[1] }
      assert.are.equal("B01", S.selectBase(reversed, { 150, 0, 0 }).id)
    end)
  end)

  describe("planningCases", function()
    it("from A01 every point is GOOD with a 96.177 m longest baseline", function()
      local pc = def.planningCases
      local ids = {}
      for i, row in ipairs(pc.points) do ids[i] = row.pointId end
      local plan = S.planning(def, def.planningAlternative, ids)
      assert.are.equal(pc.baseId, plan.baseId)
      for i, row in ipairs(pc.points) do
        local got = plan.points[i]
        assert.are.equal(row.pointId, got.pointId)
        assert.are.equal(row.expected, got.class, row.pointId)
        H.near(got.baselineM, row.expectedBaselineM, H.M_TOL, row.pointId .. " baseline")
        H.near(got.H, row.expectedMm[1], H.MM_TOL, row.pointId .. " H")
        H.near(got.V, row.expectedMm[2], H.MM_TOL, row.pointId .. " V")
      end
      H.near(plan.longestBaselineM, pc.expectedLongestBaselineM, H.M_TOL, "longest")
      assert.are.equal(pc.expectedGoodCount, plan.goodCount)
      -- P02 is GOOD by 0.0012 mm (horizontal).
      H.near(1 - plan.points[2].H, 0.0012, 0.0001, "P02 margin")
    end)

    it("from B01 two points are GOOD with a 192.354 m longest baseline", function()
      local real = def.planningCases.fromRealBase
      local plan = S.planning(def, { id = real.baseId, markM = def.base.markM }, { "P01", "P02", "P03", "P04", "P05" })
      H.near(plan.longestBaselineM, real.expectedLongestBaselineM, H.M_TOL, "longest")
      assert.are.equal(real.expectedGoodCount, plan.goodCount)
    end)
  end)

  describe("fence line", function()
    local function observations(registeredM)
      local obs = {}
      for _, p in ipairs(def.points) do
        obs[p.id] = { groundM = S.reduce(p.markM, registeredM, def.base.markM, 1.8), H = 13 }
      end
      return obs
    end

    it("measures boundaryLine.expectedLengthM from the observations", function()
      local f = S.fenceLine(def, observations(def.base.registeredM))
      H.near(f.lengthM, def.boundaryLine.expectedLengthM, H.M_TOL, "fence")
      assert.are.same({ "P02", "P03", "P05" }, f.pointIds)
    end)

    it("is unchanged by a +2 m east reference shift", function()
      local R = def.base.registeredM
      local f = S.fenceLine(def, observations({ R[1] + 2, R[2], R[3] }))
      H.near(f.lengthM, def.boundaryLine.expectedLengthM, H.M_TOL, "shifted fence")
    end)

    it("is absent while a boundary point is missing", function()
      local obs = observations(def.base.registeredM)
      obs.P03 = nil
      assert.is_nil(S.fenceLine(def, obs))
    end)
  end)
end)
