-- M4a.3 and M4a.5 route probe (tools/omw_probe.sh --route LEVEL): the whole
-- survey as a player could run it, from the road spawn to the submission at
-- B01, with the ants of LEVEL on patrol and no weapon ever drawn.
--
-- After the install it works in parts: a mark, then a place to wait (a
-- hide), and at the end the hops home. Each part is searched in space and
-- time (domain/route.lua R.search) from where the ants stand on their
-- patrols now: when to leave, where to wait, when to run or walk. It follows
-- the plan and searches again when it falls behind or an ant is not where
-- the plan expected it. Chased, it runs away along the paths, toward the
-- refuge when near it; a blow winding up within reach is dodged. After an
-- incapacitation it starts again from the checkpoint. It logs the escapes,
-- the waits, the searches, the lost points and the time (specs/roadmap.md,
-- recovery costs).
local core = require('openmw.core')
local input = require('openmw.input')
local interfaces = require('openmw.interfaces')
local nearby = require('openmw.nearby')
local self = require('openmw.self')
local types = require('openmw.types')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local def = require('domain.fixtures.relay_01')
local Pe = require('domain.perils')
local R = require('domain.route')
local LEVEL = require('scripts.route_level')
-- M5.2: the protagonist is picked at the start, a different one by level,
-- so both close the debrief across the CI routes.
local CHOSEN = (LEVEL == 'easy' or LEVEL == 'hard') and 'fem' or 'masc'
-- A03: the body each surveyor wears.
local BODY = CHOSEN == 'fem' and 'ds_surveyor_b' or 'ds_surveyor_a'
local milestone   -- the run's record (M5.3), defined by onFrame

local Actor = types.Actor
local ANT = '^ds_mutant_ant'      -- in any of its looks
local MARGINS = { sightM = 1, fovDeg = 5, seconds = 0.5, noiseM = 1, cornerM = 0.5 }
local LATE = 1.0          -- seconds behind the plan before searching again
local SPREAD = 2.0        -- the field of view widens by this many mean wanderings of an ant's facing
local DRIFT = 3.0         -- metres along its learnt track an ant may stray from where the plan put it
local DRIFT_HOLD = 0.5    -- seconds it must stay that far before the plan is dropped
local PACE_FLOOR = 0.05   -- seconds a metre at the least: the metres of a corner an ant cuts
local FAR_OFF_PATROL = 60 -- metres: an ant off its patrol farther than this is left out of the search
local SNAP = math.rad(20) -- a turn within a second past this is a corner snapped round (clockAnt)
local DOUBT_AHEAD = 8     -- seconds: a foretold sighting further ahead than this does not drop the plan yet
local lastDoubtLog = nil
local HORIZON = 120       -- seconds a search looks ahead
local TURN = 8            -- radians per second
local PURSUE = Pe.stat(def, LEVEL, 'mutant-ant', 'pursueMps') or 4
local REACH = def.encounter.creatureCommon.attackReachM
local WINDUP = Pe.stat(def, LEVEL, 'mutant-ant', 'windupSeconds') or 0.8

local function here() local p = self.position return ENU.toEnu(ENU.VALLEY_ORIGIN, { p.x, p.y, p.z }) end
local function distH(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) end
local function log(fmt, ...) print(('DATUM_ROUTE ' .. fmt):format(...)) end

-- Hard and Survival: the weed cut too, shut at BR01 until the facão cuts
-- it, so an escape from by the pump house has a loop back to the road (the
-- paths alone are a tree, and its ends past P05 lie in C4's patrol on
-- Survival; on Hard an escape from P05 was caught all the same, CI).
local WEED = LEVEL == 'hard' or LEVEL == 'survival'
local G = R.graph(def, nil, { weedCut = WEED })
G.at.BR01 = G.at.cut
local CUT_S = 4.5          -- seconds at the cut spot: the facão drawn, one swing, the hit
local FACAO = 'ds_facao'
local ctx = R.context(def, LEVEL, MARGINS)
ctx.slow = {}
local BARE = R.context(def, LEVEL)   -- no margins: the last resort in the open
BARE.ants, BARE.slow = ctx.ants, ctx.slow
-- Half the margins: after RELAX_AFTER seconds at a hide with no way on, the
-- search tries these too (still unnoticed by the forecast).
local HALF = R.context(def, LEVEL, { sightM = MARGINS.sightM / 2, fovDeg = MARGINS.fovDeg / 2,
  seconds = MARGINS.seconds / 2, noiseM = MARGINS.noiseM / 2 })
HALF.ants, HALF.slow = ctx.ants, ctx.slow
local RELAX_AFTER = 45
-- Hard: an ant whose loop runs over a mark and round the only hide near it
-- (C1 over P03, round the pump house) can leave no unseen way off the mark
-- for many minutes. After BOLD_AFTER seconds at a hide with no way on, the
-- search takes a way that stays unseen up to the end of the dwell and leaves
-- the way off it to the next search. Out in the open with no unseen way to a
-- hide, it takes one seen only from beyond BOLD_SIGHT metres: a pursuer that
-- far behind does not catch a running surveyor, who escapes (no ant is hurt).
local BOLD_AFTER = 90
local BOLDER_AFTER = 180
-- Chased, after BOLDER_AFTER: a way an ant may notice, if wherever it runs
-- from where it noticed it cannot strike before the dwell ends (R.caught,
-- with 2 m spare over its reach); the surveyor then escapes, running faster.
local CHASE = { pursue = PURSUE, reach = REACH + 2, windup = WINDUP }
local WAYPOINT_M = 60
local onward = false -- out at a waypoint: shelter on towards the mark, bold before back
local waypointFor = nil -- the mark a waypoint was tried for: later tries need only RELAX_AFTER
local waypointFrom = nil -- the hide a waypoint left from, and for what: { X, key }
local bouncedFor = nil -- the mark (or 'home') a waypoint led back from to the same hide
local BOLD = R.context(def, LEVEL, { noiseM = MARGINS.noiseM, seconds = MARGINS.seconds, fovDeg = MARGINS.fovDeg })
BOLD.sight, BOLD.ants, BOLD.slow = 20, ctx.ants, ctx.slow
-- Less bold first: Hard and Survival, C1 lingering at its corner by
-- (130, 118) saw the surveyor from 24-27 m on the way down to the pump
-- house, on ways the search had taken as unseen beyond 20 m.
local WARY = R.context(def, LEVEL, { noiseM = MARGINS.noiseM, seconds = MARGINS.seconds, fovDeg = MARGINS.fovDeg })
WARY.sight, WARY.ants, WARY.slow = 28, ctx.ants, ctx.slow
local function bold(from, ph, st, horizon)
  local acts, T = R.search(G, WARY, from, ph, st, { horizon = horizon })
  if acts then return acts, T, WARY end
  acts, T = R.search(G, BOLD, from, ph, st, { horizon = horizon })
  return acts, T, BOLD
end
local noWaySince = nil   -- when the searches at this spot started finding no way
local HIDES = R.hides(G, ctx)
local DIST = R.distances(G, G.at.beside)
local DIST_TO = {}   -- mark ID -> path distances from the mark
local road = def.layout.roadM
local ARRIVAL = { road[2], road[3], road[4], G.nodes[G.at.atBase] }
local MARKS = WEED and { 'P01', 'P02', 'BR01', 'P03', 'P04', 'P05' } or { 'P01', 'P02', 'P03', 'P04', 'P05' }
local MARK_NODE = {}
for _, id in ipairs(MARKS) do MARK_NODE[G.at[id]] = id end

local state = 'start'        -- start, arrive, install, plan, exec, escape, submit, done
local t, stateStart = 0, 0
local marksDone, markIndex = {}, 1
local plan, planT0, act, actIndex, planPhases = nil, 0, nil, 0, nil
local planMps = {}        -- each ant's pace when the plan was searched
local planAnts = {}       -- each ant's loop and timeline when the plan was searched
-- What the plan foretold an ant by: a clock lap as it is (a new one is a new
-- table), a learnt track with its timeline then.
local function snapshot(ant)
  if ant.clock then return ant end
  return { loop = ant.loop, timeline = ant.timeline, mps = ant.mps, track = ant.track, nodes = ant.nodes, omni = ant.omni }
