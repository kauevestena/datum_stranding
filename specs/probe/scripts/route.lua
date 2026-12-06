-- M4a.3 route probe (tools/omw_probe.sh --route LEVEL): the whole survey as a
-- player could run it, from the road spawn to the submission at B01, with the
-- ants of LEVEL on patrol and no weapon ever drawn. Before each leg it
-- watches the ants: it goes only when none, kept on its course, would see or
-- hear the surveyor on the leg and the dwell at its end. When an ant gives
-- chase, or is about to find the surveyor where they wait, it runs away from
-- the ant, toward the refuge; a blow winding up within reach is dodged. After
-- an incapacitation it runs the plan again from the checkpoint. It logs the
-- escapes, the waits, the lost points and the time (specs/roadmap.md,
-- recovery costs).
local core = require('openmw.core')
local input = require('openmw.input')
local interfaces = require('openmw.interfaces')
local nearby = require('openmw.nearby')
local self = require('openmw.self')
local types = require('openmw.types')
local util = require('openmw.util')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local def = require('domain.fixtures.relay_01')
local R = require('domain.route')
local LEVEL = require('scripts.route_level')

local Actor = types.Actor
local ANT = 'ds_mutant_ant'
local common = def.encounter.creatureCommon
local SIGHT = def.encounter.difficulties[LEVEL].sightM or 25
local CONE = math.cos(math.rad(common.fieldOfViewDeg / 2 + 15)) -- the view cone, widened
local HEAR_RUN = def.encounter.noiseRadiusM.run
local HEAR_STILL = def.encounter.noiseRadiusM.walk
local RUN = 5.0           -- the surveyor's run speed (specs/encounter-tuning.md)
local DWELL = def.rover.dwellSeconds + 1.0
local WAIT_LIMIT = 300    -- seconds to wait for a clear leg before going anyway
local PURSUE = def.encounter.difficulties[LEVEL].pursueMps or 4
local REACH = common.attackReachM
local WINDUP = def.encounter.difficulties[LEVEL].windupSeconds or 0.8
local TURN = 8            -- radians per second

local function here() local p = self.position return ENU.toEnu(ENU.VALLEY_ORIGIN, { p.x, p.y, p.z }) end
local function distH(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) end
local function log(fmt, ...) print(('DATUM_ROUTE ' .. fmt):format(...)) end
-- The plan (domain/route.lua): legs to run and the actions between them.
local L = def.layout
local B = def.base.markM
local road = L.roadM
local PLAN, spots = R.plan(def)
local beside = spots.beside
local AFTER_INSTALL = 3
local REFUGE = { B[1] - 5, B[2] - 4, B[3] } -- inside the refuge, clear of the station

