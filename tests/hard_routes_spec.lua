-- F07 beyond Relay Valley (C6.1; on Medium too since C7.1c): every other survey
-- mission can be finished without a shot, its creatures never noticing the
-- Surveyor. The search is the reference route's (domain/route.lua) over open
-- ground: a grid across the mission's map, with its marks. It is stricter
-- than the game: cover and the lie of the land hide nothing, the creatures
-- see a metre farther and 5 degrees wider and may be a second early or late
-- (a pack together: specs/bestiary.md#the-ant),
-- and all eight snare sites are kept clear of, not only the four drawn.
local R = require("domain.route")
local S = require("domain.survey")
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
