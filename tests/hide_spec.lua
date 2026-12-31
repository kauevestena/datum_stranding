-- C7.6: hiding places (specs/encounter-tuning.md#crouching-and-hiding-places).
local C = require("domain.creature")
local Hide = require("domain.hide")
local M = require("domain.mission")
local S = require("domain.survey")
local H = require("tests.helpers")
local V = require("domain.validate")
local U = require("domain.util")

describe("hiding places (C7.6)", function()
  local def, hide
  before_each(function()
    def = H.def()
    hide = { id = "Z1", model = "store", positionM = { 100, 100, 0 }, yawDeg = 0 }
    def.layout.hides = { hide }
  end)

  -- Whether the straight line between two places goes through a wall.
  local function walled(P, Q)
    for k = 0, 400 do
      local p = { P[1] + (Q[1] - P[1]) * k / 400, P[2] + (Q[2] - P[2]) * k / 400 }
      local x, y = Hide.toLocal(hide, p)
      local l, w = Hide.LENGTH_M / 2, Hide.WIDTH_M / 2
      local ax, ay = math.abs(x), math.abs(y)
      if ax <= l and ay <= w and (ax > l - Hide.WALL_M or ay > w - Hide.WALL_M) then
        local s = x < 0 and -1 or 1
        if not (ax > l - Hide.WALL_M and math.abs(y - s * Hide.GAP_ASIDE_M) < Hide.GAP_M / 2) then return true end
      end
    end
    return false
  end

  -- Whether that line touches the shelter at all; and the way round it, by the
  -- corner that makes it shortest.
  local function through(P, Q)
    for k = 0, 200 do
      if Hide.inside(hide, { P[1] + (Q[1] - P[1]) * k / 200, P[2] + (Q[2] - P[2]) * k / 200 }, 0.05) then return true end
    end
    return false
  end
  local function round(X, goal)
    if not through(X, goal) then return goal end
    local corners = {}
    for _, sx in ipairs({ -1, 1 }) do
      for _, sy in ipairs({ -1, 1 }) do
        corners[#corners + 1] = Hide.fromLocal(hide, sx * (Hide.LENGTH_M / 2 + 0.5), sy * (Hide.WIDTH_M / 2 + 0.5))
      end
    end
    -- From a corner to the goal, by one more corner at most.
    local function onward(c)
      if not through(c, goal) then return S.distH(c, goal) end
      local least = math.huge
      for _, c2 in ipairs(corners) do
        if not through(c, c2) and not through(c2, goal) then least = math.min(least, S.distH(c, c2) + S.distH(c2, goal)) end
      end
      return least
    end
    local best, bestD = goal, math.huge
    for _, c in ipairs(corners) do
      local d = S.distH(X, c) + onward(c)
      if S.distH(X, c) > 0.1 and not through(X, c) and d < bestD then best, bestD = c, d end
    end
    return best
  end

  -- A creature that hunts a Surveyor who stands at spot(t), walls and all.
  local function hunt(species, X, spot, seconds, opts)
    opts = opts or {}
    for _, p in ipairs(def.layout.patrols) do if p.id == "C1" then p.species = species end end
    local st = C.new(def, "C1", 1)
    st.mode, st.lastSeen = opts.mode or "pursue", opts.lastSeen
    local t, dt, heading, log = 0, 0.05, opts.heading or 0, { blows = 0, modes = {} }
    while t < seconds do
      t = t + dt
      local Pl = spot(t)
      local cmd = C.step(def, opts.level or "medium", st, {
        X = X, heading = heading, player = Pl, clear = not walled(X, Pl), protected = false,
        hurt = opts.hurt ~= nil and math.abs(t - opts.hurt) < dt / 2, turn = opts.turn, before = opts.before,
        noise = opts.noise and opts.noise(t) or nil,
      }, dt)
      if cmd.strike then log.blows = log.blows + 1 end
      if log.modes[#log.modes] ~= st.mode then log.modes[#log.modes + 1] = st.mode end
      if cmd.goal then
        local to = round(X, cmd.goal)
        local dx, dy = to[1] - X[1], to[2] - X[2]
        local d = math.sqrt(dx * dx + dy * dy)
        local m = math.min(d, cmd.speed * dt)
        if d > 1e-9 then
          X = { X[1] + dx / d * m, X[2] + dy / d * m, 0 }
          heading = math.deg(math.atan2(dx, dy))
        end
      elseif cmd.face then
        heading = math.deg(math.atan2(Pl[1] - X[1], Pl[2] - X[2]))
      end
      if opts.watch then opts.watch(t, X, st, cmd) end
    end
    log.X, log.st = X, st
    return log
  end
  local function inside(x, y) return Hide.fromLocal(hide, x, y) end
  local function still(P) return function() return P end end

  it("have two gaps no creature fits through, square to the map", function()
    assert.is_true(Hide.GAP_M < 0.6)
    for _, yaw in ipairs({ 0, 90, 180, 270 }) do
      hide.yawDeg = yaw
      local a, b = Hide.gap(hide, 1), Hide.gap(hide, 2)
      assert.is_near(math.sqrt(Hide.LENGTH_M ^ 2 + (2 * Hide.GAP_ASIDE_M) ^ 2), S.distH(a, b), 1e-9)
      assert.is_true(Hide.inside(hide, a, 1e-6) and Hide.inside(hide, b, 1e-6))
      assert.is_false(Hide.inside(hide, Hide.gap(hide, 1, 0.1)))
      for _, p in ipairs({ { 1.3, 0.4 }, { -2, -1 } }) do
        local x, y = Hide.toLocal(hide, Hide.fromLocal(hide, p[1], p[2]))
        assert.is_near(p[1], x, 1e-9)
        assert.is_near(p[2], y, 1e-9)
      end
    end
  end)

  it("hold the Surveyor out of reach of a creature at either gap", function()
    for i = 1, 2 do
      assert.is_true(S.distH(Hide.gap(hide, i, Hide.STAND_M), hide.positionM) > def.encounter.creatureCommon.attackReachM)
    end
  end)

  it("see nothing of the sky", function()
    assert.are.equal(S.ROOF_CLASS, S.coverAt(def, { 100, 100, 0 }))
    assert.are.equal(S.regionCover(def, { 100, 104, 0 }), S.coverAt(def, { 100, 104, 0 }))
  end)

  it("are where what follows comes to the nearer gap, reaches in, and gives up", function()
    local from = Hide.gap(hide, 1, 12)
    local log = hunt("mutant-ant", from, still(inside(0, 0)), 20, { lastSeen = Hide.gap(hide, 1) })
    assert.are.equal(0, log.blows)
    assert.are.equal("search", log.modes[2])
    -- Beside the gap the blow goes in.
    log = hunt("mutant-ant", from, still(inside(-1.9, -0.85)), 6, { lastSeen = Hide.gap(hide, 1) })
    assert.is_true(log.blows >= 1)
  end)

  it("are no way out of a chase for one that did not see them go in", function()
    local log = hunt("mutant-ant", { 100, 130, 0 }, still(inside(0, 0)), 3, { lastSeen = { 100, 128, 0 } })
    assert.are.equal("search", log.modes[#log.modes])
    assert.is_nil(log.st.gap)
  end)

  it("are nothing to a creature on its round, unless it is shot from there", function()
    local log = hunt("mutant-ant", Hide.gap(hide, 1, 3), still(inside(1.5, 0.5)), 5, { mode = "patrol", heading = 90 })
    assert.are.same({ "patrol" }, log.modes)
    log = hunt("mutant-ant", Hide.gap(hide, 1, 3), still(inside(1.5, 0.5)), 5, { mode = "patrol", heading = 90, hurt = 1 })
    assert.are.equal("pursue", log.modes[2])
  end)

  it("do not shake off a cockroach, which stands at the gap nearer to the Surveyor", function()
    local spot = function(t) return t < 25 and inside(-1, 0) or inside(1.2, 0) end
    local at = {}
    local log = hunt("cockroach", Hide.gap(hide, 1, 6), spot, 70, { lastSeen = Hide.gap(hide, 1),
      watch = function(t, X) if math.abs(t - 24) < 0.03 then at.first = X elseif t > 69.9 then at.last = X end end })
    assert.are.same({ "pursue" }, log.modes)
    assert.are.equal(0, log.blows)
    assert.is_true(S.distH(at.first, Hide.gap(hide, 1, Hide.STAND_M)) <= C.ARRIVE_M + 0.01)
    assert.is_true(S.distH(at.last, Hide.gap(hide, 2, Hide.STAND_M)) <= C.ARRIVE_M + 0.01)
  end)

  it("have the second of a pack at the other gap", function()
    local log = hunt("mutant-ant", Hide.gap(hide, 1, 8), still(inside(-0.4, 0)), 3.5,
      { lastSeen = Hide.gap(hide, 1), turn = false, before = { Hide.gap(hide, 1, 1) } })
    assert.are.equal(2, log.st.gap)
  end)

  it("bring the termite where it felt the step", function()
    local log = hunt("termite", Hide.gap(hide, 2, 7), still(inside(-1, 0)), 3,
      { mode = "patrol", heading = 180, noise = function(t) return t < 0.06 and inside(1, 0) or nil end })
    assert.are.equal("pursue", log.modes[1])
    assert.are.equal(2, log.st.gap)
  end)

  it("stand in missions 2 to 8, one each up to the fourth and two from the fifth, clear of all else", function()
    for id, n in pairs({ tutorial_01 = 0, relay_01 = 1, quarry_03 = 1, flats_04 = 1, watchpost_05 = 2,
      orchard_06 = 2, station_07 = 2, boundary_08 = 2, breach_09 = 0, divide_10 = 0 }) do
      assert.are.equal(n, #(U.deepcopy(require("domain.fixtures." .. id)).layout.hides or {}), id)
    end
  end)

  it("are refused near a mark, by the refuge, askew, or of an unknown kind", function()
    local function refused(change, message)
      def = H.def()
      change(def.layout.hides[1])
      local ok, errs = V.validate(def)
      assert.is_false(ok)
      assert.is_truthy(table.concat(errs, "; "):find(message, 1, true), table.concat(errs, "; "))
    end
    assert.is_true((V.validate(H.def())))
    refused(function(z) z.positionM = { 34, 48, 2 } end, "layout.hides.Z21.positionM: too near to P01")
    refused(function(z) z.positionM = { 28, 0, 0 } end, "layout.hides.Z21.positionM: too near to the refuge of B01")
    refused(function(z) z.yawDeg = 45 end, "layout.hides.Z21.yawDeg")
    refused(function(z) z.model = "tent" end, "layout.hides.Z21.model")
    -- 5 m from the fly's round at the old boundary, whose smell would come in.
    local bd = U.deepcopy(require("domain.fixtures.boundary_08"))
    assert.is_true((V.validate(bd)))
    bd.layout.hides[1].positionM = { 118, 88, 3.5 }
    local ok, errs = V.validate(bd)
    assert.is_false(ok)
    assert.are.same({ "layout.hides.Z81.positionM: too near to the round of F81" }, errs)
  end)

  it("have no sky: the panel shows no fix under the roof, and one a step outside", function()
    def = H.def()
    hide = def.layout.hides[1]
    local state = H.surveying(def)
    local function panel(X)
      local _, coverage = M.update(state, def, { dt = 0.1, X = X })
      return coverage.status
    end
    assert.are.equal("GOOD", panel(Hide.gap(hide, 1, 0.5)))
    assert.are.equal("LOW_QUALITY", panel({ hide.positionM[1], hide.positionM[2], hide.positionM[3] }))
    assert.are.equal("GOOD", panel(Hide.gap(hide, 2, 0.5)))
  end)

  it("have none in any mission, however near the base", function()
    local S = require("domain.survey")
    local n = 0
    for _, id in ipairs({ "relay_01", "quarry_03", "flats_04", "watchpost_05", "orchard_06", "station_07", "boundary_08" }) do
      local mission = require("domain.fixtures." .. id)
      local near = mission.clearing.penumbraRadiusM
      for _, z in ipairs(mission.layout.hides) do
        n = n + 1
        local X = z.positionM
        local base = { id = "B", markM = { X[1] + near, X[2], X[3] }, rangeM = 200, active = true }
        assert.are.equal("LOW_QUALITY", S.gradeWithBase(base, X, S.coverAt(mission, X), mission.quality).status, z.id)
      end
    end
    assert.is_true(n >= 10)
  end)
end)
