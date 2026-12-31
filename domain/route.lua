-- The reference survey route (specs/roadmap.md M4a.3): the legs a surveyor
-- runs from the road spawn to the submission at B01, and, for each leg, how
-- often the ants of a level on their patrols leave it unseen and unheard.
-- The engine's route probe (specs/probe/scripts/route.lua) runs these legs;
-- the headless tests show a no-kill route exists on each level by timing.
local Sky = require("domain.sky")
local S = require("domain.survey")
local P = require("domain.perils")

-- How far a level's creatures see (specs/bestiary.md): what every kind shares.
local F = require("domain.field")

local function sightOf(def, level, species) return P.stat(def, level, species, "sightM") end

-- From how far a kind notices the surveyor's running, walking, cutting and
-- standing still, whichever way it looks (a blind one's touch: C7.4).
local function noticeReach(def, level, species, extraM)
  local out = { still = species and P.stat(def, level, species, "touchM") or 0 }
  for mode, kind in pairs({ run = "run", walk = "walk", cut = "facaoCut" }) do
    out[mode] = F.noiseReach(def, kind, level, species) + (extraM or 0)
  end
  return out
end

local R = {}

R.RUN_MPS = 5.0 -- the surveyor's run speed (specs/encounter-tuning.md)
R.DOOR_HALF_M = 0.6 -- half the pump house's doorway, centred in its south wall (tools/gen_props.py)

local function mark(def, id)
  for _, p in ipairs(def.points) do if p.id == id then return p.markM end end
end

-- The plan: legs (go = polyline, dwell = an observation at its end) and
-- the actions between them. B01 is approached beside its station once it
-- stands there; P04 from the west, clear of the obstructed patch.
function R.plan(def)
  local L = def.layout
  local B = def.base.markM
  local road, sh, fin = L.roadM, L.shelteredPathM, L.finalLegM
  local P04 = mark(def, "P04")
  local atBase = { B[1] + 0.4, B[2] - 0.3, B[3] }
  local beside = { B[1] + 1.6, B[2] + 1.2, B[3] }
  local westOfP04 = { P04[1] - 0.25, P04[2], P04[3] }
  local turn = { P04[1] - 4, P04[2] + 1, P04[3] }
  return {
    { go = { road[2], road[3], road[4], atBase }, safe = true },
    { install = true },
    { go = { atBase, road[5], road[6], mark(def, "P01") }, dwell = true },
    { observe = "P01" },
    { go = { mark(def, "P01"), road[7], mark(def, "P02") }, dwell = true },
    { observe = "P02" },
    { go = { mark(def, "P02"), sh[2], mark(def, "P03") }, dwell = true },
    { observe = "P03" },
    { go = { mark(def, "P03"), sh[4], sh[5], turn, westOfP04 }, dwell = true },
    { observe = "P04" },
    { go = { westOfP04, turn, sh[5], fin[2], mark(def, "P05") }, dwell = true },
    { observe = "P05" },
    { go = { mark(def, "P05"), fin[2], sh[5] } },
    { go = { sh[5], sh[4], sh[3] } },
    { go = { sh[3], sh[2], sh[1] } },
    { go = { sh[1], road[7], road[6] } },
    { go = { road[6], road[5], beside }, safe = true },
    { submit = true },
  }, { atBase = atBase, beside = beside, westOfP04 = westOfP04 }
end

-- A polyline's total horizontal length and its point s metres along.
local function along(path, s)
  for i = 2, #path do
    local l = S.distH(path[i - 1], path[i])
    if s <= l then
      local u = l > 0 and s / l or 0
      return { path[i - 1][1] + (path[i][1] - path[i - 1][1]) * u, path[i - 1][2] + (path[i][2] - path[i - 1][2]) * u },
        true
    end
    s = s - l
  end
  return path[#path], false
end

function R.length(path)
  local total = 0
  for i = 2, #path do total = total + S.distH(path[i - 1], path[i]) end
  return total
end

-- A patrol loop walked from phase s metres past its first node: position
-- and unit heading.
function R.onLoop(nodes, s)
  local total = 0
  for k = 1, #nodes do total = total + S.distH(nodes[k], nodes[k % #nodes + 1]) end
  s = s % total
  for k = 1, #nodes do
    local a, b = nodes[k], nodes[k % #nodes + 1]
    local l = S.distH(a, b)
    if s <= l then
      local u = s / l
      return { a[1] + (b[1] - a[1]) * u, a[2] + (b[2] - a[2]) * u }, { (b[1] - a[1]) / l, (b[2] - a[2]) / l }
    end
    s = s - l
  end
end

-- Would an ant at A heading dir notice the surveyor at P: in sight (within
-- the level's range and the field of view; cover is not counted) or within
-- earshot of their running footsteps? Standing still makes no noise. species:
-- its kind, or nil for the ant.
function R.notices(def, level, A, dir, X, running, species)
  local common = def.encounter.creatureCommon
  local d = S.distH(A, X)
  if running and d < F.noiseReach(def, "run", level, species) then return true end
  local touch = species and P.stat(def, level, species, "touchM")
  if touch then return d <= touch end
  if d > sightOf(def, level, species) then return false end
  if d < 1e-9 then return true end
  local cos = ((X[1] - A[1]) * dir[1] + (X[2] - A[2]) * dir[2]) / d
  return cos >= math.cos(math.rad(common.fieldOfViewDeg / 2))
end

-- How long an observation from X takes: that of the mark X stands on
-- (domain/sky.lua: longer under canopy), or the open sky's.
function R.dwellNear(def, X)
  for _, list in ipairs({ def.points, def.suspicion and def.suspicion.points or {} }) do
    for _, p in ipairs(list) do
      if S.distH(X, p.markM) <= def.rover.occupyRadiusM then return Sky.dwellSeconds(def, p.coverClass) end
    end
  end
  return def.rover.dwellSeconds
end

-- The fraction of an ant's patrol phases at which a leg run at run speed,
-- with the dwell at its end when dwell is set, goes unnoticed by it.
-- samples phases evenly over the loop; the leg is checked every step s.
-- mates: the loops of the rest of its pack, walked beside it. species: its
-- kind, or nil for the ant.
function R.window(def, level, path, dwell, nodes, samples, step, mates, species)
  samples, step = samples or 120, step or 0.1
  local loop = 0
  for k = 1, #nodes do loop = loop + S.distH(nodes[k], nodes[k % #nodes + 1]) end
  local mps = P.stat(def, level, species, "patrolMps") or def.encounter.creatureCommon.patrolMps
  local T = R.length(path) / R.RUN_MPS + (dwell and R.dwellNear(def, path[#path]) or 0)
  local clear = 0
  for i = 0, samples - 1 do
    local phase, ok, tau = loop * i / samples, true, 0
    while ok and tau <= T do
      local at, running = along(path, tau * R.RUN_MPS)
      local A, dir = R.onLoop(nodes, phase + mps * tau)
      if R.notices(def, level, A, dir, at, running, species) then ok = false end
      for _, m in ipairs(mates or {}) do
        local B, facing = R.onLoop(m, phase + mps * tau)
        if R.notices(def, level, B, facing, at, running, species) then ok = false end
      end
      tau = tau + step
    end
    if ok then clear = clear + 1 end
  end
  return clear / samples
end

-- For each leg of the plan, the chance that a start at a random moment goes
-- unnoticed by every ant of the level on its patrol (phases independent,
-- but a pack's one): { { leg = index, path, perAnt = { id = fraction },
-- all = product } }, a pack under its first ant's id.
function R.windows(def, level)
  local plan = R.plan(def)
  local active, ids, mates = {}, {}, {}
  for _, id in ipairs(P.population(def, level)) do active[id] = true end
  for _, pt in ipairs(def.layout.patrols) do
    if active[pt.id] and pt.pack then
      mates[pt.pack] = mates[pt.pack] or {}
      table.insert(mates[pt.pack], pt.nodesM)
    elseif active[pt.id] then
      ids[#ids + 1] = pt
    end
  end
  local out = {}
  for i, step in ipairs(plan) do
    if step.go and not step.safe then
      local row = { leg = i, path = step.go, perAnt = {}, all = 1 }
      for _, pt in ipairs(ids) do
        local f = R.window(def, level, step.go, step.dwell, pt.nodesM, nil, nil, mates[pt.id], P.species(def, pt.id))
        row.perAnt[pt.id] = f
        row.all = row.all * f
      end
      out[#out + 1] = row
    end
  end
  return out
end

-- Timed routes (M4a.5). The surveyor moves on a graph of the walked paths
-- and may wait at any node; the ants walk their patrols at patrol speed.
-- A search in space and time finds when to leave, where to wait and when to
-- run or walk so that no ant of the level, kept on its patrol, notices them.

-- The pump house's walls as 2D segments, its doorway left open: they block
-- sight (the walls stand 2.6 m and more), not noise. widen opens the doorway
-- wider on each side; corner shortens every wall at both ends, so a line of
-- sight that only grazes a corner counts as clear (Hard: an ant 35 m east
-- saw the surveyor just south of the house past its south-east corner).
function R.walls(def, widen, corner)
  local c, sz = def.layout.pumpHouse.centerM, def.layout.pumpHouse.sizeM
  local x0, x1, y0, y1 = c[1] - sz[1] / 2, c[1] + sz[1] / 2, c[2] - sz[2] / 2, c[2] + sz[2] / 2
  local door = R.DOOR_HALF_M + (widen or 0)
  local walls = {
    { { x0, y0 }, { c[1] - door, y0 } }, { { c[1] + door, y0 }, { x1, y0 } },
    { { x1, y0 }, { x1, y1 } }, { { x1, y1 }, { x0, y1 } }, { { x0, y1 }, { x0, y0 } },
  }
  local k = corner or 0
  if k <= 0 then return walls end
  local out = {}
  for _, w in ipairs(walls) do
    local a, b = w[1], w[2]
    local dx, dy = b[1] - a[1], b[2] - a[2]
    local l = math.sqrt(dx * dx + dy * dy)
    -- The door's jambs stay where they are: only the house's corners move.
    local ka = (a[2] == y0 and a[1] ~= x0 and a[1] ~= x1) and 0 or k
    local kb = (b[2] == y0 and b[1] ~= x0 and b[1] ~= x1) and 0 or k
    if l > ka + kb then
      out[#out + 1] = { { a[1] + dx / l * ka, a[2] + dy / l * ka }, { b[1] - dx / l * kb, b[2] - dy / l * kb } }
    end
  end
  return out
end

local function side(a, b, p) return (b[1] - a[1]) * (p[2] - a[2]) - (b[2] - a[2]) * (p[1] - a[1]) end

-- Does a wall stand between A and X?
function R.blocked(walls, A, X)
  for _, w in ipairs(walls) do
    if side(A, X, w[1]) * side(A, X, w[2]) < 0 and side(w[1], w[2], A) * side(w[1], w[2], X) < 0 then return true end
  end
  return false
end

-- The graph: the road from the base, P01, the sheltered path, the final leg
-- and the repeater path, cut into steps of at most stepM; P04 from the west
-- and from the pump house's doorway; the pump house's inside.
-- With opts.weedCut, the weed cut too (P02, past the brush patch BR01, to
-- the rejoin by the pump house): its edges through the patch are listed in
-- G.brush and closed until R.setBrush opens them; G.at.cut is the spot a
-- facão cuts the patch from, 1 m short of its edge along the cut.
-- Returns { nodes = { {e, n} }, adj = { [i] = { [j] = true } }, at = { name = i } }.
function R.graph(def, stepM, opts)
  stepM = stepM or 4
  opts = opts or {}
  local L, B = def.layout, def.base.markM
  local road, sh, fin, rep = L.roadM, L.shelteredPathM, L.finalLegM, L.repeaterPathM
  local G = { nodes = {}, adj = {}, at = {} }
  local function node(v)
    for i, n in ipairs(G.nodes) do if S.distH(n, v) < 0.3 then return i end end
    G.nodes[#G.nodes + 1] = { v[1], v[2] }
    G.adj[#G.nodes] = {}
    return #G.nodes
  end
  local function line(pts, step)
    local prev = node(pts[1])
    for i = 2, #pts do
      local a, b = G.nodes[prev], pts[i]
      local n = math.max(1, math.ceil(S.distH(a, b) / (step or stepM)))
      for j = 1, n do
        local q = node({ a[1] + (b[1] - a[1]) * j / n, a[2] + (b[2] - a[2]) * j / n })
        G.adj[prev][q], G.adj[q][prev] = true, true
        prev = q
      end
    end
  end
  local P04 = mark(def, "P04")
  local c, sz = L.pumpHouse.centerM, L.pumpHouse.sizeM
  local x0, x1, y0, y1 = c[1] - sz[1] / 2, c[1] + sz[1] / 2, c[2] - sz[2] / 2, c[2] + sz[2] / 2
  local spots = {
    beside = { B[1] + 1.6, B[2] + 1.2 }, atBase = { B[1] + 0.4, B[2] - 0.3 },
    P04 = { P04[1] - 0.25, P04[2] }, turn = { P04[1] - 4, P04[2] + 1 },
    corner = { x0 - 1.2, y0 - 0.8 }, door = { c[1], y0 - 0.8 }, threshold = { c[1], y0 + 0.8 },
    inside = { x1 - 1.0, y1 - 0.9 },
  }
  line({ spots.beside, road[5], road[6], road[7] })
  line({ spots.atBase, road[5] })
  line({ road[6], mark(def, "P01"), road[7] })
  line({ road[7], sh[1], sh[2], sh[3], sh[4], sh[5] })
  line({ sh[5], fin[2], fin[3], rep[2], rep[3] })
  line({ spots.corner, spots.turn, spots.P04 })
  line({ sh[5], spots.corner, spots.door }, 2)
  line({ spots.turn, spots.door }, 2)
  line({ spots.door, spots.P04 }, 2)
  line({ spots.door, spots.threshold, spots.inside }, 1.5)
  if opts.weedCut then
    local w, b = L.weedCutPathM, L.brushPatches[1]
    local dx, dy = b.centerM[1] - w[2][1], b.centerM[2] - w[2][2]
    local dn = math.sqrt(dx * dx + dy * dy)
    spots.cut = { b.centerM[1] - dx / dn * (b.radiusM + 1), b.centerM[2] - dy / dn * (b.radiusM + 1) }
    line({ w[1], w[2], spots.cut, w[3], w[4], w[5] })
    G.brush = { center = { b.centerM[1], b.centerM[2] }, edges = {} }
    for i, nb in pairs(G.adj) do
      for j in pairs(nb) do
        if i < j then
          local A, B = G.nodes[i], G.nodes[j]
          local ex, ey = B[1] - A[1], B[2] - A[2]
          local u = math.max(0, math.min(1, ((b.centerM[1] - A[1]) * ex + (b.centerM[2] - A[2]) * ey) / (ex * ex + ey * ey)))
          if S.distH({ A[1] + ex * u, A[2] + ey * u }, b.centerM) < b.radiusM then
            G.brush.edges[#G.brush.edges + 1] = { i, j }
          end
        end
      end
    end
    R.setBrush(G, false)
  end
  for name, v in pairs(spots) do G.at[name] = node(v) end
  for _, id in ipairs({ "P01", "P02", "P03", "P05" }) do G.at[id] = node(mark(def, id)) end
  return G
end

-- Open (cut) or close the weed cut's way through the brush patch.
function R.setBrush(G, open)
  for _, e in ipairs(G.brush and G.brush.edges or {}) do
    G.adj[e[1]][e[2]], G.adj[e[2]][e[1]] = open or nil, open or nil
  end
end

-- Graph distances from node i along the edges.
function R.distances(G, i)
  local dist = {}
  for n = 1, #G.nodes do dist[n] = math.huge end
  dist[i] = 0
  local queue, head = { i }, 1
  while head <= #queue do
    local u = queue[head]
    head = head + 1
    for v in pairs(G.adj[u]) do
      local d = dist[u] + S.distH(G.nodes[u], G.nodes[v])
      if d < dist[v] then dist[v] = d queue[#queue + 1] = v end
    end
  end
  return dist
end

-- What the search checks against: the level's ants on their patrols, its
-- sight range and field of view, the noise radii, the walls, and margins
-- for the engine's ants (sightM metres, fovDeg degrees, seconds either side).
function R.context(def, level, margins)
  margins = margins or {}
  local enc = def.encounter
  local ctx = {
    ants = {}, walls = R.walls(def, margins.doorM or 0, margins.cornerM or 0),
    sight = (sightOf(def, level) or 0) + (margins.sightM or 0),
    half = math.rad(enc.creatureCommon.fieldOfViewDeg / 2 + (margins.fovDeg or 0)),
    cos = math.cos(math.rad(enc.creatureCommon.fieldOfViewDeg / 2 + (margins.fovDeg or 0))),
    noise = { run = enc.noiseRadiusM.run + (margins.noiseM or 0), walk = enc.noiseRadiusM.walk + (margins.noiseM or 0),
              cut = enc.noiseRadiusM.facaoCut + (margins.noiseM or 0), still = 0 },
    mps = enc.creatureCommon.patrolMps, dwellAt = function(X) return R.dwellNear(def, X) + (margins.dwellS or 0) end,
    offsets = (margins.seconds or 0) > 0 and { -margins.seconds, 0, margins.seconds } or { 0 },
    speed = { run = R.RUN_MPS, walk = def.player and def.player.walkMps or 1.6 },
  }
  local active = {}
  for _, id in ipairs(P.population(def, level)) do active[id] = true end
  for _, pt in ipairs(def.layout.patrols) do
    if active[pt.id] then
      local loop = 0
      for k = 1, #pt.nodesM do loop = loop + S.distH(pt.nodesM[k], pt.nodesM[k % #pt.nodesM + 1]) end
      -- C7.3: a kind may walk at a pace of its own, and a fly's smell counts
      -- as noticed on every side of it.
      local kind = P.species(def, pt.id)
      -- C7.4: a blind one feels steps, from as far as its kind does, and sees
      -- nothing.
      local smell = P.stat(def, level, kind, "smellM")
      local blind = P.stat(def, level, kind, "touchM") ~= nil
      ctx.ants[#ctx.ants + 1] = { id = pt.id, nodes = pt.nodesM, loop = loop, mps = P.stat(def, level, kind, "patrolMps"),
                                  near = smell and smell + (margins.sightM or 0),
                                  feels = blind and noticeReach(def, level, kind, margins.noiseM) or nil }
      for k, a in ipairs(ctx.ants) do if a.id == pt.pack then ctx.ants[#ctx.ants].first = k end end
    end
  end
  return ctx
end

-- phases with every ant of a pack where its first one is: they walk together.
function R.together(ctx, phases)
  local out = {}
  for i, a in ipairs(ctx.ants) do out[i] = a.first and phases[a.first] or phases[i] end
  return out
end

-- Where an ant of the context is at phase s (metres along its loop), and
-- its heading. An ant may carry the track it was seen to walk (a.track: the
-- position at each whole metre of phase, as the engine's ants stray from
-- the straight legs); else the straight legs between its patrol nodes.
-- A track point's other facing (p[6], p[7]): at a corner an ant snaps
-- round, and a second early or late it looks along the other leg.
local function alt(p)
  if not p[6] then return nil end
  local l = math.sqrt(p[6] * p[6] + p[7] * p[7])
  return l > 1e-6 and { p[6] / l, p[7] / l } or nil
end

function R.antAt(a, s)
  local tr = a.track
  if tr then
    -- A learnt track: where nothing is learnt yet, the ant may look any way
    -- (no direction; R.noticed then counts sight all round).
    local q = tr[math.floor(s % a.loop)]
    if not (q and q[3]) and a.omni then return (R.onLoop(a.nodes, s)), nil end
    s = s % a.loop
    local i = math.floor(s)
    local p, q = tr[i], tr[(i + 1) % math.ceil(a.loop)]
    if p and q then
      local u = s - i
      local dx, dy = q[1] - p[1], q[2] - p[2]
      local l = math.sqrt(dx * dx + dy * dy)
      if l > 1e-6 then
        local hx, hy = dx / l, dy / l
        -- A learnt facing, where the ant really looks (it turns before a
        -- corner and wanders off its line), over the direction of travel.
        if p[3] and q[3] then
          local fx, fy = p[3] + (q[3] - p[3]) * u, p[4] + (q[4] - p[4]) * u
          local fl = math.sqrt(fx * fx + fy * fy)
          if fl > 1e-6 then hx, hy = fx / fl, fy / fl end
        end
        -- How far its facing was seen to wander there: the cosine of the
        -- widest half field of view to count.
        local lim = p[5] and q[5] and math.min(p[5], q[5]) or nil
        return { p[1] + dx * u, p[2] + dy * u }, { hx, hy }, lim, alt(p)
      elseif p[3] then
        -- Standing still there (an ant lingering at a corner): where it
        -- stands, looking the way it was seen to look.
        local fx, fy = p[3], p[4]
        local fl = math.sqrt(fx * fx + fy * fy)
        if fl > 1e-6 then return { p[1], p[2] }, { fx / fl, fy / fl }, p[5], alt(p) end
      end
    end
  end
  return R.onLoop(a.nodes, s)
end

-- An ant's pace along its loop as a timeline: tl[k + 1] is the seconds from
-- phase 0 to phase k (k = 0..n, n = ceil(loop)), with each metre at its learnt
-- pace (a.pace[k], seconds per metre) or at mps. a.timeline = R.timeline(a, mps).
-- With a measured lap (a.lapSecs, seconds a whole loop took), the metres with
-- no learnt pace share the time the learnt ones leave (at least 0.02 s a
-- metre), and the whole timeline is then scaled to that lap: at a corner an
-- ant cuts it never walks some metres, and they take no time.
function R.timeline(a, mps)
  local n = math.ceil(a.loop)
  local tl, secs = { 0 }, {}
  local lap = a.lapSecs
  if lap and not (lap > 0.5 * a.loop / mps and lap < 2 * a.loop / mps) then lap = nil end
  local fill = 1 / mps
  if lap then
    local learnt, open = 0, 0
    for k = 0, n - 1 do
      local len = math.min(1, a.loop - k)
      if a.pace and a.pace[k] then learnt = learnt + len * a.pace[k] else open = open + len end
    end
    if open > 0 then fill = math.max(0.02, (lap - learnt) / open) end
  end
  for k = 0, n - 1 do
    local len = math.min(1, a.loop - k)
    secs[k] = len * ((a.pace and a.pace[k]) or fill)
    tl[k + 2] = tl[k + 1] + secs[k]
  end
  if lap then
    local f = lap / tl[n + 1]
    for k = 0, n - 1 do secs[k] = secs[k] * f tl[k + 2] = tl[k + 1] + secs[k] end
  end
  return { cum = tl, secs = secs, n = n, lap = tl[n + 1] }
end

-- The ant's phase tau seconds after phase s0: along its timeline when it has
-- one, else at its measured pace (a.mps) or mps. Corners and slopes slow an
-- ant; a single pace foretells it metres off there.
function R.phaseAfter(a, s0, tau, mps)
  local tl = a.timeline
  if not tl then return s0 + (a.mps or mps) * tau end
  local s = s0 % a.loop
  local k = math.min(math.floor(s), tl.n - 1)
  local len = math.min(1, a.loop - k)
  local t0 = tl.cum[k + 1] + (s - k) / len * tl.secs[k]
  local laps = math.floor((t0 + tau) / tl.lap)
  local rest = t0 + tau - laps * tl.lap
  -- The metre where the rest of the time falls.
  local lo, hi = 0, tl.n - 1
  while lo < hi do
    local mid = math.floor((lo + hi + 1) / 2)
    if tl.cum[mid + 1] <= rest then lo = mid else hi = mid - 1 end
  end
  local l = math.min(1, a.loop - lo)
  local u = tl.secs[lo] > 0 and (rest - tl.cum[lo + 1]) / tl.secs[lo] or 0
  return (s0 - s) + laps * a.loop + lo + math.max(0, math.min(1, u)) * l
end

-- Is the surveyor at X, moving in mode (run, walk or still), noticed t
-- seconds after the ants stood at phases (metres along their loops)? An ant
-- moves at its learnt pace (R.phaseAfter) when it has one. An ant whose
-- phase is false is absent: the engine holds it still in a cell far from
-- the surveyor, and the caller searches again once it is near.
-- Where each present ant stands and looks t seconds after phases, at each
-- of the context's offsets: { { A, dir, lim }, ... }.
function R.antStates(ctx, phases, t)
  local row = {}
  for i, a in ipairs(ctx.ants) do
    for _, dt in ipairs(phases[i] ~= false and ctx.offsets or {}) do
      local A, dir, lim, other = R.antAt(a, R.phaseAfter(a, phases[i], t + dt, ctx.mps))
      row[#row + 1] = { A, dir, lim, a.near, a.feels }
      if other then row[#row + 1] = { A, other, lim, a.near, a.feels } end
    end
  end
  return row
end

-- Does any of the ant states (R.antStates) notice the surveyor at X?
function R.noticedBy(ctx, row, X, mode)
  local noise, sight = ctx.noise[mode], ctx.sight
  for _, e in ipairs(row) do
    local A, dir = e[1], e[2]
    local dx, dy = X[1] - A[1], X[2] - A[2]
    local d = math.sqrt(dx * dx + dy * dy)
    if d < (e[5] and e[5][mode] or noise) or e[4] and d < e[4] then return true, A end
    if d <= sight and not e[5]
      and (d < 1e-9 or not dir or (dx * dir[1] + dy * dir[2]) / d >= (e[3] or ctx.cos))
      and not R.blocked(ctx.walls, A, X) then
      return true, A
    end
  end
  return false
end

function R.noticed(ctx, X, mode, phases, t)
  return R.noticedBy(ctx, R.antStates(ctx, phases, t), X, mode)
end

-- Is the rest of a plan still unnoticed, from tNow seconds after its start,
-- with the ants at phases at that moment? acts are R.search's ({ act, from,
-- to, t0, t1 }, seconds from the plan's start), checked every step seconds.
-- When an ant strays from where the plan put it, the plan may still be safe
-- from where the ant is: then it goes on, and no search is needed.
function R.planSafe(G, ctx, acts, phases, tNow, step)
  step = step or 0.25
  for _, a in ipairs(acts) do
    if a.t1 >= tNow then
      local A, B = G.nodes[a.from], G.nodes[a.to]
      local mode = (a.act == "run" or a.act == "walk" or a.act == "cut") and a.act or "still"
      local t = math.max(a.t0, tNow)
      while true do
        local u = a.t1 > a.t0 and (t - a.t0) / (a.t1 - a.t0) or 1
        local X = { A[1] + (B[1] - A[1]) * u, A[2] + (B[2] - A[2]) * u }
        if R.noticed(ctx, X, mode, phases, t - tNow) then return false, a, t end
        if t >= a.t1 then break end
        t = math.min(a.t1, t + step)
      end
    end
  end
  return true
end

-- Nodes where a surveyor standing still is never noticed, whatever the
-- phases: places to wait between legs.
function R.hides(G, ctx, samples)
  samples = samples or 60
  local out = {}
  for n, X in ipairs(G.nodes) do
    local safe = true
    for i = 0, samples - 1 do
      for shift = 0, 1 do
        local ph = {}
        for j, a in ipairs(ctx.ants) do ph[j] = a.loop * ((i + shift * j * 17) % samples) / samples end
        if R.noticed(ctx, X, "still", R.together(ctx, ph), 0) then safe = false break end
      end
      if not safe then break end
    end
    if safe then out[n] = true end
  end
  return out
end

-- Can an ant that noticed the surveyor from A at time t0 strike them at X
-- at time t? Wherever it ran since, at chase.pursue m/s, it is no farther
-- from A than chase.pursue * (t - t0); it needs chase.reach and its windup.
function R.caught(chase, A, t0, X, t)
  return S.distH(A, X) <= chase.reach + chase.pursue * (t - t0 + chase.windup)
end

-- Is the rest of a plan out of reach of an ant at A at plan time tNow
-- (R.caught at every step of the remaining actions)?
function R.outruns(G, chase, acts, tNow, A, step)
  step = step or 0.25
  for _, a in ipairs(acts) do
    if a.t1 >= tNow then
      local P, Q = G.nodes[a.from], G.nodes[a.to]
      local t = math.max(a.t0, tNow)
      while true do
        local u = a.t1 > a.t0 and (t - a.t0) / (a.t1 - a.t0) or 1
        if R.caught(chase, A, tNow, { P[1] + (Q[1] - P[1]) * u, P[2] + (Q[2] - P[2]) * u }, t) then return false end
        if t >= a.t1 then break end
        t = math.min(a.t1, t + step)
      end
    end
  end
  return true
end

-- Search from node start, the ants at phases, through stages in order: an
-- observation ({ observe = node }: stand there for the dwell; with dwell
-- and mode = "cut", that long making the facão's noise, act "cut") or a goal
-- ({ goal = set of nodes }). Time moves in steps of dt seconds up to horizon.
-- Returns the actions in order, { act = wait | run | walk | observe | cut, from, to,
-- t0, t1 }, and the end time; nil when no unnoticed way exists in time.
-- opts.chase ({ pursue, reach, windup }) lets the way be noticed: an ant that
-- notices it chases from where it stood, and the rest of the way must stay
-- out of its reach (R.caught) to the end.
function R.search(G, ctx, start, phases, stages, opts)
  opts = opts or {}
  local dt, H = opts.dt or 0.25, math.floor((opts.horizon or 120) / (opts.dt or 0.25))
  local chase = opts.chase
  local seen, layers = {}, { [0] = { { s = 1, n = start, k = 0 } } }
  -- The ants at each step, worked out once: every state and edge of the
  -- search checks against the same few hundred moments.
  local rows = {}
  local function noticedAt(X, mode, k)
    local row = rows[k]
    if not row then row = R.antStates(ctx, phases, k * dt) rows[k] = row end
    return R.noticedBy(ctx, row, X, mode)
  end
  -- Without chase: whether X is noticed at step k. With chase: whether the
  -- surveyor there is lost (struck by a chaser), and the chasers after it.
  local chasers -- the chasers of the state being expanded, then of the move
  local function noticed(X, mode, k)
    if not chase then return (noticedAt(X, mode, k)) end
    for _, c in ipairs(chasers) do
      if R.caught(chase, c[1], c[2] * dt, X, k * dt) then return true end
    end
    local hit, A = noticedAt(X, mode, k)
    if hit then
      for _, c in ipairs(chasers) do
        -- Within an earlier chaser's reach already: nothing new.
        if S.distH(A, c[1]) <= chase.pursue * (k - c[2]) * dt then return false end
      end
      local list = { { { A[1], A[2] }, k } }
      for _, c in ipairs(chasers) do list[#list + 1] = c end
      chasers = list -- a new list: the state's own stays as it was
      if R.caught(chase, A, k * dt, X, k * dt) then return true end
    end
    return false
  end
  local function key(s, n, k, c) return ((s * 4096 + n) * 65536 + k) * 2 + ((c and #c > 0) and 1 or 0) end
  seen[key(1, start, 0)] = true
  local found
  for k = 0, H do
    local layer = layers[k]
    if layer then
      for _, st in ipairs(layer) do
        local stg = stages[st.s]
        if stg.goal and stg.goal[st.n] then
          if st.s == #stages then found = st break end
        end
        local function push(s, n, kk, act)
          local id = key(s, n, kk, chasers)
          if kk <= H and not seen[id] then
            seen[id] = true
            layers[kk] = layers[kk] or {}
            table.insert(layers[kk], { s = s, n = n, k = kk, prev = st, act = act, chasers = chasers })
          end
        end
        chasers = st.chasers or {}
        if stg.goal and stg.goal[st.n] then push(st.s + 1, st.n, k, "next") end
        if stg.observe == st.n then
          local ok, Ds, mode = true, stg.dwell and math.ceil(stg.dwell / dt)
            or math.ceil(ctx.dwellAt(G.nodes[st.n]) / dt), stg.mode or "still"
          for j = 1, Ds do
            if noticed(G.nodes[st.n], mode, k + j) then ok = false break end
          end
          if ok then push(st.s + 1, st.n, k + Ds, mode == "cut" and "cut" or "observe") end
          chasers = st.chasers or {}
        end
        if not noticed(G.nodes[st.n], "still", k + 1) then push(st.s, st.n, k + 1, "wait") end
        chasers = st.chasers or {}
        for m in pairs(G.adj[st.n]) do
          local a, b = G.nodes[st.n], G.nodes[m]
          for _, mode in ipairs({ "run", "walk" }) do
            chasers = st.chasers or {}
            local slow = ctx.slow and ctx.slow[st.n .. ">" .. m] or 1
            local steps = math.max(1, math.ceil(S.distH(a, b) * slow / ctx.speed[mode] / dt))
            -- From the first footfall on (j = 0): a run is heard where it starts.
            local ok = true
            for j = 0, steps do
              local u = j / steps
              if noticed({ a[1] + (b[1] - a[1]) * u, a[2] + (b[2] - a[2]) * u }, mode, k + j) then
                ok = false
                break
              end
            end
            if ok then push(st.s, m, k + steps, mode) end
          end
        end
      end
      layers[k] = nil
      if found then break end
    end
  end
  if not found then return nil end
  local acts, st = {}, found
  while st.prev do
    if st.act ~= "next" then
      table.insert(acts, 1, { act = st.act, from = st.prev.n, to = st.n, t0 = st.prev.k * dt, t1 = st.k * dt })
    end
    st = st.prev
  end
  -- Runs of waits at one node read as one wait.
  local out = {}
  for _, a in ipairs(acts) do
    local last = out[#out]
    if last and last.act == "wait" and a.act == "wait" and last.to == a.from then last.t1 = a.t1 else out[#out + 1] = a end
  end
  return out, found.k * dt
end

-- The stages for observing a mark: stand on it for the dwell, then reach a
-- hide; from P05 only a hide nearer the base (dist: R.distances from it), so
-- the surveyor does not end up beyond C2's loop.
function R.markStages(G, hides, dist, id)
  local m, exits = G.at[id], {}
  for n in pairs(hides) do
    if id ~= "P05" or dist[n] < dist[m] then exits[n] = true end
  end
  return { { observe = m }, { goal = exits } }
end

-- A hop toward mark id while no way to the mark itself is found from cur:
-- to a hide at least 20 m nearer the mark by the paths (distToMark from
-- R.distances at the mark), to wait there instead. nil when there is none.
function R.approachStages(G, hides, distToMark, cur)
  local goal, any = {}, false
  for n in pairs(hides) do
    if distToMark[n] < distToMark[cur] - 20 then goal[n], any = true, true end
  end
  if not any then return nil end
  return { { goal = goal } }
end

-- The next hop home from node cur: a hide at least 20 m nearer the base by
-- the paths, or the spot beside the station itself.
function R.homeStages(G, hides, dist, cur)
  local goal = { [G.at.beside] = true }
  for n in pairs(hides) do
    if dist[n] < dist[cur] - 20 then goal[n] = true end
  end
  return { { goal = goal } }
end

-- The whole survey after the install, simulated: from the spot beside the
-- station, P01 to P05 in order and back, a pack together, each part searched from where the
-- last ended with the ants moved on. A part with no unnoticed way yet waits
-- retryS seconds where it is and searches again. Returns { ok, seconds,
-- retries, parts = { { what, t0, t1 } } }.
function R.tour(def, level, phases, opts)
  opts = opts or {}
  local G = opts.graph or R.graph(def)
  local ctx = opts.ctx or R.context(def, level, opts.margins)
  local hides = opts.hides or R.hides(G, ctx)
  local dist = R.distances(G, G.at.beside)
  local t, cur, retries, parts = 0, G.at.beside, 0, {}
  phases = R.together(ctx, phases)
  local function shifted()
    local out = {}
    for i, a in ipairs(ctx.ants) do out[i] = phases[i] + ctx.mps * t end
    return out
  end
  local function run(what, stages)
    for _ = 1, opts.maxRetries or 20 do
      local acts, T = R.search(G, ctx, cur, shifted(), stages, opts)
      if acts then
        parts[#parts + 1] = { what = what, t0 = t, t1 = t + T, acts = acts }
        t = t + T
        if #acts > 0 then cur = acts[#acts].to end
        return true
      end
      retries = retries + 1
      t = t + (opts.retryS or 20)
    end
    return false
  end
  for _, id in ipairs({ "P01", "P02", "P03", "P04", "P05" }) do
    if not run(id, R.markStages(G, hides, dist, id)) then return { ok = false, at = id, seconds = t, retries = retries, parts = parts } end
  end
  for _ = 1, 40 do
    if cur == G.at.beside then break end
    if not run("home", R.homeStages(G, hides, dist, cur)) then
      return { ok = false, at = "home", seconds = t, retries = retries, parts = parts }
    end
  end
  return { ok = cur == G.at.beside, seconds = t, retries = retries, parts = parts }
end

-- Around a known trap (Survival, once the hunch has named it): the point to
-- head for on the way from X to goal. When the straight line passes within
-- clearM of a trap's centre ahead, a point clearM + 0.4 m beside the centre,
-- on the side the line already passes (from beside the trap, 2 m on along
-- the tangent round it); else the goal itself. Asked again every frame, it
-- leads round the trap and then straight on.
R.TRAP_CLEAR_M = 1.8
function R.sidestep(X, goal, traps, clearM)
  clearM = clearM or R.TRAP_CLEAR_M
  local dx, dy = goal[1] - X[1], goal[2] - X[2]
  local len = math.sqrt(dx * dx + dy * dy)
  if len < 1e-6 then return goal, nil end
  dx, dy = dx / len, dy / len
  local best, bestU
  for _, c in ipairs(traps) do
    local wx, wy = c[1] - X[1], c[2] - X[2]
    local u = wx * dx + wy * dy
    local off = wx * dy - wy * dx -- > 0: the centre is right of the line
    if u > -clearM and u < len + clearM and math.abs(off) < clearM and (not bestU or u < bestU) then
      local side = off > 0 and 1 or -1 -- left of the line is (-dy, dx): pass on the side the line is
      local r = clearM + 0.4
      best, bestU = { c[1] - dy * r * side, c[2] + dx * r * side }, u
      local rho = math.sqrt(wx * wx + wy * wy)
      if rho < r + 0.5 then
        -- Already beside it: round it along the tangent, out to the ring if
        -- inside it. A straight line to a point beside it across the ring
        -- passed 1.1 m from the centre (Survival: snared at T03 a second
        -- after the hunch named it).
        local ex, ey = -wx / math.max(rho, 1e-9), -wy / math.max(rho, 1e-9)
        if rho < 1e-6 then ex, ey = -dy * side, dx * side end
        local tx, ty = -ey, ex
        if tx * dx + ty * dy < 0 or (tx * dx + ty * dy == 0 and side < 0) then tx, ty = -tx, -ty end
        local push = math.max(0, r - rho)
        best = { X[1] + 2 * tx + ex * push, X[2] + 2 * ty + ey * push }
      end
      -- A goal inside the clearance itself is left to the caller.
      if math.sqrt((goal[1] - c[1]) ^ 2 + (goal[2] - c[2]) ^ 2) < clearM then best = goal end
    end
  end
  return best or goal, best and best ~= goal or nil
end

-- Distance from P to the segment AB, and the segment's nearest point.
local function segDist(P, A, B)
  local dx, dy = B[1] - A[1], B[2] - A[2]
  local l2 = dx * dx + dy * dy
  local u = l2 > 1e-12 and math.max(0, math.min(1, ((P[1] - A[1]) * dx + (P[2] - A[2]) * dy) / l2)) or 0
  local qx, qy = A[1] + dx * u, A[2] + dy * u
  return math.sqrt((qx - P[1]) ^ 2 + (qy - P[2]) ^ 2), { qx, qy }
end

-- A known trap on the paths: a node of the graph within clearM of its
-- centre moves clearM + 0.4 m beside it, square to the path through the node
-- (its first two neighbours), so no plan waits on the trap or aims into it.
-- The edges keep their ends; their lengths follow the moved node. An edge
-- still passing within clearM is split by a node beside the trap. Returns
-- the moved and added nodes.
function R.avoidTrap(G, c, clearM)
  clearM = clearM or R.TRAP_CLEAR_M
  local moved = {}
  for i, X in ipairs(G.nodes) do
    local d = S.distH(X, c)
    if d < clearM then
      local nb = {}
      for m in pairs(G.adj[i]) do nb[#nb + 1] = m end
      table.sort(nb)
      local dx, dy = 1, 0
      if #nb >= 2 then
        dx, dy = G.nodes[nb[2]][1] - G.nodes[nb[1]][1], G.nodes[nb[2]][2] - G.nodes[nb[1]][2]
      elseif #nb == 1 then
        dx, dy = X[1] - G.nodes[nb[1]][1], X[2] - G.nodes[nb[1]][2]
      end
      local l = math.max(math.sqrt(dx * dx + dy * dy), 1e-9)
      local r = clearM + 0.4
      X[1], X[2] = c[1] - dy / l * r, c[2] + dx / l * r
      moved[#moved + 1] = i
    end
  end
  -- An edge that still passes within the clearance (no node of it was near
  -- the trap: Survival, T03 on the sheltered path between two nodes) gets a
  -- node beside the trap, on the side the edge passes.
  local r = clearM + 0.4
  local split = {}
  for a = 1, #G.nodes do
    for b in pairs(G.adj[a]) do
      if a < b then
        local d, Q = segDist(c, G.nodes[a], G.nodes[b])
        if d < clearM then split[#split + 1] = { a, b, Q } end
      end
    end
  end
  for _, e in ipairs(split) do
    local a, b, Q = e[1], e[2], e[3]
    local ox, oy = Q[1] - c[1], Q[2] - c[2]
    local ol = math.sqrt(ox * ox + oy * oy)
    if ol < 1e-6 then
      -- Straight through the centre: to the edge's left.
      local dx, dy = G.nodes[b][1] - G.nodes[a][1], G.nodes[b][2] - G.nodes[a][2]
      ox, oy, ol = -dy, dx, math.max(math.sqrt(dx * dx + dy * dy), 1e-9)
    end
    G.nodes[#G.nodes + 1] = { c[1] + ox / ol * r, c[2] + oy / ol * r }
    local k = #G.nodes
    G.adj[k] = { [a] = true, [b] = true }
    G.adj[a][b], G.adj[b][a] = nil, nil
    G.adj[a][k], G.adj[b][k] = true, true
    moved[#moved + 1] = k
  end
  return moved
end

-- Where to run from an ant hunting the surveyor at X, standing near node
-- from: the path to a node at least opts.farM (30) from the ant, or the
-- refuge's node opts.refuge, that the surveyor reaches with the widest lead
-- over the ant, at every node on the way (surveyor at runMps along the
-- edges, slowed by opts.slow; the ant straight at antMps). A dead end the ant
-- walks into scores no lead. opts.keep: the node the escape already runs
-- for, worth opts.keepS (2) seconds of lead more, so that the way does not
-- flip with every step of the ant. opts.others: more hunting ants' positions; the
-- lead is over the nearest of them all at every node. opts.avoid: points
-- (known traps) the way keeps opts.avoidM clear of, edge by edge. Returns
-- the path's nodes after from, in order, and the lead in seconds.
function R.escape(G, from, X, antX, opts)
  opts = opts or {}
  local runMps, antMps, farM = opts.runMps or R.RUN_MPS, opts.antMps or 4, opts.farM or 30
  local slow = opts.slow or {}
  local n = #G.nodes
  local dist, prev, done = {}, {}, {}
  dist[from] = S.distH(X, G.nodes[from])
  for _ = 1, n do
    local u, best = nil, math.huge
    for v, d in pairs(dist) do
      if not done[v] and d < best then u, best = v, d end
    end
    if not u then break end
    done[u] = true
    for v in pairs(G.adj[u]) do
      local clear = true
      for _, P in ipairs(opts.avoid or {}) do
        if segDist(P, G.nodes[u], G.nodes[v]) < (opts.avoidM or 0) then clear = false break end
      end
      local w = S.distH(G.nodes[u], G.nodes[v]) * (slow[u .. ">" .. v] or 1)
      if clear and (not dist[v] or best + w < dist[v]) then dist[v], prev[v] = best + w, u end
    end
  end
  local hunters = { antX }
  for _, o in ipairs(opts.others or {}) do hunters[#hunters + 1] = o end
  local function nearest(P)
    local best = math.huge
    for _, A in ipairs(hunters) do best = math.min(best, S.distH(P, A)) end
    return best
  end
  local bestPath, bestLead, bestScore = nil, nil, nil
  for v, d in pairs(dist) do
    local far = nearest(G.nodes[v])
    -- The end it already runs for stays one 8 m nearer an ant: a patrolling
    -- ant walking past 30 m from it dropped the pump house mid-escape, and
    -- the way flipped to the north-east past the hunter (Survival).
    if v ~= from and (far >= farM or v == opts.refuge or (v == opts.keep and far >= farM - 8)) then
      local lead, m = math.huge, v
      while m and m ~= from do
        lead = math.min(lead, nearest(G.nodes[m]) / antMps - dist[m] / runMps)
        m = prev[m]
      end
      local score = lead + (v == opts.refuge and 3 or 0) + 0.01 * far + (v == opts.keep and (opts.keepS or 2) or 0)
      if not bestScore or score > bestScore then bestPath, bestLead, bestScore = v, lead, score end
    end
  end
  if not bestPath then return nil end
  local path, m = {}, bestPath
  while m and m ~= from do
    table.insert(path, 1, m)
    m = prev[m]
  end
  return path, bestLead
end

return R
