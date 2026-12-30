-- Replay a stuck route search headless from the route probe's dump
-- (specs/probe/scripts/route.lua dumpAnts): the learnt tracks, facings,
-- fields of view, paces and phases of the ants when the probe found no way.
-- Usage: lua tools/route_replay.lua LEVEL MARK openmw.log [dump index] (MARK home: the way home)
-- Prints whether a way exists with the probe's margins, without them, and
-- with each ant left out in turn: the ant whose absence opens a way is the
-- one that shuts it. FROM=x,y starts the searches at the node nearest
-- there instead of where the probe stood.
-- MARK tour: the whole survey from the base and back, at four moments, with
-- the ants as the dump saw them walk; MOVE="ID:de,dn ..." moves the tracks of
-- an ant and of whoever walks behind it first, to try a loop before the ground
-- is made anew: a way the ideal loops leave open can be shut by the real ones,
-- which look about at their corners.
package.path = "./?.lua;" .. package.path
local R = require("domain.route")
local def = require("domain.fixtures.relay_01")

local level, markId, logPath, which = arg[1], arg[2], arg[3], tonumber(arg[4] or 1)
assert(level and markId and logPath, "usage: lua tools/route_replay.lua LEVEL MARK openmw.log [dump index]")

local dumps, cur, brushCut = {}, nil, false
for line in io.lines(logPath) do
  if line:match("DATUM_ROUTE cut BR01 ") then brushCut = true end
  if line:match("DATUM_ROUTE restored ") then brushCut = false end
  local c = line:match("DATUM_ROUTE dump cur=(%d+)")
  if c then
    cur = { node = tonumber(c), ants = {}, brushCut = brushCut }
    dumps[#dumps + 1] = cur
  end
  local id, phase, mps, track = line:match("DATUM_ROUTE dump ant=(%S+) phase=(%S+) mps=(%S+) [^t]*track=(.*)$")
  local lap = line:match(" lap=([%d%.]+) ")
  local cid, cph, clap, ctrack = line:match("DATUM_ROUTE dump clock=(%S+) phase=(%S+) lap=(%S+) track=(.*)$")
  if cid and cur then
    local tr = {}
    for item in ctrack:gmatch("[^;]+") do
      local v = {}
      for x in item:gmatch("[%-%d%.]+") do v[#v + 1] = tonumber(x) end
      local e = { v[2], v[3], v[4], v[5], v[6] }
      if v[7] and (v[7] ~= 0 or v[8] ~= 0) then e[6], e[7] = v[7], v[8] end
      tr[v[1]] = e
    end
    cur.clocks = cur.clocks or {}
    cur.clocks[cid] = { phase = tonumber(cph), loop = tonumber(clap), track = tr }
  end
  if id and cur then
    local tr, pace = {}, {}
    for k, x, y, fx, fy, lim, p in track:gmatch("(%d+):([%-%d%.]+),([%-%d%.]+),([%-%d%.]+),([%-%d%.]+),([%-%d%.]+),([%-%d%.]+)") do
      k = tonumber(k)
      local e = { tonumber(x), tonumber(y) }
      if tonumber(fx) ~= 0 or tonumber(fy) ~= 0 then e[3], e[4] = tonumber(fx), tonumber(fy) end
      if tonumber(lim) > -1.5 then e[5] = tonumber(lim) end
      tr[k] = e
      if tonumber(p) > 0 then pace[k] = tonumber(p) end
    end
    local ph = false
    if phase ~= "false" then ph = tonumber(phase) end
    cur.ants[id] = { phase = ph, mps = tonumber(mps), track = tr, lapSecs = lap and tonumber(lap),
      pace = next(pace) and pace or nil }
  end
end
local d = assert(dumps[which], "no dump " .. which .. " in " .. logPath)

-- The probe's own graph: on Hard and Survival the weed cut, open once BR01 is cut.
local G = R.graph(def, nil, { weedCut = level == "hard" or level == "survival" })
G.at.BR01 = G.at.cut
R.setBrush(G, d.brushCut)
local from = os.getenv("FROM")
if from and from ~= "" then
  local x, y = from:match("^(-?[%d.]+),(-?[%d.]+)$")
  local best, bestD = nil, nil
  for n, X in ipairs(G.nodes) do
    local dd = (X[1] - x) ^ 2 + (X[2] - y) ^ 2
    if not bestD or dd < bestD then best, bestD = n, dd end
  end
  d.node = best
end
local MARGINS = { sightM = 1, fovDeg = 5, seconds = 0.5, noiseM = 1, cornerM = 0.5 }
local function context(margins)
  local ctx = R.context(def, level, margins)
  local ph = {}
  for i, a in ipairs(ctx.ants) do
    local got = d.ants[a.id]
    local clock = (os.getenv("CLOCK") or "") ~= "" and d.clocks and d.clocks[a.id]
    if clock then
      -- The ant's last whole lap by the clock (the probe's clockAnt).
      local id, nodes = a.id, a.nodes
      for k in pairs(a) do a[k] = nil end
      a.id, a.loop, a.nodes, a.track, a.mps, a.clock = id, clock.loop, nodes, clock.track, 1, true
      ph[i] = clock.phase
    elseif got then
      a.track, a.omni, a.pace, a.mps, a.lapSecs = got.track, true, got.pace, got.mps, got.lapSecs
      a.timeline = R.timeline(a, a.mps or ctx.mps)
      ph[i] = got.phase
    else
      ph[i] = false
    end
  end
  return ctx, ph
end

local ctx, ph = context(MARGINS)

if markId == "tour" then
  for id, de, dn in (os.getenv("MOVE") or ""):gmatch("(%w+):(-?[%d.]+),(-?[%d.]+)") do
    for _, a in ipairs(ctx.ants) do
      if a.id == id or a.first and ctx.ants[a.first].id == id then
        for _, e in pairs(a.track or {}) do e[1], e[2] = e[1] + de, e[2] + dn end
      end
    end
  end
  local hides, dist = R.hides(G, ctx), R.distances(G, G.at.beside)
  local RETRY_S, TRIES = 15, 40
  for run = 1, 4 do
    -- Each pack at another point of its round, no two runs alike.
    local t, cur, waits = 0, G.at.beside, 0
    local function go(stages)
      for _ = 1, TRIES do
        local now = {}
        for i, a in ipairs(ctx.ants) do
          now[i] = ph[i] and R.phaseAfter(a, ph[i], t + (run - 1) * (19 + 12 * ((a.first or i) - 1)), ctx.mps)
        end
        local acts, T = R.search(G, ctx, cur, now, stages, { horizon = 120 })
        if acts then
          t = t + T
          if #acts > 0 then cur = acts[#acts].to end
          return true
        end
        t, waits = t + RETRY_S, waits + 1
      end
      return false
    end
    local stuck
    for _, id in ipairs({ "P01", "P02", "P03", "P04", "P05" }) do
      stuck = stuck or not go(R.markStages(G, hides, dist, id)) and id or nil
    end
    while not stuck and cur ~= G.at.beside do
      if not go(R.homeStages(G, hides, dist, cur)) then stuck = "home" end
    end
    print(("tour %d: %s, %.0f s, %d waits"):format(run, stuck and "no way for " .. stuck or "home", t, waits))
  end
  return
end
local hides = R.hides(G, ctx)
local dist = R.distances(G, G.at.beside)
-- MARK home: the way home to the refuge, as the probe searches it once every
-- mark is done.
local home = markId == "home"
local st = home and { { goal = { [G.at.beside] = true } } } or R.markStages(G, hides, dist, markId)
if markId == "BR01" then st[1].dwell, st[1].mode = 4.5, "cut" end
print(("dump %d: node %d at %.1f,%.1f, hide=%s"):format(which, d.node, G.nodes[d.node][1], G.nodes[d.node][2],
  tostring(hides[d.node])))

local function try(name, c, phases, stages, opts)
  local clock = os.clock()
  opts = opts or {}
  opts.horizon = 120
  local acts, T = R.search(G, c, d.node, phases, stages or st, opts)
  print(("%-24s %s (%.2f s)"):format(name, acts and ("way in %.1f s, %d acts"):format(T, #acts) or "no way",
    os.clock() - clock))
  return acts
end

try("margins", ctx, ph)
local bare, bph = context(nil)
try("no margins", bare, bph)
for i, a in ipairs(ctx.ants) do
  if ph[i] ~= false then
    local p2 = {}
    for j = 1, #ph do p2[j] = ph[j] end
    p2[i] = false
    try("without " .. a.id, ctx, p2)
  end
end
-- Chased (the probe after BOLDER_AFTER): approach and observe, an ant may
-- notice if it cannot strike before the dwell ends.
local enc = def.encounter
local stat = require("domain.perils").stat
local chase = { pursue = stat(def, level, "mutant-ant", "pursueMps"), reach = enc.creatureCommon.attackReachM + 2,
                windup = stat(def, level, "mutant-ant", "windupSeconds") }
local obs = home and st or { st[1], { goal = { [G.at[markId]] = true } } }
try("chased", ctx, ph, obs, { chase = chase })
for _, later in ipairs({ 15, 30, 45, 60 }) do
  local p2 = {}
  for i, a in ipairs(ctx.ants) do p2[i] = ph[i] ~= false and R.phaseAfter(a, ph[i], later, ctx.mps) or false end
  try(("chased %d s later"):format(later), ctx, p2, obs, { chase = chase })
end
-- The same ants later: does a way open within a few laps?
for _, later in ipairs({ 15, 30, 45, 60, 90 }) do
  local p2 = {}
  for i, a in ipairs(ctx.ants) do p2[i] = ph[i] ~= false and R.phaseAfter(a, ph[i], later, ctx.mps) or false end
  try(("%d s later"):format(later), ctx, p2)
end
