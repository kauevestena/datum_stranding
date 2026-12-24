local M = require("domain.mission")
local P = require("domain.plan")
local L = dofile("tools/check_l10n.lua")
local H = require("tests.helpers")

local function strings(lang)
  local f = assert(io.open("content/l10n/DS/" .. lang .. ".yaml", "rb"))
  local entries = L.parse(f:read("*a"), lang)
  f:close()
  return entries
end

local ORDER = { "P01", "P02", "P03", "P04", "P05" }

-- One passive coverage sample at X, as the engine's update gives it.
local function sample(state, def, X)
  local _, coverage = M.update(state, def, { dt = 0.01, X = X })
  return coverage
end

local function statuses(list)
  local out = {}
  for _, o in ipairs(list) do out[#out + 1] = o.status end
  return out
end

describe("plan", function()
  local def, en, pt
  before_each(function()
    def = H.def()
    en, pt = en or strings("en"), pt or strings("pt_BR")
  end)

  describe("pack status", function()
    it("before the install: the base in the pack, no corrections, no observations", function()
      local state = M.new(def)
      local pack = P.pack(state, def, sample(state, def, def.spawnM), def.spawnM)
      assert.are.equal("plan.base.CARRIED", pack.base.key)
      assert.are.same({ "NO_BASE", "plan.corrections.NO_BASE" }, { pack.corrections.status, pack.corrections.key })
      assert.is_nil(pack.baseline)
      assert.are.same({}, pack.rows)
      assert.are.same(ORDER, pack.pending)
      assert.are.equal("hud.status.noObservations", pack.worst.key)
      -- No sample yet reads the same.
      assert.are.equal("NO_BASE", P.pack(state, def, nil).corrections.status)
    end)

    it("during the setup: the base is initializing and corrections do not reach yet", function()
      local state = M.new(def)
      assert.is_true(M.command(state, def, H.cmd(state, "INSTALL"), { X = def.base.markM }).ok)
      local pack = P.pack(state, def, sample(state, def, def.base.markM), def.base.markM)
      assert.are.equal("plan.base.INITIALIZING", pack.base.key)
      assert.are.equal("NO_BASE", pack.corrections.status)
    end)

    it("with the base active: the baseline to the player and corrections reaching", function()
      local state = H.surveying(def)
      local X = H.point(def, "P01").markM
      local pack = P.pack(state, def, sample(state, def, X), X)
      assert.are.equal("plan.base.ACTIVE", pack.base.key)
      assert.are.equal("YES", pack.corrections.status)
      assert.are.equal("plan.baseline", pack.baseline.key)
      H.near(pack.baseline.args.d, 50, H.M_TOL, "P01 baseline")
      assert.are.same({ base = "B01", d = pack.baseline.args.d, range = 250 }, pack.baseline.args)
    end)

    it("on the obstructed patch corrections still reach; only the fix is lost", function()
      local state = H.surveying(def)
      local coverage = sample(state, def, def.obstructedPatch.centerM)
      assert.are.equal("LOW_QUALITY", coverage.status)
      assert.are.equal("YES", P.pack(state, def, coverage, def.obstructedPatch.centerM).corrections.status)
    end)

    it("past the range edge: out of range, with the baseline still shown", function()
      local state = H.surveying(def)
      local pack = P.pack(state, def, sample(state, def, def.repeaterM), def.repeaterM)
      assert.are.equal("OUT_OF_RANGE", pack.corrections.status)
      assert.are.equal("plan.corrections.OUT_OF_RANGE", pack.corrections.key)
      assert.is_true(pack.baseline.args.d > def.base.rangeM)
      -- Back within range, corrections reach again by themselves.
      assert.are.equal("YES", P.pack(state, def, sample(state, def, H.point(def, "P05").markM)).corrections.status)
    end)

    it("lists accepted points in fixture order with the worst values so far", function()
      local state = H.surveying(def)
      for _, id in ipairs({ "P03", "P01" }) do assert.is_true(H.observe(state, def, id).ok) end
      local pack = P.pack(state, def, sample(state, def, def.base.markM), def.base.markM)
      assert.are.same({ "P01", "P03" }, { pack.rows[1].id, pack.rows[2].id })
      assert.are.same({ "P02", "P04", "P05" }, pack.pending)
      local o1, o3 = state.observations.P01, state.observations.P03
      assert.are.same({ id = "P01", class = o1.class, H = o1.H, V = o1.V, d = o1.baselineM }, pack.rows[1])
      assert.are.equal("plan.worst", pack.worst.key)
      assert.are.same({ h = math.max(o1.H, o3.H), v = math.max(o1.V, o3.V) }, pack.worst.args)
    end)
  end)

  describe("objectives", function()
    it("move from the setup to the points to the submission", function()
      local state = M.new(def)
      assert.are.same({ "CURRENT", "PENDING", "PENDING" }, statuses(P.objectives(state, def)))
      state = H.surveying(def)
      local list = P.objectives(state, def)
      assert.are.same({ "DONE", "CURRENT", "PENDING" }, statuses(list))
      assert.are.same({ n = 0, total = 5 }, list[2].args)
      for _, id in ipairs(ORDER) do H.observe(state, def, id) end
      list = P.objectives(state, def)
      assert.are.same({ "DONE", "DONE", "CURRENT" }, statuses(list))
      assert.are.same({ n = 5, total = 5 }, list[2].args)
      assert.is_true(M.command(state, def, H.cmd(state, "SUBMIT"), { X = def.base.markM }).ok)
      assert.are.same({ "DONE", "DONE", "DONE" }, statuses(P.objectives(state, def)))
    end)
  end)

  describe("map", function()
    it("shows the refuge, the coverage boundary, the base and the marks with their status", function()
      local state = M.new(def)
      local map = P.map(state, def)
      assert.are.same(def.clearing.centerM, map.refuge.centerM)
      assert.are.equal(18, map.refuge.radiusM)
      assert.are.equal(250, map.coverage.radiusM)
      assert.is_false(map.coverage.active)
      assert.are.equal(5, #map.marks)
      state = H.surveying(def)
      H.observe(state, def, "P02")
      map = P.map(state, def)
      assert.is_true(map.coverage.active)
      assert.are.equal("ACTIVE", map.base.status)
      assert.are.same({ "PENDING", "ACCEPTED" }, { map.marks[1].status, map.marks[2].status })
      assert.are.equal(state.observations.P02.class, map.marks[2].class)
      assert.are.equal(5, #map.paths)
    end)

    it("holds every anchor of the valley inside its bounds", function()
      local b = P.map(M.new(def), def).bounds
      local anchors = { def.base.markM, def.repeaterM, def.spawnM, def.planningAlternative.markM }
      for _, p in ipairs(def.points) do anchors[#anchors + 1] = p.markM end
      for _, c in ipairs(def.clues) do anchors[#anchors + 1] = c.positionM end
      for _, line in ipairs(P.map(M.new(def), def).paths) do
        for _, v in ipairs(line) do anchors[#anchors + 1] = v end
      end
      for _, a in ipairs(anchors) do
        local _, _, inside = P.project(b, 100, 100, a[1], a[2])
        assert.is_true(inside, a[1] .. "," .. a[2])
      end
    end)

    it("projects north up: the bounds' corners to the image's corners", function()
      local b = def.layout.mapBoundsEN
      local x, y = P.project(b, 570, 420, b[1][1], b[2][2])
      assert.are.same({ 0, 0 }, { x, y })
      x, y = P.project(b, 570, 420, b[2][1], b[1][2])
      assert.are.same({ 570, 420 }, { x, y })
      local _, _, inside = P.project(b, 570, 420, b[2][1] + 1, 0)
      assert.is_false(inside)
    end)

    it("draws the coverage boundary only where it crosses the map", function()
      local b = def.layout.mapBoundsEN
      local dots = P.circle(b, def.base.markM, def.base.rangeM, 4)
      assert.is_true(#dots > 0)
      for _, d in ipairs(dots) do
        H.near(math.sqrt(d[1] ^ 2 + d[2] ^ 2), 250, 1e-9, "on the circle")
        assert.is_true(select(3, P.project(b, 1, 1, d[1], d[2])))
      end
      -- The refuge edge lies wholly on the map.
      assert.are.equal(#P.circle(b, def.clearing.centerM, 18, 2), math.floor(2 * math.pi * 18 / 2 + 0.5))
    end)
  end)

  it("has every string it uses in both languages", function()
    local keys = { "plan.base.CARRIED", "plan.base.INITIALIZING", "plan.base.ACTIVE", "plan.baseline", "plan.worst",
      "plan.corrections.YES", "plan.corrections.OUT_OF_RANGE", "plan.corrections.NO_BASE",
      "plan.corrections.JAMMED", "plan.map.youJammed", "plan.map.spoofer", "plan.map.spooferOff",
      "plan.objective.setup", "plan.objective.observe", "plan.objective.submit", "hud.status.noObservations",
      "plan.pack.title", "plan.map.title", "plan.close.pack", "plan.close.map", "plan.ledger.title",
      "plan.ledger.row", "plan.ledger.pending", "plan.objectives", "plan.map.refuge", "plan.map.coverage",
      "plan.map.you", "plan.map.repeater", "plan.objective.DONE", "plan.objective.CURRENT", "plan.objective.PENDING" }
    for _, k in ipairs(keys) do
      assert.is_not_nil(en[k], "en " .. k)
      assert.is_not_nil(pt[k], "pt_BR " .. k)
    end
  end)
end)
