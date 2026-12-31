-- C7.7: the Rhinoceros Bug (specs/bestiary.md#the-rhinoceros-bug,
-- specs/sawmill.md): it sleeps until something wakes it, comes by its road,
-- takes no harm, brings the Surveyor down with one blow, and is escaped only
-- by running, hiding and the refuge (BE11).
local C = require("domain.creature")
local F = require("domain.field")
local Hide = require("domain.hide")
local P = require("domain.perils")
local S = require("domain.survey")
local U = require("domain.util")

local DT, KIND = 0.05, "rhinoceros-bug"
local LEVELS = { "easy", "medium", "hard", "survival" }

describe("the Rhinoceros Bug", function()
  local def
  before_each(function()
    def = U.deepcopy(require("domain.fixtures.quarry_03"))
    -- A round of 40 by 30 m, and its lair in the middle of it.
    def.layout.patrols = { { id = "N1", species = KIND, minDifficulty = "easy", asleepM = { 120, 115, 0 },
      nodesM = { { 100, 100, 0 }, { 140, 100, 0 }, { 140, 130, 0 }, { 100, 130, 0 } } } }
    def.encounter.difficulties.easy.creatures = 1
  end)

  -- Runs it from X for `seconds`; at(t, X) gives the Surveyor and what else it
  -- senses. Returns the log, its state and where it ended.
  local function run(level, st, X, heading, seconds, at)
    local t, log = 0, {}
    X = { X[1], X[2], 0 }
    while t < seconds do
      local sense = at(t, X, st)
      sense.X, sense.heading, sense.hidden = X, heading, {}
      if sense.clear == nil then sense.clear = true end
      local was = st.mode
      local cmd = C.step(def, level, st, sense, DT)
      log[#log + 1] = { t = t, X = { X[1], X[2] }, mode = st.mode, was = was, cmd = cmd, player = sense.player,
                        cue = C.cue(def, "N1", cmd), voice = C.voice(def, st, cmd.goal ~= nil) }
      local to = cmd.goal or cmd.face and sense.player or nil
      if to then
        local d = S.distH(X, to)
        if d > 1e-9 then heading = math.deg(math.atan2(to[1] - X[1], to[2] - X[2])) end
        if cmd.goal and d > 1e-9 then
          local k = math.min(1, cmd.speed * DT / d)
          X = { X[1] + (to[1] - X[1]) * k, X[2] + (to[2] - X[2]) * k, 0 }
        end
      end
      t = t + DT
    end
    return log, X
  end
  local function first(log, test) for _, e in ipairs(log) do if test(e) then return e end end end
  local function awake() return C.new(def, "N1", 1, true) end
  local LAIR = { 120, 115 }

  it("sleeps through who walks past it, and breathes", function()
    for _, level in ipairs(LEVELS) do
      local st = C.new(def, "N1")
      assert.are.equal("sleep", st.mode)
      local log, X = run(level, st, LAIR, 0, 20, function(t)
        local Pl = { 120, 120 - t / 10, 0 }
        return { player = Pl, noise = Pl, noiseKind = "walk" }
      end)
      for _, e in ipairs(log) do
        assert.are.equal("sleep", e.mode, level)
        assert.are.equal("BREATH", e.voice)
        assert.is_nil(e.cmd.goal)
      end
      assert.are.same({ 120, 115 }, { X[1], X[2] })
    end
  end)

  it("wakes to a reading, a run beside it, a shot from anywhere on its ground, or a blow", function()
    local Pl = { 112, 112, 0 }
    for name, sense in pairs({ reading = { wake = Pl }, run = { noise = Pl, noiseKind = "run" }, shot = { noise = Pl, noiseKind = "shot" }, blow = { hurt = true } }) do
      local st = C.new(def, "N1")
      run("medium", st, LAIR, 0, DT, function() return { player = Pl, wake = sense.wake, noise = sense.noise, noiseKind = sense.noiseKind, hurt = sense.hurt } end)
      assert.are.equal("wake", st.mode, name)
    end
    for _, level in ipairs(LEVELS) do
      assert.are.equal(200, F.noiseReach(def, "shot", level, KIND), level)
      assert.are.equal(def.encounter.noiseRadiusM.run, F.noiseReach(def, "run", level, KIND))
    end
    assert.are.equal(def.encounter.noiseRadiusM.shot, F.noiseReach(def, "shot", "medium", "mutant-ant"))
  end)

  it("rises, and comes by its road to where the reading was taken, then walks its round", function()
    for _, level in ipairs(LEVELS) do
      local st, mark = C.new(def, "N1"), { 98, 92, 0 }
      local log = run(level, st, LAIR, 0, 120, function(t) return { player = { 40, 40, 0 }, wake = t == 0 and mark or nil } end)
      assert.is_true(log[1].cmd.wake)
      local goes = first(log, function(e) return e.cmd.goal end)
      assert.is_near(P.stat(def, level, KIND, "wakeSeconds"), goes.t, 2 * DT + 1e-6, level)
      -- By the road: it is at a corner of its round before it goes for the mark.
      local corner = first(log, function(e) return S.distH(e.X, { 100, 100 }) <= C.ARRIVE_M + 0.1 or S.distH(e.X, { 100, 130 }) <= C.ARRIVE_M + 0.1 end)
      local there = first(log, function(e) return S.distH(e.X, mark) <= C.ARRIVE_M + 0.1 end)
      assert.is_true(corner ~= nil and there ~= nil and corner.t < there.t, level)
      assert.are.equal("search", first(log, function(e) return e.t > there.t + 0.2 end).mode)
      assert.are.equal("patrol", log[#log].mode, level)
    end
  end)

  it("takes the shorter way about its round", function()
    local function names(way) local out = {} for i, n in ipairs(way) do out[i] = n[1] .. "," .. n[2] end return out end
    assert.are.same({ "100,100", "100,130" }, names(C.wayRound(def, "N1", { 101, 99, 0 }, { 99, 131, 0 })))
    assert.are.same({ "140,130", "100,130" }, names(C.wayRound(def, "N1", { 141, 131, 0 }, { 99, 131, 0 })))
    assert.are.same({ "140,100" }, names(C.wayRound(def, "N1", { 141, 99, 0 }, { 139, 101, 0 })))
  end)

  it("roars at who it sees before it comes, and only now and then", function()
    for _, level in ipairs(LEVELS) do
      local st = awake()
      local log = run(level, st, { 100, 100 }, 90, 20, function(t)
        -- Seen, lost behind something for a while, seen again.
        return { player = { 118, 100, 0 }, clear = t < 3 or t > 12 }
      end)
      assert.is_true(log[1].cmd.roar and log[1].cmd.sighted)
      assert.are.equal("ROAR", log[1].cue)
      local goes = first(log, function(e) return e.cmd.goal end)
      assert.is_near(P.stat(def, level, KIND, "roarSeconds"), goes.t, 2 * DT + 1e-6)
      local n = 0
      for _, e in ipairs(log) do if e.cue == "ROAR" then n = n + 1 end end
      assert.are.equal(1, n, level)
    end
  end)

  it("is harmed by nothing, and knows who tried", function()
    assert.is_true(C.UNHARMED[KIND])
    for kind in pairs(require("domain.fixtures.bestiary").kinds) do assert.are.equal(kind == KIND, C.UNHARMED[kind] == true, kind) end
    -- From behind, out of its sight.
    local st = awake()
    run("medium", st, { 100, 100 }, 90, 2.5, function(t) return { player = { 80, 100, 0 }, hurt = t == 0 } end)
    assert.are.equal("pursue", st.mode)
  end)

  it("brings the Surveyor down with one blow, on who stands before it only", function()
    for _, level in ipairs(LEVELS) do
      assert.is_true(P.stat(def, level, KIND, "hitDamage") >= def.encounter.player.health, level)
      local function blow(aside)
        local st = awake()
        st.mode, st.lastSeen = "pursue", { 102, 100, 0 }
        local up
        local log = run(level, st, { 100, 100 }, 90, 3, function(_, X)
          up = up or st.mode == "attack"
          return { player = up and aside or { 102, 100, 0 } }
        end)
        assert.are.equal("SNORT", first(log, function(e) return e.cmd.windup end).cue)
        return first(log, function(e) return e.cmd.strike end) ~= nil
      end
      assert.is_true(blow(nil), level .. " stood there")
      assert.is_false(blow({ 100, 102, 0 }), level .. " stepped aside")
      assert.is_false(blow({ 104.5, 100, 0 }), level .. " dodged back")
    end
  end)

  it("misses a dodge to either side, whenever in its wind-up it is over", function()
    local dodge = def.encounter.dodge
    for _, level in ipairs(LEVELS) do
      local windup = P.stat(def, level, KIND, "windupSeconds")
      for _, near in ipairs({ 0.9, 1.4, 2.0 }) do
        for _, side in ipairs({ -1, 1 }) do
          for from = 0, windup - dodge.durationSeconds - DT, 0.15 do
            local st = awake()
            st.mode, st.lastSeen = "pursue", { 100 + near, 100, 0 }
            local up
            local log = run(level, st, { 100, 100 }, 90, 3, function(t)
              if not up and st.mode == "attack" then up = t end
              local k = up and math.max(0, math.min(1, (t - up - from) / dodge.durationSeconds)) or 0
              return { player = { 100 + near, 100 + side * k * dodge.distanceM, 0 } }
            end)
            assert.is_not_nil(first(log, function(e) return e.cmd.windup end))
            assert.is_nil(first(log, function(e) return e.cmd.strike end),
              ("%s from %.1f m, %.2f s into it"):format(level, near, from))
          end
        end
      end
    end
  end)

  it("is slower than the Surveyor's run on every level, slowest on Easy, and is lost out of its sight", function()
    for i, level in ipairs(LEVELS) do
      local mps = P.stat(def, level, KIND, "pursueMps")
      assert.is_true(mps < def.encounter.player.runMps and mps > def.encounter.player.walkMps, level)
      assert.is_true(i == 1 or mps >= P.stat(def, LEVELS[i - 1], KIND, "pursueMps"))
      local st = awake()
      st.mode, st.lastSeen = "pursue", { 106, 100, 0 }
      -- Away at a run, behind something after four seconds.
      local log = run(level, st, { 100, 100 }, 90, 60, function(t) return { player = { 106 + 5 * t, 100, 0 }, clear = t < 4 } end)
      assert.is_nil(first(log, function(e) return e.cmd.strike end), level)
      assert.are.equal("patrol", log[#log].mode, level)
    end
  end)

  it("comes into the bright ring, and never into the refuge (BE03)", function()
    for _, level in ipairs(LEVELS) do
      local r = def.clearing.radiusM
      local c = def.clearing.centerM
      assert.are.equal(r, C.edgeRadius(def, level, KIND), level)
      local st = awake()
      st.mode, st.lastSeen = "pursue", { c[1] + 30, c[2], 0 }
      local log = run(level, st, { c[1] + 40, c[2] }, 270, 30, function(t)
        local Pl = t < 6 and { c[1] + r + 1, c[2], 0 } or { c[1] + 5, c[2], 0 }
        return { player = Pl, protected = S.distH(Pl, c) <= r }
      end)
      for _, e in ipairs(log) do assert.is_true(S.distH(e.X, c) >= r, level) end
      assert.are_not.equal("pursue", log[#log].mode)
    end
  end)

  it("waits at a gap for its own time, reaches no one in the middle, and leaves", function()
    local hide = { id = "Z1", model = "shed", positionM = { 100, 70, 0 }, yawDeg = 0 }
    def.layout.hides = { hide }
    for _, level in ipairs(LEVELS) do
      local st = awake()
      st.mode, st.lastSeen = "pursue", Hide.gap(hide, 1)
      local log = run(level, st, Hide.gap(hide, 1, 8), 90, 40, function(_, X)
        -- In the middle, where a straight line from a gap comes and goes.
        return { player = { 100, 70, 0 }, clear = S.distH(X, { 100, 70 }) < 4 }
      end)
      local at, waited = nil, 0
      for _, e in ipairs(log) do
        assert.is_falsy(e.cmd.strike or e.cmd.windup, level)
        if e.cmd.gap then at, waited = at or e.X, waited + DT end
      end
      -- Its body, 1.7 m wide, keeps its middle this far from the wall.
      assert.is_true(S.distH(at, { 100, 70 }) > P.stat(def, level, KIND, "reachM"), level)
      assert.is_near(P.stat(def, level, KIND, "gapSeconds"), waited, 3 * DT, level)
      assert.are.equal("patrol", log[#log].mode, level)
    end
    assert.is_true(Hide.LENGTH_M / 2 + 0.85 > P.stat(def, "hard", KIND, "reachM"), "in the engine too")
  end)
end)
