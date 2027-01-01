-- F07 beyond Relay Valley (C6.1; on Medium too since C7.1c): every other survey
-- mission can be finished without a shot, its creatures never noticing the
-- Surveyor. The search is the reference route's (domain/route.lua) over open
-- ground: a grid across the mission's map, with its marks. It is stricter
-- than the game: cover and the lie of the land hide nothing, the creatures
-- see a metre farther and 5 degrees wider and may be a second early or late
-- (a pack together: specs/bestiary.md#the-ant),
-- and all eight snare sites are kept clear of, not only the four drawn.
local R = require("domain.route")
local C = require("domain.creature")
local F = require("domain.field")
local P = require("domain.perils")
local S = require("domain.survey")
local Sky = require("domain.sky")
local Su = require("domain.suspicion")

local MISSIONS = { "tutorial_01", "quarry_03", "flats_04", "watchpost_05", "orchard_06", "station_07", "boundary_08" }
local STEP_M = 18
local MARGINS = { sightM = 1, fovDeg = 5, noiseM = 1, seconds = 1, dwellS = 0.5 }

local function clearOf(A, B, traps, r)
  local dx, dy = B[1] - A[1], B[2] - A[2]
  local l2 = dx * dx + dy * dy
  for _, c in ipairs(traps) do
    local u = l2 > 0 and math.max(0, math.min(1, ((c[1] - A[1]) * dx + (c[2] - A[2]) * dy) / l2)) or 0
    if math.sqrt((A[1] + u * dx - c[1]) ^ 2 + (A[2] + u * dy - c[2]) ^ 2) < r then return false end
  end
  return true
end

-- A mission's marks, with those the Surveyor adds to it (mission 8, domain/suspicion.lua).
local function marks(def) return Su.points(def, { raised = true }) end

local function openGraph(def)
  local G = { nodes = {}, adj = {}, at = {}, brush = {} }
  local function add(x, y) G.nodes[#G.nodes + 1] = { x, y } G.adj[#G.nodes] = {} return #G.nodes end
  local lo, hi = { math.huge, math.huge }, { -math.huge, -math.huge }
  local function reach(p) for k = 1, 2 do lo[k], hi[k] = math.min(lo[k], p[k] - 35), math.max(hi[k], p[k] + 35) end end
  for _, p in ipairs(marks(def)) do reach(p.markM) end
  for _, p in ipairs(def.layout.patrols) do for _, n in ipairs(p.nodesM) do reach(n) end end
  for x = lo[1], hi[1], STEP_M do for y = lo[2], hi[2], STEP_M do add(x, y) end end
  for _, p in ipairs(marks(def)) do G.at[p.id] = add(p.markM[1], p.markM[2]) end
  G.at.home = add(def.base.markM[1], def.base.markM[2])
  local traps = {}
  for _, s in ipairs(def.layout.trapSites or {}) do traps[#traps + 1] = s.centerM end
  local r = def.encounter.trap and def.encounter.trap.triggerRadiusM + 0.4 or 0
  for i, a in ipairs(G.nodes) do
    for j = i + 1, #G.nodes do
      if S.distH(a, G.nodes[j]) < STEP_M * 1.45 and clearOf(a, G.nodes[j], traps, r) then
        G.adj[i][j], G.adj[j][i] = true, true
      end
    end
  end
  return G
end

-- The creatures a level sends after the Surveyor, as R.context gives them.
-- The open ground has no pump house, so no walls.
local function context(def, level, margins)
  local walls = R.walls
  R.walls = function() return {} end
  local ctx = R.context(def, level, margins)
  R.walls = walls
  return ctx
end

describe("surveys with creatures about", function()
  for _, level in ipairs({ "medium", "survival" }) do for _, name in ipairs(MISSIONS) do
    it("finds an unnoticed way through " .. name .. " on " .. level, function()
      local def = require("domain.fixtures." .. name)
      assert.are.equal(def.encounter.difficulties.hard.sightM, def.encounter.difficulties.survival.sightM)
      assert.are.equal(def.encounter.difficulties.hard.pursueMps, def.encounter.difficulties.survival.pursueMps)
      local G, ctx, bare = openGraph(def), context(def, level, MARGINS), context(def, level)
      assert.are.equal(def.encounter.difficulties[level].creatures, #ctx.ants)
      assert.are.equal(def.encounter.difficulties.hard.creatures, def.encounter.difficulties.survival.creatures)
      local hides = R.hides(G, ctx)
      local at0 = {}
      for i, a in ipairs(ctx.ants) do at0[i] = a.loop * ((0.17 + 0.37 * i) % 1) end
      local t, cur = 0, G.at.home
      local function phasesAt(when)
        local out = {}
        for i, a in ipairs(ctx.ants) do out[i] = at0[i] + (a.mps or ctx.mps) * when end
        return R.together(ctx, out)
      end
      local function go(what, stages)
        for _ = 1, 15 do
          local acts, T = R.search(G, ctx, cur, phasesAt(t), stages, { dt = 0.5, horizon = 110 })
          if acts then
            -- Walked again beside the creatures as they are: never noticed.
            for _, a in ipairs(acts) do
              local A, B = G.nodes[a.from], G.nodes[a.to]
              for s = a.t0, a.t1, 0.25 do
                local u = a.t1 > a.t0 and (s - a.t0) / (a.t1 - a.t0) or 1
                local X = { A[1] + (B[1] - A[1]) * u, A[2] + (B[2] - A[2]) * u }
                local mode = (a.act == "run" or a.act == "walk") and a.act or "still"
                assert.is_false((R.noticed(bare, X, mode, phasesAt(t + s), 0)) and true or false, what .. " at " .. (t + s))
              end
            end
            t = t + T
            if #acts > 0 then cur = acts[#acts].to end
            return
          end
          t = t + 11
        end
        error("no unnoticed way for " .. what)
      end
      for _, p in ipairs(marks(def)) do go(p.id, { { observe = G.at[p.id] }, { goal = hides } }) end
      go("home", { { goal = { [G.at.home] = true } } })
      assert.is_true(t < 600, ("%.0f s"):format(t))
    end)
  end end
end)

-- OJ08 (specs/sawmill.md): the open job's one creature sleeps until the first
-- reading, comes by its road to where that was taken, searches there and then
-- walks its round. Until it notices the Surveyor that is all settled by where
-- and when the reading was taken: the way is searched against that walk, and
-- then done again beside the creature itself, with what it sees and hears.
describe("the open job", function()
  local DT = 0.1

  -- The creature moved as its commands say, on straight legs.
  local function creature(def, level)
    local bed = C.sleeps(def, "N111")
    return { st = C.new(def, "N111"), X = { bed[1], bed[2], bed[3] }, heading = 270, level = level }
  end
  local function move(def, c, sense)
    sense.X, sense.heading, sense.hidden, sense.clear = c.X, c.heading, {}, true
    local cmd = C.step(def, c.level, c.st, sense, DT)
    local d = cmd.goal and S.distH(c.X, cmd.goal) or 0
    if d > 1e-9 then
      c.heading = math.deg(math.atan2(cmd.goal[1] - c.X[1], cmd.goal[2] - c.X[2]))
      local k = math.min(1, cmd.speed * DT / d)
      c.X = { c.X[1] + (cmd.goal[1] - c.X[1]) * k, c.X[2] + (cmd.goal[2] - c.X[2]) * k, 0 }
    end
    return cmd
  end

  -- Its walk after a reading at `at`, a point each second, as R.antAt reads one.
  local function walkOf(def, level, at, seconds)
    local c, track = creature(def, level), {}
    move(def, c, { wake = at })
    for s = 0, seconds do
      local h = math.rad(c.heading)
      track[s] = { c.X[1], c.X[2], math.sin(h), math.cos(h) }
      for _ = 1, 1 / DT do move(def, c, {}) end
    end
    return { id = "N111", nodes = { { 0, 0 }, { 1, 0 } }, loop = seconds, mps = 1, track = track }
  end

  local function job(level, first)
    local def = require("domain.fixtures.sawmill_11")
    local G, ctx = openGraph(def), context(def, level, MARGINS)
    local order = { [1] = first }
    for _, p in ipairs(def.points) do if p.id ~= first then order[#order + 1] = p.id end end
    -- Asleep: a way there that it does not hear, on foot and out of earshot.
    local at = { 0, 0 }
    local plan, t = {}, 0
    local function add(act, from, to, seconds) plan[#plan + 1] = { act = act, a = from, b = to, t0 = t, t1 = t + seconds } t = t + seconds end
    local mark = S.findPoint(def, first)
    add("run", at, mark.markM, S.distH(at, mark.markM) / R.RUN_MPS)
    add("still", mark.markM, mark.markM, Sky.dwellAt(def, first))
    local woke = t
    ctx.ants = { walkOf(def, level, mark.markM, 600) }
    ctx.sight = P.stat(def, level, "rhinoceros-bug", "sightM") + MARGINS.sightM
    -- The other marks, in the first order that a search finds a way for, then home.
    local best
    for _, ids in ipairs({ { 2, 3, 4 }, { 4, 3, 2 }, { 3, 4, 2 }, { 3, 2, 4 } }) do
      local stages = {}
      for _, k in ipairs(ids) do stages[#stages + 1] = { observe = G.at[order[k]] } end
      stages[#stages + 1] = { goal = { [G.at.home] = true } }
      local acts, T = R.search(G, ctx, G.at[first], { 0 }, stages, { dt = 0.5, horizon = 280 })
      if acts then best = { acts = acts, T = T } break end
    end
    assert.is_truthy(best, "no unnoticed way after " .. first .. " on " .. level)
    for _, a in ipairs(best.acts) do
      plan[#plan + 1] = { act = (a.act == "run" or a.act == "walk") and a.act or "still", a = G.nodes[a.from], b = G.nodes[a.to],
                          t0 = woke + a.t0, t1 = woke + a.t1 }
    end
    -- The whole job beside the creature.
    local c, i, now, modes = creature(def, level), 1, 0, {}
    while now < plan[#plan].t1 do
      while plan[i + 1] and now >= plan[i].t1 do i = i + 1 end
      local a = plan[i]
      local u = a.t1 > a.t0 and math.max(0, math.min(1, (now - a.t0) / (a.t1 - a.t0))) or 1
      local X = { a.a[1] + (a.b[1] - a.a[1]) * u, a.a[2] + (a.b[2] - a.a[2]) * u, 0 }
      local heard = a.act ~= "still" and F.hears(def, c.X, a.act, X, level, "rhinoceros-bug")
      local wake = now <= woke and now + DT > woke and mark.markM or nil
      move(def, c, { player = X, noise = heard and X or nil, noiseKind = heard and a.act or nil, wake = wake,
                     protected = S.distH(X, def.clearing.centerM) < def.clearing.radiusM })
      modes[c.st.mode] = true
      assert.is_nil(c.st.lastSeen, ("%s: seen at %.1f s in mode %s"):format(level, now, c.st.mode))
      now = now + DT
    end
    assert.is_true(modes.sleep and modes.wake and modes.investigate)
    assert.is_nil(modes.pursue)
    return plan[#plan].t1
  end

  for _, level in ipairs({ "easy", "medium", "hard", "survival" }) do
    it("is done without being noticed on " .. level .. ", his mark first", function()
      assert.is_true(job(level, "V01") < 300)
    end)
  end
  it("is done without being noticed on hard, whichever mark comes first", function()
    for _, first in ipairs({ "V02", "V03", "V04" }) do assert.is_true(job("hard", first) < 300, first) end
  end)
end)