end
local driftSince = nil    -- when the drift last went beyond DRIFT
local refT0 = 0           -- when the ants were at planPhases (the plan's start, or the last time it was kept)
local cur = nil              -- the node the surveyor stands on, or last left
local missionEv, modes, patrolOf, tracks = {}, {}, {}, {}
local counts = { escapes = 0, dodges = 0, incapacitations = 0, lost = 0, waits = 0, searches = 0, failed = 0,
  replans = 0, kept = 0, stuck = 0, hurt = 0, hunches = 0, snared = 0, doubted = 0 }
-- Survival: the traps the hunch has named (centres), walked round from then on.
local traps, trapKnown = {}, {}
local waited, waitFrom = 0, nil
local arrivalVertex = 2
local escapeNode, escapeSince = nil, 0
local lastPos, lastProgress = nil, 0
local dodging, journalOpen = false, nil
local nextTry = 0

local function setState(s, why)
  state, stateStart = s, t
  if why then log('%s %s t=%.1f', s, why, t) end
end

-- The ants in the loaded cells: position, measured velocity, mode and patrol.
local function ants()
  local out = {}
  for _, a in ipairs(nearby.actors) do
    if a.recordId:find(ANT) and not Actor.isDead(a) and modes[a.id] ~= 'leave' then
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
      local yaw = a.rotation:getYaw()
      out[#out + 1] = { object = a, X = X, v = tr.v, mode = modes[a.id], patrol = patrolOf[a.id],
                        face = { math.sin(yaw), math.cos(yaw) } }
    end
  end
  return out
end

local HUNTING = { pursue = true, attack = true, ['attack-dodged'] = true }
local function hunter(list)
  local X, best = here(), nil
  for _, a in ipairs(list) do
    if HUNTING[a.mode] and (not best or distH(a.X, X) < distH(best.X, X)) then best = a end
  end
  return best
end

-- Each ant's phase: metres along its loop from its first node, at the
-- nearest point of the loop, kept near where it was last (a loop's legs pass
-- close to each other at its corners). The probe learns, as it watches, the
-- track each ant really walks at each metre of phase and its pace; the
-- search foretells the ants along those (R.antAt).
local learn = {}
local ANTS = {}    -- the ants as the probe learns them (phase in metres)
local CLOCK = {}   -- each ant's last whole lap, by the clock (clockAnt)
for i, ant in ipairs(ctx.ants) do
  learn[i] = { track = {}, hist = {} }
  ant.track, ant.omni = learn[i].track, true
  ANTS[i] = ant
end
-- An ant of a pack keeps its place by the first one (domain/creature.lua),
-- not a round of its own: LEAD[i] is its first one's index, and its lap is
-- told by that one's clock. By a clock of its own, which starts wherever it
-- happened to pass its reference, C2b was foretold 5 to 20 m from where it
-- was, and two whole plans for P04 were dropped at P03 (Medium, C7.1c).
local LEAD, PACK = {}, {}
for i, ant in ipairs(ANTS) do
  local first = Pe.pack(def, ant.id)
  for k, other in ipairs(ANTS) do
    if first == other.id and k ~= i then
      LEAD[i], PACK[k] = k, PACK[k] or {}
      table.insert(PACK[k], i)
    end
  end
end
-- ctx.ants (shared by BARE, HALF and BOLD) is what the search foretells:
-- each ant's clock lap once it has one and has passed its reference since
-- it was last off its patrol, else its learnt track in metres (phases).

-- Where each lap starts: the middle of the loop's longest leg, away from
-- the corners where an ant lingers and its phase reads metres off.
local REF_S = {}
for i, ant in ipairs(ANTS) do
  local best, s0, acc = -1, 0, 0
  for k = 1, #ant.nodes do
    local a, b = ant.nodes[k], ant.nodes[k % #ant.nodes + 1]
    local l = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
    if l > best then best, s0 = l, acc + l / 2 end
    acc = acc + l
  end
  REF_S[i] = s0
end

-- An ant's last whole lap by the clock: where it stood and looked at each
-- second from its reference (rec: { seconds, x, y, fx, fy }, every 0.2 s), as
-- an ant of the search whose phase is in seconds (loop = the lap, 1 a
-- second). Its field of view widens by the most it turned within a second
-- either side, as the next lap may run a little early or late. Laps repeat
-- to a second or so; the metres of a corner it cuts, where it lingers and
-- its phase on the loop reads metres off, no longer matter. nil for a lap
-- far from the patrol speed or with a gap over 3 s.
local function clockAnt(ant, rec, lap)
  if #rec < 2 or lap < 0.5 * ant.loop / ctx.mps or lap > 2 * ant.loop / ctx.mps then return nil end
  local n = math.ceil(lap)
  local tr, j = {}, 1
  local ang = {}
  for k = 0, n - 1 do
    while rec[j + 1] and rec[j + 1][1] <= k do j = j + 1 end
    local a, b = rec[j], rec[j + 1] or rec[j]
    if math.min(math.abs(a[1] - k), math.abs(b[1] - k)) > 3 then return nil end
    local u = b[1] > a[1] and math.max(0, math.min(1, (k - a[1]) / (b[1] - a[1]))) or 0
    local fx, fy = a[4] + (b[4] - a[4]) * u, a[5] + (b[5] - a[5]) * u
    local fl = math.max(math.sqrt(fx * fx + fy * fy), 1e-6)
    tr[k] = { a[2] + (b[2] - a[2]) * u, a[3] + (b[3] - a[3]) * u, fx / fl, fy / fl }
    ang[k] = (math.atan2 or math.atan)(fy, fx)
  end
  for k = 0, n - 1 do
    local turn, far = 0, nil
    for _, m in ipairs({ (k - 1) % n, (k + 1) % n }) do
      local d = math.abs((ang[m] - ang[k] + math.pi) % (2 * math.pi) - math.pi)
      if d > turn then turn, far = d, m end
    end
    -- A turn of over 20 degrees within a second is a corner it snaps round:
    -- it looks along one leg or the other, never all the way round. A
    -- smaller one widens its field of view by that much.
    tr[k][5] = math.cos(math.min(math.pi, ctx.half + math.min(turn, SNAP)))
    if turn > SNAP then tr[k][6], tr[k][7] = tr[far][3], tr[far][4] end
  end
  return { id = ant.id, loop = lap, nodes = ant.nodes, track = tr, mps = 1, clock = true }
end

-- How far a lap by the clock lies from the one before it, on average and at
-- the most, in metres: what a plan made with it can count on.
local function lapsApart(old, new)
  local sum, most, n = 0, 0, 0
  for k, e in pairs(new.track) do
    local o = old.track[k]
    if o then
      local d = distH(o, e)
      sum, most, n = sum + d, math.max(most, d), n + 1
    end
  end
  return n > 0 and sum / n or 0, most
end

local function setClock(i, c)
  local mean, most = 0, 0
  if CLOCK[i] then mean, most = lapsApart(CLOCK[i], c) end
  CLOCK[i] = c
  print(('DATUM_ROUTE clock %s%s lap=%.1f s apart=%.1f/%.1f m t=%.1f'):format(c.id, c.lead and ' by ' .. ANTS[c.lead].id or '', c.loop,
    mean, most, t))
end

local function circ(d, loop) return (d + loop / 2) % loop - loop / 2 end

local function project(ant, X, near)
  local nodes, s0, best, bestScore, bestD = ant.nodes, 0, nil, nil, nil
  for k = 1, #nodes do
    local n0, n1 = nodes[k], nodes[k % #nodes + 1]
    local dx, dy = n1[1] - n0[1], n1[2] - n0[2]
    local len = math.sqrt(dx * dx + dy * dy)
    local u = math.max(0, math.min(1, ((X[1] - n0[1]) * dx + (X[2] - n0[2]) * dy) / (len * len)))
    local d = distH(X, { n0[1] + u * dx, n0[2] + u * dy })
    local s = s0 + u * len
    local score = d + (near and 0.2 * math.abs(circ(s - near, ant.loop)) or 0)
    if not bestScore or score < bestScore then best, bestScore, bestD = s, score, d end
    s0 = s0 + len
  end
  return best, bestD
end

-- An ant's phase on its learnt track: the point of the track nearest where
-- it was last seen, within 8 m of phase of its loop projection. The search
-- foretells the ant along the learnt track (R.antAt), so it starts from a
-- phase on that track; near a corner, which the ant cuts, the projection
-- onto the loop's lines can be metres away from it.
--
-- Near a corner the ant cuts, its way out passes a few metres from its way
-- in, and the nearest track point can be on the wrong leg: the phase read
-- 70, 68, 66 while C1 walked on from the corner at (130, 118), and every
-- plan through there was dropped, lap after lap (CI, M4b.3). So a point
-- costs its distance plus TRACK_PULL per metre of phase from the guess, and
-- the probe keeps each ant's phase continuously (learn[i].tp), guessing from
-- the last one at the learnt pace.
local TRACK_WINDOW = 8
local TRACK_PULL = 0.5
-- A lap seen whole: arr[k] is the second of the lap the ant first reached
-- metre k. Each metre's pace is the time to the next; metres never reached
-- (none recorded) share the time of the next one reached. From the first
-- whole lap on, the pace is learnt only from laps (EMA 0.5).
local function learnLap(ant, arr, lap)
  local n = math.ceil(ant.loop)
  local have = 0
  for k = 0, n - 1 do if arr[k] then have = have + 1 end end
  if have < 0.8 * n or lap < 0.5 * ant.loop / ctx.mps or lap > 2 * ant.loop / ctx.mps then return end
  local at = {}
  local nextT = lap
  for k = n - 1, 0, -1 do
    if arr[k] then nextT = arr[k] end
    at[k] = nextT
  end
  ant.pace = ant.pace or {}
  for k = 0, n - 1 do
    local len = math.min(1, ant.loop - k)
    local secs = math.max(0, ((k + 1 < n) and at[k + 1] or lap) - at[k])
    local pace = secs / len
    ant.pace[k] = ant.lapPace and ant.pace[k] and ant.pace[k] * 0.5 + pace * 0.5 or pace
  end
  ant.lapPace = true
  ant.lapSecs = ant.lapSecs and ant.lapSecs * 0.5 + lap * 0.5 or lap
  -- The slowest stretch of 20 m: where the ant lingers (a corner).
  local best, bestK = -1, 0
  for k = 0, n - 1 do
    local sum = 0
    for j = 0, 19 do sum = sum + (ant.pace[(k + j) % n] or 0) end
    if sum > best then best, bestK = sum, k end
  end
  print(('DATUM_ROUTE lap %s %.1f s slowest %d-%d %.1f s t=%.1f'):format(ant.id, lap, bestK, (bestK + 19) % n, best, t))
end

local function trackPhase(ant, X, guess)
  local best, bestScore = guess % ant.loop, nil
  for k = -TRACK_WINDOW, TRACK_WINDOW - 1 do
    local s0 = math.floor(guess) + k
    local P0, P1 = R.antAt(ant, s0), R.antAt(ant, s0 + 1)
    local dx, dy = P1[1] - P0[1], P1[2] - P0[2]
    local l2 = dx * dx + dy * dy
    local u = l2 > 1e-9 and math.max(0, math.min(1, ((X[1] - P0[1]) * dx + (X[2] - P0[2]) * dy) / l2)) or 0
    local d = distH(X, { P0[1] + u * dx, P0[2] + u * dy })
    local score = d + TRACK_PULL * math.abs(s0 + u - guess)
    if not bestScore or score < bestScore then best, bestScore = (s0 + u) % ant.loop, score end
  end
  return best
end

-- Watch the ants on their patrols: phase, pace and track.
local function watch(list)
  local byId = {}
  for _, a in ipairs(list) do if a.patrol then byId[a.patrol] = a end end
  for i, ant in ipairs(ANTS) do
    local a, L = byId[ant.id], learn[i]
    -- Present in the loaded cells at all: an ant out of them is held still
    -- by the engine, and the search leaves it out (R.noticed).
    L.present = a ~= nil
    L.anyX = a and a.X or nil
    if a and a.mode == 'patrol' then
      L.X, L.seenT = a.X, t
      if L.clockT and (not L.rec[#L.rec] or t - L.clockT - L.rec[#L.rec][1] >= 0.2) then
        L.rec[#L.rec + 1] = { t - L.clockT, a.X[1], a.X[2], a.face[1], a.face[2] }
      end
      local lead = LEAD[i] and learn[LEAD[i]]
      if lead and lead.clockT then
        if L.packT ~= lead.clockT then L.packT, L.packRec = lead.clockT, {} end
        local last = L.packRec[#L.packRec]
        if not last or t - L.packT - last[1] >= 0.2 then
          L.packRec[#L.packRec + 1] = { t - L.packT, a.X[1], a.X[2], a.face[1], a.face[2] }
        end
      end
      local near = L.s and L.t and (L.s + (ant.mps or ctx.mps) * (t - L.t)) or nil
      local s, d = project(ant, a.X, near)
      if d <= 6 then
        if L.s then L.total = L.total + circ(s - L.s, ant.loop) else L.total = 0 end
        L.s, L.t, L.d = s, t, d
        -- The pace at each metre, over spans of 2 to 20 m of progress on the
        -- learnt track (a shorter span is jitter, a longer one a misread), up
        -- to 5 s a metre at 2 m/s: C1 lingers about 5 s before the corner at
        -- (130, 118), turning, and a pace capped at 1.25 s a metre foretold
        -- it 5 m past the corner on every lap.
        -- The phase on the learnt track, kept from the last one.
        local guess = L.tp and R.phaseAfter(ant, L.tp, t - L.tpT, ctx.mps) or s
        local sp = trackPhase(ant, a.X, guess)
        -- A whole lap seen on patrol: its seconds fit the timeline
        -- (R.timeline), the metres of a corner it cuts included.
        -- The lap: when the ant first reached each metre of it. A lap
        -- seen whole on patrol becomes its pace (learnLap), the metres of a
        -- corner it cuts (reached at once) included. A phase that jumps back
        -- or ahead over 25 m is a misreading at a corner and waits.
        -- Past its reference on the longest leg: a lap by the clock ends.
        local rel = (sp - REF_S[i]) % ant.loop
        if L.rel and rel < 10 and L.rel > ant.loop - 10 then
          if L.clockT then
            local c = clockAnt(ant, L.rec, t - L.clockT)
            if c and not (CLOCK[i] and CLOCK[i].lead) then setClock(i, c) end
            for _, k in ipairs(c and PACK[i] or {}) do
              local F = learn[k]
              local f = F.packT == L.clockT and clockAnt(ANTS[k], F.packRec, t - L.clockT)
              if f then
                f.lead = i
                setClock(k, f)
              end
            end
          end
          L.clockT, L.rec = t - rel / (ant.mps or ctx.mps), {}
        end
        L.rel = rel
        local top = L.lapMax
        if top and sp < top - ant.loop / 2 and top > ant.loop - 25 then
          if L.lapT and L.arr then learnLap(ant, L.arr, t - L.lapT) end
          L.lapT, L.arr, L.lapMax = t, {}, sp
          for k = 0, math.floor(sp) do L.arr[k] = 0 end
        elseif top and sp > top and sp - top < 25 then
          if L.arr then
            for k = math.floor(top) + 1, math.floor(sp) do L.arr[k] = t - L.lapT end
          end
          L.lapMax = sp
        elseif not top then
          L.lapMax = sp
        end
        L.tp, L.tpT = sp, t
        local span = L.span
        if span then
          local ds = circ(sp - span.s, ant.loop)
          if ds < 0 or ds >= 20 then
            L.span = { s = sp, t = t }
          elseif ds >= 2 and not ant.lapPace then
            -- At a corner the ant cuts it lingers, turns and goes on along
            -- the next leg: its phase catches up over the metres of the corner
            -- it never walks, in spans of a few metres or a jump of up to
            -- 20 m, which take next to no time. A floor at 1.3 times the
            -- patrol speed (or a dropped jump) foretold C1 9 m behind after
            -- its (130, 118) corner on Hard, lap after lap.
            local pace = math.max(PACE_FLOOR, math.min(1 / (0.1 * ctx.mps), (t - span.t) / ds))
            ant.pace = ant.pace or {}
            for k = math.floor(span.s), math.floor(span.s + ds) do
              local bin = k % math.ceil(ant.loop)
              ant.pace[bin] = ant.pace[bin] and ant.pace[bin] * 0.7 + pace * 0.3 or pace
            end
            L.span = { s = sp, t = t }
          end
        else
          L.span = { s = sp, t = t }
        end
        table.insert(L.hist, { t = t, total = L.total })
        while #L.hist > 2 and t - L.hist[2].t > 10 do table.remove(L.hist, 1) end
        local h0 = L.hist[1]
        -- The pace over the last 4-10 s, kept near the patrol speed: a phase
        -- jump at a corner must not make the ant crawl or race.
        if t - h0.t >= 4 then
          ant.mps = math.max(0.75 * ctx.mps, math.min(1.1 * ctx.mps, (L.total - h0.total) / (t - h0.t)))
        end
        local bin = math.floor(s) % math.ceil(ant.loop)
        local old = L.track[bin]
        -- The facing there, and how far it wanders from it (decaying
        -- slowly): the search widens the field of view by that much.
        local f = a.face
        local e = old and { old[1] * 0.7 + a.X[1] * 0.3, old[2] * 0.7 + a.X[2] * 0.3,
                            old[3] * 0.7 + f[1] * 0.3, old[4] * 0.7 + f[2] * 0.3 }
          or { a.X[1], a.X[2], f[1], f[2] }
        local fl = math.max(math.sqrt(e[3] * e[3] + e[4] * e[4]), 1e-6)
        local off = math.acos(math.max(-1, math.min(1, (f[1] * e[3] + f[2] * e[4]) / fl)))
        e[6] = math.max((old and old[6] or 0) * 0.995, off)
        e[7] = old and old[7] and old[7] * 0.95 + off * 0.05 or off
        e[5] = math.cos(math.min(math.pi, ctx.half + SPREAD * e[7]))
        L.track[bin] = e
      else
        -- Off its loop for a moment (C1 strays over 6 m at its corner):
        -- the lap goes on.
        L.s, L.hist, L.span, L.tp = nil, {}, nil, nil
      end
    else
      L.s, L.hist, L.span, L.tp, L.lapT, L.lapMax, L.arr = nil, {}, nil, nil, nil, nil, nil
      L.clockT, L.rec, L.rel = nil, nil, nil
    end
  end
end

-- The phases for a search: nil when an ant of the level is not on its
-- patrol, or not seen, so the ants cannot be foretold.
-- A clock ant's phase: the seconds since its lap began, unless it was last
-- seen metres from where its last lap puts it then. Then the point of that
-- lap within 8 s nearest where it was seen, nearer the clock on a tie: a lap
-- runs a few seconds slower or faster than the last, and the clock alone
-- read C2 5.8 m behind it for a quarter of a lap (Survival: it rounded its
-- corner by the pump house late, looking at P04).
local function clockPhase(c, L)
  local p = (t - L.clockT) % c.loop
  if not L.X or not L.seenT then return p end
  local ago = t - L.seenT
  local ps = p - ago
  local predD = distH((R.antAt(c, ps)), L.X)
  if predD <= 1.5 then return p end
  local bestQ, bestD, bestScore = ps, predD, predD
  for k = -32, 32 do
    local q = ps + k * 0.25
    local d = distH((R.antAt(c, q)), L.X)
    local score = d + 0.1 * math.abs(k * 0.25)
    if score < bestScore then bestQ, bestD, bestScore = q, d, score end
  end
  if bestD < predD - 1.0 then return (bestQ + ago) % c.loop end
  return p
end

local function phases()
  local out = {}
  for i, ant in ipairs(ctx.ants) do
    local L = learn[i]
    if not L.present and not L.s then
      out[i] = false
    elseif (not L.s or t - L.t > 0.6) and L.anyX and distH(L.anyX, here()) > FAR_OFF_PATROL then
      -- Off its patrol far away (a spawned ant walking to its loop): left
      -- out like an absent one until it is on its loop.
      out[i] = false
    elseif not L.s or t - L.t > 0.6 then
      return nil, ant.id
    elseif CLOCK[i] and CLOCK[i].lead and CLOCK[CLOCK[i].lead] and learn[CLOCK[i].lead].clockT and out[CLOCK[i].lead] then
      -- Where its first one is on their lap, so it is on its own.
      local k = CLOCK[i].lead
      ctx.ants[i] = CLOCK[i]
      out[i] = clockPhase(CLOCK[k], learn[k]) / CLOCK[k].loop * CLOCK[i].loop
    elseif CLOCK[i] and not CLOCK[i].lead and L.clockT then
      ctx.ants[i] = CLOCK[i]
      out[i] = clockPhase(CLOCK[i], L)
    else
      local m = ANTS[i]
      ctx.ants[i] = m
      m.timeline = R.timeline(m, m.mps or ctx.mps)
      out[i] = R.phaseAfter(m, L.tp, t - L.tpT, ctx.mps)
    end
  end
  return out
end

-- How far the farthest ant is from where the plan put it, in metres along
-- its learnt track: its phase there (the track point nearest its last
-- position, around the plan's phase) against the plan's phase for that
-- moment, at the pace the plan used. A phase on the loop's lines jumps at the
-- corners the ant cuts, and a position strays a few metres from lap to lap.
-- Huge when an ant has not been seen on its patrol for a second.
local function drift()
  if not planPhases then return 0 end
  local worst, why = 0, ''
  for i, ant in ipairs(ctx.ants) do
    local L = learn[i]
    local d = 0
    local want, s
    if planPhases[i] == false then
      -- Absent when planned: search again once it is in the loaded cells.
      if L.present and L.s and t - L.t <= 0.6 then return math.huge, ant.id .. ' appeared' end
    else
      if not L.X or t - L.seenT > 1.0 then return math.huge, ant.id .. ' unseen' end
      local pa = planAnts[i]
      want = R.phaseAfter(pa, planPhases[i], L.seenT - refT0, ctx.mps)
      -- Metres from where the plan put it, along its loop or on the ground,
      -- whichever is less: at a corner the phase can read metres off while
      -- the ant stands where it was foretold (or strays off its loop). A
      -- clock lap is on the ground only.
      local dGround = distH(L.X, (R.antAt(pa, want)))
      if pa.clock then
        s, d = -1, dGround
      elseif L.tp then
        s = R.phaseAfter(ant, L.tp, L.seenT - L.tpT, ctx.mps) % ant.loop
        d = math.min(math.abs(circ(s - want, ant.loop)), dGround)
      else
        s, d = -1, dGround
      end
    end
    if d > worst then
      worst = d
      why = ('%s%s want=%.1f is=%.1f at=%.1f,%.1f mps=%.2f/%s'):format(ant.id, planAnts[i].clock and '(clock)' or '',
        want % planAnts[i].loop, s, L.X[1], L.X[2],
        planMps[i] or ctx.mps, ant.mps and ('%.2f'):format(ant.mps) or '-')
    end
  end
  return worst, why
end

local function stop() self.controls.movement, self.controls.sideMovement, self.controls.run = 0, 0, false end

-- Turn toward goal and run or walk.
local function head(goal, dt, walk)
  local want = V.yawTowards(here(), goal)
  local d = want - self.rotation:getYaw()
  d = (d + math.pi) % (2 * math.pi) - math.pi
  local step = TURN * dt
  self.controls.yawChange = math.max(-step, math.min(step, d))
  self.controls.movement = math.abs(d) < 1.0 and 1 or 0
  self.controls.run = not walk
end

-- Toward goal; true on arrival. A sidestep after 2 s without progress.
local lastTrapLog = nil
local function moveTo(goal, dt, tol, walk)
  local X = here()
  if distH(X, goal) < tol then return true end
  -- Round a trap the hunch has named, then on to the goal.
  local aim = #traps > 0 and R.sidestep(X, goal, traps) or goal
  head(aim, dt, walk)
  -- Near a known trap: where the surveyor is and heads, for the log.
  for _, c in ipairs(traps) do
    if distH(X, c) < 4 and t - (lastTrapLog or -1) >= 0.2 then
      lastTrapLog = t
      log('by trap at=%.2f,%.2f d=%.2f aim=%.2f,%.2f goal=%.2f,%.2f t=%.2f', X[1], X[2], distH(X, c), aim[1], aim[2],
        goal[1], goal[2], t)
    end
  end
  if not lastPos or distH(X, lastPos) > 0.4 then lastPos, lastProgress = X, t end
  -- A node moved beside a trap that cannot be reached (Survival: T07's, in
  -- the north-east, against something solid; the surveyor stood there until
  -- the ant came): to the trap's other side, once.
  if t - lastProgress > 1.5 and not goal.flipped then
    for _, c in ipairs(traps) do
      if distH(goal, c) < R.TRAP_CLEAR_M + 0.6 then
        goal[1], goal[2], goal.flipped = 2 * c[1] - goal[1], 2 * c[2] - goal[2], true
        log('flip node by trap to=%.2f,%.2f t=%.1f', goal[1], goal[2], t)
        lastProgress = t
        break
      end
    end
  end
  if t - lastProgress > 3 then
    counts.stuck = counts.stuck + 1
    log('stuck at=%.1f,%.1f goal=%.1f,%.1f t=%.1f', X[1], X[2], goal[1], goal[2], t)
    lastProgress = t
  end
  self.controls.sideMovement = (t - lastProgress > 2) and ((counts.stuck % 2 == 0) and 1 or -1) or 0
  return false
end

local function nearestNode(X)
  local best, bd
  for i, n in ipairs(G.nodes) do
    local d = distH(X, n)
    if not bd or d < bd then best, bd = i, d end
  end
  return best
end

local function press() input.activateTrigger('Activate') end

-- M5.1: the delivery. The route's own verdict is kept (over the reload too)
-- while the checks after the report run, in real time, as the debrief
-- pauses the game: the debrief opens by itself with the run's figures, Tab
-- closes it, E at B01 again sends no second submission, and a quick save and
-- quick load reopen the same report.
local verdict = nil      -- { ok, line }: the route's result, before the delivery checks
local delivery = nil     -- { step, at, first, ... }: the check in hand
local commandResults = 0 -- DatumCommandResult events since the delivery began

local function finish()
  setState('delivery')
  stop()
  local rounds = Actor.inventory(self):countOf('ds_pistol_round')
  local ok = missionEv.REPORT_READY ~= nil and counts.hurt == 0 and counts.incapacitations == 0
    and counts.snared == 0
    and rounds == def.encounter.pistol.rounds
  verdict = { ok = ok, line = ('level=%s seconds=%.0f escapes=%d dodges=%d incapacitations=%d lost=%d waits=%d waited=%.0f searches=%d failed=%d replans=%d kept=%d doubted=%d stuck=%d hurt=%d hunches=%d snared=%d rounds=%d/%d'):format(
    LEVEL, t, counts.escapes, counts.dodges, counts.incapacitations, counts.lost, counts.waits, waited,
    counts.searches, counts.failed, counts.replans, counts.kept, counts.doubted, counts.stuck, counts.hurt, counts.hunches, counts.snared, rounds,
    def.encounter.pistol.rounds) }
  delivery = { step = 'open', at = core.getRealTime(), ok = true }
end

local function done()
  setState('done')
  local ok = verdict.ok and delivery.ok
  log('done ok=%s %s delivery=%s', tostring(ok), verdict.line, tostring(delivery.ok))
  print('DATUM_VIEWS done')
end

-- The debrief's figures, as the plan window shows them now: the fence line,
-- the planning comparison and the number of lines, or nil while it is shut.
local function debriefFigures()
  local v = interfaces.DatumPlan and interfaces.DatumPlan.view()
  if not v or v.showing ~= 'debrief' or not v.debrief then return nil end
  local f = { lines = #v.debrief, fence = 0, alt = '-', altGood = 0, altLongest = 0, accepted = 0, gender = '-',
    points = {} }
  for _, l in ipairs(v.debrief) do
    if l.key == 'report.fenceLine' then f.fence = l.args.length end
    if l.key == 'report.planning' then f.alt, f.altGood, f.altLongest = l.args.alt, l.args.altGood, l.args.altLongest end
    if l.key == 'report.completion' then f.accepted = l.args.accepted end
    if l.key == 'story.closing' then f.gender = l.args.gender end
    -- Each accepted point's precision, baseline and class: the survey
    -- results a run on other models must repeat (asset swap check).
    if l.key:find('^report%.point%.') then
      f.points[#f.points + 1] = ('%s:%.1f/%.1f/%.2f/%s'):format(l.args.point, l.args.h, l.args.v, l.args.d,
        tostring(l.sub and l.sub.class))
    end
  end
  f.sig = ('%.1f|%s|%d|%.1f|%d|%d|%s'):format(f.fence, f.alt, f.altGood, f.altLongest, f.accepted, f.lines, f.gender)
  -- M6.4: every line rendered in the language of the moment: text, not its
  -- key, and no placeholder left unfilled.
  f.unrendered = 0
  for _, l in ipairs(v.debrief) do
    if type(l.text) ~= 'string' or l.text == '' or l.text == l.key or l.text:find('{', 1, true) then
      f.unrendered = f.unrendered + 1
    end
  end
  f.title = v.debriefTitle or '-'
  return f
end

local function deliveryCheck(name, ok, fmt, ...)
  if not ok then delivery.ok = false end
  log('delivery %s ok=%s ' .. fmt, name, tostring(ok), ...)
end

-- The journal's entries, by ID, as one string.
local function journalIds()
  return table.concat(interfaces.DatumJournal.view().entries, ',')
end

local function deliveryNext(step)
  delivery.step, delivery.at = step, core.getRealTime()
end

local function deliveryStep()
  local d = delivery
  if not d or state ~= 'delivery' then return end
  local wait = core.getRealTime() - d.at
  local mode = interfaces.UI.getMode()
  if d.step == 'open' or d.step == 'reopen' then
    local f = debriefFigures()
    if f and not d.shot then
      d.shot, d.at = true, core.getRealTime()
      print('DATUM_SHOT ' .. (d.step == 'open' and 'debrief' or 'debrief-reload'))
    elseif f and wait > 1.5 then
      if d.step == 'open' then
        -- The fence line P02-P03-P05 and the lost mark A01's five GOOD
        -- points at 96.2 m (domain/fixtures/relay_01.lua planningCases).
        local ok = math.abs(f.fence - 110) < 2 and f.alt == 'A01' and f.altGood == 5
          and math.abs(f.altLongest - 96.2) < 0.1 and f.accepted == #def.points and f.gender == CHOSEN
        deliveryCheck('open', ok and f.unrendered == 0,
          'fence=%.1f alt=%s altGood=%d altLongest=%.1f accepted=%d lines=%d gender=%s unrendered=%d',
          f.fence, f.alt, f.altGood, f.altLongest, f.accepted, f.lines, f.gender, f.unrendered)
        log('delivery title %s', f.title)
        log('delivery points %s', table.concat(f.points, ','))
        d.first, d.journal = f.sig, journalIds()
        print('DATUM_KEY Tab')
        deliveryNext('close')
      else
        -- The choice came back with the load and is not offered again.
        local pv = interfaces.DatumProtagonist.view()
        -- M6.4: in whichever language the load runs, every line rendered
        -- and the same journal entries.
        local journal = journalIds()
        local same = f.sig == d.first and pv.gender == CHOSEN and not pv.open and f.unrendered == 0
          and journal == d.journal and pv.body == BODY
        deliveryCheck('reload', same, 'same=%s sig=%s offered=%s unrendered=%d journal=%s body=%s',
          tostring(f.sig == d.first), f.sig, tostring(pv.open), f.unrendered, tostring(journal == d.journal),
          tostring(pv.body))
        log('delivery title %s', f.title)
        interfaces.UI.removeMode('Interface')
        return done()
      end
    elseif not f and wait > 15 then
      deliveryCheck(d.step, false, 'showing=%s mode=%s', tostring(interfaces.DatumPlan.view().showing), tostring(mode))
      if d.step == 'reopen' then return done() end
      deliveryNext('again')
    end
  elseif d.step == 'close' then
    if mode == nil then
      deliveryCheck('close', true, 'key=Tab waited=%.1f', wait)
      deliveryNext('again')
    elseif wait > 10 then
      deliveryCheck('close', false, 'mode=%s', tostring(mode))
      interfaces.UI.removeMode('Interface')
      deliveryNext('again')
    end
  elseif d.step == 'again' then
    -- E at B01 after the report: the native activation, no submission.
    if not d.pressed then
      d.pressed, d.results, d.reports = true, commandResults, missionEv.reportCount or 0
      press()
    elseif wait > 3 then
      local m = interfaces.DatumMission
      local quiet = commandResults == d.results and (missionEv.reportCount or 0) == d.reports and mode == nil
      deliveryCheck('again', quiet, 'results=%d reports=%d mode=%s', commandResults - d.results,
        (missionEv.reportCount or 0) - d.reports, tostring(mode))
      print('DATUM_KEY F5')
      deliveryNext('save')
    end
  elseif d.step == 'save' and wait > 3 then
    -- The probe's onSave names the step to resume at after the load.
    deliveryCheck('save', d.saved == true, 'saved=%s', tostring(d.saved))
    print('DATUM_KEY F9')
    deliveryNext('load')
  elseif d.step == 'load' and wait > 20 then
    deliveryCheck('load', false, 'reloaded=false')
    return done()
  end
end

-- The stages of the part in hand: the next mark not yet observed, then a
-- hide; with all five done, the next hop home.
local function stages()
  local id = MARKS[markIndex]
  if id then
    local st = R.markStages(G, HIDES, DIST, id)
    if id == 'BR01' then st[1].dwell, st[1].mode = CUT_S, 'cut' end
    if marksDone[id] then return { st[2] }, id .. '-exit' end
    return st, id
  end
  return R.homeStages(G, HIDES, DIST, cur), 'home'
end

local function beginWait()
  if not waitFrom then waitFrom = t counts.waits = counts.waits + 1 end
end
local function endWait()
  if waitFrom then waited = waited + (t - waitFrom) waitFrom = nil end
end

-- Chased: run along the paths to where the surveyor keeps the widest lead
-- over the ant (R.escape), the refuge when it can; the way is searched again
-- at each node, from where the ant is then.
local escapePath = nil
local function nextEscapeNode(threat, from, X)
  -- Every ant, not only the nearest hunter: two closing from either side
  -- (Hard, C1 and C2 by the pump house) left the way to the refuge through
  -- one, and a way into another's patrol (C4's, the north-east corner) turns
  -- it into a hunter too.
  local others = {}
  for _, a in ipairs(ants()) do
    if distH(a.X, threat.X) > 0.5 then others[#others + 1] = a.X end
  end
  -- Off any path past a trap the hunch has shown (Survival: an escape from
  -- P05 ran onto T07 and the snare held the surveyor for the ant); through
  -- it only if there is no other way. The clearance is the graph's own
  -- (R.avoidTrap): a wider one shut the sheltered path past T03, and the
  -- escape from by the pump house ran east past C2 into the north-east.
  local opts = { antMps = PURSUE, refuge = G.at.beside, slow = ctx.slow, others = others,
                 avoid = traps, avoidM = R.TRAP_CLEAR_M - 0.05 }
  -- On for the end it already runs for, unless another is 2 s of lead
  -- better: re-weighed every step, the way flipped between the pump house,
  -- the sheltered path and the north-east, back past the ant each time
  -- (Survival, chased off P05).
  opts.keep = state == 'escape' and escapePath and escapePath[#escapePath] or nil
  local path, lead = R.escape(G, from, X, threat.X, opts)
  if not path and #traps > 0 then
    opts.avoid = nil
    path, lead = R.escape(G, from, X, threat.X, opts)
  end
  if not path then path = { from } end
  escapePath, escapeNode = path, path[1]
  local last = G.nodes[path[#path]]
  log('escape to=%.0f,%.0f via=%.0f,%.0f lead=%.1f ant=%.0f,%.0f mode=%s t=%.1f', last[1], last[2],
    G.nodes[escapeNode][1], G.nodes[escapeNode][2], lead or 0, threat.X[1], threat.X[2], tostring(threat.mode), t)
end

-- The facão away, the controls back to the engine's (an escape mid-cut).
-- A stance set while the swing still plays does not hold (Survival: the
-- mission refused P03 three times as HANDS_BUSY), so the observe and the
-- cut's end check it again (stanceClear).
local cutting = nil
local brushCut = false  -- BR01 cleared (an escape may cut the cut step short after the hit)
local function sheathe()
  if not cutting then return end
  self.controls.use = 0
  interfaces.Controls.overrideCombatControls(false)
  Actor.setStance(self, Actor.STANCE.Nothing)
  Actor.setEquipment(self, {})
  cutting = nil
end
-- Hands free (no weapon drawn, as the mission's observe needs): true, or
-- false after setting it again.
local function stanceClear()
  if Actor.getStance(self) == Actor.STANCE.Nothing then return true end
  Actor.setStance(self, Actor.STANCE.Nothing)
  Actor.setEquipment(self, {})
  return false
end

local function beginEscape(why, threat)
  sheathe()
  counts.escapes = counts.escapes + 1
  noWaySince = nil
  local foretold = planPhases
  local X = here()
  escapeSince = t
  lastPos, lastProgress = nil, t
  plan, act, planPhases, escapePath = nil, nil, nil, nil
  endWait()
  log('escape why=%s at=%.0f,%.0f ant=%.0f,%.0f (%.0fm) mode=%s t=%.1f', why, X[1], X[2], threat.X[1], threat.X[2],
    distH(threat.X, X), tostring(threat.mode), t)
  -- What the plan foretold of each ant now, against where it is and looks.
  if foretold then
    for i, ant in ipairs(ctx.ants) do
      local P, dir = nil, nil
      if foretold[i] ~= false then
        P, dir = R.antAt(planAnts[i] or ant, R.phaseAfter(planAnts[i] or ant, foretold[i], t - refT0, ctx.mps))
      end
      for _, a in ipairs(ants()) do
        if P and a.patrol == ant.id then
          log('foretold %s at=%.1f,%.1f look=%s; is at=%.1f,%.1f look=%.2f,%.2f t=%.1f', ant.id, P[1], P[2],
            dir and ('%.2f,%.2f'):format(dir[1], dir[2]) or 'all', a.X[1], a.X[2], a.face[1], a.face[2], t)
        end
      end
    end
  end
  setState('escape')
  nextEscapeNode(threat, nearestNode(X), X)
end

local HIDES_EVERY = 20  -- seconds between re-workings of the hides from the ants as learnt
local hidesT = 0
local function search()
  local ph, missing = phases()
  if not ph then return nil, 'ant ' .. tostring(missing) .. ' off its patrol' end
  if t - hidesT >= HIDES_EVERY then
    -- The hides from the tracks the ants are seen to walk, not the straight
    -- legs between their nodes (Hard: just south of the pump house was a
    -- hide by the legs, and C2 saw the surveyor there from its corner).
    hidesT = t
    HIDES = R.hides(G, ctx)
  end
  local st, what = stages()
  counts.searches = counts.searches + 1
  local clock = core.getRealTime()
  local id = MARKS[markIndex]
  -- The part itself; else, toward a mark, a hop to a hide nearer it (an
  -- escape may have left the surveyor far from it), to wait there.
  local function attempt(c, tag)
    local a, T2 = R.search(G, c, cur, ph, st, { horizon = HORIZON })
    if a then return a, T2, what .. tag, c end
    if id and not marksDone[id] then
      DIST_TO[id] = DIST_TO[id] or R.distances(G, G.at[id])
      local hop = R.approachStages(G, HIDES, DIST_TO[id], cur)
      if hop then
        a, T2 = R.search(G, c, cur, ph, hop, { horizon = HORIZON })
        if a then return a, T2, what .. '-approach' .. tag, c end
      end
    end
  end
  if HIDES[cur] then onward = false end
  -- Back at the hide a waypoint left from: the waypoint only bounced
  -- (Survival: from the road to a spot on C3's loop and back, for 40
  -- minutes). Then a wary way to the mark comes before another.
  if HIDES[cur] and waypointFrom then
    if distH(G.nodes[cur], waypointFrom.X) < 5 then bouncedFor = waypointFrom.key end
    waypointFrom = nil
  end
  -- The margins a plan was found with: the drift check holds it to the same.
  local acts, T, named, used = attempt(ctx, '')
  if not acts and HIDES[cur] and noWaySince and t - noWaySince >= RELAX_AFTER then
    acts, T, named, used = attempt(HALF, '-half')
  end
  used = used or ctx
  if not acts and id and not marksDone[id] and HIDES[cur] and noWaySince and t - noWaySince >= BOLD_AFTER then
    local a, T2 = R.search(G, ctx, cur, ph, { st[1], { goal = { [G.at[id]] = true } } }, { horizon = HORIZON })
    if a then acts, T, named = a, T2, what .. '-bold' end
  end
  local chased = false
  if not acts and id and not marksDone[id] and HIDES[cur] and noWaySince and t - noWaySince >= BOLDER_AFTER then
    -- Bolder still: a way an ant may notice on the way in and at the mark,
    -- if it cannot reach the surveyor before the dwell ends (CHASE).
    local a, T2 = R.search(G, ctx, cur, ph, { st[1], { goal = { [G.at[id]] = true } } },
      { horizon = HORIZON, chase = CHASE })
    if a then acts, T, named, chased = a, T2, what .. '-chased', true end
  end
  -- Home with every mark done (Hard: in the pump house after P05 for half
  -- an hour): a way home no noticing ant can catch.
  if not acts and not id and HIDES[cur] and noWaySince and t - noWaySince >= BOLD_AFTER then
    local a, T2 = R.search(G, ctx, cur, ph, { { goal = { [G.at.beside] = true } } }, { horizon = HORIZON, chase = CHASE })
    if a then acts, T, named, chased = a, T2, what .. '-chased', true end
  end
  -- Towards the mark, or home: the distances to it.
  local key = id or 'home'
  if id and not marksDone[id] then DIST_TO[id] = DIST_TO[id] or R.distances(G, G.at[id]) end
  local toward = (not id and DIST) or (not marksDone[id] and DIST_TO[id]) or nil
  -- Wary: the mark and the way off it unseen at 28 m and then 20 m sight
  -- (Survival, P04 from the road: no way at the full margins or chased at
  -- any phase, one at 20 m at every phase tried in the replay).
  local function wary()
    if acts or not id or marksDone[id] or not HIDES[cur] or not noWaySince or t - noWaySince < BOLDER_AFTER then
      return
    end
    local a, T2, c = bold(cur, ph, st, HORIZON)
    if a then acts, T, named, used, bouncedFor = a, T2, what .. '-wary', c, nil end
  end
  if bouncedFor == key then wary() end
  if not acts and toward and HIDES[cur] and noWaySince and bouncedFor ~= key
      and t - noWaySince >= (waypointFor == key and RELAX_AFTER or BOLDER_AFTER) then
    -- Far from the mark after an escape, with no hide nearer it in reach:
    -- unnoticed to any spot WAYPOINT_M nearer it, hide or not; from there
    -- the shelter (bold if it must) takes it on (Hard, P05 after an escape
    -- home: by P03's spot to the pump house, as the tour goes). Home the
    -- same, the other way.
    local goal, any = {}, false
    for n, dd in pairs(toward) do
      if dd < toward[cur] - WAYPOINT_M then goal[n], any = true, true end
    end
    if any then
      local a, T2 = R.search(G, ctx, cur, ph, { { goal = goal } }, { horizon = HORIZON })
      if a then
        acts, T, named, onward, waypointFor = a, T2, what .. '-waypoint', true, key
        waypointFrom = { X = { G.nodes[cur][1], G.nodes[cur][2] }, key = key }
      end
    end
  end
  wary()
  if not acts and not id and HIDES[cur] and noWaySince and t - noWaySince >= BOLDER_AFTER then
    -- Home bold, as a mark: unseen at 28 m and then 20 m sight (Survival: in
    -- the pump house after P05 for half an hour, with no way home at the
    -- full margins at any phase of C1 and C3, and one at 28 m in most).
    local a, T2, c = bold(cur, ph, { { goal = { [G.at.beside] = true } } }, HORIZON)
    if a then acts, T, named, used = a, T2, what .. '-bold', c end
  end
  if acts then what = named end
  if not acts and not HIDES[cur] then
    -- Caught out in the open (behind the plan, an ant early): into the
    -- nearest hide, with the margins if it can, without them if it must;
    -- else home to the refuge, noticed if no ant can catch it on the way.
    st, what = { { goal = HIDES } }, what .. '-shelter'
    -- Hides on towards the mark (the next one's) come first when bold.
    local on = nil
    if toward then
      on = {}
      for n in pairs(HIDES) do
        if toward[n] and toward[n] < toward[cur] then on[n] = true end
      end
      acts, T = R.search(G, ctx, cur, ph, { { goal = on } }, { horizon = 30 })
      if acts then what = what .. '-on' end
    end
    if not acts and on and onward then
      -- Out at a waypoint: on, even bold, rather than back the way it came;
      -- waiting there unnoticed for a gap as long as a search looks ahead.
      acts, T = R.search(G, ctx, cur, ph, { { goal = on } }, { horizon = HORIZON })
      if not acts then
        acts, T = R.search(G, BARE, cur, ph, { { goal = on } }, { horizon = HORIZON })
        used = BARE
      end
      if not acts then acts, T, used = bold(cur, ph, { { goal = on } }, 30) end
      if acts then what = what .. '-on-onward' end
    end
    if not acts then acts, T = R.search(G, ctx, cur, ph, st, { horizon = 30 }) end
    if not acts then
      acts, T = R.search(G, BARE, cur, ph, st, { horizon = 30 })
      used = BARE
    end
    if not acts and on then
      acts, T, used = bold(cur, ph, { { goal = on } }, 30)
      if acts then what = what .. '-on-bold' end
    end
    if not acts then
      acts, T = R.search(G, ctx, cur, ph, { { goal = { [G.at.beside] = true } } }, { horizon = HORIZON, chase = CHASE })
      used = ctx
      if acts then what, chased = what .. '-home-chased', true end
    end
    if not acts then
      acts, T, used = bold(cur, ph, st, 30)
      if acts then what = what .. '-bold' end
    end
  end
  local cpu = core.getRealTime() - clock
  if not acts then
    counts.failed = counts.failed + 1
    return nil, ('no way for %s (%.2f s)'):format(what, cpu)
  end
  return { acts = acts, T = T, what = what, phases = ph, cpu = cpu, chase = chased, ctx = used }
end

-- Stuck for a minute with no way on: what the search knows of each ant
-- (learnt track, facing, field of view, pace) and the phases, once per
-- spot, for replaying the search headless (tools/route_replay.lua).
local dumped = {}
local function dumpAnts()
  if not noWaySince or t - noWaySince < 60 or dumped[cur] then return end
  dumped[cur] = true
  local ph = {}
  for i, ant in ipairs(ANTS) do
    local L = learn[i]
    ph[i] = L.tp and R.phaseAfter(ant, L.tp, t - L.tpT, ctx.mps) % ant.loop or false
  end
  log('dump cur=%d at=%.1f,%.1f t=%.1f', cur, G.nodes[cur][1], G.nodes[cur][2], t)
  for i, ant in ipairs(ANTS) do
    local parts = {}
    for k = 0, math.ceil(ant.loop) - 1 do
      local e = ant.track and ant.track[k]
      if e then
        parts[#parts + 1] = ('%d:%.2f,%.2f,%.3f,%.3f,%.3f,%.3f'):format(k, e[1], e[2], e[3] or 0, e[4] or 0, e[5] or -2,
          ant.pace and ant.pace[k] or 0)
      end
    end
    log('dump ant=%s phase=%s mps=%.3f lap=%s track=%s', ant.id, tostring(ph[i]), ant.mps or ctx.mps,
      ant.lapSecs and ('%.2f'):format(ant.lapSecs) or '-', table.concat(parts, ';'))
    local c, L = CLOCK[i], learn[i]
    if c and L.clockT then
      local cp = {}
      for k = 0, math.ceil(c.loop) - 1 do
        local e = c.track[k]
        cp[#cp + 1] = ('%d:%.2f,%.2f,%.3f,%.3f,%.3f,%.3f,%.3f'):format(k, e[1], e[2], e[3], e[4], e[5], e[6] or 0, e[7] or 0)
      end
      log('dump clock=%s phase=%.2f lap=%.2f track=%s', ant.id, t - L.clockT, c.loop, table.concat(cp, ';'))
    end
  end
end

-- At the node cur: go when the plan leaves now; while it waits first, wait
-- here and search again shortly before it would leave.
local function planStep(list)
  stop()
  local h = hunter(list)
  if h then return beginEscape('chased', h) end
  if t < nextTry then return end
  local found, why = search()
  if found then noWaySince = nil else noWaySince = noWaySince or t end
  if not found then
    beginWait()
    nextTry = t + 3
    log('wait %s at=%.0f,%.0f t=%.1f', why, G.nodes[cur][1], G.nodes[cur][2], t)
    dumpAnts()
    return
  end
  local first = found.acts[1]
  if first and first.act == 'wait' and first.to == cur and first.t1 > 3 then
    beginWait()
    nextTry = t + math.min(first.t1 - 1.5, 6)
    return
  end
  endWait()
  plan, planT0, planPhases, actIndex, act = found, t, found.phases, 0, nil
  refT0 = t
  driftSince = nil
  for i, ant in ipairs(ctx.ants) do
    planMps[i] = ant.mps or ctx.mps
    planAnts[i] = snapshot(ant)
  end
  local summary = {}
  for _, a in ipairs(found.acts) do
    summary[#summary + 1] = ('%s>%.0f,%.0f@%.1f'):format(a.act, G.nodes[a.to][1], G.nodes[a.to][2], a.t1)
  end
  log('plan %s from=%.0f,%.0f T=%.1f cpu=%.2f %s t=%.1f', found.what, G.nodes[cur][1], G.nodes[cur][2], found.T,
    found.cpu, table.concat(summary, ' '), t)
  setState('exec')
end

local function replan(why)
  counts.replans = counts.replans + 1
  log('replan %s at=%.0f,%.0f t=%.1f', why, G.nodes[cur][1], G.nodes[cur][2], t)
  plan, act, planPhases = nil, nil, nil
  stop()
  nextTry = t
  setState('plan')
end

-- Pursued while observing: the dwell goes on if the ant cannot strike before
-- it ends (only damage interrupts it).
local function dwellOutlasts(h)
  if not (act and act.act == 'observe' and missionEv.DWELL_STARTED) then return false end
  local left = math.max(0, R.dwellNear(def, G.nodes[act.to]) - (t - missionEv.DWELL_STARTED))
  return distH(h.X, here()) >= REACH + 1 + PURSUE * (left + WINDUP)
end

-- A leg that took longer than the search allowed (a steep slope, a rock):
-- the search times that edge slower from now on, up to three times.
local actStart = 0
local function learnSlow(a, took)
  local planned = a.t1 - a.t0
  if planned <= 0 or took <= planned + 0.3 then return end
  local key = a.from .. '>' .. a.to
  local f = math.min(3, math.max(ctx.slow[key] or 1, took / planned * (ctx.slow[key] or 1)))
  if f > (ctx.slow[key] or 1) + 0.05 then
    ctx.slow[key] = f
    log('slow %.0f,%.0f>%.0f,%.0f x%.2f t=%.1f', G.nodes[a.from][1], G.nodes[a.from][2], G.nodes[a.to][1],
      G.nodes[a.to][2], f, t)
  end
end

-- Chased on a plan that allows it: it goes on while no hunting ant can
-- reach the rest of it from where it is now.
local function chaseOutlasts(list)
  if not plan.chase then return false end
  for _, a in ipairs(list) do
    if HUNTING[a.mode] and not R.outruns(G, CHASE, plan.acts, t - planT0, a.X) then return false end
  end
  return true
end

local function execStep(dt, list)
  local h = hunter(list)
  if h and not dwellOutlasts(h) and not chaseOutlasts(list) then return beginEscape('pursued', h) end
  local pt = t - planT0
  if not act then
    actIndex = actIndex + 1
    act = plan.acts[actIndex]
    if not act then
      -- The part is done: the surveyor stands at its end.
      stop()
      plan, planPhases = nil, nil
      if MARKS[markIndex] and marksDone[MARKS[markIndex]] then markIndex = markIndex + 1 end
      if not MARKS[markIndex] and cur == G.at.beside then return setState('submit', 'beside B01') end
      nextTry = t
      return setState('plan')
    end
    lastPos, lastProgress, actStart = nil, t, pt
  end
  if act.act == 'cut' then
    -- At the cut spot, facing the patch: the facão drawn, one swing (Use
    -- held a moment), and the brush cleared (DatumBrushCleared); a second
    -- swing if the first missed, then search again.
    local stance = G.nodes[act.to]
    if not cutting and brushCut then cutting = { sheathing = true, t0 = pt, swings = 0 } end
    if not cutting then
      if distH(here(), stance) > 0.2 then
        moveTo(stance, dt, 0.2, true)
        return
      end
      stop()
      local want = V.yawTowards(here(), G.brush.center)
      local d = (want - self.rotation:getYaw() + math.pi) % (2 * math.pi) - math.pi
      if math.abs(d) > 0.15 then
        self.controls.yawChange = math.max(-TURN * dt, math.min(TURN * dt, d))
        return
      end
      self.controls.yawChange = 0
      local facao = Actor.inventory(self):find(FACAO)
      if not facao then
        log('cut no facão t=%.1f', t)
        cur = act.to
        return replan('no facão')
      end
      interfaces.Controls.overrideCombatControls(true)
      Actor.setEquipment(self, { [Actor.EQUIPMENT_SLOT.CarriedRight] = facao })
      Actor.setStance(self, Actor.STANCE.Weapon)
      cutting = { t0 = pt, swings = 0 }
      return
    end
    stop()
    local c = cutting
    if c.cleared then
      -- Let the swing play out before putting the facão away.
      c.clearedAt = c.clearedAt or pt
      if pt - c.clearedAt < 0.8 then return end
      sheathe()
      cutting = { sheathing = true, t0 = c.t0, swings = c.swings }
      return
    end
    if c.sheathing then
      if not stanceClear() then return end
      cutting = nil
      marksDone.BR01 = true
      R.setBrush(G, true)
      HIDES, DIST, DIST_TO = R.hides(G, ctx), R.distances(G, G.at.beside), {}
      log('cut BR01 swings=%d took=%.1f t=%.1f', c.swings, pt - c.t0, t)
      cur, act = act.to, nil
      return
    end
    -- Drawn after 1.2 s; Use held 0.35 s; the hit lands within a second.
    local since = pt - c.t0 - 1.2 - c.swings * 1.6
    if since >= 0 then
      self.controls.use = since < 0.35 and 1 or 0
      if since >= 1.6 then
        c.swings = c.swings + 1
        if c.swings >= 2 then
          sheathe()
          log('cut missed BR01 t=%.1f', t)
          cur = act.to
          return replan('cut missed')
        end
      end
    end
    return
  end
  if act.act == 'observe' then
    -- Onto the stance at a walk first: a run arrives up to a frame past it
    -- (P04's stance is west of its mark, clear of the obstructed patch).
    if not act.pressed then
      local stance = G.nodes[act.to]
      if distH(here(), stance) > 0.2 then
        moveTo(stance, dt, 0.2, true)
        return
      end
      stop()
      if not stanceClear() then return end
      act.pressed, act.pressedAt, missionEv = true, pt, {}
      press()
      return
    end
    stop()
    if missionEv.OBSERVATION_ACCEPTED then
      local id = MARK_NODE[act.to]
      marksDone[id] = true
      log('observed %s t=%.1f', id, t)
      cur, act = act.to, nil
    elseif missionEv.DWELL_CANCELLED or missionEv.DWELL_INTERRUPTED or
        (not missionEv.DWELL_STARTED and pt > act.pressedAt + 1.5) or pt > act.pressedAt + (act.t1 - act.t0) + 3 then
      local X, m = here(), nil
      for _, p in ipairs(def.points) do if p.id == MARK_NODE[act.to] then m = p.markM end end
      log('dwell failed at %s off=%.2f,%.2f,%.2f t=%.1f', tostring(MARK_NODE[act.to]), X[1] - m[1], X[2] - m[2],
        X[3] - (m[3] or 0), t)
      cur = act.to
      return replan('dwell')
    end
    return
  end
  -- Behind the plan, or an ant not where it put it: search again.
  if pt > act.t1 + LATE then
    if act.act ~= 'wait' then learnSlow(act, (pt - actStart) * 1.2) end
    cur = act.act == 'wait' and act.to or nearestNode(here())
    return replan(('late %.1f s'):format(pt - act.t1))
  end
  -- A moment's stray (a corner cut, a missed sighting) is not a drift.
  local d, why = drift()
  -- Chased on a plan that allows it, the chaser is off its patrol: the plan
  -- goes on (chaseOutlasts above keeps it out of reach).
  if h and plan.chase then d = 0 end
  if d <= DRIFT then
    driftSince = nil
  elseif not driftSince then
    driftSince = t
  elseif t - driftSince >= DRIFT_HOLD then
    -- The rest of the plan may still be safe from where the ants are now
    -- (R.planSafe, with the search's margins): then it goes on, foretelling
    -- the ants from here. Near a corner the ants cut, their phase is
    -- uncertain by a few metres every lap, and a plan dropped there each
    -- time never got through (CI, M4b.3).
    local ph = phases()
    local safe, _, badT = false, nil, nil
    if ph then safe, _, badT = R.planSafe(G, plan.ctx or ctx, plan.acts, ph, pt) end
    if not safe and badT and badT - pt > DOUBT_AHEAD then
      -- The sighting it foretells is still far ahead: an ant rounding a
      -- corner it cuts reads metres off for a few seconds, then settles.
      -- Go on and look again in a second (Hard: long plans with waits were
      -- dropped at every corner and the window passed).
      counts.doubted = counts.doubted + 1
      if t - (lastDoubtLog or -99) > 5 then
        lastDoubtLog = t
        log('doubt ant %.1f m off (%s) trouble in %.1f s t=%.1f', d, why, badT - pt, t)
      end
      driftSince = t - DRIFT_HOLD + 1.0
    elseif safe then
      counts.kept = counts.kept + 1
      log('kept ant %.1f m off (%s) still safe t=%.1f', d, why, t)
      planPhases, refT0, driftSince = ph, t, nil
      for i, ant in ipairs(ctx.ants) do
        planMps[i] = ant.mps or ctx.mps
        planAnts[i] = snapshot(ant)
      end
    else
      cur = act.act == 'wait' and act.to or nearestNode(here())
      return replan(('ant %.1f m off (%s)'):format(d, why))
    end
  end
  if act.act == 'wait' then
    stop()
    if pt >= act.t1 then cur, act = act.to, nil end
    return
  end
  -- A move toward its node; a mark is reached within 0.45 m.
  local goal = G.nodes[act.to]
  if moveTo(goal, dt, MARK_NODE[act.to] and 0.45 or 0.9, act.act == 'walk') then
    learnSlow(act, pt - actStart)
    cur, act = act.to, nil
    -- Early: hold at the node until the plan leaves it.
    local nxt = plan.acts[actIndex + 1]
    if nxt and pt < nxt.t0 - 0.25 then
      table.insert(plan.acts, actIndex + 1, { act = 'wait', from = cur, to = cur, t0 = pt, t1 = nxt.t0 })
    end
  end
end

local function escapeStep(dt, list)
  local h = hunter(list)
  if h then escapeSince = t end
  if not h and t - escapeSince > 3 then
    cur = nearestNode(here())
    log('safe at=%.0f,%.0f t=%.1f', G.nodes[cur][1], G.nodes[cur][2], t)
    nextTry = t
    return setState('plan')
  end
  if moveTo(G.nodes[escapeNode], dt, 1.2, false) then
    if h then nextEscapeNode(h, escapeNode, G.nodes[escapeNode]) else stop() end
  end
end

local function step(dt)
  local list = ants()
  watch(list)
  -- A blow winding up within reach: dodge it.
  for _, a in ipairs(list) do
    if a.mode == 'attack' and distH(a.X, here()) < 4 then
      counts.dodges = counts.dodges + 1
      modes[a.object.id] = 'attack-dodged'
      self.controls.movement = 1
      input.activateTrigger('Jump')
    end
  end
  if state == 'arrive' then
    local last = arrivalVertex == #ARRIVAL
    if moveTo(ARRIVAL[arrivalVertex], dt, last and 0.3 or 1.5, false) then
      if last then
        stop()
        missionEv = {}
        press()
        setState('install', 'at B01')
      else
        arrivalVertex = arrivalVertex + 1
      end
    end
  elseif state == 'install' then
    -- A run can carry the surveyor past B01 at a low frame rate: walk back
    -- onto it before pressing again (installRadiusM is 1 m).
    if not missionEv.BASE_DEPLOYED and distH(here(), ARRIVAL[#ARRIVAL]) > 0.3 then
      moveTo(ARRIVAL[#ARRIVAL], dt, 0.2, true)
      return
    end
    stop()
    if missionEv.BASE_ACTIVE then
      log('active t=%.1f', t)
      cur, nextTry = G.at.atBase, t
      setState('plan')
    elseif not missionEv.BASE_DEPLOYED and t - stateStart > 3 then
      press()
      stateStart = t
    end
  elseif state == 'plan' then
    planStep(list)
  elseif state == 'exec' then
    execStep(dt, list)
  elseif state == 'escape' then
    escapeStep(dt, list)
  elseif state == 'submit' then
    stop()
    if missionEv.REPORT_READY then return finish() end
    if t - stateStart > 2 or not missionEv.submitPressed then
      missionEv = { submitPressed = t }
      press()
      stateStart = t
    end
  end
end

local statusClock = 0
local function status()
  local list, parts = ants(), {}
  for _, a in ipairs(list) do
    parts[#parts + 1] = ('%s@%.0f,%.0f:%s'):format(tostring(a.patrol), a.X[1], a.X[2], tostring(a.mode))
  end
  local X = here()
  local learnt = {}
  for i, ant in ipairs(ANTS) do
    local n, devs, means = 0, {}, {}
    for _, e in pairs(learn[i].track) do
      n = n + 1
      if e[6] then devs[#devs + 1] = math.deg(e[6]) means[#means + 1] = math.deg(e[7]) end
    end
    table.sort(devs)
    table.sort(means)
    local function q(l, f) return l[math.max(1, math.ceil(#l * f))] or 0 end
    learnt[#learnt + 1] = ('%s:%d/%d@%.2f~max%.0f/%.0f/%.0f~mean%.0f/%.0f/%.0f'):format(ant.id, n, math.ceil(ant.loop),
      ant.mps or ctx.mps, q(devs, 0.5), q(devs, 0.9), q(devs, 1), q(means, 0.5), q(means, 0.9), q(means, 1))
  end
  log('status state=%s mark=%s at=%.0f,%.0f ants=%s learnt=%s drift=%.1f t=%.1f', state, tostring(MARKS[markIndex]),
    X[1], X[2], table.concat(parts, ' '), table.concat(learnt, ','), drift(), t)
end

local function onUpdate(dt)
  if dt <= 0 or state == 'done' or state == 'delivery' then return end
  t = t + dt
  statusClock = statusClock - dt
  if statusClock <= 0 then statusClock = 20 status() end
  if state == 'start' then
    if stateStart == 0 then
      interfaces.Controls.overrideMovementControls(true)
      interfaces.DatumSettings.setLevel(LEVEL)
      log('task=1 start level=%s t=%.1f', LEVEL, t)
      stateStart = t
    end
    -- The level applies on the next unpaused update.
    if t > 3 then setState('arrive') end
    return
  end
  -- A dodge drives the surveyor itself; its end hands movement back to the
  -- keyboard, so take it again.
  if dodging then return end
  interfaces.Controls.overrideMovementControls(true)
  step(dt)
end

-- The briefing opens on the pack at the spawn and pauses the game: read it
-- for a second and close it, as a player would.
local bodyReported = false
local function protagonistFrame()
  local P = interfaces.DatumProtagonist
  local v = P and P.view()
  if v and v.open and P.choose(CHOSEN) then log('protagonist %s t=%.1f', CHOSEN, t) end
  -- A03: once chosen, the surveyor wears their own body.
  if v and v.gender and v.body and not bodyReported then
    bodyReported = true
    log('body ok=%s body=%s want=%s', tostring(v.body == BODY), v.body, BODY)
  end
end

-- M5.3: the run recorded from start to report. Each milestone is logged
-- with its time and captured (tools/omw_probe.sh --display xvfb), numbered
-- in order: the spawn, the base installed and active, each mark accepted, a
-- clue found, and the delivery, logged only: the debrief's capture shows it.
local MILESTONES = { BASE_DEPLOYED = 'install', BASE_ACTIVE = 'active', OBSERVATION_ACCEPTED = 'mark',
                     CLUE_FOUND = 'clue', REPORT_READY = 'delivery', CHECKPOINT_RESTORED = 'restored' }
local shots = 0
local function capture(label, logOnly)
  shots = shots + 1
  log('milestone %d %s t=%.1f', shots, label, t)
  if not logOnly then print(('DATUM_SHOT run-%02d-%s'):format(shots, label:lower())) end
end
milestone = function(ev)
  local name = MILESTONES[ev.type]
  if not name then return end
  if ev.pointId then name = name .. '-' .. ev.pointId end
  if ev.clueId then name = name .. '-' .. ev.clueId end
  -- The delivery opens the debrief at once: its own capture shows it.
  capture(name, ev.type == 'REPORT_READY')
end

local spawnShot = false
local function onFrame()
  protagonistFrame()
  -- The spawn, once the briefing is read and the game runs.
  if not spawnShot and t > 1.0 and interfaces.UI.getMode() == nil then
    spawnShot = true
    capture('spawn')
  end
  deliveryStep()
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
  engineHandlers = {
    onUpdate = onUpdate,
    onFrame = onFrame,
    -- Saved only during the delivery checks: the load resumes them.
    onSave = function()
      if state ~= 'delivery' or not delivery then return nil end
      delivery.saved = true
      return { verdict = verdict, first = delivery.first, journal = delivery.journal, ok = delivery.ok, t = t, shots = shots }
    end,
    onLoad = function(data)
      if not data or not data.verdict then return end
      verdict, t = data.verdict, data.t
      state, stateStart = 'delivery', t
      delivery = { step = 'reopen', at = core.getRealTime(), first = data.first, journal = data.journal, ok = data.ok }
      spawnShot, shots = true, data.shots or 0
      deliveryCheck('load', true, 'reloaded=true t=%.1f', t)
    end,
  },
  eventHandlers = {
    DatumMissionEvents = function(e)
      for _, ev in ipairs(e.events) do
        milestone(ev)
        missionEv[ev.type] = missionEv[ev.type] or t
        if ev.type == 'REPORT_READY' then missionEv.reportCount = (missionEv.reportCount or 0) + 1 end
      end
    end,
    DatumCommandResult = function() commandResults = commandResults + 1 end,
    DatumRouteAnt = function(e) if e.object then modes[e.object.id] = e.mode end end,
    DatumRouteHurt = function() counts.hurt = counts.hurt + 1 end,
    DatumSnared = function(e)
      counts.snared = counts.snared + 1
      local X = here()
      log('snared %s at=%.2f,%.2f t=%.1f', tostring(e.trapId), X[1], X[2], t)
    end,
    DatumRouteIds = function(e) patrolOf = e.ids end,
    DatumBrushCleared = function(e)
      if e.id ~= 'BR01' then return end
      brushCut = true
      if cutting then cutting.cleared = true end
    end,
    DatumDodge = function(e) dodging = e.phase == 'start' end,
    -- The hunch: a trap ahead. From now on every move steps round it, and
    -- the graph's nodes on it move beside it (the hides and distances with them).
    DatumHudHunch = function(e)
      for _, f in ipairs(e.fired or {}) do
        if not trapKnown[f.id] and f.center then
          trapKnown[f.id] = true
          counts.hunches = counts.hunches + 1
          traps[#traps + 1] = { f.center[1], f.center[2] }
          local moved = R.avoidTrap(G, f.center)
          if #moved > 0 then
            HIDES, DIST, DIST_TO = R.hides(G, ctx), R.distances(G, G.at.beside), {}
          end
          local X = here()
          log('hunch %s at=%.1f,%.1f s=%.2f from=%.1f,%.1f moved=%d t=%.1f', f.id, f.center[1], f.center[2], f.s or -1,
            X[1], X[2], #moved, t)
          -- Escaping: another way, off the trap.
          if state == 'escape' then
            local h = hunter(ants())
            if h then nextEscapeNode(h, nearestNode(X), X) end
          end
        end
      end
    end,
    -- Incapacitated: back at the checkpoint, the survey again from there.
    DatumRestored = function(e)
      if not e.checkpoint then return end
      counts.incapacitations = counts.incapacitations + 1
      counts.lost = counts.lost + (e.lost or 0)
      log('restored checkpoint=%s lost=%s t=%.1f', e.checkpoint, tostring(e.lost), t)
      marksDone, markIndex, plan, act, planPhases = {}, 1, nil, nil, nil
      -- A patch cut after the checkpoint grows back.
      sheathe()
      if WEED then
        brushCut = false
        R.setBrush(G, false)
        HIDES, DIST, DIST_TO = R.hides(G, ctx), R.distances(G, G.at.beside), {}
      end
      endWait()
      if e.checkpoint == 'ENTRY' then
        arrivalVertex = 2
        setState('arrive')
      else
        cur, nextTry = nearestNode(here()), t + 1
        setState('plan')
      end
    end,
  },
}
