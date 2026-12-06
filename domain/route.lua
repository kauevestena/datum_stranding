-- The reference survey route (specs/roadmap.md M4a.3): the legs a surveyor
-- runs from the road spawn to the submission at B01, and, for each leg, how
-- often the ants of a level on their patrols leave it unseen and unheard.
-- The engine's route probe (specs/probe/scripts/route.lua) runs these legs;
-- the headless tests show a no-kill route exists on each level by timing.
local S = require("domain.survey")
local P = require("domain.perils")

local R = {}

R.RUN_MPS = 5.0 -- the surveyor's run speed (specs/encounter-tuning.md)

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
-- earshot of their running footsteps? Standing still makes no noise.
function R.notices(def, level, A, dir, P, running)
  local common = def.encounter.creatureCommon
  local d = S.distH(A, P)
  if running and d < def.encounter.noiseRadiusM.run then return true end
  if d > def.encounter.difficulties[level].sightM then return false end
  if d < 1e-9 then return true end
  local cos = ((P[1] - A[1]) * dir[1] + (P[2] - A[2]) * dir[2]) / d
  return cos >= math.cos(math.rad(common.fieldOfViewDeg / 2))
end

-- The fraction of an ant's patrol phases at which a leg run at run speed,
-- with the dwell at its end when dwell is set, goes unnoticed by it.
-- samples phases evenly over the loop; the leg is checked every step s.
function R.window(def, level, path, dwell, nodes, samples, step)
  samples, step = samples or 120, step or 0.1
  local loop = 0
  for k = 1, #nodes do loop = loop + S.distH(nodes[k], nodes[k % #nodes + 1]) end
  local mps = def.encounter.creatureCommon.patrolMps
  local T = R.length(path) / R.RUN_MPS + (dwell and def.rover.dwellSeconds or 0)
  local clear = 0
  for i = 0, samples - 1 do
    local phase, ok, tau = loop * i / samples, true, 0
    while ok and tau <= T do
      local P, running = along(path, tau * R.RUN_MPS)
      local A, dir = R.onLoop(nodes, phase + mps * tau)
      if R.notices(def, level, A, dir, P, running) then ok = false end
      tau = tau + step
    end
    if ok then clear = clear + 1 end
  end
  return clear / samples
end

-- For each leg of the plan, the chance that a start at a random moment goes
-- unnoticed by every ant of the level on its patrol (phases independent):
-- { { leg = index, path, perAnt = { id = fraction }, all = product } }.
function R.windows(def, level)
  local plan = R.plan(def)
  local active, ids = {}, {}
  for _, id in ipairs(P.population(def, level)) do active[id] = true end
  for _, pt in ipairs(def.layout.patrols) do
    if active[pt.id] then ids[#ids + 1] = pt end
  end
  local out = {}
  for i, step in ipairs(plan) do
    if step.go and not step.safe then
      local row = { leg = i, path = step.go, perAnt = {}, all = 1 }
      for _, pt in ipairs(ids) do
        local f = R.window(def, level, step.go, step.dwell, pt.nodesM)
        row.perAnt[pt.id] = f
        row.all = row.all * f
      end
      out[#out + 1] = row
    end
  end
  return out
end

return R
