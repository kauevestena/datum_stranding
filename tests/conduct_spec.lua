-- The kinds with a way of their own (specs/bestiary.md): the cricket's leap
-- (BE06), the bee's one sting (BE05), the fly's smell (BE07), the termite's
-- blindness (BE04), the cockroach that never loses the Surveyor (BE10), and
-- none of them in the refuge (BE03).
local C = require("domain.creature")
local F = require("domain.field")
local P = require("domain.perils")
local S = require("domain.survey")
local U = require("domain.util")

local DT = 0.05

-- The quarry with one creature of `species` and nothing else.
local function mission(species)
  local def = U.deepcopy(require("domain.fixtures.quarry_03"))
  def.layout.patrols = { { id = "K1", species = species, minDifficulty = "medium", nodesM = { { 100, 100, 0 }, { 120, 100, 0 } } } }
  return def
end

-- Steps a creature that starts at X, looking at the player, until `seconds`
-- pass or stop(cmd) is true; playerAt(t) says where the Surveyor is. A
-- creature that is told to walk or leap gets there at the speed it is told.
local function play(def, level, X, playerAt, seconds, stop)
  local st, t, log = C.new(def, "K1"), 0, {}
  X = { X[1], X[2], X[3] or 0 }
  local heading = nil
  while t < seconds do
    local Pl = playerAt(t)
    heading = heading or math.deg(math.atan2(Pl[1] - X[1], Pl[2] - X[2]))
    local cmd = C.step(def, level, st, { X = X, heading = heading, player = Pl, clear = true,
      protected = S.distH(Pl, def.clearing.centerM) <= def.clearing.radiusM, hidden = {} }, DT)
    log[#log + 1] = { t = t, X = { X[1], X[2] }, cmd = cmd, mode = st.mode, phase = st.phase, voice = C.voice(def, st), player = Pl }
    if stop and stop(cmd) then break end
    if cmd.face then heading = math.deg(math.atan2(Pl[1] - X[1], Pl[2] - X[2])) end
    local to, speed = cmd.goal, cmd.speed
    if cmd.leap then to, speed = cmd.leap.to, cmd.leap.speed end
    if to and speed then
      local d = S.distH(X, to)
      local k = d > 1e-9 and math.min(1, speed * DT / d) or 0
      X[1], X[2] = X[1] + (to[1] - X[1]) * k, X[2] + (to[2] - X[2]) * k
    end
    t = t + DT
  end
  return log, st, X
end

local function find(log, key)
  for _, e in ipairs(log) do if e.cmd[key] then return e end end
end

describe("the cricket", function()
  local def = mission("cricket")
  local function still(d) return function() return { 100 + d, 100, 0 } end end

  it("gathers itself, leaps in 0.7 s and lands just in front of one who stands still (BE06)", function()
    for _, level in ipairs({ "medium", "hard", "survival" }) do
      local log, _, X = play(def, level, { 100, 100 }, still(6), 4, function(cmd) return cmd.strike end)
      local up, off, down = find(log, "windup"), nil, find(log, "strike")
      for _, e in ipairs(log) do if e.cmd.leap and e.cmd.leap.start then off = e end end
      assert.is_not_nil(down, level)
      assert.is_near(P.stat(def, level, "cricket", "windupSeconds"), off.t - up.t, DT + 1e-6, level)
      assert.is_near(0.7, down.t - off.t, DT + 1e-6, level)
      assert.is_near(106 - C.LEAP_SHORT_M, X[1], 0.05, level)
    end
  end)

  it("misses one who walks on, dodges or runs (BE06)", function()
    local walk = def.encounter.player.walkMps
    for _, way in ipairs({ { 0, walk }, { 0, -walk }, { walk, 0 }, { 0, -def.encounter.player.runMps } }) do
      local log = play(def, "medium", { 100, 100 }, function(t) return { 106 + way[1] * t, 100 + way[2] * t, 0 } end, 2.5)
      assert.is_not_nil(find(log, "leap"))
      assert.is_nil(find(log, "strike"), way[1] .. "," .. way[2])
    end
    -- Walking towards it is walking into it.
    local towards = play(def, "medium", { 100, 100 }, function(t) return { 106 - walk * t, 100, 0 } end, 2.5)
    assert.is_not_nil(find(towards, "strike"))
    -- Still until it is in the air, then a dodge aside: 2.5 m in 0.35 s.
    local now, off = 0, nil
    local log = play(def, "medium", { 100, 100 }, function(t)
      now = t
      return { 106, 100 + (off and math.min(2.5, (t - off) / 0.35 * 2.5) or 0), 0 }
    end, 2.5, function(cmd) if cmd.leap and cmd.leap.start then off = now end end)
    assert.is_not_nil(off)
    assert.is_nil(find(log, "strike"))
  end)

  it("lands on one who stands where it comes down, though a slow frame shows it short", function()
    for _, short in ipairs({ 0, 2, 4 }) do
      local st = C.new(def, "K1")
      local Pl = { 106, 100, 0 }
      local sense = function(X) return { X = X, heading = 90, player = Pl, clear = true, protected = false } end
      local cmd, X = nil, { 100, 100, 0 }
      for _ = 1, 200 do
        cmd = C.step(def, "medium", st, sense(X), DT)
        if cmd.leap then X = { cmd.leap.to[1] - short, 100, 0 } end
        if st.phase == "recover" then break end
      end
      assert.are.equal(short < 4, cmd.strike, short)
    end
  end)

  it("turns to one who stepped aside as it rests, and leaps again", function()
    -- A dodge as it takes off leaves them 2.9 m away and out of its sight.
    local now, off = 0, nil
    local log = play(def, "medium", { 100, 100 }, function(t)
      now = t
      return { 106, 100 + (off and math.min(2.5, (t - off) / 0.35 * 2.5) or 0), 0 }
    end, 8, function(cmd) if cmd.leap and cmd.leap.start and not off then off = now end return cmd.strike end)
    local down = log[#log]
    assert.is_true(down.cmd.strike)
    local cycle = 0.7 + P.stat(def, "medium", "cricket", "recoverySeconds") + P.stat(def, "medium", "cricket", "windupSeconds") + 0.7
    assert.is_near(cycle, down.t - off, 0.3)
    for _, e in ipairs(log) do assert.are_not.equal("search", e.mode, tostring(e.t)) end
  end)

  it("leaps 8 m at the most, and comes on in leaps slower than a run", function()
    local log, _, X = play(def, "medium", { 100, 100 }, still(24), 0.9 + 0.75)
    local leap = find(log, "leap").cmd.leap
    assert.is_near(8, S.distH({ 100, 100 }, leap.to), 0.26)
    assert.is_near(108, X[1], 0.3)
    for _, level in ipairs({ "medium", "hard", "survival" }) do
      local cycle = P.stat(def, level, "cricket", "windupSeconds") + P.stat(def, level, "cricket", "leapSeconds")
                    + P.stat(def, level, "cricket", "recoverySeconds")
      assert.is_true(P.stat(def, level, "cricket", "leapM") / cycle < def.encounter.player.runMps, level)
    end
  end)

  it("chirps on its round and is silent from the moment it gathers itself until it is down (BE06)", function()
    local st = C.new(def, "K1")
    assert.are.equal("CHIRP", C.voice(def, st))
    local log = play(def, "medium", { 100, 100 }, still(6), 3)
    local up = find(log, "windup")
    local down = find(log, "strike")
    for _, e in ipairs(log) do
      if e.t >= up.t and e.t < down.t then assert.is_nil(e.voice, tostring(e.t)) end
      if e.t >= down.t then assert.are.equal("CHIRP", e.voice, tostring(e.t)) end
    end
  end)

  it("never comes down in the refuge, nor leaps over it (BE03)", function()
    local c, r = def.clearing.centerM, C.edgeRadius(def, "medium")
    for bearing = 0, 350, 10 do
      local b = math.rad(bearing)
      local X = { c[1] + math.sin(b) * (r + 3), c[2] + math.cos(b) * (r + 3), 0 }
      for across = -4, 4, 2 do
        local Pl = { c[1] - math.sin(b) * 2 + math.cos(b) * across, c[2] - math.cos(b) * 2 - math.sin(b) * across, 0 }
        local to = C.leapTo(def, "medium", X, Pl, 8)
        assert.is_true(S.distH(to, c) >= r - 1e-6, ("%d %d"):format(bearing, across))
      end
    end
    -- Nor onto ground too bright for it: mission 1's meadow.
    local home = require("domain.fixtures.tutorial_01")
    local shade = home.shadeRegions[1].polygonEN
    local at = { (shade[1][1] + shade[3][1]) / 2, (shade[1][2] + shade[3][2]) / 2, 0 }
    for bearing = 0, 350, 10 do
      local b = math.rad(bearing)
      local to = C.leapTo(home, "medium", at, { at[1] + math.sin(b) * 60, at[2] + math.cos(b) * 60, 0 }, 60)
      assert.is_true(C.groundAllowed(home, "medium", to), tostring(bearing))
    end
  end)

  it("finishes the leap it is in when the Surveyor reaches the refuge, and hurts nobody there", function()
    local c = def.clearing.centerM
    local r = def.clearing.radiusM
    local out = { c[1] + C.edgeRadius(def, "medium") + 4, c[2], 0 }
    local log = play(def, "medium", { out[1] + 5, out[2] }, function(t) return t < 1.0 and out or { c[1] + r - 1, c[2], 0 } end, 4)
    assert.is_not_nil(find(log, "leap"))
    assert.is_nil(find(log, "strike"))
    assert.are.equal("retreat", log[#log].mode)
  end)
end)

describe("the bee", function()
  local def = mission("bee")

  it("marks the blow that lands as its last, and no other (BE05)", function()
    local log = play(def, "medium", { 100, 100 }, function() return { 101, 100, 0 } end, 3, function(cmd) return cmd.strike end)
    assert.is_true(find(log, "strike").cmd.sting)
    assert.are.equal(45, P.stat(def, "medium", "bee", "hitDamage"))
    log = play(def, "medium", { 100, 100 }, function(t) return { t < 0.4 and 101 or 106, 100, 0 } end, 1.2)
    assert.is_not_nil(find(log, "windup"))
    assert.is_nil(find(log, "sting"))
    log = play(mission("mutant-ant"), "medium", { 100, 100 }, function() return { 101, 100, 0 } end, 3)
    assert.is_not_nil(find(log, "strike"))
    assert.is_nil(find(log, "sting"))
  end)
end)

describe("the fly", function()
  local def = mission("fly")

  it("wanders and follows slower than the Surveyor's walk, and never strikes", function()
    for _, level in ipairs({ "medium", "hard", "survival" }) do
      assert.is_true(P.stat(def, level, "fly", "pursueMps") < def.encounter.player.walkMps, level)
      local st = C.new(def, "K1")
      assert.are.equal(P.stat(def, level, "fly", "patrolMps"), C.step(def, level, st, { X = { 100, 90, 0 }, heading = 0 }, DT).speed)
      local log, _, X = play(def, level, { 100, 100 }, function() return { 104, 100, 0 } end, 12)
      assert.is_nil(find(log, "windup"), level)
      assert.is_nil(find(log, "strike"), level)
      assert.are.equal("pursue", log[#log].mode, level)
      assert.is_near(P.stat(def, level, "fly", "nearM"), S.distH(X, { 104, 100 }), 0.1, level)
    end
  end)

  it("sickens whoever is near, by the nearest one alone, never in the refuge (BE07, BE03)", function()
    local function smell(flies, X, protected) return C.smell(def, "medium", flies, X, protected) end
    assert.are.equal(5, smell({ { 100, 100, 0 } }, { 105.9, 100, 0 }))
    assert.are.equal(0, smell({ { 100, 100, 0 } }, { 106.1, 100, 0 }))
    assert.are.equal(0, smell({ { 100, 100, 6 } }, { 101, 100, 0 }))
    assert.are.equal(5, smell({ { 100, 100, 0 }, { 101, 100, 0 } }, { 102, 100, 0 }))
    assert.are.equal(0, smell({}, { 102, 100, 0 }))
    assert.are.equal(0, smell({ { 100, 100, 0 } }, { 102, 100, 0 }, true))
    assert.are.equal(0, C.smell(def, "easy", { { 100, 100, 0 } }, { 100, 100, 0 }))
  end)

  it("is heard more than twice as far as it smells: it buzzes whatever it does", function()
    local st = C.new(def, "K1")
    for _, mode in ipairs(C.MODES) do
      st.mode = mode
      assert.are.equal("BUZZ", C.voice(def, st), mode)
    end
    assert.is_nil(C.voice(mission("mutant-ant"), C.new(mission("mutant-ant"), "K1")))
  end)
end)

-- A creature of the quarry's with the Surveyor's own steps about it: at(t)
-- says where they are and how they go ("run", "walk" or nil, standing). Each
-- half second of moving is a step, which it takes in as F.hears says.
local function stalk(def, level, X, at, seconds, opts)
  opts = opts or {}
  local species = def.layout.patrols[1].species
  local st, t, log, stepIn = opts.st or C.new(def, "K1"), 0, {}, 0
  X = { X[1], X[2], X[3] or 0 }
  local heading = opts.heading or 0
  while t < seconds do
    local Pl, how = at(t, X)
    stepIn = stepIn - DT
    local noise = nil
    if how and stepIn <= 0 then
      stepIn = 0.5
      if F.hears(def, X, how, Pl, level, species) then noise = { Pl[1], Pl[2], Pl[3] } end
    end
    local cmd = C.step(def, level, st, { X = X, heading = heading, player = Pl, clear = opts.clear ~= false, noise = noise,
      protected = S.distH(Pl, def.clearing.centerM) <= def.clearing.radiusM, hidden = {} }, DT)
    log[#log + 1] = { t = t, X = { X[1], X[2] }, cmd = cmd, mode = st.mode, d = S.distH(X, Pl), voice = C.voice(def, st, cmd.goal ~= nil),
                      cue = C.cue(def, "K1", cmd) }
    if cmd.goal then
      heading = math.deg(math.atan2(cmd.goal[1] - X[1], cmd.goal[2] - X[2]))
      local d = S.distH(X, cmd.goal)
      local k = d > 1e-9 and math.min(1, cmd.speed * DT / d) or 0
      X[1], X[2] = X[1] + (cmd.goal[1] - X[1]) * k, X[2] + (cmd.goal[2] - X[2]) * k
    end
    t = t + DT
  end
  return log, st, X
end

local function nearest(log)
  local d = math.huge
  for _, e in ipairs(log) do d = math.min(d, e.d) end
  return d
end

describe("the termite", function()
  local def = mission("termite")
  local LEVELS = { "medium", "hard", "survival" }

  it("passes a Surveyor who stands still, in plain sight and close by (BE04)", function()
    for _, level in ipairs(LEVELS) do
      -- Two metres off its round, looked at all the way.
      local log = stalk(def, level, { 100, 100 }, function() return { 110, 102, 0 }, nil end, 25)
      assert.is_true(nearest(log) < 2.1, level)
      for _, e in ipairs(log) do
        assert.are.equal("patrol", e.mode, level)
        assert.is_nil(e.cmd.strike, level)
      end
    end
  end)

  it("comes for one who runs, from far, and for one who walks, from near", function()
    for _, level in ipairs(LEVELS) do
      for how, key in pairs({ run = "feelRunM", walk = "feelWalkM" }) do
        local reach = P.stat(def, level, "termite", key)
        local function noticed(d)
          local log = stalk(def, level, { 100, 100 }, function(_, X) return { X[1], X[2] - d, 0 }, how end, 0.2)
          return log[1].mode == "pursue", log[1]
        end
        local yes, first = noticed(reach - 0.5)
        assert.is_true(yes, level .. " " .. how)
        assert.are.equal("ROLL", first.cue, level .. " answers what it feels")
        assert.is_false(noticed(reach + 0.5), level .. " " .. how)
      end
      assert.is_true(P.stat(def, level, "termite", "feelRunM") > 2 * P.stat(def, level, "termite", "feelWalkM"), level)
      assert.is_true(P.stat(def, level, "termite", "pursueMps") < def.encounter.player.runMps, level)
    end
  end)

  it("goes to where the last step fell, feels about there and goes back, whoever stands beyond its touch", function()
    -- Ran past at 20 m, then walked on for 6 m, out of its reach, and stands.
    local function at(t)
      if t < 2 then return { 100 + 5 * t, 80, 0 }, "run" end
      if t < 6 then return { 110 + 1.6 * (t - 2), 80, 0 }, "walk" end
      return { 116.4, 80, 0 }, nil
    end
    local log = stalk(def, "medium", { 100, 100 }, at, 30)
    local chased, searched, arrived = false, 0, nil
    for _, e in ipairs(log) do
      chased = chased or e.mode == "pursue"
      if e.mode == "search" then
        searched = searched + DT
        arrived = arrived or e.X
      end
      assert.is_nil(e.cmd.windup)
      if e.mode == "pursue" then assert.is_nil(e.voice, "silent while it comes") end
    end
    assert.is_true(chased)
    -- The last step it felt was the last of the run, near (110, 80).
    assert.is_true(S.distH(arrived, { 110, 80 }) <= 2.6, ("%.1f, %.1f"):format(arrived[1], arrived[2]))
    assert.is_near(P.stat(def, "medium", "termite", "searchSeconds"), searched, 0.2)
    assert.are.equal("patrol", log[#log].mode)
    assert.are.equal("KNOCK", log[#log].voice)
  end)

  it("strikes what it touches, and only that", function()
    local log = stalk(def, "medium", { 100, 100 }, function(t) return { 100, 88, 0 }, t < 0.4 and "run" or nil end, 8)
    local blow
    for _, e in ipairs(log) do blow = blow or e.cmd.strike and e or nil end
    assert.is_not_nil(blow, "ran beside it and stood where the last step fell")
    log = stalk(def, "medium", { 100, 100 }, function(t)
      return t < 0.4 and { 100, 88, 0 } or { 102.5, 88, 0 }, t < 0.4 and "run" or nil
    end, 8)
    for _, e in ipairs(log) do assert.is_nil(e.cmd.windup) end
    assert.is_true(nearest(log) < 3.5)
  end)

  it("keeps after one who goes on running beside it, blow after blow", function()
    local log = stalk(def, "medium", { 100, 100 }, function(t, X)
      -- Round it at six metres, as fast as they can.
      return { X[1] + 6 * math.cos(t), X[2] + 6 * math.sin(t), 0 }, "run"
    end, 12)
    for i, e in ipairs(log) do if i > 1 then assert.are_not.equal("patrol", e.mode) end end
    local rolls = 0
    for _, e in ipairs(log) do if e.cue == "ROLL" then rolls = rolls + 1 end end
    assert.are.equal(1, rolls, "it answers once, not at every step")
  end)

  it("feels nothing of the refuge, and stops at the bright ring (BE03)", function()
    assert.is_false(F.hears(def, { 24, 0, 0 }, "run", { 10, 0, 0 }, "medium", "termite"))
    local log = stalk(def, "medium", { 40, 0 }, function() return { 20, 0, 0 }, "run" end, 20)
    for _, e in ipairs(log) do assert.is_true(S.distH(e.X, def.clearing.centerM) >= 22, e.mode) end
  end)
end)

describe("the cockroach", function()
  local def = mission("cockroach")
  local LEVELS = { "medium", "hard", "survival" }

  it("never loses a Surveyor it has seen, however far, whatever stands between (BE10)", function()
    for _, level in ipairs(LEVELS) do
      local seen
      -- Seen at 15 m, then away at a run for half a minute, behind walls.
      local st = C.new(def, "K1")
      local _, _, X = stalk(def, level, { 100, 100 }, function() return { 115, 100, 0 } end, 1, { st = st, heading = 90 })
      assert.are.equal("pursue", st.mode, level)
      local log = stalk(def, level, X, function(t) return { 115 + math.min(5 * t, 150), 100, 0 }, t < 30 and "run" or nil end, 110,
        { st = st, clear = false })
      for _, e in ipairs(log) do
        seen = math.max(seen or 0, e.d)
        assert.is_true(e.mode == "pursue" or e.mode == "attack", level .. " " .. e.mode)
      end
      assert.is_true(seen > 90, level .. " outrun")
      assert.is_true(log[#log].d < 3, level .. " still came: " .. log[#log].d)
    end
  end)

  it("is a little faster than the walk, slower than any other, and leaves time to read a mark", function()
    local p = def.encounter.player
    for _, level in ipairs(LEVELS) do
      local mps = P.stat(def, level, "cockroach", "pursueMps")
      assert.is_true(mps > p.walkMps and mps < p.runMps / 2, level)
      -- Ten seconds of running: more than an open sky's reading and a blow.
      local lead = 10 * (p.runMps - mps) / mps
      assert.is_true(lead > def.rover.dwellSeconds + P.stat(def, level, "cockroach", "windupSeconds"), level)
      assert.is_true(P.stat(def, level, "cockroach", "patrolMps") < p.walkMps, level)
    end
  end)

  it("follows into the bright ring that stops the others on Medium, never into the refuge (BE03)", function()
    assert.are.equal(18, C.edgeRadius(def, "medium", "cockroach"))
    assert.are.equal(22, C.edgeRadius(def, "medium", "mutant-ant"))
    assert.is_true(P.creatureMayEnter(def, "medium", { 20, 0, 0 }, "cockroach"))
    assert.is_false(P.creatureMayEnter(def, "medium", { 17, 0, 0 }, "cockroach"))
    local function into(t) return t < 12 and { 19.5, 0, 0 } or { 5, 0, 0 }, nil end
    local log = stalk(def, "medium", { 40, 0 }, into, 40, { heading = 270 })
    local ring, last = false, nil
    for _, e in ipairs(log) do
      local r = S.distH(e.X, def.clearing.centerM)
      assert.is_true(r >= 18, "inside the refuge")
      ring = ring or r < 22
      last = e
    end
    assert.is_true(ring, "came into the ring")
    assert.are_not.equal("pursue", last.mode, "the refuge ends it")
    assert.are_not.equal("attack", last.mode)
  end)

  it("winds up slowly, hits hard, and hisses first", function()
    for _, level in ipairs(LEVELS) do
      local log = stalk(def, level, { 100, 100 }, function() return { 106, 100, 0 } end, 12, { heading = 90 })
      local up, down = nil, nil
      for _, e in ipairs(log) do
        if e.cmd.windup and not up then up = e end
        if e.cmd.strike and not down then down = e end
      end
      assert.are.equal("HISS", log[1].cue, level)
      assert.are.equal("HISS", up.cue, level)
      assert.is_near(P.stat(def, level, "cockroach", "windupSeconds"), down.t - up.t, DT + 1e-6, level)
      assert.is_true(P.stat(def, level, "cockroach", "windupSeconds") > P.stat(def, level, "mutant-ant", "windupSeconds"), level)
      assert.is_true(2 * P.stat(def, level, "cockroach", "hitDamage") >= def.encounter.player.health, level)
    end
  end)

  it("drags its legs while it walks, and is silent standing", function()
    local st = C.new(def, "K1")
    assert.are.equal("DRAG", C.voice(def, st, true))
    assert.is_nil(C.voice(def, st, false))
  end)
end)