-- The walkable graph: the plan's vertices joined along its legs (each walked
-- in M3.2 or here), and the refuge. Escapes and resumes move along it.
local NODES, ADJ = {}, {}
local function nodeOf(v)
  for i, n in ipairs(NODES) do if distH(n, v) < 0.5 then return i end end
  NODES[#NODES + 1] = v
  ADJ[#NODES] = {}
  return #NODES
end
local function link(a, b) if a ~= b then ADJ[a][b], ADJ[b][a] = true, true end end
for _, p in ipairs(PLAN) do
  if p.go then
    local prev
    for _, v in ipairs(p.go) do
      local i = nodeOf(v)
      if prev then link(prev, i) end
      prev = i
    end
  end
end
-- The path to the repeater, walked in M3.2: room to run east of P05.
do
  local prev
  for _, v in ipairs(L.repeaterPathM) do
    local i = nodeOf(v)
    if prev then link(prev, i) end
    prev = i
  end
end
local REF = nodeOf(REFUGE)
link(REF, nodeOf(beside))
link(REF, nodeOf(road[4]))
link(REF, nodeOf(road[5]))

-- Shortest walk along the graph from node a to node b: node indices.
local function walk(a, b)
  local dist, prev, open = { [a] = 0 }, {}, { [a] = true }
  while next(open) do
    local u, du
    for k in pairs(open) do if not du or dist[k] < du then u, du = k, dist[k] end end
    open[u] = nil
    if u == b then break end
    for v in pairs(ADJ[u]) do
      local dv = du + distH(NODES[u], NODES[v])
      if not dist[v] or dv < dist[v] then dist[v], prev[v], open[v] = dv, u, true end
    end
  end
  local out, u = {}, b
  while u do table.insert(out, 1, u) u = prev[u] end
  return out
end

local task, phase = 1, 'gate'
local t, taskStart, waitStart = 0, 0, nil
local vertex = 2
local missionEv, modes, tracks, patrolOf = {}, {}, {}, {}
local counts = { escapes = 0, dodges = 0, incapacitations = 0, lost = 0, waits = 0, forced = 0, stuck = 0, hurt = 0 }
local waited = 0
local escapeFrom, escapeNode, escapePrev, escapeAim0 = nil, nil, nil, 0
local lastProgress, lastPos = 0, nil
local done, started, journalOpen = false, false, nil
local dodging = false
local checkedVertex, holdStart = nil, nil
local escapeHunted = false

-- The ants in the loaded cells: position, measured velocity, heading, mode.
local function ants()
  local out = {}
  for _, a in ipairs(nearby.actors) do
    if a.recordId == ANT and not Actor.isDead(a) and modes[a.id] ~= 'leave' then
      local p = a.position
      local X = ENU.toEnu(ENU.VALLEY_ORIGIN, { p.x, p.y, p.z })
      local tr = tracks[a.id]
      if not tr then
        tr = { at = X, atT = t, v = { 0, 0 } }
        tracks[a.id] = tr
      elseif t - tr.atT >= 0.5 then
        tr.v = { (X[1] - tr.at[1]) / (t - tr.atT), (X[2] - tr.at[2]) / (t - tr.atT) }
        tr.at, tr.atT = X, t
      end
      local speed = math.sqrt(tr.v[1] ^ 2 + tr.v[2] ^ 2)
      local dir
      if speed > 0.5 then
        dir = { tr.v[1] / speed, tr.v[2] / speed }
      else
        local yaw = a.rotation:getYaw()
        dir = { math.sin(yaw), math.cos(yaw) }
      end
      out[#out + 1] = { object = a, X = X, v = tr.v, dir = dir, mode = modes[a.id], patrol = patrolOf[a.id] }
    end
  end
  return out
end

local HUNTING = { pursue = true, attack = true, ['attack-dodged'] = true }
local function hunter(list)
  for _, a in ipairs(list) do
    if HUNTING[a.mode] then return a end
  end
end

local PATROLS = {}
for _, pt in ipairs(L.patrols) do PATROLS[pt.id] = pt.nodesM end

-- Where a patrolling ant will be tau seconds on, and its heading: along its
-- patrol loop at patrol speed from the leg it walks now (the leg nearest to
-- it that its velocity follows). nil when that cannot be told.
local function onPatrol(a, tau)
  local nodes = a.patrol and PATROLS[a.patrol]
  if not nodes or a.mode ~= 'patrol' then return nil end
  local speed = math.sqrt(a.v[1] ^ 2 + a.v[2] ^ 2)
  if speed < 0.5 then return nil end
  local best, bestD
  for k = 1, #nodes do
    local n0, n1 = nodes[k], nodes[k % #nodes + 1]
    local dx, dy = n1[1] - n0[1], n1[2] - n0[2]
    local len = math.sqrt(dx * dx + dy * dy)
    local align = (dx * a.v[1] + dy * a.v[2]) / (len * speed)
    local u = math.max(0, math.min(1, ((a.X[1] - n0[1]) * dx + (a.X[2] - n0[2]) * dy) / (len * len)))
    local d = distH(a.X, { n0[1] + u * dx, n0[2] + u * dy })
    if align > 0.7 and (not bestD or d < bestD) then best, bestD = k, d end
  end
  if not best or bestD > 4 then return nil end
  local s = common.patrolMps * tau
  local k, P = best, a.X
  for _ = 1, 3 * #nodes do
    local n1 = nodes[k % #nodes + 1]
    local d = distH(P, n1)
    local dir = { (n1[1] - P[1]) / math.max(d, 1e-6), (n1[2] - P[2]) / math.max(d, 1e-6) }
    if s <= d then return { P[1] + dir[1] * s, P[2] + dir[2] * s }, dir end
    s, P, k = s - d, n1, k % #nodes + 1
  end
end

-- Would the ant, on its patrol or kept on its course for tau seconds, see or
-- hear the surveyor at P? margin widens with tau.
local function exposed(a, P, tau, running)
  local A, dir = onPatrol(a, tau)
  local margin = 2 + 0.15 * tau
  if not A then
    local k = math.min(tau, 6)
    A, dir = { a.X[1] + a.v[1] * k, a.X[2] + a.v[2] * k }, a.dir
    margin = 2 + 0.3 * tau
  end
  local dx, dy = P[1] - A[1], P[2] - A[2]
  local d = math.sqrt(dx * dx + dy * dy)
  if d < (running and HEAR_RUN or HEAR_STILL) + margin then return true end
  if d > SIGHT + margin then return false end
  return (dx * dir[1] + dy * dir[2]) / math.max(d, 1e-6) > CONE
end

-- The leg from its first vertex at run speed, then the dwell at its end.
local function legSafe(path, dwell, list)
  local lens, total = {}, 0
  for i = 2, #path do lens[i] = distH(path[i - 1], path[i]) total = total + lens[i] end
  local T = total / RUN + (dwell and DWELL or 0)
  for _, a in ipairs(list) do
    if HUNTING[a.mode] or a.mode == 'investigate' then return false end
    local tau = 0
    while tau <= T do
      local s, P, running = tau * RUN, path[#path], false
      for i = 2, #path do
        if s <= lens[i] then
          local u = s / lens[i]
          P = { path[i - 1][1] + (path[i][1] - path[i - 1][1]) * u, path[i - 1][2] + (path[i][2] - path[i - 1][2]) * u }
          running = true
          break
        end
        s = s - lens[i]
      end
      if exposed(a, P, tau, running) then return false end
      tau = tau + 0.25
    end
  end
  return true
end

-- Bold: the leg and its dwell in full view, but no ant that set off after
-- the surveyor the moment it could see them would reach striking distance
-- before the dwell ends (pursuit is slower than a run, and being seen does
-- not interrupt a dwell). An ant on the leg itself still holds it.
local function legBold(path, list)
  local lens, total = {}, 0
  for i = 2, #path do lens[i] = distH(path[i - 1], path[i]) total = total + lens[i] end
  local T = total / RUN + DWELL
  for _, a in ipairs(list) do
    if HUNTING[a.mode] then return false end
    local tau = 0
    while tau <= T do
      local s, P, running = tau * RUN, path[#path], false
      for i = 2, #path do
        if s <= lens[i] then
          local u = s / lens[i]
          P = { path[i - 1][1] + (path[i][1] - path[i - 1][1]) * u, path[i - 1][2] + (path[i][2] - path[i - 1][2]) * u }
          running = true
          break
        end
        s = s - lens[i]
      end
      local A, dir = onPatrol(a, tau)
      if not A then local k = math.min(tau, 6) A, dir = { a.X[1] + a.v[1] * k, a.X[2] + a.v[2] * k }, a.dir end
      local d = distH(A, P)
      if d < (running and HEAR_RUN + 3 or 10) then return false end
      -- Seen now (in its widened cone and range): could it reach the mark
      -- before the dwell ends?
      local seen = d < SIGHT + 2 and ((P[1] - A[1]) * dir[1] + (P[2] - A[2]) * dir[2]) / d > CONE
      if seen and distH(A, path[#path]) < REACH + 2 + PURSUE * (T - tau + WINDUP) then return false end
      tau = tau + 0.25
    end
  end
  return true
end

-- Standing here, is any ant about to find the surveyor within horizon s?
local function hereThreat(list, horizon)
  local X = here()
  for _, a in ipairs(list) do
    for tau = 0, horizon or 2, 0.5 do
      if exposed(a, X, tau, false) then return a end
    end
  end
end

local function inRefuge() return distH(here(), def.clearing.centerM) < def.clearing.radiusM - 2 end

local function stop() self.controls.movement, self.controls.sideMovement, self.controls.run = 0, 0, false end

-- Turn toward goal and run (or walk the last metres to a mark).
local function head(goal, dt, walk)
  local want = V.yawTowards(here(), goal)
  local d = want - self.rotation:getYaw()
  d = (d + math.pi) % (2 * math.pi) - math.pi
  local step = TURN * dt
  self.controls.yawChange = math.max(-step, math.min(step, d))
  self.controls.movement = math.abs(d) < (walk and 0.6 or 1.2) and 1 or 0
  self.controls.run = not walk
end

local function press() input.activateTrigger('Activate') end

local function setTask(i, why)
  task, phase, vertex, taskStart, waitStart = i, 'gate', 2, t, nil
  checkedVertex, holdStart = nil, nil
  missionEv = {}
  stop()
  log('task=%d %s t=%.1f', i, why or '', t)
end

local function finish()
  done = true
  stop()
  local rounds = Actor.inventory(self):countOf('ds_pistol_round')
  local ok = missionEv.REPORT_READY ~= nil and counts.hurt == 0 and rounds == def.encounter.pistol.rounds
  log('done ok=%s level=%s seconds=%.0f escapes=%d dodges=%d incapacitations=%d lost=%d waits=%d waited=%.0f forced=%d stuck=%d hurt=%d rounds=%d/%d',
    tostring(ok), LEVEL, t, counts.escapes, counts.dodges, counts.incapacitations, counts.lost, counts.waits,
    waited, counts.forced, counts.stuck, counts.hurt, rounds, def.encounter.pistol.rounds)
  print('DATUM_VIEWS done')
end

-- Run toward goal; true on arrival. Unstick with a sidestep after 3 s
-- without progress.
local function runTo(goal, dt, tol, walkLast)
  local X = here()
  if distH(X, goal) < tol then return true end
  head(goal, dt, walkLast and distH(X, goal) < 3)
  if not lastPos or distH(X, lastPos) > 0.5 then lastPos, lastProgress = X, t end
  if t - lastProgress > 3 then
    counts.stuck = counts.stuck + 1
    log('stuck task=%d at=%.1f,%.1f goal=%.1f,%.1f t=%.1f', task, X[1], X[2], goal[1], goal[2], t)
    lastProgress = t
  end
  self.controls.sideMovement = (t - lastProgress > 2) and ((counts.stuck % 2 == 0) and 1 or -1) or 0
  return false
end

local function runLeg(path, dt)
  local last = vertex == #path
  if runTo(path[vertex], dt, last and 0.3 or 1.5, last) then
    if last then stop() return true end
    vertex = vertex + 1
  end
  return false
end

-- How well a run to node c leads away from the threat, toward the refuge.
local function awayScore(X, threat, c)
  local ax, ay = X[1] - threat.X[1], X[2] - threat.X[2]
  local al = math.max(math.sqrt(ax * ax + ay * ay), 1e-6)
  local d = math.max(distH(X, c), 1e-6)
  local toward = distH(X, REFUGE) <= 60 and 0.15 * (distH(X, REFUGE) - distH(c, REFUGE)) / 10 or 0
  return ((c[1] - X[1]) * ax + (c[2] - X[2]) * ay) / (d * al) + toward
end

-- The two nodes nearest the surveyor: the ends of the leg they are on.
local function nearestTwo(X)
  local a, b, da, db
  for i, n in ipairs(NODES) do
    local d = distH(X, n)
    if not da or d < da then b, db, a, da = a, da, i, d elseif not db or d < db then b, db = i, d end
  end
  return a, b
end

local function beginEscape(why, threat)
  counts.escapes = counts.escapes + 1
  escapeFrom = task
  local X = here()
  local a, b = nearestTwo(X)
  escapeNode = awayScore(X, threat, NODES[a]) >= awayScore(X, threat, NODES[b]) and a or b
  escapePrev, escapeAim0, phase = nil, t, 'escape'
  escapeHunted = HUNTING[threat.mode] == true
  lastPos, lastProgress = nil, t
  log('escape task=%d why=%s at=%.0f,%.0f ant=%.0f,%.0f (%.0fm) mode=%s t=%.1f', task, why, X[1], X[2], threat.X[1],
    threat.X[2], distH(threat.X, X), tostring(threat.mode), t)
end

-- At a node while escaping: on toward the refuge along the graph, unless
-- that step leads at a close ant; then the neighbour leading most away.
local function nextEscapeNode(threat)
  local X = NODES[escapeNode]
  if escapeNode == REF then return end
  local path = walk(escapeNode, REF)
  local nxt = path[2]
  -- Not chased (an ant about to find the surveyor): one step away will do.
  if not HUNTING[threat.mode] then nxt = nil end
  -- Far from the refuge, the way there crosses other patrols: run away.
  if distH(X, REFUGE) > 60 then nxt = nil end
  if nxt and (distH(threat.X, X) > 10 or awayScore(X, threat, NODES[nxt]) > -0.3) then
    escapePrev, escapeNode = escapeNode, nxt
    return
  end
  local best, bestScore
  for v in pairs(ADJ[escapeNode]) do
    local score = awayScore(X, threat, NODES[v]) - (v == escapePrev and 0.5 or 0)
    if not bestScore or score > bestScore then best, bestScore = v, score end
  end
  if best then escapePrev, escapeNode = escapeNode, best end
end

local function step(dt)
  local p = PLAN[task]
  if not p then return finish() end
  local list = ants()
  -- A blow winding up within reach: dodge it.
  for _, a in ipairs(list) do
    if a.mode == 'attack' and distH(a.X, here()) < 4 then
      counts.dodges = counts.dodges + 1
      modes[a.object.id] = 'attack-dodged'
      self.controls.movement = 1
      input.activateTrigger('Jump')
    end
  end
  if phase == 'escape' then
    -- Chased: until no ant would find the surveyor for 6 s. Only about to be
    -- found: a step away, until the 2 s look that started it is clear.
    local threat = hunter(list) or (not inRefuge() and hereThreat(list, escapeHunted and 6 or 2))
    if not threat and t - escapeAim0 > (escapeHunted and 2.5 or 1.5) then
      -- Safe: on to the end of the leg that was cut, along the graph.
      local i = escapeFrom
      while PLAN[i] and not PLAN[i].go do i = i - 1 end
      -- Back to the leg's start first, then the leg itself, watched again
      -- from there; from where the escape ended if it is on the leg.
      local leg = PLAN[i].go
      local goal = leg[#leg]
      local nodes = walk(escapeNode, nodeOf(goal))
      local join
      for n, k in ipairs(nodes) do
        for j = 1, #leg - 1 do
          if not join and k == nodeOf(leg[j]) then join = { n = n, j = j } end
        end
      end
      local path = { here() }
      for n, k in ipairs(nodes) do
        if not join or n <= join.n then path[#path + 1] = NODES[k] end
      end
      if join then
        local rest = {}
        for j = join.j, #leg do rest[#rest + 1] = leg[j] end
        PLAN[i].approach = rest
      end
      setTask(i, 'resume')
      PLAN[i].via = path
      return
    end
    if threat and HUNTING[threat.mode] then escapeHunted = true end
    if runTo(NODES[escapeNode], dt, 1.5, false) then
      if threat then nextEscapeNode(threat) else stop() end
    end
    return
  end
  if p.go then
    local path = p.via or p.go
    if phase == 'gate' then
      local clear
      if p.approach then
        -- The way back to the leg: its first 40 m, watched like a leg.
        local pre, len = { path[1] }, 0
        for k = 2, #path do
          pre[k] = path[k]
          len = len + distH(path[k - 1], path[k])
          if len > 40 then break end
        end
        clear = inRefuge() or legSafe(pre, false, list)
      else
        clear = p.safe or legSafe(path, p.dwell, list) or (p.dwell and legBold(path, list))
      end
      if clear then
        if waitStart then waited = waited + (t - waitStart) end
        phase, vertex, lastPos, lastProgress = 'run', 2, nil, t
        return
      end
      if not waitStart then
        waitStart = t
        counts.waits = counts.waits + 1
        log('wait task=%d t=%.1f', task, t)
      end
      -- Standing still makes no noise: wait unless chased.
      stop()
      local threat = not inRefuge() and hunter(list)
      if threat then return beginEscape('chased', threat) end
      if t - waitStart > WAIT_LIMIT then
        counts.forced = counts.forced + 1
        log('go task=%d after the wait t=%.1f', task, t)
        waited = waited + (t - waitStart)
        phase, vertex, lastPos, lastProgress = 'run', 2, nil, t
      end
      return
    end
    -- Pursued on the leg: a pursuer is slower than a running surveyor, so go
    -- on while the next vertex leads away from it; else escape.
    local h = not p.safe and hunter(list)
    if h then
      local X, goal = here(), path[vertex]
      local gx, gy = goal[1] - X[1], goal[2] - X[2]
      local ax, ay = X[1] - h.X[1], X[2] - h.X[2]
      local away = (gx * ax + gy * ay) / math.max(math.sqrt(gx * gx + gy * gy) * math.sqrt(ax * ax + ay * ay), 1e-6)
      if away < 0 or distH(h.X, X) < 6 then return beginEscape('pursued', h) end
    end
    -- On the way back to a leg, watch again at each node: the next 40 m.
    if p.approach and vertex > 2 and checkedVertex ~= vertex then
      local pre, len = { here() }, 0
      for k = vertex, #path do
        pre[#pre + 1] = path[k]
        len = len + distH(pre[#pre - 1], path[k])
        if len > 40 then break end
      end
      if not (inRefuge() or legSafe(pre, false, list)) and (not holdStart or t - holdStart < WAIT_LIMIT) then
        -- About to be seen where it holds: back to the previous node, and
        -- hold there.
        if vertex > 3 and hereThreat(list, 2) then
          log('back task=%d vertex=%d t=%.1f', task, vertex, t)
          vertex = vertex - 2
          checkedVertex = vertex
          return
        end
        stop()
        if not holdStart then
          holdStart = t
          counts.waits = counts.waits + 1
          log('hold task=%d vertex=%d t=%.1f', task, vertex, t)
        end
        return
      end
      if holdStart then waited = waited + (t - holdStart) end
      checkedVertex, holdStart = vertex, nil
    end
    if runLeg(path, dt) then
      p.via = nil
      if p.approach then
        local rest = p.approach
        p.approach = nil
        setTask(task, 'on the leg')
        p.via = rest
      else
        setTask(task + 1)
      end
    end
    return
  end
  if p.install then
    if phase == 'gate' then press() phase = 'deploying' return end
    if phase == 'deploying' then
      if missionEv.BASE_DEPLOYED then phase = 'setup' log('deployed t=%.1f', t)
      elseif t - taskStart > 3 then phase, taskStart = 'gate', t end
      return
    end
    if missionEv.BASE_ACTIVE then
      log('active t=%.1f', t)
      setTask(task + 1)
    end
    return
  end
  if p.observe then
    -- Pursued at the mark: finish the dwell if the ant cannot strike before
    -- it ends (only damage interrupts it), else run.
    local h = hunter(list)
    if h then
      local started = phase == 'dwell' and missionEv.DWELL_STARTED
      local left = started and math.max(0, def.rover.dwellSeconds - (t - started)) or def.rover.dwellSeconds + 0.5
      if distH(h.X, here()) < REACH + 1 + PURSUE * (left + WINDUP) then return beginEscape('pursued', h) end
    end
    if phase == 'gate' then press() phase = 'dwell' return end
    if missionEv.OBSERVATION_ACCEPTED then
      log('observed %s t=%.1f', p.observe, t)
      setTask(task + 1)
    elseif missionEv.DWELL_CANCELLED or missionEv.DWELL_INTERRUPTED or
        (not missionEv.DWELL_STARTED and t - taskStart > 1.5) or t - taskStart > 5 then
      phase, taskStart, missionEv = 'gate', t, {}
    end
    return
  end
  if p.submit then
    if phase == 'gate' then press() phase = 'submitting' return end
    if missionEv.REPORT_READY then return finish() end
    if t - taskStart > 2 then phase, taskStart = 'gate', t end
  end
end

local statusClock = 0
local function status()
  local parts = {}
  for _, a in ipairs(ants()) do
    parts[#parts + 1] = ('%s@%.0f,%.0f:%s'):format(tostring(a.patrol), a.X[1], a.X[2], tostring(a.mode))
  end
  local X = here()
  log('status task=%d phase=%s at=%.0f,%.0f ants=%s t=%.1f', task, phase, X[1], X[2], table.concat(parts, ' '), t)
end

local function onUpdate(dt)
  if dt <= 0 or done then return end
  t = t + dt
  statusClock = statusClock - dt
  if statusClock <= 0 then statusClock = 20 status() end
  if not started then
    started = true
    interfaces.Controls.overrideMovementControls(true)
    interfaces.DatumSettings.setLevel(LEVEL)
    setTask(1, 'start level=' .. LEVEL)
    return
  end
  if t < 3 then return end -- the level applies on the next unpaused update
  -- A dodge drives the surveyor itself; its end hands movement back to the
  -- keyboard, so take it again.
  if dodging then return end
  interfaces.Controls.overrideMovementControls(true)
  step(dt)
end

-- The briefing opens on the pack at the spawn and pauses the game: read it
-- for a second and close it, as a player would.
local function onFrame()
  local J = interfaces.DatumJournal
  local v = J and J.view()
  if v and v.open then
    journalOpen = journalOpen or core.getRealTime()
    if core.getRealTime() - journalOpen > 1.0 then interfaces.UI.removeMode('Journal') end
  else
    journalOpen = nil
  end
end

return {
  engineHandlers = { onUpdate = onUpdate, onFrame = onFrame },
  eventHandlers = {
    DatumMissionEvents = function(e)
      for _, ev in ipairs(e.events) do missionEv[ev.type] = missionEv[ev.type] or t end
    end,
    DatumRouteAnt = function(e) if e.object then modes[e.object.id] = e.mode end end,
    DatumRouteHurt = function() counts.hurt = counts.hurt + 1 end,
    DatumRouteIds = function(e) patrolOf = e.ids end,
    DatumDodge = function(e) dodging = e.phase == 'start' end,
    -- Incapacitated: back at the checkpoint, run the plan again from there.
    DatumRestored = function(e)
      if not e.checkpoint then return end
      counts.incapacitations = counts.incapacitations + 1
      counts.lost = counts.lost + (e.lost or 0)
      for _, p in ipairs(PLAN) do p.via, p.approach = nil, nil end
      log('restored checkpoint=%s lost=%s', e.checkpoint, tostring(e.lost))
      setTask(e.checkpoint == 'ENTRY' and 1 or AFTER_INSTALL, 'restored')
    end,
  },
}
