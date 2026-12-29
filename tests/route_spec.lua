local R = require("domain.route")
local H = require("tests.helpers")

describe("route", function()
  local def
  before_each(function() def = H.def() end)

  it("runs from the road to the base, the five marks in order and back to submit", function()
    local plan = R.plan(def)
    local actions = {}
    for _, p in ipairs(plan) do
      if p.install then actions[#actions + 1] = "install" end
      if p.observe then actions[#actions + 1] = p.observe end
      if p.submit then actions[#actions + 1] = "submit" end
    end
    assert.are.same({ "install", "P01", "P02", "P03", "P04", "P05", "submit" }, actions)
    assert.are.same(def.spawnM, plan[1].go[1])
    -- Each leg starts where the last one ended, and each mark's leg ends
    -- within its occupation radius; P04's clear of the obstructed patch.
    local at
    for i, p in ipairs(plan) do
      if p.go then
        if at then H.near(R.length({ at, p.go[1] }), 0, 1e-9, "leg " .. i) end
        at = p.go[#p.go]
      elseif p.observe then
        local m
        for _, q in ipairs(def.points) do if q.id == p.observe then m = q.markM end end
        assert.is_true(R.length({ at, m }) <= def.rover.occupyRadiusM, p.observe)
      end
    end
    local _, spots = R.plan(def)
    assert.is_true(R.length({ spots.westOfP04, def.obstructedPatch.centerM }) > def.obstructedPatch.radiusM)
    assert.is_true(R.length({ spots.atBase, def.base.markM }) <= def.base.installRadiusM)
    assert.is_true(R.length({ spots.beside, def.base.markM }) <= def.base.submitRadiusM)
  end)

  it("notices by sight within range and field of view, and running footsteps within earshot", function()
    local A, north = { 0, 0 }, { 0, 1 }
    assert.is_true(R.notices(def, "medium", A, north, { 0, 24 }, false))
    assert.is_false(R.notices(def, "medium", A, north, { 0, 26 }, false))
    assert.is_true(R.notices(def, "hard", A, north, { 0, 30 }, false))
    -- Behind it, standing still: unnoticed even close; running: heard.
    assert.is_false(R.notices(def, "medium", A, north, { 0, -10 }, false))
    assert.is_true(R.notices(def, "medium", A, north, { 0, -10 }, true))
    assert.is_false(R.notices(def, "medium", A, north, { 0, -16 }, true))
  end)

  describe("a chase it outruns", function()
    -- A line of three nodes, the mark at the far end, one ant walking west
    -- towards it along the line from farther or nearer.
    local G = { nodes = { { 0, 0 }, { 10, 0 }, { 20, 0 } },
                adj = { { [2] = true }, { [1] = true, [3] = true }, { [2] = true } } }
    local CHASE = { pursue = 4.5, reach = 4, windup = 0.6 }
    local function hard(from)
      local ctx = R.context(def, "hard")
      ctx.walls = {}
      ctx.ants = { { id = "X", nodes = { { from, 0 }, { from - 30, 0 } }, loop = 60 } }
      return ctx
    end
    local stages = { { observe = 3 }, { goal = { [3] = true } } }

    it("observes a mark an ant far off notices, out of its reach to the end", function()
      local ctx = hard(60)
      assert.is_nil(R.search(G, ctx, 1, { 0 }, stages, { horizon = 10 }))
      local acts, T = R.search(G, ctx, 1, { 0 }, stages, { horizon = 10, chase = CHASE })
      assert.is_not_nil(acts)
      assert.are.equal("observe", acts[#acts].act)
      assert.is_true(T <= 10)
      -- From where the ant stands when the run starts, it cannot reach the plan.
      assert.is_true(R.outruns(G, CHASE, acts, 0, { 60, 0 }))
    end)

    it("does not when the ant is near enough to catch the dwell", function()
      assert.is_nil(R.search(G, hard(40), 1, { 0 }, stages, { horizon = 10, chase = CHASE }))
      assert.is_false(R.outruns(G, CHASE, { { act = "observe", from = 3, to = 3, t0 = 0, t1 = 2 } }, 0, { 30, 0 }))
    end)
  end)

  it("leaves out an absent ant (phase false) and counts the others", function()
    local ctx = R.context(def, "hard")
    local phases, C4 = {}, nil
    for i, a in ipairs(ctx.ants) do phases[i] = 0 if a.id == "C4" then C4 = a end end
    local at = R.onLoop(C4.nodes, 0)
    -- Standing on C4's loop where it stands, running: heard.
    assert.is_true(R.noticed(ctx, at, "run", phases, 0))
    -- C4 and its follower absent (their cell not loaded): nothing there notices.
    for i, a in ipairs(ctx.ants) do if a.id == "C4" or a.id == "C4b" then phases[i] = false end end
    assert.is_false(R.noticed(ctx, at, "run", phases, 0))
    -- C1 on its loop still does.
    assert.is_true(R.noticed(ctx, R.onLoop(ctx.ants[1].nodes, 0), "run", phases, 0))
  end)

  it("walks a patrol loop at its nodes and between them", function()
    local nodes = { { 0, 0 }, { 10, 0 }, { 10, 10 } }
    local X, dir = R.onLoop(nodes, 5)
    assert.are.same({ 5, 0 }, X)
    assert.are.same({ 1, 0 }, dir)
    X = R.onLoop(nodes, 10 + 10 + math.sqrt(200) + 5)
    assert.are.same({ 5, 0 }, X)
  end)

  -- F07: a no-kill route exists by timing alone. On Easy nothing patrols; on
  -- Medium and Hard each leg of the reference route has moments when no ant
  -- on its patrol would see or hear the surveyor on the leg and the dwell at
  -- its end. The thinnest windows are the legs to and from P05, inside C2's
  -- loop (specs/openmw.md M4a.3).
  it("leaves every leg a window on every level", function()
    for _, r in ipairs(R.windows(def, "easy")) do assert.are.equal(1, r.all) end
    local thinnest = 1
    for _, r in ipairs(R.windows(def, "medium")) do
      assert.is_true(r.all > 0, "medium leg " .. r.leg)
      thinnest = math.min(thinnest, r.all)
    end
    assert.is_true(thinnest >= 0.05, ("medium %.3f"):format(thinnest))
    for _, r in ipairs(R.windows(def, "hard")) do assert.is_true(r.all > 0, "hard leg " .. r.leg) end
  end)

  it("steps round a trap the hunch has named, on the side the line passes, then goes straight on", function()
    local c = { 5, 0.5 }
    local G = { 10, 0 }
    local P, around = R.sidestep({ 0, 0 }, G, { c })
    assert.is_true(around)
    -- The centre is left of the line: pass right of it, clear of the trigger.
    assert.is_true(P[2] < c[2] - R.TRAP_CLEAR_M)
    assert.is_near(5, P[1], 1e-9)
    -- From beside the trap the way on is straight, and the line keeps clear.
    local Q, again = R.sidestep(P, G, { c })
    assert.are.same(G, Q)
    assert.is_nil(again)
    -- A trap well off the line, or behind, changes nothing.
    assert.are.same(G, (R.sidestep({ 0, 0 }, G, { { 5, 3 } })))
    assert.are.same(G, (R.sidestep({ 0, 0 }, G, { { -4, 0 } })))
    -- A goal inside the clearance is left as it is.
    assert.are.same({ 5, 1 }, (R.sidestep({ 0, 0 }, { 5, 1 }, { c })))
    -- The nearer of two traps ahead first.
    local N = R.sidestep({ 0, 0 }, { 20, 0 }, { { 15, 0 }, { 5, -0.2 } })
    assert.is_near(5, N[1], 1e-9)
    assert.is_true(N[2] > -0.2 + R.TRAP_CLEAR_M)
  end)

  it("rounds a trap along the tangent from beside it, never across the ring", function()
    local c = { 0, 0 }
    local r = R.TRAP_CLEAR_M + 0.4
    -- Beside it with the goal straight through it, and just inside the ring.
    for _, X in ipairs({ { -r, 0 }, { -1.5, 0.2 }, { -0.3, -1.4 } }) do
      local P, around = R.sidestep(X, { 6, 0 }, { c })
      assert.is_true(around)
      -- Every point of the step to P keeps at least as far out as the
      -- surveyor stands, or out to the ring.
      for k = 0, 10 do
        local u = k / 10
        local Q = { X[1] + (P[1] - X[1]) * u, X[2] + (P[2] - X[2]) * u }
        local d = math.sqrt(Q[1] ^ 2 + Q[2] ^ 2)
        assert.is_true(d >= math.min(r, math.sqrt(X[1] ^ 2 + X[2] ^ 2)) - 1e-9, ("%.2f,%.2f"):format(X[1], X[2]))
      end
    end
    -- Stepped round, frame by frame, it passes and goes on, never within the trigger.
    local X, closest = { -r, 0.01 }, math.huge
    for _ = 1, 200 do
      local P = R.sidestep(X, { 6, 0 }, { c })
      local dx, dy = P[1] - X[1], P[2] - X[2]
      local l = math.sqrt(dx * dx + dy * dy)
      if l < 0.05 then break end
      X = { X[1] + dx / l * 0.1, X[2] + dy / l * 0.1 }
      closest = math.min(closest, math.sqrt(X[1] ^ 2 + X[2] ^ 2))
    end
    assert.is_true(closest > R.TRAP_CLEAR_M, ("closest %.2f"):format(closest))
    assert.is_true(X[1] > 5.9, ("reached %.2f,%.2f"):format(X[1], X[2]))
  end)

  it("foretells an ant standing still on its learnt track where it stands, looking as it looked", function()
    local a = { loop = 4, nodes = { { 0, 0 }, { 10, 0 } },
      track = { [0] = { 5, 5, 0, 1 }, [1] = { 5, 5, 0, 1 }, [2] = { 6, 5, 1, 0 }, [3] = { 7, 5, 1, 0 } } }
    local P, dir = R.antAt(a, 0.5)
    assert.are.same({ 5, 5 }, P)
    assert.are.same({ 0, 1 }, dir)
  end)

  it("looks both ways at a corner where an ant snaps round, not all the way round", function()
    -- Facing north, about to face east: south-west of it, unseen either way.
    local a = { id = "A", loop = 4, nodes = { { 0, 0 }, { 10, 0 } },
      track = { [0] = { 0, 0, 0, 1, 0.5, 1, 0 }, [1] = { 0, 0, 1, 0, 0.5 }, [2] = { 1, 0, 1, 0, 0.5 }, [3] = { 2, 0, 1, 0, 0.5 } } }
    local ctx = { ants = { a }, offsets = { 0 }, noise = { still = 0 }, sight = 30, cos = 0.5, walls = {}, mps = 1 }
    a.mps = 1
    assert.is_true(R.noticed(ctx, { 0, 10 }, "still", { 0.2 }, 0))  -- ahead
    assert.is_true(R.noticed(ctx, { 10, 0.5 }, "still", { 0.2 }, 0)) -- along the next leg
    assert.is_false(R.noticed(ctx, { -7, -7 }, "still", { 0.2 }, 0)) -- behind both
  end)

  it("fits an ant's timeline to its measured lap, the unlearnt metres sharing what is left", function()
    local a = { loop = 10, pace = {} }
    for k = 0, 5 do a.pace[k] = 0.5 end -- 6 m learnt at 2 m/s: 3 s
    a.lapSecs = 4 -- the other 4 m took 1 s in all (a corner cut)
    local tl = R.timeline(a, 2)
    assert.is_near(4, tl.lap, 1e-9)
    assert.is_near(0.5, tl.secs[0], 1e-9)
    assert.is_near(0.25, tl.secs[7], 1e-9)
    -- Every metre learnt: the whole timeline is scaled to the lap.
    for k = 6, 9 do a.pace[k] = 0.5 end
    tl = R.timeline(a, 2)
    assert.is_near(4, tl.lap, 1e-9)
    assert.is_near(0.4, tl.secs[3], 1e-9)
    -- A lap far from the patrol speed is a misreading: ignored.
    a.lapSecs = 40
    assert.is_near(5, R.timeline(a, 2).lap, 1e-9)
  end)

  it("moves a graph node off a trap the hunch has named, beside the path", function()
    local G = { nodes = { { 0, 0 }, { 4, 0 }, { 8, 0 } }, adj = { { [2] = true }, { [1] = true, [3] = true }, { [2] = true } } }
    local moved = R.avoidTrap(G, { 4.2, 0.1 })
    assert.are.same({ 2 }, moved)
    assert.is_near(4.2, G.nodes[2][1], 1e-9)
    assert.is_near(0.1 + R.TRAP_CLEAR_M + 0.4, G.nodes[2][2], 1e-9)
    assert.are.same({ 0, 0 }, G.nodes[1])
    -- The edges either side now pass clear of the trigger (1 m).
    for _, e in ipairs({ { 1, 2 }, { 2, 3 } }) do
      local a, b = G.nodes[e[1]], G.nodes[e[2]]
      local P = R.sidestep(a, b, { { 4.2, 0.1 } }, 1.0)
      assert.are.same(b, P)
    end
  end)

  it("splits an edge that passes a trap between its nodes", function()
    local G = { nodes = { { 0, 0 }, { 10, 0 } }, adj = { { [2] = true }, { [1] = true } } }
    local moved = R.avoidTrap(G, { 5, 0.3 })
    assert.are.same({ 3 }, moved)
    assert.is_nil(G.adj[1][2])
    assert.is_true(G.adj[1][3] and G.adj[3][2])
    -- The new node stands beside the trap on the side the edge passed.
    assert.is_near(5, G.nodes[3][1], 1e-9)
    assert.is_near(0.3 - R.TRAP_CLEAR_M - 0.4, G.nodes[3][2], 1e-9)
    -- An escape that keeps the clearance off the trap still runs that way
    -- (Survival: a wider berth shut the way west past T03, and the escape
    -- ran east past the hunting ant).
    local path = R.escape(G, 1, G.nodes[1], { -20, 0 }, { antMps = 4, avoid = { { 5, 0.3 } }, avoidM = R.TRAP_CLEAR_M })
    assert.are.same({ 3, 2 }, path)
  end)

  describe("timed routes", function()
    local G, ctx, zero, hides
    local MARGINS = { sightM = 1, fovDeg = 5, seconds = 0.5, noiseM = 1 }
    before_each(function()
      G = G or R.graph(def)
      ctx = ctx or R.context(def, "medium", MARGINS)
      zero = zero or R.context(def, "medium")
      hides = hides or R.hides(G, ctx)
    end)

    -- Every action of a plan, checked every 0.05 s against the ants with no
    -- margins: never noticed.
    local function unnoticed(acts, phases, check)
      for _, a in ipairs(acts) do
        local A, B = G.nodes[a.from], G.nodes[a.to]
        local mode = (a.act == "run" or a.act == "walk") and a.act or "still"
        local t = a.t0
        while t <= a.t1 do
          local u = a.t1 > a.t0 and (t - a.t0) / (a.t1 - a.t0) or 1
          local X = { A[1] + (B[1] - A[1]) * u, A[2] + (B[2] - A[2]) * u }
          if R.noticed(check or zero, X, mode, phases, t) then return false, a, t end
          t = t + 0.05
        end
      end
      return true
    end

    it("joins the marks, the base and the pump house's inside along the paths", function()
      for _, name in ipairs({ "P01", "P02", "P03", "P04", "P05", "beside", "inside", "door" }) do
        assert.is_not_nil(G.at[name], name)
        assert.is_not_nil(next(G.adj[G.at[name]]), name .. " has a neighbour")
      end
      local dist = R.distances(G, G.at.beside)
      for n = 1, #G.nodes do assert.is_true(dist[n] < math.huge, "node " .. n .. " reachable") end
    end)

    it("runs no edge through the pump house's walls", function()
      local walls = R.walls(def)
      for u, adj in pairs(G.adj) do
        for v in pairs(adj) do
          assert.is_false(R.blocked(walls, G.nodes[u], G.nodes[v]),
            ("%.1f,%.1f to %.1f,%.1f"):format(G.nodes[u][1], G.nodes[u][2], G.nodes[v][1], G.nodes[v][2]))
        end
      end
    end)

    it("foretells an ant along the track it was seen to walk, at its own pace", function()
      local a = { nodes = { { 0, 0 }, { 10, 0 } }, loop = 20 }
      assert.are.same({ 5, 0 }, (R.antAt(a, 5)))
      a.track = {}
      for i = 0, 19 do a.track[i] = { i <= 10 and i or 20 - i, 2 } end
      local X, dir = R.antAt(a, 5.5)
      assert.are.same({ 5.5, 2 }, X)
      assert.are.same({ 1, 0 }, dir)
      local c = { ants = { a }, walls = {}, sight = 3, cos = math.cos(math.rad(55)), noise = { still = 0 },
                  mps = 2, offsets = { 0 } }
      assert.is_true(R.noticed(c, { 8, 2 }, "still", { 5.5 }, 0))
      a.mps = 0.5
      assert.is_true(R.noticed(c, { 8, 2 }, "still", { 5.5 }, 1))
      assert.is_false(R.noticed(c, { 6, 2 }, "still", { 5.5 }, 2))
      -- A learnt facing is where it looks, over its direction of travel.
      for i = 0, 19 do a.track[i][3], a.track[i][4] = 0, 1 end
      X, dir = R.antAt(a, 5.5)
      assert.are.same({ 0, 1 }, dir)
      a.mps = 2
      assert.is_false(R.noticed(c, { 8, 2 }, "still", { 5.5 }, 0))
      assert.is_true(R.noticed(c, { 5.5, 4 }, "still", { 5.5 }, 0))
      -- A facing seen to wander widens its field of view there.
      assert.is_false(R.noticed(c, { 4, 1 }, "still", { 5.5 }, 0))
      for i = 0, 19 do a.track[i][5] = math.cos(math.rad(150)) end
      assert.is_true(R.noticed(c, { 4, 1 }, "still", { 5.5 }, 0))
      -- Where nothing is learnt, an ant whose track is being learnt looks all round.
      a.omni = true
      a.track[5] = nil
      X, dir = R.antAt(a, 5.5)
      assert.are.same({ 5.5, 0 }, X)
      assert.is_nil(dir)
      assert.is_true(R.noticed(c, { 3.5, 0 }, "still", { 5.5 }, 0))
    end)

    it("lets the pump house's walls block sight but not its doorway", function()
      local walls = R.walls(def)
      local c = def.layout.pumpHouse.centerM
      local inside = G.nodes[G.at.inside]
      assert.is_true(R.blocked(walls, { c[1], c[2] + 10 }, inside))
      assert.is_true(R.blocked(walls, { c[1] + 10, c[2] }, inside))
      assert.is_false(R.blocked(walls, { c[1], c[2] - 10 }, { c[1], c[2] }))
    end)

    it("finds places to wait on Medium: the road near the base and the pump house, not the marks beyond P02", function()
      assert.is_true(hides[G.at.inside])
      assert.is_true(hides[G.at.P01])
      for _, id in ipairs({ "P03", "P04", "P05" }) do assert.is_nil(hides[G.at[id]], id) end
    end)

    it("runs straight to a mark and on to a hide on Easy", function()
      local easy = R.context(def, "easy")
      local all = R.hides(G, easy)
      local acts = R.search(G, easy, G.at.beside, {}, R.markStages(G, all, R.distances(G, G.at.beside), "P01"))
      assert.is_not_nil(acts)
      local observed = 0
      for _, a in ipairs(acts) do
        assert.is_true(a.act == "run" or a.act == "observe", a.act)
        if a.act == "observe" then observed = observed + 1 end
      end
      assert.are.equal(1, observed)
      assert.are.equal(G.at.P01, acts[#acts].to)
    end)

    it("escapes along the paths with a lead on the ant, never into a dead end", function()
      -- Beside the pump house, the ant coming from the east: away west, not
      -- to P04's dead end.
      local turn = G.nodes[G.at.turn]
      local path, lead = R.escape(G, G.at.turn, turn, { 128, 98 }, { antMps = 4, refuge = G.at.beside })
      assert.is_not_nil(path)
      assert.is_number(lead)
      for _, n in ipairs(path) do assert.are_not.equal(G.at.P04, n) end
      assert.is_true(G.nodes[path[#path]][1] < turn[1])
      -- Near the refuge with the ant up the road: into the refuge.
      local p1 = G.nodes[G.at.P01]
      path = R.escape(G, G.at.P01, p1, { 60, 80 }, { antMps = 4, refuge = G.at.beside })
      assert.are.equal(G.at.beside, path[#path])
    end)

    it("adds the weed cut, shut at the brush patch until it is cut", function()
      local W = R.graph(def, nil, { weedCut = true })
      local b = def.layout.brushPatches[1]
      local cut = W.nodes[W.at.cut]
      H.near(R.length({ cut, b.centerM }), b.radiusM + 1, 1e-6, "the cut spot is 1 m short of the patch")
      assert.is_true(#W.brush.edges >= 1)
      -- Shut: from the cut spot to the rejoin only back by P02 and the
      -- sheltered path; open: straight through the patch.
      local rejoin
      for i, n in ipairs(W.nodes) do
        if R.length({ n, def.layout.rejoinM }) < 0.3 then rejoin = i end
      end
      local shut = R.distances(W, W.at.cut)[rejoin]
      R.setBrush(W, true)
      local open = R.distances(W, W.at.cut)[rejoin]
      H.near(open, R.length({ cut, b.centerM, def.layout.weedCutPathM[4], def.layout.rejoinM }), 1e-6)
      assert.is_true(shut > open + 30, ("shut %.1f open %.1f"):format(shut, open))
      R.setBrush(W, false)
      H.near(R.distances(W, W.at.cut)[rejoin], shut, 1e-6)
      -- The graph without it is as it was.
      assert.is_nil(G.brush)
      assert.is_nil(G.at.cut)
    end)

    it("cuts the brush for its dwell, heard as far as the facão's noise", function()
      local W = R.graph(def, nil, { weedCut = true })
      local cut = W.nodes[W.at.cut]
      -- An ant standing 8 m off, looking away: it does not see the surveyor,
      -- but it hears the cut (12 m) and not a walk (5 m).
      local away = { cut[1] + 8, cut[2] }
      local c = { ants = { { id = "X", nodes = { away, { away[1] + 0.01, away[2] } }, loop = 0.02 } },
                  walls = {}, sight = 30, half = math.rad(45), cos = math.cos(math.rad(45)),
                  noise = { run = 15, walk = 5, cut = 12, still = 0 }, mps = 0, dwellAt = function() return 2 end, offsets = { 0 },
                  speed = ctx.speed }
      assert.is_false(R.noticed(c, cut, "walk", { 0 }, 0))
      assert.is_true(R.noticed(c, cut, "cut", { 0 }, 0))
      local still = R.search(W, c, W.at.cut, { 0 }, { { observe = W.at.cut }, { goal = { [W.at.cut] = true } } })
      assert.is_not_nil(still)
      assert.is_nil(R.search(W, c, W.at.cut, { 0 },
        { { observe = W.at.cut, dwell = 3, mode = "cut" }, { goal = { [W.at.cut] = true } } }))
      -- Out of earshot: the cut takes its own dwell, act "cut".
      c.ants[1].nodes = { { cut[1] + 14, cut[2] }, { cut[1] + 14.01, cut[2] } }
      local acts = R.search(W, c, W.at.cut, { 0 },
        { { observe = W.at.cut, dwell = 3, mode = "cut" }, { goal = { [W.at.cut] = true } } })
      assert.is_not_nil(acts)
      assert.are.equal("cut", acts[1].act)
      H.near(acts[1].t1 - acts[1].t0, 3, 1e-9)
      assert.is_true(R.planSafe(W, c, acts, { 0 }, 0))
      c.ants[1].nodes = { away, { away[1] + 0.01, away[2] } }
      assert.is_false(R.planSafe(W, c, acts, { 0 }, 0))
      -- The context gives the facão's radius, with the margin.
      local m = R.context(def, "survival", { noiseM = 1 })
      assert.are.equal(def.encounter.noiseRadiusM.facaoCut + 1, m.noise.cut)
    end)

    it("escapes from every hunting ant, not only the nearest", function()
      -- Near the refuge with one ant up the road: into the refuge. A second
      -- ant between the surveyor and the refuge closes that way.
      local p1 = G.nodes[G.at.P01]
      local path = R.escape(G, G.at.P01, p1, { 60, 80 }, { antMps = 4, refuge = G.at.beside })
      assert.are.equal(G.at.beside, path[#path])
      local between = { (p1[1] + G.nodes[G.at.beside][1]) / 2, (p1[2] + G.nodes[G.at.beside][2]) / 2 }
      path = R.escape(G, G.at.P01, p1, { 60, 80 }, { antMps = 4, refuge = G.at.beside, others = { between } })
      assert.is_not_nil(path)
      assert.are_not.equal(G.at.beside, path[#path])
    end)

    it("keeps to the end it runs for unless another is clearly better", function()
      local H2 = { nodes = { { 0, 0 }, { 40, 0 }, { -45, 0 } }, adj = { { [2] = true, [3] = true }, { [1] = true }, { [1] = true } } }
      -- East is a fifth of a second better than west.
      assert.are.same({ 2 }, R.escape(H2, 1, { 0, 0 }, { 0, -50 }, { antMps = 4 }))
      -- Already running west: on west.
      assert.are.same({ 3 }, R.escape(H2, 1, { 0, 0 }, { 0, -50 }, { antMps = 4, keep = 3 }))
      -- Unless east is far better (the ant now nearer the west end).
      assert.are.same({ 2 }, R.escape(H2, 1, { 0, 0 }, { -20, -30 }, { antMps = 4, keep = 3 }))
      -- An ant come 25 m from the west end keeps it an end, only while
      -- running for it.
      local others = { { -45, 25 } }
      assert.are.same({ 2 }, R.escape(H2, 1, { 0, 0 }, { 0, -50 }, { antMps = 4, others = others }))
      assert.are.same({ 3 }, R.escape(H2, 1, { 0, 0 }, { 0, -50 }, { antMps = 4, others = others, keep = 3, keepS = 20 }))
    end)

    it("escapes off a known trap", function()
      local p1 = G.nodes[G.at.P01]
      local path = R.escape(G, G.at.P01, p1, { 60, 80 }, { antMps = 4, refuge = G.at.beside })
      -- A trap on the first leg of the way to the refuge closes it.
      local first = G.nodes[path[1]]
      local trap = { (p1[1] + first[1]) / 2, (p1[2] + first[2]) / 2 }
      local other = R.escape(G, G.at.P01, p1, { 60, 80 }, { antMps = 4, refuge = G.at.beside,
        avoid = { trap }, avoidM = 2.8 })
      if other then assert.are_not.equal(path[1], other[1]) end
    end)

    it("foretells an ant along its learnt pace", function()
      local a = { loop = 30.5, nodes = ctx.ants[1].nodes }
      -- No timeline: the measured pace, else the patrol speed.
      H.near(R.phaseAfter(a, 3, 2, 2.0), 7, 1e-9, "linear")
      a.timeline = R.timeline(a, 2.0)
      H.near(a.timeline.lap, 15.25, 1e-9, "lap")
      for _, c in ipairs({ { 3, 2 }, { 29.9, 1 }, { 0, -0.5 }, { 12.25, 40 }, { 61.2, 3.3 } }) do
        local got = R.phaseAfter(a, c[1], c[2], 2.0)
        H.near(got, c[1] + 2 * c[2], 1e-9, ("uniform %.2f+%.2f"):format(c[1], c[2]))
      end
      -- Ten slow metres (1 s each instead of 0.5) take twice as long.
      a.pace = {}
      for k = 10, 19 do a.pace[k] = 1.0 end
      a.timeline = R.timeline(a, 2.0)
      H.near(a.timeline.lap, 20.25, 1e-9, "slow lap")
      H.near(R.phaseAfter(a, 10, 10, 2.0), 20, 1e-9, "through the slow metres")
      H.near(R.phaseAfter(a, 5, 2.5, 2.0), 10, 1e-9, "up to them")
      H.near(R.phaseAfter(a, 8, 2, 2.0), 11, 1e-9, "into them")
      H.near(R.phaseAfter(a, 0, 20.25, 2.0), 30.5, 1e-9, "one lap")
    end)

    it("hops toward a mark to a hide nearer it", function()
      local toP05 = R.distances(G, G.at.P05)
      local hop = R.approachStages(G, hides, toP05, G.at.beside)
      assert.is_not_nil(hop)
      for n in pairs(hop[1].goal) do
        assert.is_true(hides[n])
        assert.is_true(toP05[n] < toP05[G.at.beside] - 20)
      end
      -- From the hide nearest P05 there is nowhere nearer to hop to.
      local nearest = nil
      for n in pairs(hides) do if not nearest or toP05[n] < toP05[nearest] then nearest = n end end
      assert.is_nil(R.approachStages(G, hides, toP05, nearest))
    end)

    it("times an edge learnt to be slow slower", function()
      local easy = R.context(def, "easy")
      local stages = R.markStages(G, R.hides(G, easy), R.distances(G, G.at.beside), "P01")
      local _, T = R.search(G, easy, G.at.beside, {}, stages)
      local acts = R.search(G, easy, G.at.beside, {}, stages)
      local a = acts[1]
      easy.slow = { [a.from .. ">" .. a.to] = 3 }
      local slowActs, slowT = R.search(G, easy, G.at.beside, {}, stages)
      assert.is_true(slowT > T)
      local b = slowActs[1]
      if b.from == a.from and b.to == a.to then
        assert.is_true(b.t1 - b.t0 >= 3 * (a.t1 - a.t0) - 0.25)
      end
    end)

    it("times P04 from inside the pump house on Medium, unnoticed", function()
      local dist = R.distances(G, G.at.beside)
      local phases = { 0, 0, 0, 0, 0 }
      local acts = R.search(G, ctx, G.at.inside, phases, R.markStages(G, hides, dist, "P04"), { horizon = 120 })
      assert.is_not_nil(acts)
      assert.is_true(hides[acts[#acts].to])
      assert.is_true((unnoticed(acts, phases)))
    end)

    it("keeps a plan that is still safe from where the ants are, and drops one that is not", function()
      local dist = R.distances(G, G.at.beside)
      local phases = { 0, 0, 0, 0, 0 }
      local acts = R.search(G, ctx, G.at.inside, phases, R.markStages(G, hides, dist, "P04"), { horizon = 120 })
      assert.is_not_nil(acts)
      -- As searched: safe from its start, and from any moment on.
      assert.is_true((R.planSafe(G, ctx, acts, phases, 0)))
      local mid = acts[#acts].t1 / 2
      local at = {}
      for i, a in ipairs(ctx.ants) do at[i] = R.phaseAfter(a, phases[i], mid, ctx.mps) end
      assert.is_true((R.planSafe(G, ctx, acts, at, mid)))
      -- With an ant standing on the plan's last leg, looking along it: not safe.
      local last = acts[#acts]
      local P = G.nodes[last.to]
      local ant = { id = "X", loop = 1, nodes = { { P[1], P[2] }, { P[1] + 0.5, P[2] } } }
      local c = { ants = { ant }, offsets = ctx.offsets, noise = ctx.noise, sight = ctx.sight, cos = ctx.cos,
        walls = ctx.walls, mps = ctx.mps }
      assert.is_false((R.planSafe(G, c, acts, { 0 }, 0)))
    end)

    -- F07 on Medium: the whole survey after the install, from beside the
    -- station back to it, with the margins the engine probe uses; every part
    -- unnoticed by the ants without margins.
    it("completes the survey on Medium without being noticed", function()
      for _, start in ipairs({ { 0.1, 0.6 }, { 0.7, 0.2 } }) do
        -- C1's pack at one of the two moments, C2's at the other.
        local phases = {}
        for i, a in ipairs(ctx.ants) do phases[i] = a.loop * start[(a.first or i) == 1 and 1 or 2] end
        phases = R.together(ctx, phases)
        local r = R.tour(def, "medium", phases, { graph = G, ctx = ctx, hides = hides })
        assert.is_true(r.ok, "stopped at " .. tostring(r.at))
        assert.is_true(r.seconds < 600, ("%.0f s"):format(r.seconds))
        for _, part in ipairs(r.parts) do
          local shifted = {}
          for i, a in ipairs(ctx.ants) do shifted[i] = phases[i] + ctx.mps * part.t0 end
          local ok, act, t = unnoticed(part.acts, shifted)
          assert.is_true(ok, part.what .. (act and (" " .. act.act .. " at " .. t) or ""))
        end
      end
    end)
  end)
end)
