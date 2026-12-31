local C = require("domain.creature")
local S = require("domain.survey")
local P = require("domain.perils")
local H = require("tests.helpers")

-- Moves a creature along the commands it gives, at 20 Hz, for up to
-- `seconds`. world.player(t) gives the player position (or nil), world.clear
-- and world.hidden the line-of-sight answers. Returns a log of steps.
local function run(def, level, st, X, world, seconds, stopWhen)
  local dt, t, log = 0.05, 0, {}
  local heading = world.heading or 0
  X = { X[1], X[2], X[3] or 0 }
  while t < seconds do
    t = t + dt
    local Pl = world.player and world.player(t) or nil
    local sense = {
      X = X, heading = heading, player = Pl,
      clear = world.clear == nil and true or world.clear,
      protected = Pl ~= nil and S.distH(Pl, def.clearing.centerM) <= def.clearing.radiusM,
      hidden = world.hidden, noise = world.noise and world.noise(t) or nil,
      hurt = world.hurt and world.hurt(t) or false,
    }
    local cmd = C.step(def, level, st, sense, dt)
    if cmd.goal then
      local dx, dy = cmd.goal[1] - X[1], cmd.goal[2] - X[2]
      local d = math.sqrt(dx * dx + dy * dy)
      local stepM = math.min(d, cmd.speed * dt)
      if d > 1e-9 then
        X = { X[1] + dx / d * stepM, X[2] + dy / d * stepM, 0 }
        heading = math.deg(math.atan2(dx, dy))
      end
    end
    log[#log + 1] = { t = t, mode = st.mode, X = X, cmd = cmd }
    if stopWhen and stopWhen(st, cmd, t, X) then break end
  end
  return log, X
end

local function modes(log)
  local out = {}
  for _, e in ipairs(log) do
    if out[#out] ~= e.mode then out[#out + 1] = e.mode end
  end
  return out
end

local function minRadius(def, log)
  local r = math.huge
  for _, e in ipairs(log) do r = math.min(r, S.distH(e.X, def.clearing.centerM)) end
  return r
end

describe("creature", function()
  local def
  before_each(function() def = H.def() end)

  describe("tolerance edge", function()
    it("is never crossed on the way to one on the other side of the refuge (C7.4)", function()
      for _, level in ipairs({ "medium", "hard" }) do
        for _, kind in ipairs({ "mutant-ant", "cockroach" }) do
          local edge = C.edgeRadius(def, level, kind)
          for _, from in ipairs({ edge + 0.5, edge + 3, 45 }) do
            for _, to in ipairs({ edge + 1.5, 30 }) do
              for a = 0, 350, 10 do
                local X, goal, least, steps = { from, 0, 0 }, { to * math.cos(math.rad(a)), to * math.sin(math.rad(a)), 0 }, math.huge, 0
                while S.distH(X, goal) > 0.6 and steps < 4000 do
                  local w = C.waypoint(def, level, X, goal, kind)
                  local d = S.distH(X, w)
                  X = { X[1] + (w[1] - X[1]) / d * math.min(d, 0.1), X[2] + (w[2] - X[2]) / d * math.min(d, 0.1), 0 }
                  least, steps = math.min(least, S.distH(X, { 0, 0 })), steps + 1
                end
                local what = ("%s %s from %.1f to %.1f at %d"):format(level, kind, from, to, a)
                assert.is_true(steps < 4000, what .. ": never there")
                assert.is_true(least >= edge, what .. (": %.2f m"):format(least))
              end
            end
          end
        end
      end
    end)
    it("is the bright ring's outer edge on Medium and the refuge edge above", function()
      assert.are.equal(22, C.edgeRadius(def, "medium"))
      assert.are.equal(18, C.edgeRadius(def, "hard"))
      assert.are.equal(18, C.edgeRadius(def, "survival"))
    end)

    it("clamps a goal inside the edge out to the edge plus the margin", function()
      local g = C.clampToEdge(def, "medium", { 10, 0, 0 })
      H.near(g[1], 22 + C.EDGE_MARGIN_M, 1e-9, "east")
      H.near(g[2], 0, 1e-9, "north")
      assert.are.same({ 40, 5, 0 }, C.clampToEdge(def, "medium", { 40, 5, 0 }))
    end)

    it("routes a leg that would cross the refuge around it", function()
      local w = C.waypoint(def, "medium", { -40, 1, 0 }, { 40, 1, 0 })
      assert.is_true(S.distH(w, def.clearing.centerM) > 22.5)
      assert.are.same({ 40, 30, 0 }, C.waypoint(def, "medium", { -40, 30, 0 }, { 40, 30, 0 }))
    end)
  end)

  describe("sight", function()
    it("needs range, the field of view and a clear line", function()
      assert.is_true(C.sees(def, "medium", { 0, 40 }, 0, { 0, 60 }, true))
      assert.is_false(C.sees(def, "medium", { 0, 40 }, 0, { 0, 66 }, true))   -- 26 m > 25 m
      assert.is_true(C.sees(def, "hard", { 0, 40 }, 0, { 0, 66 }, true))      -- 35 m on Hard
      assert.is_false(C.sees(def, "medium", { 0, 40 }, 0, { 0, 60 }, false))  -- cover
      assert.is_true(C.sees(def, "medium", { 0, 40 }, 0, { 10, 50 }, true))   -- 45 degrees off
      assert.is_false(C.sees(def, "medium", { 0, 40 }, 0, { 10, 40 }, true))  -- 90 degrees off
      assert.is_false(C.sees(def, "medium", { 0, 40 }, 0, { 0, 30 }, true))   -- behind
    end)

    it("makes out a crouched player from 0.6 of that, unless it is already after them", function()
      assert.is_true(C.sees(def, "medium", { 0, 40 }, 0, { 0, 54.9 }, true, nil, true))
      assert.is_false(C.sees(def, "medium", { 0, 40 }, 0, { 0, 55.1 }, true, nil, true))   -- 15.1 m > 15 m
      assert.is_true(C.sees(def, "hard", { 0, 40 }, 0, { 0, 60.9 }, true, nil, true))       -- 21 m on Hard
      local function step(st, crouched)
        C.step(def, "medium", st, { X = { 0, 60 }, heading = 0, player = { 0, 80 }, clear = true, crouched = crouched }, 0.1)
        return st.mode
      end
      assert.are.equal("patrol", step(C.new(def, "C1"), true))
      local st = C.new(def, "C1")
      assert.are.equal("pursue", step(st, false))
      assert.are.equal("pursue", step(st, true))
      assert.are.same({ 0, 80 }, { st.lastSeen[1], st.lastSeen[2] })
    end)
  end)

  describe("patrol", function()
    it("walks the nodes in order at the patrol speed, looping", function()
      local st = C.new(def, "C1")
      local nodes = def.layout.patrols[1].nodesM
      local visited = {}
      local log = run(def, "medium", st, nodes[1], {}, 200, function(s)
        if visited[#visited] ~= s.node then visited[#visited + 1] = s.node end
        return #visited >= 6
      end)
      assert.are.same({ 2, 3, 4, 1, 2 }, { visited[1], visited[2], visited[3], visited[4], visited[5] })
      assert.are.equal(def.encounter.creatureCommon.patrolMps, log[1].cmd.speed)
    end)
  end)

  describe("pursuit and attack", function()
    it("pursues a seen player at the pursue speed and strikes after the windup", function()
      local st = C.new(def, "C3")
      local player = { 60, 70, 0 }
      local log = run(def, "medium", st, { 60, 50 }, { player = function() return player end }, 12,
        function(_, cmd) return cmd.strike end)
      assert.are.same({ "pursue", "attack" }, modes(log))
      assert.are.equal(P.stat(def, "medium", "mutant-ant", "pursueMps"), log[1].cmd.speed)
      local windup, strike
      for _, e in ipairs(log) do
        if e.cmd.windup then windup = e.t end
        if e.cmd.strike then strike = e.t end
      end
      H.near(strike - windup, 0.8, 0.051, "windup")
    end)

    it("leaves room: one that stands too near backs off between its blows, facing the player (C7.1c)", function()
      local st = C.new(def, "C3")
      C.step(def, "hard", st, { X = { 60, 60, 0 }, heading = 0, player = { 60, 62, 0 }, clear = true, protected = false }, 0.05)
      assert.are.equal("attack", st.mode)
      local X, Pl, t, struck, after, least = { 60, 61.5, 0 }, { 60, 62, 0 }, 0, nil, nil, math.huge
      while t < 1.5 do
        t = t + 0.05
        local cmd = C.step(def, "hard", st, { X = X, heading = 0, player = Pl, clear = true, protected = false }, 0.05)
        if cmd.strike then struck = t end
        if cmd.back then
          assert.is_truthy(struck, "not while it winds up")
          assert.is_true(cmd.face)
          assert.is_nil(cmd.goal)
          X = { X[1], X[2] - cmd.speed * 0.05, 0 }
          after = after or t
        end
        least = math.min(least, S.distH(X, Pl))
      end
      assert.is_true(after - struck <= 0.051, "as soon as the blow is over")
      assert.is_true(S.distH(X, Pl) >= C.ROOM_M + C.ROOM_PAST_M - 0.001 and S.distH(X, Pl) < 1.3, tostring(S.distH(X, Pl)))
      assert.are.equal(0.5, least)
    end)

    it("does not back off into the light", function()
      local st = C.new(def, "C3")
      local edge = C.edgeRadius(def, "medium")
      local X, Pl = { edge + 0.3, 0, 0 }, { edge + 0.8, 0, 0 }
      C.step(def, "medium", st, { X = { edge + 2.5, 0, 0 }, heading = 270, player = Pl, clear = true, protected = false }, 0.05)
      for _ = 1, 60 do
        local cmd = C.step(def, "medium", st, { X = X, heading = 90, player = Pl, clear = true, protected = false }, 0.05)
        assert.is_nil(cmd.back)
      end
    end)

    it("backs off in the light its kind endures (C7.4)", function()
      local st = C.new(def, "C3")
      st.species = "cockroach"
      local edge, ants = C.edgeRadius(def, "medium", "cockroach"), C.edgeRadius(def, "medium")
      assert.is_true(ants - edge > 3)
      local X, Pl, back = { edge + 1.5, 0, 0 }, { edge + 2.1, 0, 0 }, false
      for _ = 1, 100 do
        local cmd = C.step(def, "medium", st, { X = X, heading = 90, player = Pl, clear = true, protected = false }, 0.05)
        back = back or cmd.back == true
      end
      assert.is_true(back)
    end)

    it("misses a player who dodged out of reach during the windup", function()
      local st = C.new(def, "C3")
      local dodged = nil
      local log = run(def, "medium", st, { 60, 50 }, { player = function(t)
        if st.mode == "attack" and not dodged then dodged = t end
        if dodged and t - dodged > 0.3 then return { 60, 72.5 + 2.5, 0 } end
        return { 60, 72.5, 0 }
      end }, 12, function(s) return s.phase == "recover" end)
      local last = log[#log]
      assert.is_false(last.cmd.strike)
    end)

    it("recovers, then pursues again", function()
      local st = C.new(def, "C3")
      local player = { 60, 70, 0 }
      local log = run(def, "hard", st, { 60, 50 }, { player = function() return player end }, 20)
      local strikes = 0
      for _, e in ipairs(log) do if e.cmd.strike then strikes = strikes + 1 end end
      -- Each cycle: windup 0.6 s, recovery 1.2 s.
      assert.is_true(strikes >= 8 and strikes <= 11, "strikes " .. strikes)
    end)

    it("searches the last known position when sight is lost, then patrols", function()
      local st = C.new(def, "C3")
      local log = run(def, "medium", st, { 60, 50 }, {
        player = function(t) return t < 1 and { 60, 70, 0 } or { 60, 74, 0 } end,
        clear = true,
      }, 1)
      assert.are.equal("pursue", st.mode)
      -- Cover from now on.
      log = run(def, "medium", st, log[#log].X, { player = function() return { 60, 74, 0 } end, clear = false }, 30)
      -- It runs on to where it last saw the player, then searches there.
      assert.are.same({ "pursue", "search", "patrol" }, modes(log))
      local searchEnd
      for _, e in ipairs(log) do if e.mode == "patrol" then searchEnd = e.t break end end
      assert.is_true(searchEnd >= 8, "searched " .. searchEnd)
    end)

    it("searches from where it is held when it cannot reach the last known position", function()
      -- One of its pack stands there already, or a rock does.
      local st = C.new(def, "C3")
      local X, Pl = { 100, 100, 0 }, { 104, 100, 0 }
      C.step(def, "medium", st, { X = X, heading = 90, player = Pl, clear = true, protected = false }, 0.05)
      assert.are.equal("pursue", st.mode)
      local held, t = { 102.5, 100, 0 }, 0
      while st.mode == "pursue" and t < 60 do
        t = t + 0.05
        C.step(def, "medium", st, { X = held, heading = 90, player = { 180, 100, 0 }, clear = false, protected = false }, 0.05)
      end
      assert.are.equal("search", st.mode)
      assert.is_true(t < C.STALL_SECONDS + 0.2, "held for " .. t)
    end)
  end)

  describe("the refuge", function()
    it("never enters ground brighter than its tolerance and gives up at the edge", function()
      for _, level in ipairs({ "medium", "hard" }) do
        local st = C.new(def, "C3")
        -- The player runs from 40 m out into the bright ring (20 m) and waits there.
        local log = run(def, level, st, { 0, 60 }, { heading = 180, player = function(t)
          return { 0, math.max(20, 40 - 5 * t), 0 }
        end }, 30)
        local m = modes(log)
        if level == "medium" then
          assert.are.same({ "pursue", "search", "patrol" }, m)
          assert.is_true(minRadius(def, log) >= 22, "min radius " .. minRadius(def, log))
        else
          -- Hard ants endure the ring: they reach the player there.
          assert.are.equal("attack", m[2])
        end
      end
    end)

    it("never strikes a protected player and retreats to a hidden node", function()
      local st = C.new(def, "C3")
      local inside = false
      local log = run(def, "hard", st, { 30, 30 }, { heading = 225,
        player = function() return inside and { 10, 10, 0 } or { 17, 15, 0 } end,
        hidden = { [2] = true },
      }, 60, function(s) if s.mode == "attack" then inside = true end return s.mode == "patrol" end)
      for _, e in ipairs(log) do assert.is_falsy(e.cmd.strike) end
      local m = modes(log)
      assert.are.same({ "pursue", "attack", "retreat", "search", "patrol" }, m)
      assert.are.equal(2, st.retreat)
      local arrived
      for _, e in ipairs(log) do if e.mode == "search" then arrived = e.X break end end
      assert.is_true(S.distH(arrived, def.layout.retreatNodesM[2]) <= C.ARRIVE_M)
      assert.is_true(minRadius(def, log) >= 18)
    end)

    it("ignores damage and noise while retreating", function()
      local st = C.new(def, "C3")
      st.mode, st.retreat, st.timer = "retreat", 1, 0
      local cmd = C.step(def, "medium", st, { X = { 30, -10, 0 }, heading = 180, player = { 5, 0, 0 },
        clear = true, protected = true, hurt = true, noise = { 25, -12, 0 } }, 0.05)
      assert.are.equal("retreat", st.mode)
      assert.are.same(def.layout.retreatNodesM[1], cmd.goal)
    end)

    it("counts a retreat node it stalls short of as reached", function()
      -- The engine's walk stops 1.4 m from node 3, outside ARRIVE_M.
      local st = C.new(def, "C3")
      st.mode, st.retreat, st.timer = "retreat", 3, 0
      local node = def.layout.retreatNodesM[3]
      local X = { node[1] - 1, node[2] + 1, 0 }
      local sense = { X = X, heading = 0, player = { 5, 0, 0 }, clear = false, protected = true }
      local t = 0
      while st.mode == "retreat" and t < 10 do
        C.step(def, "hard", st, sense, 0.05)
        t = t + 0.05
      end
      assert.are.equal("search", st.mode)
      assert.is_true(t >= C.STALL_SECONDS and t < C.STALL_SECONDS + 0.2)
    end)

    it("keeps walking while it makes progress", function()
      local st = C.new(def, "C3")
      st.mode, st.retreat, st.timer = "retreat", 3, 0
      local node = def.layout.retreatNodesM[3]
      for k = 1, 200 do
        local X = { node[1] - 30 + k * 0.1, node[2], 0 }
        C.step(def, "hard", st, { X = X, heading = 90, clear = false }, 0.05)
      end
      assert.are.equal("retreat", st.mode)
    end)

    it("gives up a node it moves about below without coming nearer", function()
      -- As one that fell beside the breach's bridge did: pacing to and fro.
      local st = C.new(def, "C3")
      st.mode, st.retreat, st.timer = "retreat", 3, 0
      local node = def.layout.retreatNodesM[3]
      local t = 0
      while st.mode == "retreat" and t < 60 do
        local X = { node[1] - 6, node[2] + 0.5 * math.sin(t), 0 }
        C.step(def, "hard", st, { X = X, heading = 90, clear = false }, 0.05)
        t = t + 0.05
      end
      assert.are.equal("search", st.mode)
      assert.is_true(t <= C.NO_NEARER_SECONDS + 2)
    end)

    it("picks the nearest hidden retreat node, or the nearest when none is hidden", function()
      assert.are.equal(3, C.retreatNode(def, { 50, 20 }, {}))
      assert.are.equal(1, C.retreatNode(def, { 50, 20 }, { [1] = true, [2] = true }))
      assert.are.equal(2, C.retreatNode(def, { 50, 20 }, { [2] = true }))
    end)
  end)

  describe("dismissal", function()
    it("cancels an attack in progress and walks away to the farthest spawn node", function()
      local st = C.new(def, "C3")
      local player = { 60, 70, 0 }
      run(def, "medium", st, { 60, 50 }, { player = function() return player end }, 12,
        function(s) return s.mode == "attack" end)
      C.dismiss(def, st, { 60, 69 }, player)
      assert.are.equal("leave", st.mode)
      local far, farD = nil, -1
      for i, n in ipairs(def.layout.spawnNodesM) do
        if S.distH(player, n) > farD then far, farD = i, S.distH(player, n) end
      end
      assert.are.equal(far, st.leave)
      -- In sight, unprotected, hurt and loud: it strikes nothing and leaves.
      local log = run(def, "medium", st, { 60, 69 }, { player = function() return player end,
        hurt = function() return true end, noise = function() return player end }, 3)
      for _, e in ipairs(log) do
        assert.is_falsy(e.cmd.strike)
        assert.is_falsy(e.cmd.windup)
        assert.is_false(e.cmd.gone)
        assert.are.equal("leave", e.mode)
      end
      assert.is_true(S.distH(log[#log].X, player) > S.distH({ 60, 69 }, player))
    end)

    it("turns to the node farthest from the player when the player moves toward its goal", function()
      local st = C.new(def, "C1")
      local nodes = def.layout.spawnNodesM
      C.dismiss(def, st, { 70, 100 }, { 20, 120, 1 })
      local goal = st.leave
      assert.are.equal(4, goal)
      -- A step to the side keeps the goal.
      C.step(def, "medium", st, { X = { 70, 100 }, player = { 25, 120, 1 }, clear = true }, 0.05)
      assert.are.equal(goal, st.leave)
      -- At the goal itself, the node farthest from there becomes the goal.
      local cmd = C.step(def, "medium", st, { X = { 170, 150 }, player = nodes[goal], clear = true }, 0.05)
      assert.are_not.equal(goal, st.leave)
      local d = S.distH(nodes[goal], nodes[st.leave])
      for _, n in ipairs(nodes) do assert.is_true(S.distH(nodes[goal], n) <= d) end
      assert.is_false(cmd.gone)
      assert.is_not_nil(cmd.goal)
    end)

    it("walks to a far node in legs the engine's travel can follow", function()
      local st = C.new(def, "C1")
      C.dismiss(def, st, { 40, 64, 0 }, { 40, 60, 0 })
      local node = def.layout.spawnNodesM[st.leave]
      local cmd = C.step(def, "medium", st, { X = { 40, 64, 0 }, player = { 40, 60, 0 }, clear = true }, 0.05)
      H.near(S.distH({ 40, 64 }, cmd.goal), C.LEAVE_LEG_M, 1e-9, "one leg")
      -- Toward the node: the leg's end is closer to it.
      assert.is_true(S.distH(cmd.goal, node) < S.distH({ 40, 64 }, node) - C.LEAVE_LEG_M + 1e-6)
      local near = { node[1] - 10, node[2], node[3] }
      cmd = C.step(def, "medium", st, { X = near, player = { 40, 60, 0 }, clear = true }, 0.05)
      H.near(S.distH(cmd.goal, node), 0, 1e-9, "the last leg ends at the node")
    end)

    it("is gone once the player cannot see it", function()
      local st = C.new(def, "C1")
      C.dismiss(def, st, { 70, 100 }, { 0, 0, 0 })
      local log = run(def, "medium", st, { 70, 100 }, { player = function() return { 0, 0, 0 } end, clear = false }, 0.1)
      assert.is_true(log[1].cmd.gone)
      assert.is_true(C.step(def, "medium", st, { X = { 70, 100, 0 } }, 0.05).gone)
      -- In a clear line but beyond the view.
      local far = C.new(def, "C1")
      C.dismiss(def, far, { 70, 100 }, { 0, 0, 0 })
      local P0 = { 70 - C.OUT_OF_VIEW_M + 1, 100, 0 }
      assert.is_false(C.step(def, "medium", far, { X = { 70, 100, 0 }, player = P0, clear = true }, 0.05).gone)
      P0[1] = 70 - C.OUT_OF_VIEW_M - 1
      assert.is_true(C.step(def, "medium", far, { X = { 70, 100, 0 }, player = P0, clear = true }, 0.05).gone)
    end)
  end)

  describe("noise", function()
    it("investigates a noise outside the refuge and ignores one inside it", function()
      local st = C.new(def, "C3")
      C.step(def, "medium", st, { X = { 45, 55 }, heading = 0, noise = { 5, 5, 0 } }, 0.05)
      assert.are.equal("patrol", st.mode)
      C.step(def, "medium", st, { X = { 45, 55 }, heading = 0, noise = { 40, 40, 0 } }, 0.05)
      assert.are.equal("investigate", st.mode)
    end)

    it("pursues an unprotected player who hurts it, even unseen", function()
      local st = C.new(def, "C3")
      C.step(def, "medium", st, { X = { 45, 55 }, heading = 0, player = { 45, 45, 0 }, clear = true, hurt = true }, 0.05)
      assert.are.equal("pursue", st.mode)
    end)
  end)
end)

-- C1.6 (TU05): mission 1's ants keep to the woodlot shade. The meadow
-- around it (sun level 6) is as closed to them as the refuge.
describe("creature in mission 1's woodlot", function()
  local home = require("domain.fixtures.tutorial_01")

  local function allOnShade(log)
    for _, e in ipairs(log) do
      if not P.creatureMayEnter(home, "medium", e.X) then return false, e.X end
    end
    return true
  end

  it("counts the meadow beyond its reach and the woodlot within it", function()
    assert.is_true(C.beyondEdge(home, "medium", { 100, 110, 0 }))
    assert.is_false(C.beyondEdge(home, "medium", { 100, 130, 0 }))
    assert.is_true(C.beyondEdge(home, "medium", home.spawnM))
    local g = C.clampToEdge(home, "medium", { 100, 100, 0 })
    H.near(g[1], 100, 1e-9, "x")
    H.near(g[2], 120 + C.EDGE_MARGIN_M, 1e-9, "y")
    assert.are.same({ 100, 130, 0 }, C.clampToEdge(home, "medium", { 100, 130, 0 }))
    -- A creature-free level keeps the old rule: only the clearing counts.
    assert.is_false(C.groundAllowed(home, "medium", home.spawnM))
    assert.is_true(C.groundAllowed(home, "easy", home.spawnM))
  end)

  it("loses a player who runs out into the meadow, and stays in the shade", function()
    for _, level in ipairs({ "medium", "hard" }) do
      local st = C.new(home, "W1")
      -- Seen 8 m away inside the woodlot, the player runs south at 5 m/s
      -- out into the meadow and waits there in plain view.
      local log = run(home, level, st, { 100, 136 }, { heading = 180, player = function(t)
        return { 100, math.max(95, 128 - 5 * t), 0 }
      end }, 30)
      local m = modes(log)
      assert.are.same({ "pursue", "search", "patrol" }, m, level)
      local ok, at = allOnShade(log)
      assert.is_true(ok, level .. " left the shade at " .. (at and (at[1] .. "," .. at[2]) or ""))
      for _, e in ipairs(log) do assert.is_falsy(e.cmd.strike, level .. " struck") end
    end
  end)

  it("never chases a player seen in the meadow", function()
    local st = C.new(home, "W1")
    local log = run(home, "medium", st, { 100, 125 }, { heading = 180, player = function() return { 100, 112, 0 } end }, 10)
    assert.are.same({ "patrol" }, modes(log))
    assert.is_true((allOnShade(log)))
  end)
end)
