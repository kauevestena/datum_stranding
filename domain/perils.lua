-- Difficulty, traps, the hunch and sunlight tolerance (specs/difficulty.md,
-- specs/encounter-tuning.md). Pure functions over plain data.
local S = require("domain.survey")
local Bestiary = require("domain.fixtures.bestiary")

local P = {}

P.LEVELS = { "easy", "medium", "hard", "survival" }
local LEVEL_RANK = { easy = 1, medium = 2, hard = 3, survival = 4 }

function P.levelRank(level) return LEVEL_RANK[level] end

function P.isLevel(level) return LEVEL_RANK[level] ~= nil end

-- Lowest level by rank among those with positive seconds in a timeline.
function P.lowestLevel(timeline, current)
  for _, level in ipairs(P.LEVELS) do
    if (timeline[level] or 0) > 0 then return level end
  end
  return current
end

-- Patrol IDs active at a level: patrols whose minDifficulty is at or below
-- the level, in fixture order. Easy has none.
function P.population(def, level)
  local ids = {}
  if def.encounter.difficulties[level].creatures == 0 then return ids end
  for _, patrol in ipairs(def.layout.patrols) do
    if LEVEL_RANK[patrol.minDifficulty] <= LEVEL_RANK[level] then ids[#ids + 1] = patrol.id end
  end
  return ids
end

-- The species of patrol `patrolId`: its own, else the encounter's common one,
-- else the mutant ant (specs/quarry.md#crooked-winged-mutants).
function P.species(def, patrolId)
  for _, patrol in ipairs(def.layout.patrols) do
    if patrol.id == patrolId and patrol.species then return patrol.species end
  end
  local common = def.encounter.creatureCommon
  return common and common.species or "mutant-ant"
end

-- The pack a patrol belongs to (specs/bestiary.md#the-ant): its first
-- creature's patrol ID, how many of the pack come before it (0 for the first)
-- and the offset of its loop from the first one's, east and north in metres.
-- Nil when it walks alone.
function P.pack(def, patrolId)
  local first, own, n, members = nil, nil, 0, 0
  for _, p in ipairs(def.layout.patrols) do if p.id == patrolId then own = p end end
  if not own then return nil end
  local firstId = own.pack or own.id
  for _, p in ipairs(def.layout.patrols) do
    if p.id == firstId then first = p end
    if p.pack == firstId then
      members = members + 1
      if p.id == patrolId then n = members end
    end
  end
  if members == 0 or not first then return nil end
  return firstId, n, { own.nodesM[1][1] - first.nodesM[1][1], own.nodesM[1][2] - first.nodesM[1][2] }
end

-- Which of its kind's looks a creature has (specs/bestiary.md#how-they-look),
-- 1 to `looks`, from its patrol's or its raider's ID alone: the same after a
-- save, a restore or a return. The creatures of a pack take them in turn.
-- It changes nothing but the look.
P.LOOKS = 3
function P.look(def, id)
  local n = 0
  local firstId, order = P.pack(def, id)
  for c in tostring(firstId or id):gmatch(".") do n = (n * 31 + c:byte()) % 65521 end
  return (n + (order or 0)) % P.LOOKS + 1
end

-- One of a creature's numbers at a level (specs/bestiary.md): the mission's
-- own for its kind when the level has one (mission 1's slow ants, the ants
-- and wasps of mission 9's attack), else its kind's, else what every kind
-- shares at that level, the mission's own first. Without a species, only what
-- is shared. nil on a level without creatures.
function P.stat(def, level, species, key)
  local own = def.encounter.difficulties[level]
  local mine = species and own.kinds and own.kinds[species]
  if mine and mine[key] ~= nil then return mine[key] end
  local kind = species and Bestiary.kinds[species]
  local row = kind and kind[level]
  if row and row[key] ~= nil then return row[key] end
  if own[key] ~= nil then return own[key] end
  local common = Bestiary.common[level]
  return common and common[key]
end

-- Creatures to remove (highest patrol ID first) and add when the level changes.
function P.populationChange(def, from, to)
  local before, after = {}, {}
  for _, id in ipairs(P.population(def, from)) do before[id] = true end
  for _, id in ipairs(P.population(def, to)) do after[id] = true end
  local remove, add = {}, {}
  for _, patrol in ipairs(def.layout.patrols) do
    if before[patrol.id] and not after[patrol.id] then remove[#remove + 1] = patrol.id end
    if after[patrol.id] and not before[patrol.id] then add[#add + 1] = patrol.id end
  end
  table.sort(remove, function(a, b) return a > b end)
  return { remove = remove, add = add }
end

-- Where a creature added by a level change appears (specs/difficulty.md):
-- a spawn node at least spawnMinDistanceM from the player at X and out of
-- the player's line of sight (visible[i] true when node i is seen), and not
-- taken by another creature added in the same change (taken[i]). Of those,
-- the one nearest the creature's patrol (patrolNodes, its nodesM), so it
-- joins its patrol after a short walk; without patrolNodes, the first.
-- nil when none qualifies: the caller retries each second.
function P.spawnNode(def, X, visible, taken, patrolNodes)
  local minD = def.encounter.creatureCommon.spawnMinDistanceM
  local best, bestD = nil, nil
  for i, n in ipairs(def.layout.spawnNodesM) do
    local dx, dy = n[1] - X[1], n[2] - X[2]
    if math.sqrt(dx * dx + dy * dy) >= minD and not (visible and visible[i]) and not (taken and taken[i]) then
      if not patrolNodes then return i end
      local d = math.huge
      for _, q in ipairs(patrolNodes) do d = math.min(d, S.distH(n, q)) end
      if not bestD or d < bestD then best, bestD = i, d end
    end
  end
  return best
end

-- Trap selection: Park-Miller generator driving a partial Fisher-Yates
-- shuffle over the candidate sites in fixture order. Every intermediate value
-- stays below 2^47, so doubles compute it exactly.
local MODULUS = 2147483647

function P.selectTraps(def, epoch, k)
  local trap = def.encounter.trap
  local x = ((trap.seedSalt + epoch * trap.epochMultiplier) % (MODULUS - 1)) + 1
  local a = {}
  for i, site in ipairs(def.layout.trapSites) do a[i] = site.id end
  local n = #a
  local selected = {}
  for i = 1, k do
    x = (x * 16807) % MODULUS
    local j = i + (x % (n - i + 1))
    a[i], a[j] = a[j], a[i]
    selected[i] = a[i]
  end
  return selected
end

local function trapSite(def, id)
  for _, site in ipairs(def.layout.trapSites) do
    if site.id == id then return site end
  end
  return nil
end

-- The trap triggered at X, if any (horizontal distance within the trigger radius).
function P.trapTriggered(def, X, armedIds)
  local r = def.encounter.trap.triggerRadiusM
  for _, id in ipairs(armedIds) do
    if S.distH(X, trapSite(def, id).centerM) <= r then return id end
  end
  return nil
end

-- Whether a point lies inside a horizontal view cone: seen from eye (ENU)
-- facing yaw (radians, 0 north, pi/2 east), within halfRad of the facing
-- either way. A point within nearM of the eye is always inside, whichever
-- way the camera looks: the player would catch it at the edge of sight.
-- The engine adds the line of sight (scripts/datum/player.lua).
function P.inViewCone(eye, yaw, halfRad, X, nearM)
  local dx, dy = X[1] - eye[1], X[2] - eye[2]
  local d = math.sqrt(dx * dx + dy * dy)
  if d <= (nearM or 0) then return true end
  local fx, fy = math.sin(yaw), math.cos(yaw)
  return (dx * fx + dy * fy) / d >= math.cos(halfRad)
end

-- Hunch update for one simulation sample. lit: table trapId -> true for traps
-- whose warning has fired and not re-armed (mutated in place).
-- velocityEN: horizontal velocity {east, north} in m/s.
-- Returns the list of traps that fired this update and the trap to display
-- (closest lit trap by distance to its trigger edge), with its s value.
function P.hunchUpdate(def, lit, X, velocityEN, armedIds)
  local cfg = def.encounter.hunch
  local r = def.encounter.trap.triggerRadiusM
  local fired, shown, shownS = {}, nil, nil
  for _, id in ipairs(armedIds) do
    local c = trapSite(def, id).centerM
    local dx, dy = c[1] - X[1], c[2] - X[2]
    local dist = math.sqrt(dx * dx + dy * dy)
    local s = dist - r
    local v = 0
    if dist > 0 then v = (velocityEN[1] * dx + velocityEN[2] * dy) / dist end
    local threshold = cfg.minWarnDistanceM
    if v * cfg.warnSecondsAhead > threshold then threshold = v * cfg.warnSecondsAhead end
    if lit[id] then
      -- Re-arm only beyond both the re-arm distance and the current warning
      -- distance, so a running approach (warning at 5 m) stays lit.
      if s > cfg.rearmDistanceM and s > threshold then lit[id] = nil end
    elseif s <= threshold then
      lit[id] = true
      fired[#fired + 1] = id
    end
    if lit[id] and (shownS == nil or s < shownS) then shown, shownS = id, s end
  end
  return fired, shown, shownS
end

-- Sunlight: refuge (horizontal) is the clearing's level, the bright ring
-- its penumbra level. Elsewhere the last listed shade region containing X
-- gives its level (a woodlot in a sunlit field), and the rest of the ground
-- has the definition's default.
local function sunRank(def, level)
  for i, l in ipairs(def.sunLevels) do
    if l == level then return i end
  end
  error("unknown sun level " .. tostring(level))
end

-- The sunlight of the ground at X apart from the clearing: the default level,
-- or that of the last shade region holding X.
function P.groundSunLevel(def, X)
  local level = def.defaultSunLevel
  for _, r in ipairs(def.shadeRegions or {}) do
    if S.inPolygon(X[1], X[2], r.polygonEN) then level = r.sunLevel end
  end
  return level
end

function P.sunLevelAt(def, X)
  local c = def.clearing
  local d = S.distH(X, c.centerM)
  if d <= c.radiusM then return c.sunLevel end
  if d <= c.penumbraRadiusM then return c.penumbraSunLevel end
  return P.groundSunLevel(def, X)
end

-- Whether a creature of this difficulty level may stand at X. species: its
-- kind, as some endure more light than the others (C7.4), or nil for what
-- they share.
function P.creatureMayEnter(def, level, X, species)
  local tolerance = P.stat(def, level, species, "sunTolerance")
  if tolerance == nil then return false end
  return sunRank(def, P.sunLevelAt(def, X)) <= sunRank(def, tolerance)
end

function P.sunRank(def, level) return sunRank(def, level) end

return P
