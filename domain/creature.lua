-- Creature behaviour (specs/encounter-tuning.md): one mutant ant's decisions
-- from what it senses, as pure functions over plain data. The engine adapter
-- (content/scripts/datum/creature.lua) senses, moves and animates; this module
-- decides. Positions are ENU metres, headings degrees clockwise from north.
--
-- Modes:
--   patrol       walk the patrol's nodes in order, looping
--   investigate  walk to a heard noise, then search there
--   pursue       chase a seen, reachable player at the level's pursue speed
--   attack       stand, wind up, strike once if the player is still in reach
--                and unprotected, then recover
--   retreat      the player became protected: walk to a retreat node hidden
--                from the player, ignoring damage and noise on the way
--   search       wait at the last known position for the level's search
--                time, then patrol again from the nearest node
--   raid         (a creature of the attack, specs/breach.md) run at the
--                person the attack names (sense.target), or at the Surveyor
--                when it names none; over the bridge and through the gap,
--                never across the ravine (C.breachWay). With someone to go
--                for, only a blow or the Surveyor within drawM turns it on
--                them. It has no patrol: a search ends in a raid again.
--   sleep        (a patrol with asleepM, specs/sawmill.md) lie there until a
--                reading, a noise that wakes (C.WAKES) or a blow
--   wake         rise, for wakeSeconds, then go to what woke it by its round
--   roar         a kind with roarSeconds that has just seen the player stands
--                and lets them know before it comes
--
-- A pack (specs/bestiary.md#the-ant): on patrol each ant keeps its place by
-- the first one while that one patrols too (sense.lead); one that sees the
-- player calls the others (sense.called); and they strike one at a time, the
-- one longest in reach first, packGapSeconds apart (C.packTurn, sense.turn).
--
-- Kinds with a way of their own (specs/bestiary.md):
--   termite      blind: it sees nobody, touches whoever is within touchM, and
--                goes for the step it felt last (sense.noise, from as far as
--                its kind feels each: domain/field.lua), then searches there
--   cockroach    once after the player it always knows where they are, until
--                the refuge protects them; it stands in the bright ring
--   cricket      does not run at the player: it gathers itself (an attack's
--                wind-up), leaps to where they stood when it took off
--                (cmd.leap) and strikes where it comes down; then it rests
--   bee          an ant's attack, but a sting that lands is its last (cmd.sting)
--   fly          follows at its own slow pace and never strikes: its smell is
--                the harm, and the player's own script's (C.smell)
--   rhinoceros-bug
--                nothing the player carries harms it (C.UNHARMED), and a shot
--                or a blow tells it where they are; it strikes only what is
--                before it, and reaches farther (strikeDeg, reachM)
--
-- A pursuer that loses sight runs on to the last position it saw the player
-- at before it searches, so a line of sight that flickers over uneven ground
-- does not end a chase.
local S = require("domain.survey")
local P = require("domain.perils")
local F = require("domain.field")
local H = require("domain.hide")

local C = {}

C.MODES = { "patrol", "investigate", "pursue", "attack", "retreat", "search", "raid", "sleep", "wake", "roar" }

-- The kinds that take no harm from the pistol or the facão (C7.7).
C.UNHARMED = { ["rhinoceros-bug"] = true }
-- The noises that wake one asleep; who walks past it does not.
C.WAKES = { run = true, dodge = true, facaoCut = true, shot = true, trapTrigger = true }
-- One that roared at the player comes without a word for this long.
C.ROAR_AGAIN_S = 30

-- Distance at which a goal counts as reached, and how far outside the
-- tolerance edge a creature stops.
C.ARRIVE_M = 1.0
C.EDGE_MARGIN_M = 0.5

-- A creature that walks towards a goal but stays within STALL_MOVE_M of one
-- spot for STALL_SECONDS has reached it as near as it can: the engine's walk
-- may stop short of a goal by its own tolerance, or against an obstacle.
C.STALL_MOVE_M = 0.25
C.STALL_SECONDS = 3.0
C.NO_NEARER_SECONDS = 15.0  -- moving about, yet no nearer the goal for this long: given up too

-- A pack on patrol: each walks its own round to the node its first one walks
-- to, and takes its pace from it: as fast as that one at its own place, up to
-- PACK_HURRY times the patrol's walk behind it, and none PACK_EASE_M past it.
-- More than PACK_LINE_M beside its place, or with the first one turning, it
-- heads for the point that far ahead of its place instead. A new order costs
-- the engine a standing frame, and a point that moves with the first one is a
-- new order every metre: at a few frames a second the followers fell 5 m
-- behind (C7.1c). The call reaches the others within PACK_CALL_M.
C.PACK_AHEAD_M = 2.5
C.PACK_HURRY = 1.5
C.PACK_STAND_M = 0.6
C.PACK_EASE_M = 1.0
C.PACK_LINE_M = 2.0
C.PACK_NODE_DEG = 25
C.PACK_CALL_M = 15

-- A pack on the Surveyor: each has its own side of them. Within PACK_CLOSE_M
-- an ant goes round until PACK_APART_DEG lie between it and each of its pack
-- before it in order, PACK_SIDE_M from them, PACK_ROUND_DEG of the way at a
-- time, for a point PACK_PAST_DEG past its side: the engine ends a walk 0.6 m
-- short of its goal. One kept from its side for PACK_SETTLE_S strikes from
-- where it is.
C.PACK_CLOSE_M = 4
C.PACK_APART_DEG = 80
C.PACK_SIDE_M = 1.6
C.PACK_ROUND_DEG = 70
C.PACK_PAST_DEG = 25
C.PACK_SETTLE_S = 2.5
C.PACK_FACE_DEG = 35       -- it strikes only what is this near to straight ahead

-- A leap stops this often along its way to ask whether the ground is still
-- dark enough for its kind.
C.LEAP_STEP_M = 0.25
C.LEAP_SHORT_M = 0.9     -- it comes down this short of where they stood, not in them
-- On a slow machine's few frames the body is still up to two metres behind
-- when the leap's time is up: whom it lands on goes by where it comes down,
-- unless something stopped it farther short than this.
C.LEAP_LAG_M = 2.5

-- One that stands nearer to the Surveyor than ROOM_M backs off, facing them,
-- until it is ROOM_PAST_M beyond that. The engine cannot move an actor that
-- two others touch from opposite sides, wherever it wants to go: a Surveyor
-- who ran between two ants was held there for good (C7.1c).
C.ROOM_M = 0.9
C.ROOM_PAST_M = 0.2
C.BACK_MPS = 1.5

local function patrol(def, id)
  for _, p in ipairs(def.layout.patrols) do
    if p.id == id then return p end
  end
  error("unknown patrol " .. tostring(id))
end

local function copy3(X) return { X[1], X[2], X[3] or 0 } end

-- Smallest horizontal distance from the clearing centre a creature of this
-- level may stand at: the refuge radius if it endures the bright ring, the
-- ring's outer radius if not. species, here and below: its kind, as the
-- cockroach endures more than the others (C7.4), or nil for what they share.
function C.edgeRadius(def, level, species)
  local c = def.clearing
  local probe = { c.centerM[1] + (c.radiusM + c.penumbraRadiusM) / 2, c.centerM[2], 0 }
  if P.creatureMayEnter(def, level, probe, species) then return c.radiusM end
  return c.penumbraRadiusM
end

-- Whether the ground at X, apart from the clearing, is dark enough for the
-- level's creatures (C1.6): mission 1's meadow is too bright for them, its
-- woodlot shade is not. A level without creatures counts every ground as
-- dark enough, as before.
function C.groundAllowed(def, level, X, species)
  local tolerance = P.stat(def, level, species, "sunTolerance")
  if tolerance == nil then return true end
  return P.sunRank(def, P.groundSunLevel(def, X)) <= P.sunRank(def, tolerance)
end

-- Whether X lies beyond the creature's reach: inside its tolerance edge
-- around the clearing, or on ground too bright for it.
function C.beyondEdge(def, level, X, species)
  return S.distH(X, def.clearing.centerM) < C.edgeRadius(def, level, species) or not C.groundAllowed(def, level, X, species)
end

-- The point of a polygon's boundary nearest (x, y).
local function nearestOnPolygon(poly, x, y)
  local bx, by, bd = nil, nil, nil
  for i = 1, #poly do
    local a, b = poly[i], poly[i % #poly + 1]
    local ex, ey = b[1] - a[1], b[2] - a[2]
    local len2 = ex * ex + ey * ey
    local t = len2 > 0 and math.max(0, math.min(1, ((x - a[1]) * ex + (y - a[2]) * ey) / len2)) or 0
    local px, py = a[1] + t * ex, a[2] + t * ey
    local d = (px - x) ^ 2 + (py - y) ^ 2
    if bd == nil or d < bd then bx, by, bd = px, py, d end
  end
  return bx, by, math.sqrt(bd)
end

-- X moved onto the nearest ground dark enough for the level, the margin
-- inside a shade region's boundary; X when no shade region is dark enough.
local function clampToGround(def, level, X, species)
  if C.groundAllowed(def, level, X, species) then return X end
  local best, bestD = nil, nil
  for _, r in ipairs(def.shadeRegions or {}) do
    local tolerance = P.stat(def, level, species, "sunTolerance")
    if P.sunRank(def, r.sunLevel) <= P.sunRank(def, tolerance) then
      local qx, qy, d = nearestOnPolygon(r.polygonEN, X[1], X[2])
      if bestD == nil or d < bestD then
        local k = d > 1e-9 and C.EDGE_MARGIN_M / d or 0
        best, bestD = { qx + (qx - X[1]) * k, qy + (qy - X[2]) * k, X[3] or 0 }, d
      end
    end
  end
  return best or X
end

-- X pushed radially out to the tolerance edge plus the margin when it lies
-- inside it, then onto ground dark enough for the level (C1.6) when it is
-- too bright; otherwise X unchanged.
function C.clampToEdge(def, level, X, species)
  local c = def.clearing.centerM
  local r = C.edgeRadius(def, level, species) + C.EDGE_MARGIN_M
  local dx, dy = X[1] - c[1], X[2] - c[2]
  local d = math.sqrt(dx * dx + dy * dy)
  if d >= r then return copy3(clampToGround(def, level, X, species)) end
  if d < 1e-9 then dx, dy, d = 0, -1, 1 end -- straight south, arbitrary but fixed
  return clampToGround(def, level, { c[1] + dx / d * r, c[2] + dy / d * r, X[3] or 0 }, species)
end

-- Next waypoint from X towards goal that keeps the straight leg outside the
-- tolerance edge: when the leg would cut the circle of the edge plus the
-- margin, a point of the line from X that only touches that circle, on the
-- side of the goal and WAY_ROUND_DEG past the touch, so the creature walks
-- around the refuge rather than through it.
C.WAY_ROUND_DEG = 30
function C.waypoint(def, level, X, goal, species)
  local c = def.clearing.centerM
  local r = C.edgeRadius(def, level, species) + C.EDGE_MARGIN_M
  local ax, ay = X[1] - c[1], X[2] - c[2]
  local bx, by = goal[1] - X[1], goal[2] - X[2]
  local len2 = bx * bx + by * by
  if len2 < 1e-12 then return copy3(goal) end
  local t = -(ax * bx + ay * by) / len2
  if t <= 0 or t >= 1 then return copy3(goal) end
  local px, py = ax + t * bx, ay + t * by
  local d = math.sqrt(px * px + py * py)
  if d >= r - 1e-9 then return copy3(goal) end
  local side = ax * by - ay * bx >= 0 and 1 or -1 -- leg through the centre: go left
  local out, past = math.sqrt(ax * ax + ay * ay), math.rad(C.WAY_ROUND_DEG)
  local at = math.atan2(ay, ax) + side * (math.acos(math.min(1, r / math.max(out, 1e-9))) + past)
  local far = r / math.cos(past)
  return { c[1] + math.cos(at) * far, c[2] + math.sin(at) * far, goal[3] or 0 }
end

-- Whether a creature at X facing headingDeg sees the player at Pl. clear:
-- the engine's line-of-sight test (nothing solid between their eyes).
-- species: its kind (specs/bestiary.md), or nil for what every kind shares.
-- A blind one has only its feelers: what it touches, on any side of it.
-- crouched: a Surveyor who crouches is harder to make out (C7.6).
function C.sees(def, level, X, headingDeg, Pl, clear, species, crouched)
  if not clear then return false end
  local dx, dy = Pl[1] - X[1], Pl[2] - X[2]
  local dist = math.sqrt(dx * dx + dy * dy)
  local touch = species and P.stat(def, level, species, "touchM")
  if touch then return dist <= touch end
  if dist > P.stat(def, level, species, "sightM") * (crouched and F.CROUCH.sightFactor or 1) then return false end
  if dist < 1e-9 then return true end
  local bearing = math.deg(math.atan2(dx, dy))
  local off = math.abs((bearing - headingDeg + 540) % 360 - 180)
  return off <= def.encounter.creatureCommon.fieldOfViewDeg / 2
end

-- Retreat node for a creature at X: the nearest node hidden from the player
-- (hidden[i] true), or the nearest node when none is hidden.
-- Where a story has bodies (WP06), only among those whose straight way
-- keeps story.creatureClearM from them, if there is one.
function C.retreatNode(def, X, hidden)
  local best, bestD, anyHidden, clear, anyClear = nil, nil, false, {}, false
  local crew = def.story and def.story.crew or {}
  for i, n in ipairs(def.layout.retreatNodesM) do
    clear[i] = true
    for _, body in ipairs(crew) do
      if S.distToSegment(body.positionM, X, n) < def.story.creatureClearM then clear[i] = false end
    end
    anyClear = anyClear or clear[i]
  end
  for i in ipairs(def.layout.retreatNodesM) do
    clear[i] = clear[i] or not anyClear
    if hidden and hidden[i] and clear[i] then anyHidden = true end
  end
  for i, n in ipairs(def.layout.retreatNodesM) do
    if clear[i] and (not anyHidden or hidden[i]) then
      local d = S.distH(X, n)
      if bestD == nil or d < bestD then best, bestD = i, d end
    end
  end
  return best
end

-- Index of the patrol node nearest X.
function C.nearestNode(def, patrolId, X)
  local best, bestD = 1, nil
  for i, n in ipairs(patrol(def, patrolId).nodesM) do
    local d = S.distH(X, n)
    if bestD == nil or d < bestD then best, bestD = i, d end
  end
  return best
end

-- awake: one whose patrol sleeps at first has been woken before (C.sleeps).
function C.new(def, patrolId, node, awake)
  local mode = C.sleeps(def, patrolId) and not awake and "sleep" or "patrol"
  return { patrolId = patrolId, mode = mode, node = node or 1, timer = 0 }
end

-- Where a patrol's creature sleeps until something wakes it, or nil.
function C.sleeps(def, patrolId) return patrol(def, patrolId).asleepM end

-- The way from X to `goal` along a creature's round, the shorter way about:
-- its nodes from the one nearest X to the one nearest the goal. From a lair it
-- comes down the road, not through the yard (specs/sawmill.md).
function C.wayRound(def, patrolId, X, goal)
  local nodes = patrol(def, patrolId).nodesM
  local from, to = C.nearestNode(def, patrolId, X), C.nearestNode(def, patrolId, goal)
  local best, bestD = nil, nil
  for _, s in ipairs({ 1, -1 }) do
    local way, d, i = { copy3(nodes[from]) }, 0, from
    while i ~= to do
      local n = (i - 1 + s) % #nodes + 1
      d, i = d + S.distH(nodes[i], nodes[n]), n
      way[#way + 1] = copy3(nodes[i])
    end
    if bestD == nil or d < bestD then best, bestD = way, d end
  end
  return best
end

-- The pace a creature of the attack goes at towards whoever is nearest: the
-- mission's own for its kind (specs/breach.md#the-numbers), else its chase.
function C.raidMps(def, level, species)
  return P.stat(def, level, species, "raidMps") or P.stat(def, level, species, "pursueMps")
end

-- A creature of the breach (C5.4): no patrol, raiding from the start.
function C.newRaider(def, raiderId, species)
  assert(def.attack, "a raider needs an attack section")
  return { raiderId = raiderId, species = species, mode = "raid", timer = 0 }
end

-- A creature's kind (specs/bestiary.md): a raider's own, or its patrol's.
function C.kind(def, st) return st.species or P.species(def, st.patrolId) end

-- The way a creature of the breach takes to goal from X (C5.4): the quarter
-- lies west of the fence, the ravine east of it, crossed only by the bridge
-- (attack.bridgeM: its far end, then the end at the gap). Inside, or with
-- goal on its own side, it walks straight; otherwise to the next stop: the
-- far end, the bridge's end at the gap, a point just inside the gap.
-- Stateless: the stop follows from where it stands. Without an attack, goal.
C.GAP_IN_M = 2.0     -- the stop inside the gap, this far west of the fence
C.ON_BRIDGE_M = 0.6  -- off the bridge's line by less than this is on it; farther off it
                     -- goes back to the end at the gap first, or it would walk off the deck's edge
function C.breachWay(def, X, goal)
  local r = def.attack
  if not r then return goal end
  local fenceE = math.min(def.layout.fenceEN[1][1], def.layout.fenceEN[#def.layout.fenceEN][1])
  local far, near = r.bridgeM[1], r.bridgeM[2]
  local gapN = (r.breachEndsEN[1][2] + r.breachEndsEN[2][2]) / 2
  local inside = { fenceE - C.GAP_IN_M, gapN, near[3] }
  local function zone(p)
    if p[1] < fenceE then return 0 end
    if p[1] >= far[1] - C.ARRIVE_M then return 2 end
    return 1
  end
  local zx, zg = zone(X), zone(goal)
  if zx == zg then return goal end
  local onBridge = X[1] >= near[1] - C.ARRIVE_M and X[1] <= far[1] + C.ARRIVE_M
                   and (math.abs(X[2] - near[2]) < C.ON_BRIDGE_M or S.distH(X, near) <= C.ARRIVE_M)
  -- In the gap's own band, between the stop inside it and the bridge's end.
  local inGap = math.abs(X[2] - gapN) <= math.abs(r.breachEndsEN[2][2] - r.breachEndsEN[1][2]) / 2
                and X[1] >= inside[1] - C.ARRIVE_M and X[1] <= near[1] + C.ARRIVE_M
  if zg < zx then
    -- Inward: to the far end, along the bridge, then into the gap.
    if zx == 2 then return S.distH(X, far) > C.ARRIVE_M and far or near end
    if inGap and X[1] <= near[1] + C.ARRIVE_M and (X[1] < near[1] - C.ARRIVE_M or S.distH(X, near) <= C.ARRIVE_M) then
      return inside
    end
    return near
  end
  -- Outward: to the gap, the bridge's end there, along it, then on.
  if zx == 0 then return inGap and near or inside end
  if onBridge then return S.distH(X, far) > C.ARRIVE_M and far or goal end
  return near
end

-- A pack's turns to strike: `ready` says whether ant `id` is within reach,
-- the ones that are wait in the order they came.
function C.newTurns() return { hold = 0, waiting = {} } end

function C.packReady(turns, id, ready)
  for i, other in ipairs(turns.waiting) do
    if other == id then
      if not ready then table.remove(turns.waiting, i) end
      return
    end
  end
  if ready then turns.waiting[#turns.waiting + 1] = id end
end

-- The ant whose turn it is now, or nil: gap seconds after the last one's.
function C.packTurn(turns, gap, dt)
  turns.hold = math.max(0, turns.hold - dt)
  if turns.hold > 0 or #turns.waiting == 0 then return nil end
  turns.hold = gap
  return table.remove(turns.waiting, 1)
end

local function turnBetween(from, to) return (to - from + 540) % 360 - 180 end
local function bearingOf(from, to) return math.deg(math.atan2(to[1] - from[1], to[2] - from[2])) end

-- Where an ant of a pack at X goes round to, to strike the Surveyor at Pl
-- from its own side; nil where it has its side already. before: where those
-- before it in the pack are.
function C.packSide(X, Pl, before)
  if S.distH(X, Pl) > C.PACK_CLOSE_M then return nil end
  local mine, taken = bearingOf(Pl, X), {}
  for _, other in ipairs(before) do
    if S.distH(other, Pl) <= C.PACK_CLOSE_M then taken[#taken + 1] = bearingOf(Pl, other) end
  end
  local function free(b, margin)
    for _, o in ipairs(taken) do if math.abs(turnBetween(o, b)) < C.PACK_APART_DEG - margin then return false end end
    return true
  end
  if free(mine, 10) then return nil end
  -- The nearest side that is free; between two as near, one to each hand.
  local best, hand = nil, #before % 2 == 1 and 1 or -1
  for _, o in ipairs(taken) do
    for _, s in ipairs({ hand, -hand }) do
      local b = o + s * C.PACK_APART_DEG
      if free(b, 1) and (best == nil or math.abs(turnBetween(mine, b)) < math.abs(best) - 1) then best = turnBetween(mine, b) end
    end
  end
  if not best then return nil end
  best = best + (best < 0 and -C.PACK_PAST_DEG or C.PACK_PAST_DEG)
  local b = math.rad(mine + math.max(-C.PACK_ROUND_DEG, math.min(C.PACK_ROUND_DEG, best)))
  return { Pl[1] + math.sin(b) * C.PACK_SIDE_M, Pl[2] + math.cos(b) * C.PACK_SIDE_M, Pl[3] }
end

-- The node of its patrol the first one of a pack walks to, by where it is and
-- looks; nil while it turns or goes round something.
function C.leadNode(nodes, lead)
  local best, bestOff = nil, C.PACK_NODE_DEG
  for i, n in ipairs(nodes) do
    if S.distH(lead.at, n) > C.ARRIVE_M then
      local off = math.abs(turnBetween(lead.heading, bearingOf(lead.at, n)))
      if off < bestOff then best, bestOff = i, off end
    end
  end
  return best
end

-- Where a leap from X at Pl comes down: just short of Pl, or as far towards them as the
-- kind leaps, or short of the first ground beyond the creature's edge.
-- Returns the point and its distance.
function C.leapTo(def, level, X, Pl, reachM)
  local d = S.distH(X, Pl)
  if d <= C.LEAP_SHORT_M then return copy3(X), 0 end
  local ux, uy, want = (Pl[1] - X[1]) / d, (Pl[2] - X[2]) / d, math.min(d - C.LEAP_SHORT_M, reachM)
  local best = 0
  for k = 1, math.ceil(want / C.LEAP_STEP_M) do
    local s = math.min(want, k * C.LEAP_STEP_M)
    local at = { X[1] + ux * s, X[2] + uy * s, X[3] or 0 }
    if C.beyondEdge(def, level, at) or S.distH(at, C.clampToEdge(def, level, at)) > 1e-6 then break end
    best = s
  end
  return { X[1] + ux * best, X[2] + uy * best, (X[3] or 0) + ((Pl[3] or 0) - (X[3] or 0)) * best / d }, best
end

-- What the flies' smell does to a player at X each second: the strongest of
-- those near enough, not their sum; 0 out of reach, or while the refuge
-- protects them. flies: the living ones' positions.
function C.smell(def, level, flies, X, protected)
  local reach, harm = P.stat(def, level, "fly", "smellM"), P.stat(def, level, "fly", "hitDamage")
  if not reach or protected then return 0 end
  for _, at in ipairs(flies) do
    local dz = (at[3] or 0) - (X[3] or 0)
    if S.distH(at, X) ^ 2 + dz * dz <= reach * reach then return harm end
  end
  return 0
end

-- The sound a kind makes of itself now, or nil when it is silent: the cricket
-- from the moment it gathers itself until it has come down, the termite while
-- it goes for a step, the cockroach's legs while it stands. moving: whether
-- it walks now.
-- The Rhinoceros Bug breathes while it sleeps; awake it is its steps that are
-- heard, each as its foot comes down (scripts/datum/creature.lua).
C.VOICES = { cricket = "CHIRP", bee = "HUM", fly = "BUZZ", termite = "KNOCK", cockroach = "DRAG", ["rhinoceros-bug"] = "BREATH" }

function C.voice(def, st, moving)
  local voice = C.VOICES[C.kind(def, st)]
  if voice == "CHIRP" and st.mode == "attack" and st.phase ~= "recover" then return nil end
  if voice == "KNOCK" and (st.mode == "pursue" or st.mode == "attack" or st.mode == "raid") then return nil end
  if voice == "DRAG" and not moving then return nil end
  if voice == "BREATH" and st.mode ~= "sleep" then return nil end
  return voice
end

local function enter(st, mode)
  st.mode, st.timer, st.phase, st.way = mode, 0, nil, nil
  st.stallAt, st.stallT = nil, 0
  st.bestD, st.bestT = nil, 0
end

-- Whether a creature at X walking to goal has reached it: within ARRIVE_M,
-- or stalled (C.STALL_SECONDS without moving C.STALL_MOVE_M, or
-- C.NO_NEARER_SECONDS of moving about without coming that much nearer to it).
local function reached(st, X, goal, dt)
  local d = S.distH(X, goal)
  local function done()
    st.stallAt, st.stallT = nil, 0
    st.bestD, st.bestT = nil, 0
    return true
  end
  if d <= C.ARRIVE_M then return done() end
  if st.bestD == nil or d < st.bestD - C.STALL_MOVE_M then
    st.bestD, st.bestT = d, 0
  else
    st.bestT = (st.bestT or 0) + dt
    if st.bestT >= C.NO_NEARER_SECONDS then return done() end
  end
  if st.stallAt == nil or S.distH(X, st.stallAt) > C.STALL_MOVE_M then
    st.stallAt, st.stallT = copy3(X), 0
    return false
  end
  st.stallT = (st.stallT or 0) + dt
  if st.stallT < C.STALL_SECONDS then return false end
  return done()
end

local function startPursuit(st, Pl)
  enter(st, "pursue")
  st.lastSeen = copy3(Pl)
end

local function startSearch(st, at)
  enter(st, "search")
  st.searchAt = at and copy3(at) or nil
end

local function startRetreat(def, st, X, hidden)
  enter(st, "retreat")
  st.retreat = C.retreatNode(def, X, hidden)
  st.lastSeen = nil
end

-- A level change takes this creature away (specs/difficulty.md): it turns
-- non-hostile at once, cancelling any attack in progress, and walks to the
-- spawn node farthest from the player (Pl, or its own position when there is
-- no player), to be removed once the player cannot see it (C.step's gone).
-- While it walks, the goal follows the player: the node farthest from them.
local function farthestNode(def, from)
  local best, bestD = 1, nil
  for i, n in ipairs(def.layout.spawnNodesM) do
    local d = S.distH(from, n)
    if bestD == nil or d > bestD then best, bestD = i, d end
  end
  return best, bestD
end

-- A leaving creature changes its goal when the player moves so that another
-- spawn node lies at least this much farther from them than its goal.
C.LEAVE_SWITCH_M = 10
-- and walks there in legs of at most this length: the engine's travel finds
-- no path to a goal far outside the area it has loaded around the player
-- (patrol legs are at most 43 m).
C.LEAVE_LEG_M = 30
-- Beyond this distance the player cannot see a creature whatever lies between
-- them: the engine draws nothing past its viewing distance and moves no actor
-- past its processing range, both 7168 units (102 m) by default.
C.OUT_OF_VIEW_M = 100

function C.dismiss(def, st, X, Pl)
  enter(st, "leave")
  st.leave = farthestNode(def, Pl or X)
  st.lastSeen = nil
end

-- A walk's next goal: around the refuge, and over the bridge for the breach.
local function route(def, level, X, goal, species)
  return C.waypoint(def, level, X, C.breachWay(def, X, goal), species)
end

-- Within reach of the Surveyor: the blow, or for one of a pack the wait for
-- its turn, facing them.
local function strikeFrom(cmd, st, X, Pl, sense)
  if sense.turn ~= nil and math.abs(turnBetween(sense.heading or 0, bearingOf(X, Pl))) > C.PACK_FACE_DEG then
    cmd.face = true
  elseif sense.turn == false then
    cmd.ready, cmd.face = true, true
  else
    enter(st, "attack")
    cmd.windup, cmd.call = true, true
  end
  return cmd
end

-- One decision step. st: the creature's state (C.new), mutated in place.
-- sense:
--   X           creature position
--   heading     creature heading (degrees clockwise from north)
--   player      player position, or nil when there is none to consider
--   clear       line of sight to the player is unobstructed
--   protected   the player stands in the refuge (mission.isProtected)
--   crouched    the player crouches (C7.6)
--   hidden      retreat node index -> true when hidden from the player
--               (needed only when a retreat may start)
--   noise       position of a noise heard this step, or nil
--   noiseKind   which noise it was (specs/encounter-tuning.md#noise)
--   wake        where the reading was taken that calls it (specs/sawmill.md)
--   hurt        the creature took damage from the player this step
--   target      a raider's goal: where the person nearest to it is, or nil
--               for the Surveyor
--   busy        a raider is on someone: it stands
--   lead        the first of its pack, on patrol: { at = position, heading }
--   called      one of its pack has just seen the player, or strikes at them
--   turn        in a pack: whether its blow is due (C.packTurn); nil alone
--   before      in a pack: where the living ones before it in order are
-- dt: seconds since the last step.
-- Returns the command for the adapter:
--   goal        where to walk (nil: stand still)
--   ready       in a pack and within reach: it waits for its turn to strike
--   face        it stands and turns to the player
--   back        with face: it steps back from them, at speed (C.ROOM_M)
--   speed       m/s for the walk
--   windup      true on the step an attack starts (play the attack)
--   strike      true on the step the attack lands (deal hitDamage)
--   sting       with strike: the blow is a bee's, and its last if it lands
--   leap        { to, speed, start } while it leaps: run straight at `to`,
--               start true on the step it takes off
--   sighted     true on the step a calm creature becomes aware of the player
--               and starts a pursuit (C.cue)
--   wake        true on the step it begins to rise from its sleep
--   roar        true on the step it begins to roar at the player
--   gap         it waits at a hiding place's gap for who is inside
--   gone        a dismissed creature the player cannot see: remove it
--   call        true on a step the others of its pack are called: it has
--               just become aware of the player, or begins a blow
local function step(def, level, st, sense, dt)
  local common = def.encounter.creatureCommon
  local kind = C.kind(def, st)
  local function stat(key) return P.stat(def, level, kind, key) end
  local X, Pl = sense.X, sense.player

  -- Dismissed: it hears, sees and strikes nothing, and walks away until the
  -- player cannot see it: a line of sight blocked, or beyond the view.
  if st.mode == "leave" then
    st.timer = st.timer + dt
    local cmd = { speed = common.patrolMps,
                  gone = Pl == nil or not sense.clear or S.distH(X, Pl) > C.OUT_OF_VIEW_M }
    if Pl then
      local best, bestD = farthestNode(def, Pl)
      if bestD - S.distH(Pl, def.layout.spawnNodesM[st.leave]) >= C.LEAVE_SWITCH_M then st.leave = best end
    end
    local node = def.layout.spawnNodesM[st.leave]
    if S.distH(X, node) > C.ARRIVE_M then
      local g = route(def, level, X, node, kind)
      local dx, dy = g[1] - X[1], g[2] - X[2]
      local len = math.sqrt(dx * dx + dy * dy)
      if len > C.LEAVE_LEG_M then
        local k = C.LEAVE_LEG_M / len
        g = { X[1] + dx * k, X[2] + dy * k, (X[3] or 0) + ((g[3] or 0) - (X[3] or 0)) * k }
      end
      cmd.goal = g
    end
    return cmd
  end

  -- Asleep: only a reading, a noise that wakes or a blow reaches it. It
  -- rises, and goes to what woke it by its round.
  if st.mode == "sleep" or st.mode == "wake" then
    local woke = sense.wake or (sense.hurt == true and Pl) or (sense.noise and C.WAKES[sense.noiseKind or ""] and sense.noise) or nil
    if woke then st.noiseAt = C.clampToEdge(def, level, woke, kind) end
    if st.mode == "sleep" then
      if not woke then return { speed = 0 } end
      enter(st, "wake")
      return { speed = 0, wake = true }
    end
    st.timer = st.timer + dt
    if st.timer >= stat("wakeSeconds") then
      enter(st, "investigate")
      st.way = C.wayRound(def, st.patrolId, X, st.noiseAt)
    end
    return { speed = 0 }
  end
  st.quiet = st.quiet and st.quiet > dt and st.quiet - dt or nil

  -- One already after them sees a crouched Surveyor as far as a standing one.
  local low = sense.crouched == true and st.mode ~= "pursue" and st.mode ~= "attack" and st.mode ~= "roar"
  local seen = Pl ~= nil and C.sees(def, level, X, sense.heading or 0, Pl, sense.clear, kind, low)
  -- In a hiding place (domain/hide.lua) nothing can go to them; one that hunts
  -- comes to a gap, and its blow goes in as far as it reaches.
  local hide = Pl ~= nil and not sense.protected and H.at(def, Pl) or nil
  local reachable = Pl ~= nil and not sense.protected and not hide and not C.beyondEdge(def, level, Pl, kind)
  local inReach = Pl ~= nil and (reachable or hide ~= nil) and sense.clear ~= false and S.distH(X, Pl) <= (stat("reachM") or common.attackReachM)
  -- Damage from a reachable player reveals where they are, seen or not.
  -- Nor does one of a pack lose them by going round them (C.packSide).
  local close = sense.turn ~= nil and st.mode == "pursue" and Pl ~= nil and sense.clear == true
                and S.distH(X, Pl) <= C.PACK_CLOSE_M
  -- And a cockroach never loses them again, whatever lies between
  -- (specs/bestiary.md#the-cockroach); in the attack it goes for the nearest.
  local relentless = kind == "cockroach" and not st.raiderId and (st.mode == "pursue" or st.mode == "attack")
  local aware = seen or ((reachable or hide ~= nil) and (sense.hurt == true or close or relentless))
  -- A blind kind goes by the steps it feels: to where the last one fell.
  local felt = stat("touchM") ~= nil and sense.noise ~= nil
               and S.distH(sense.noise, def.clearing.centerM) > def.clearing.radiusM
  st.feltT = felt and 0 or st.feltT and st.feltT + dt or nil
  local cmd = { speed = stat("patrolMps") or common.patrolMps }
  st.timer = st.timer + dt

  -- Reactions shared by the calm modes: a seen reachable player, damage from
  -- an unprotected player, a noise.
  local calm = st.mode == "patrol" or st.mode == "investigate" or st.mode == "search" or st.mode == "raid"
  if st.mode == "raid" and sense.hurt ~= true and (sense.busy or (sense.target and Pl
      and S.distH(X, Pl) > def.attack.creatures.drawM)) then
    calm = false
  end
  if calm and aware and (reachable or hide and (sense.hurt == true or inReach or relentless)) then
    startPursuit(st, Pl)
    cmd.sighted, cmd.call = true, true
    if stat("roarSeconds") and not st.quiet then
      st.mode, st.quiet = "roar", C.ROAR_AGAIN_S
      cmd.roar, cmd.face = true, true
      return cmd
    end
  elseif calm and sense.wake then
    enter(st, "investigate")
    st.noiseAt = C.clampToEdge(def, level, sense.wake, kind)
    st.way = C.wayRound(def, st.patrolId, X, st.noiseAt)
  elseif calm and sense.called and reachable then
    startPursuit(st, Pl)
  elseif calm and felt then
    cmd.sighted, cmd.call = true, true
    startPursuit(st, C.clampToEdge(def, level, sense.noise, kind))
  elseif felt then
    st.lastSeen = C.clampToEdge(def, level, sense.noise, kind)
  elseif calm and sense.noise and st.mode ~= "investigate"
      and S.distH(sense.noise, def.clearing.centerM) > def.clearing.radiusM then
    -- Noises made inside the refuge are ignored.
    enter(st, "investigate")
    st.noiseAt = C.clampToEdge(def, level, sense.noise, kind)
  end

  -- A creature of the attack goes for whoever is nearest: after the Surveyor,
  -- it turns back to a person nearer than they are, unless they stand within
  -- drawM of it or have hit it in the last grudgeSeconds.
  if st.raiderId then
    st.grudge = sense.hurt and def.attack.creatures.grudgeSeconds or math.max(0, (st.grudge or 0) - dt)
    if (st.mode == "pursue" or st.mode == "search" or st.mode == "investigate") and sense.target and st.grudge <= 0
        and not (Pl and S.distH(X, Pl) <= def.attack.creatures.drawM) then
      enter(st, "raid")
    end
  end

  if st.mode == "roar" then
    if aware then st.lastSeen = copy3(Pl) end
    cmd.face = Pl ~= nil
    if st.timer >= stat("roarSeconds") then startPursuit(st, st.lastSeen) end
    return cmd
  end

  if not hide or calm then st.gap, st.waited, st.atGap = nil, nil, nil end
  if st.mode == "pursue" then
    if Pl ~= nil and sense.protected then
      startRetreat(def, st, X, sense.hidden)
    elseif hide and (aware or st.lastSeen and H.inside(hide, st.lastSeen, H.BY_M)) then
      -- They went in, and it saw them go or is after them there.
      if aware then st.lastSeen = copy3(Pl) end
      if inReach and seen and kind ~= "cricket" and kind ~= "fly" then return strikeFrom(cmd, st, X, Pl, sense) end
      local gap = H.gapFor(hide, st.lastSeen, st.gap, #(sense.before or {}) % 2 == 1)
      if gap ~= st.gap then st.gap, st.atGap = gap, nil end
      local at = H.gap(hide, gap, stat("standM") or H.STAND_M)
      st.atGap = st.atGap or reached(st, X, at, dt)
      if not st.atGap then
        cmd.goal, cmd.speed = route(def, level, X, at, kind), stat("pursueMps")
        return cmd
      end
      st.waited = (st.waited or 0) + dt
      if relentless or st.waited < (stat("gapSeconds") or H.WAIT_SECONDS) then
        cmd.face, cmd.gap = true, true
        return cmd
      end
      startSearch(st, X)
    elseif aware then
      st.lastSeen = copy3(Pl)
      st.stallAt, st.stallT = nil, 0
      st.bestD, st.bestT = nil, 0
      local side = sense.turn ~= nil and reachable and C.packSide(X, Pl, sense.before or {}) or nil
      if side and S.distH(side, C.clampToEdge(def, level, side, kind)) > 0.1 then side = nil end
      local within = inReach
      if kind == "cricket" and reachable then
        enter(st, "attack")
        cmd.windup, cmd.face = true, true
        return cmd
      elseif kind == "fly" and reachable and S.distH(X, Pl) <= stat("nearM") then
        cmd.face = true
        return cmd
      elseif kind == "fly" then
        within = false
      end
      if not side then
        st.settle = 0
      elseif within then
        st.settle = (st.settle or 0) + dt
        if st.settle > C.PACK_SETTLE_S then side = nil end
      end
      if side then
        cmd.goal, cmd.speed = side, within and common.patrolMps * C.PACK_HURRY or stat("pursueMps")
        return cmd
      end
      if within then return strikeFrom(cmd, st, X, Pl, sense) end
      local goal = C.clampToEdge(def, level, Pl, kind)
      if not reachable and S.distH(X, goal) <= C.ARRIVE_M then
        -- Stopped at the edge with the target beyond it: unreachable.
        startSearch(st, X)
      else
        cmd.goal, cmd.speed = route(def, level, X, goal, kind), stat("pursueMps")
        return cmd
      end
    else
      -- Sight lost: run on to where the player was last seen, or as near to
      -- it as it gets (another of its pack may stand there), then search. One
      -- of the attack hit a moment ago (st.grudge) does not give up for being
      -- held on the way.
      local at = st.lastSeen and C.clampToEdge(def, level, st.lastSeen, kind) or X
      if reached(st, X, at, dt) and (S.distH(X, at) <= C.ARRIVE_M or (st.grudge or 0) <= 0) then
        startSearch(st, X)
      else
        cmd.goal, cmd.speed = route(def, level, X, at, kind), stat("pursueMps")
        return cmd
      end
    end
  end

  if st.mode == "attack" then
    if st.phase == "air" then
      -- It comes down where it meant to, whatever the player has done since.
      local leap = st.leap
      if st.timer >= stat("leapSeconds") - 1e-6 then
        local down = S.distH(X, leap.to) <= C.LEAP_LAG_M and leap.to or X
        cmd.strike = Pl ~= nil and reachable and S.distH(down, Pl) <= stat("leapHitM")
        st.phase, st.timer, st.leap = "recover", 0, nil
      else
        cmd.leap = { to = leap.to, speed = math.min(leap.speed, (leap.length - leap.done) / dt) }
        leap.done = leap.done + cmd.leap.speed * dt
      end
      return cmd
    elseif Pl ~= nil and sense.protected then
      startRetreat(def, st, X, sense.hidden)
    elseif st.phase == "recover" then
      if st.timer >= stat("recoverySeconds") then
        if (reachable or hide) and (seen or relentless) then
          startPursuit(st, Pl)
        elseif st.feltT and st.feltT < stat("recoverySeconds") and st.lastSeen then
          startPursuit(st, st.lastSeen)
        else
          startSearch(st, st.lastSeen and C.clampToEdge(def, level, st.lastSeen, kind) or X)
        end
      else
        -- A cricket turns to the player as it rests, near and in the open:
        -- one who stepped aside is out of its sight otherwise, two metres off.
        cmd.face = kind == "cricket" and reachable and sense.clear == true and S.distH(X, Pl) <= stat("leapM") or nil
        return cmd
      end
    elseif kind == "cricket" then
      if aware then st.lastSeen = copy3(Pl) end
      if st.timer < stat("windupSeconds") then
        cmd.face = true
        return cmd
      end
      local to, length = C.leapTo(def, level, X, st.lastSeen or X, stat("leapM"))
      local speed = length / stat("leapSeconds")
      st.phase, st.timer = "air", 0
      st.leap = { to = to, speed = speed, length = length, done = speed * dt }
      cmd.leap = { to = to, speed = speed, start = true }
      return cmd
    elseif st.timer >= stat("windupSeconds") then
      -- The blow lands now; a player who dodged out of reach is missed.
      -- A blow with a side to it lands only on who is before the creature.
      cmd.strike = inReach and (not stat("strikeDeg")
        or math.abs(turnBetween(sense.heading or 0, bearingOf(X, Pl))) <= stat("strikeDeg"))
      cmd.sting = cmd.strike and kind == "bee" or nil
      st.phase, st.timer = "recover", 0
      return cmd
    else
      return cmd
    end
  end

  if st.mode == "retreat" then
    local node = def.layout.retreatNodesM[st.retreat]
    if reached(st, X, node, dt) then
      startSearch(st, nil)
    else
      cmd.goal = route(def, level, X, node, kind)
      return cmd
    end
  end

  if st.mode == "investigate" and st.way then
    if #st.way > 0 and reached(st, X, st.way[1], dt) then table.remove(st.way, 1) end
    if #st.way > 0 then
      cmd.goal = route(def, level, X, st.way[1], kind)
      return cmd
    end
    st.way = nil
  end
  if st.mode == "investigate" then
    if reached(st, X, st.noiseAt, dt) then
      startSearch(st, nil)
    else
      cmd.goal = route(def, level, X, st.noiseAt, kind)
      return cmd
    end
  end

  if st.mode == "search" then
    if st.searchAt and not reached(st, X, st.searchAt, dt) then
      cmd.goal = route(def, level, X, st.searchAt, kind)
      st.timer = 0 -- the search time starts on arrival
      return cmd
    end
    st.searchAt = nil
    if st.timer < stat("searchSeconds") then return cmd end
    if st.raiderId then
      enter(st, "raid")
    else
      enter(st, "patrol")
      st.node = C.nearestNode(def, st.patrolId, X)
    end
  end

  if st.mode == "raid" then
    -- The one it goes for, else the Surveyor (where it can reach them: the
    -- refuge's edge when they are protected).
    local goal = not sense.busy and (sense.target or (Pl and C.clampToEdge(def, level, Pl, kind))) or nil
    if goal and S.distH(X, goal) > C.ARRIVE_M then
      cmd.goal, cmd.speed = route(def, level, X, goal, kind), C.raidMps(def, level, kind)
    end
    return cmd
  end

  if st.mode == "patrol" then
    local nodes = patrol(def, st.patrolId).nodesM
    local first, before, off = P.pack(def, st.patrolId)
    if first and before > 0 and sense.lead then
      -- Its place by the first of the pack, which finds the way.
      local h = math.rad(sense.lead.heading)
      local ux, uy = math.sin(h), math.cos(h)
      local px, py = sense.lead.at[1] + off[1], sense.lead.at[2] + off[2]
      local node = nodes[C.leadNode(patrol(def, first).nodesM, sense.lead) or 0]
      local goal, pace
      st.led = true
      if node and math.abs((px - X[1]) * uy - (py - X[2]) * ux) <= C.PACK_LINE_M then
        local behind = (px - X[1]) * ux + (py - X[2]) * uy
        goal, pace = node, 1 + behind / (behind > 0 and C.PACK_AHEAD_M or C.PACK_EASE_M)
      else
        goal = C.clampToEdge(def, level, { px + ux * C.PACK_AHEAD_M, py + uy * C.PACK_AHEAD_M, sense.lead.at[3] or 0 }, kind)
        pace = S.distH(X, goal) / C.PACK_AHEAD_M
      end
      if pace > C.PACK_STAND_M / C.PACK_AHEAD_M and S.distH(X, goal) > C.PACK_STAND_M then
        cmd.goal = route(def, level, X, goal, kind)
        cmd.speed = cmd.speed * math.min(C.PACK_HURRY, pace)
      end
      return cmd
    elseif st.led then
      -- The first is gone or busy: on along its own loop.
      st.led, st.node = nil, C.nearestNode(def, st.patrolId, X)
    end
    if reached(st, X, nodes[st.node], dt) then st.node = st.node % #nodes + 1 end
    cmd.goal = route(def, level, X, nodes[st.node], kind)
  end
  -- Otherwise a mode entered this step (a pursuit after recovery) stands
  -- still until the next step.
  return cmd
end

function C.step(def, level, st, sense, dt)
  local cmd = step(def, level, st, sense, dt)
  local X, Pl = sense.X, sense.player
  local near = Pl ~= nil and S.distH(X, Pl) or math.huge
  local room = C.ROOM_M + (st.backing and C.ROOM_PAST_M or 0)
  st.backing = nil
  local stands = not cmd.goal and not cmd.windup and not cmd.leap and (st.mode == "pursue" or st.mode == "attack" and st.phase == "recover")
  if stands and near < room and near > 1e-6 and not sense.protected then
    local k = room / near
    local to = { Pl[1] + (X[1] - Pl[1]) * k, Pl[2] + (X[2] - Pl[2]) * k, X[3] or 0 }
    -- Never into the light.
    if not C.beyondEdge(def, level, to, C.kind(def, st)) then
      st.backing, cmd.back, cmd.face, cmd.speed = true, true, true, C.BACK_MPS
    end
  end
  return cmd
end

-- The threat cue each species gives (C2.4, specs/quarry.md#crooked-winged-mutants):
-- the crooked-winged mutant rattles its wings on sighting the Surveyor and
-- in each attack's wind-up, a sound heard before it is seen. The ant gives
-- none. C7.4: the termite answers a step it feels with a roll of knocks, and
-- the cockroach hisses as the wasp rattles. C7.7: the Rhinoceros Bug roars at
-- who it sees, and snorts before a blow. Returns the cue for this step's
-- command, or nil.
C.CUES = { ["winged-mutant"] = "RATTLE", termite = "ROLL", cockroach = "HISS", ["rhinoceros-bug"] = "ROAR" }

function C.cue(def, patrolId, cmd, species)
  local cue = C.CUES[species or P.species(def, patrolId)]
  if cue == "ROAR" then return cmd.roar and "ROAR" or cmd.windup and "SNORT" or nil end
  if cue and (cmd.sighted or (cmd.windup and cue ~= "ROLL")) then return cue end
  return nil
end

return C
