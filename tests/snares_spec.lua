-- C7.11: the four hand-made snares: which stands where, which show, and what
-- the line of a shot hits (specs/difficulty.md#how-a-snare-looks).
local Sn = require("domain.snares")
local M = require("domain.mission")
local H = require("tests.helpers")

describe("how a snare looks", function()
  it("gives a site the same kind every time, each kind to two of eight sites", function()
    for _, name in ipairs({ "relay_01", "quarry_03", "flats_04", "watchpost_05", "orchard_06", "station_07", "boundary_08" }) do
      local def = require("domain.fixtures." .. name)
      local of, before = {}, nil
      for _, site in ipairs(def.layout.trapSites) do
        local kind = Sn.kind(def, site.id)
        assert.are.equal(kind, Sn.kind(def, site.id))
        assert.are_not.equal(before, kind)
        of[kind], before = (of[kind] or 0) + 1, kind
      end
      assert.are.same({ wire = 2, sapling = 2, cloth = 2, scrap = 2 }, of)
    end
  end)

  it("shows one of each kind in a mission's first three attempts, and always more than one", function()
    local P = require("domain.perils")
    local def = H.def()
    for epoch = 0, 40 do
      local of, n = {}, 0
      for _, id in ipairs(P.selectTraps(def, epoch, 4)) do
        local kind = Sn.kind(def, id)
        if not of[kind] then of[kind], n = true, n + 1 end
      end
      assert.is_true(n >= (epoch < 3 and 4 or 2), "attempt " .. epoch + 1 .. ": " .. n)
    end
  end)

  it("turns no two snares of a mission the same way", function()
    local def, seen = H.def(), {}
    for _, site in ipairs(def.layout.trapSites) do
      local yaw = Sn.yawDeg(def, site.id)
      assert.is_true(yaw >= 0 and yaw < 360)
      for _, other in ipairs(seen) do assert.is_true(math.abs(yaw - other) > 5) end
      seen[#seen + 1] = yaw
    end
  end)

  it("has a body to hit for every kind, near its site", function()
    for _, kind in ipairs(Sn.KINDS) do
      local body = Sn.BODY[kind]
      assert.is_true(#body >= 2)
      for _, p in ipairs(body) do assert.is_true(math.sqrt(p[1] ^ 2 + p[2] ^ 2) < 1.2 and p[3] > 0 and p[3] < 1.2) end
    end
  end)
end)

describe("the snares that show", function()
  local def, state
  before_each(function()
    def = H.def()
    state = M.new(def, { difficulty = "survival" })
    M.update(state, def, { dt = 1 / 30, X = def.spawnM })
  end)

  it("shows nothing until one is spotted", function()
    assert.are.same({}, Sn.shown(state))
    state.traps.spotted.T03 = true
    assert.are.same({ T03 = "SET" }, Sn.shown(state))
  end)

  it("does not show one that still waits to be set", function()
    state.traps.spotted.T03, state.traps.waiting.T03 = true, true
    assert.are.same({}, Sn.shown(state))
  end)

  it("lies sprung after a shot, until the traps are selected again", function()
    state.traps.spotted.T03 = true
    assert.is_true(M.command(state, def, H.cmd(state, "TRAP_HIT", "T03"), {}).ok)
    assert.are.same({ T03 = "SPRUNG" }, Sn.shown(state))
    M.update(state, def, { dt = 1 / 30, X = def.spawnM, incapacitated = true })
    assert.are.same({}, Sn.shown(state))
  end)

  it("lies sprung once it has caught the Surveyor, spotted or not", function()
    local c = def.layout.trapSites[3].centerM
    local events = M.update(state, def, { dt = 1 / 30, X = c })
    assert.is_truthy(H.hasEvent(events, "TRAP_TRIGGERED", "trapId", "T03"))
    assert.are.same({ T03 = "SPRUNG" }, Sn.shown(state))
  end)

  it("are gone outside Survival, and in a save made before they were drawn", function()
    state.traps.spotted.T03 = true
    M.setDifficulty(state, def, "hard")
    assert.are.same({}, Sn.shown(state))
    local old = M.new(def, { difficulty = "survival" })
    old.traps.sprung, old.traps.waiting = nil, nil
    assert.are.same({}, Sn.shown(old))
  end)
end)

describe("a snare that goes off", function()
  local def, state
  local function heard(events)
    local out = {}
    for _, e in ipairs(events) do out[#out + 1] = Sn.goesOff(e) end
    return out
  end
  before_each(function()
    def = H.def()
    state = M.new(def, { difficulty = "survival" })
    M.update(state, def, { dt = 1 / 30, X = def.spawnM })
  end)

  it("is heard as it catches the Surveyor", function()
    assert.are.same({ "T03" }, heard(M.update(state, def, { dt = 1 / 30, X = def.layout.trapSites[3].centerM })))
  end)

  it("is heard as a shot springs it, and not when the shot finds nothing set", function()
    assert.are.same({}, heard(M.command(state, def, H.cmd(state, "TRAP_HIT", "T03"), {}).events))
    state.traps.spotted.T03 = true
    assert.are.same({ "T03" }, heard(M.command(state, def, H.cmd(state, "TRAP_HIT", "T03"), {}).events))
    assert.are.same({}, heard(M.command(state, def, H.cmd(state, "TRAP_HIT", "T03"), {}).events))
  end)

  it("is silent when a hand disarms it", function()
    assert.is_nil(Sn.goesOff({ type = "TRAP_DISARMED", trapId = "T03", method = "HAND" }))
    assert.is_nil(Sn.goesOff({ type = "TRAP_SET", trapId = "T03" }))
  end)
end)

describe("a shot at a snare", function()
  local body = Sn.BODY.wire
  local function unit(x, y, z)
    local l = math.sqrt(x * x + y * y + z * z)
    return { x / l, y / l, z / l }
  end

  it("hits when its line passes within 0.35 m of the snare, and says how far along", function()
    H.near(Sn.struck({ 0, -5, 0.08 }, { 0, 1, 0 }, 50, body, Sn.SHOT_M), 5, 1e-9, "through the middle")
    assert.is_truthy(Sn.struck({ 0.34, -5, 0.08 }, { 0, 1, 0 }, 50, body, Sn.SHOT_M))
    assert.is_nil(Sn.struck({ 0.36, -5, 0.08 }, { 0, 1, 0 }, 50, body, Sn.SHOT_M))
    -- The stake that holds it, too.
    assert.is_truthy(Sn.struck({ -0.60, -5, 0.70 }, { 0, 1, 0 }, 50, body, Sn.SHOT_M))
    assert.is_nil(Sn.struck({ -0.60, -5, 0.90 }, { 0, 1, 0 }, 50, body, Sn.SHOT_M))
  end)

  it("hits from the height of the eyes, and misses over it, behind it and out of reach", function()
    local eye = { 0, -6, 1.7 }
    assert.is_truthy(Sn.struck(eye, unit(0, 6, -1.62), 50, body, Sn.SHOT_M))
    assert.is_nil(Sn.struck(eye, unit(0, 6, -0.6), 50, body, Sn.SHOT_M))
    assert.is_nil(Sn.struck(eye, unit(0, -6, -1.62), 50, body, Sn.SHOT_M))
    assert.is_nil(Sn.struck(eye, unit(0, 6, -1.62), 4, body, Sn.SHOT_M))
  end)

  it("works in any unit of length", function()
    local U, big = 70, {}
    for k, p in ipairs(body) do big[k] = { p[1] * U, p[2] * U, p[3] * U } end
    H.near(Sn.struck({ 0, -5 * U, 0.08 * U }, { 0, 1, 0 }, 50 * U, big, Sn.SHOT_M * U), 5 * U, 1e-6, "engine units")
  end)

  it("agrees with a fine search over both lines", function()
    local p, d = { 1.1, -3.0, 1.4 }, unit(-0.42, 1, -0.36)
    for _, kind in ipairs(Sn.KINDS) do
      local b, least = Sn.BODY[kind], math.huge
      for k = 1, #b - 1 do
        for i = 0, 200 do
          for j = 0, 600 do
            local u, s = i / 200, j / 100
            local e = 0
            for a = 1, 3 do e = e + (p[a] + d[a] * s - b[k][a] - (b[k + 1][a] - b[k][a]) * u) ^ 2 end
            least = math.min(least, e)
          end
        end
      end
      least = math.sqrt(least)
      assert.is_truthy(Sn.struck(p, d, 6, b, least + 1e-3), kind)
      assert.is_nil(Sn.struck(p, d, 6, b, least - 0.02), kind)
    end
  end)
end)
