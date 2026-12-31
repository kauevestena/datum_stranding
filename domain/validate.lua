-- Mission definition validation. Fails before play, naming the field.
local Sky = require("domain.sky")
local S = require("domain.survey")
local P = require("domain.perils")
local C = require("domain.creature")
local Hide = require("domain.hide")
local T = require("domain.teaching")
local Bestiary = require("domain.fixtures.bestiary")

local V = {}

-- The creature species a patrol may name: the kinds of the bestiary that are
-- built (specs/bestiary.md, specs/fixtures/bestiary.json).
V.SPECIES = {}
for name in pairs(Bestiary.kinds) do V.SPECIES[name] = true end
-- What a creature needs to be met, at each level that has any.
V.CREATURE_STATS = { "creatureHealth", "hitDamage", "pursueMps", "sightM", "windupSeconds", "recoverySeconds", "searchSeconds",
  "packGapSeconds" }
-- And what the kinds with a way of their own need besides (domain/creature.lua).
V.KIND_STATS = { cricket = { "leapM", "leapSeconds", "leapHitM" }, fly = { "patrolMps", "smellM", "nearM" },
  termite = { "feelRunM", "feelWalkM", "feelCrouchM", "feelNearM", "touchM" }, cockroach = { "patrolMps" },
  ["rhinoceros-bug"] = { "patrolMps", "gapSeconds", "reachM", "standM", "strikeDeg", "hearsShotM", "wakeSeconds", "roarSeconds" } }
V.HARMLESS_CLEAR_M = 10      -- the nearest a harmless one's place may be to a mark
-- The harmless ones' numbers, the same on every level (domain/harmless.lua).
V.HARMLESS_STATS = {
  mantis = { "seesM", "danceM", "nearM", "leaveM", "leapM", "leapSeconds", "swaySeconds", "comeMps", "awayMps" },
  butterfly = { "creatureHealth", "limpMps", "restSeconds", "lamentSeconds" },
}
-- The truths a truth mission may show (specs/world-and-story.md#campaign).
V.TRUTHS = { outsiders = true, waking = true, contradictions = true }

-- The shared table itself (specs/fixtures/bestiary.json): each kind complete
-- at every level that can have creatures. Returns ok, errors.
function V.validateBestiary(b)
  local errs = {}
  for name, kind in pairs(type(b) == "table" and b.kinds or {}) do
    local levels = { "medium", "hard", "survival" }
    if type(kind) == "table" and kind.easy then levels[#levels + 1] = "easy" end      -- C7.7: the one kind that is there on Easy too
    for _, level in ipairs(levels) do
      local keys = {}
      for _, list in ipairs({ V.CREATURE_STATS, V.KIND_STATS[name] or {} }) do
        for _, key in ipairs(list) do keys[#keys + 1] = key end
      end
      for _, key in ipairs(keys) do
        local x = kind[level] and kind[level][key]
        if x == nil then x = b.common and b.common[level] and b.common[level][key] end
        if type(x) ~= "number" or x <= 0 or x == math.huge then
          errs[#errs + 1] = ("kinds.%s.%s.%s: expected a positive number"):format(tostring(name), level, key)
        end
      end
    end
  end
  if type(b) ~= "table" or type(b.kinds) ~= "table" or next(b.kinds) == nil then errs[#errs + 1] = "kinds: none" end
  for _, key in ipairs({ "walkMps", "noiseM", "sightFactor", "eyeM" }) do
    local v = type(b) == "table" and type(b.crouch) == "table" and b.crouch[key]
    if type(v) ~= "number" or v <= 0 or v == math.huge then errs[#errs + 1] = "crouch." .. key .. ": expected a positive number" end
  end
  for name, keys in pairs(V.HARMLESS_STATS) do
    local own = type(b) == "table" and type(b.harmless) == "table" and b.harmless[name] or {}
    for _, key in ipairs(keys) do
      if type(own[key]) ~= "number" or own[key] <= 0 or own[key] == math.huge then
        errs[#errs + 1] = ("harmless.%s.%s: expected a positive number"):format(name, key)
      end
    end
  end
  table.sort(errs)
  return #errs == 0, errs
end

local function isFinite(x) return type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge end

local function triple(errs, field, t)
  if type(t) ~= "table" or #t ~= 3 or not (isFinite(t[1]) and isFinite(t[2]) and isFinite(t[3])) then
    errs[#errs + 1] = field .. ": expected a finite [east, north, up] triple"
    return false
  end
  return true
end

local function positive(errs, field, x)
  if not isFinite(x) or x <= 0 then errs[#errs + 1] = field .. ": expected a positive number" return false end
  return true
end

local function coverClass(errs, field, c)
  if c ~= 0 and c ~= 1 and c ~= 2 then errs[#errs + 1] = field .. ": unknown cover class " .. tostring(c) end
end

-- The spoof's drift, hint and standing still, and the filter's check
-- (domain/spoof.lua), under the field prefixes fs and ff: a true peak whose
-- band on every level lies within the sweep.
local function spoofRules(errs, fs, sp, ff, fl)
  if type(sp) ~= "table" then errs[#errs + 1] = fs .. ": required" sp = {} end
  for _, k in ipairs({ "driftMps", "maxOffsetM", "hintSeconds", "stillSeconds", "stillMps" }) do
    positive(errs, fs .. "." .. k, sp[k])
  end
  if not (isFinite(sp.bearingDeg) and sp.bearingDeg >= 0 and sp.bearingDeg < 360) then
    errs[#errs + 1] = fs .. ".bearingDeg: expected degrees from 0 to under 360"
  end
  if type(fl) ~= "table" then errs[#errs + 1] = ff .. ": required" fl = {} end
  positive(errs, ff .. ".sweepSeconds", fl.sweepSeconds)
  positive(errs, ff .. ".retrySeconds", fl.retrySeconds)
  local peak = fl.truePeak
  if not (isFinite(peak) and peak > 0 and peak < 1) then
    errs[#errs + 1] = ff .. ".truePeak: expected a share of the sweep between 0 and 1"
    peak = nil
  end
  for _, level in ipairs(P.LEVELS) do
    local b = type(fl.band) == "table" and fl.band[level] or nil
    local f = ff .. ".band." .. level
    if not (isFinite(b) and b > 0 and b < 1) then
      errs[#errs + 1] = f .. ": expected a share of the sweep between 0 and 1"
    elseif peak and (peak - b / 2 < 0 or peak + b / 2 > 1) then
      errs[#errs + 1] = f .. ": the band runs off the sweep"
    end
  end
end

-- Returns true, or false and the list of errors (first is the most useful).
function V.validate(def)
  local errs = {}
  local function need(cond, msg) if not cond then errs[#errs + 1] = msg end end

  need(def.schemaVersion == 1, "schemaVersion: unsupported version " .. tostring(def.schemaVersion))
  need(type(def.missionId) == "string" and def.missionId ~= "", "missionId: required")
  need(type(def.frameId) == "string" and def.frameId ~= "", "frameId: required")
  triple(errs, "spawnM", def.spawnM)
  triple(errs, "checkpointSpawnM", def.checkpointSpawnM)
  triple(errs, "clearing.centerM", def.clearing.centerM)
  positive(errs, "clearing.radiusM", def.clearing.radiusM)
  need(isFinite(def.clearing.penumbraRadiusM) and def.clearing.penumbraRadiusM > def.clearing.radiusM,
       "clearing.penumbraRadiusM: must exceed clearing.radiusM")

  local b = def.base
  triple(errs, "base.markM", b.markM)
  triple(errs, "base.registeredM", b.registeredM)
  for _, k in ipairs({ "installRadiusM", "setupRadiusM", "setupSeconds", "submitRadiusM", "rangeM" }) do
    positive(errs, "base." .. k, b[k])
  end
  for _, k in ipairs({ "targetRadiusM", "occupyRadiusM", "dwellSeconds", "antennaHeightM" }) do
    positive(errs, "rover." .. k, def.rover[k])
  end
  need(def.rover.occupyRadiusM <= def.rover.targetRadiusM, "rover.occupyRadiusM: must not exceed rover.targetRadiusM")
  -- The sky (domain/sky.lua).
  local sky = type(def.sky) == "table" and def.sky or {}
  need(type(sky.satellites) == "number" and sky.satellites % 1 == 0 and sky.satellites >= Sky.FEWEST
       and sky.satellites <= Sky.FULL, "sky.satellites: expected a whole number from 5 to 16")
  need(sky.season == nil or Sky.SEASONS[sky.season], "sky.season: expected spring or autumn")
  positive(errs, "timing.maxStepSeconds", def.timing.maxStepSeconds)

  local ids = {}
  for i, p in ipairs(def.points) do
    local f = "points[" .. i .. "]"
    need(type(p.id) == "string" and not ids[p.id], f .. ".id: missing or duplicate")
    ids[p.id] = true
    triple(errs, f .. ".markM", p.markM)
    coverClass(errs, f .. ".coverClass", p.coverClass)
    need(p.kind == "control" or p.kind == "boundary", f .. ".kind: expected control or boundary")
  end
  -- Mission 8's old line (domain/suspicion.lua): its marks, which the
  -- register does not list, its stations through them and the land it was
  -- moved in over.
  local su = def.suspicion
  if su ~= nil then
    need(type(su.kind) == "string" and su.kind ~= "", "suspicion.kind: required")
    need(def.truths ~= nil, "suspicion: needs truths to raise it")
    need(#su.points >= 1, "suspicion.points: expected a list")
    for i, p in ipairs(su.points) do
      local f = "suspicion.points[" .. i .. "]"
      need(type(p.id) == "string" and not ids[p.id], f .. ".id: missing or duplicate")
      ids[p.id] = true
      need(p.kind == su.kind, f .. ".kind: expected " .. tostring(su.kind))
      triple(errs, f .. ".markM", p.markM)
      coverClass(errs, f .. ".coverClass", p.coverClass)
      need(S.dist3(p.markM, b.markM) <= b.rangeM, f .. ": beyond the base's range")
      local onLine = false
      for _, m in ipairs(su.lineM) do if S.dist3(m, p.markM) < 0.001 then onLine = true end end
      need(onLine, f .. ": not on suspicion.lineM")
    end
    need(#su.lineM >= 2, "suspicion.lineM: expected two stations or more")
    need(#su.landEN >= 3, "suspicion.landEN: expected three corners or more")
    for _, k in ipairs({ "houses", "wells" }) do need(type(su[k]) == "number" and su[k] >= 0, "suspicion." .. k .. ": expected a count") end
  end
  local patch = def.obstructedPatch
  if patch then
    need(ids[patch.pointId], "obstructedPatch.pointId: unknown point " .. tostring(patch.pointId))
    positive(errs, "obstructedPatch.radiusM", patch.radiusM)
    coverClass(errs, "obstructedPatch.coverClass", patch.coverClass)
    local p = S.findPoint(def, patch.pointId)
    if p then
      need(S.distH(patch.centerM, p.markM) + patch.radiusM <= def.rover.occupyRadiusM,
           "obstructedPatch: must lie within the point's occupation tolerance")
    end
  end
  for i, r in ipairs(def.coverRegions or {}) do coverClass(errs, "coverRegions[" .. i .. "].coverClass", r.coverClass) end
  local sun = {}
  for _, l in ipairs(def.sunLevels or {}) do sun[l] = true end
  need(sun[def.defaultSunLevel], "defaultSunLevel: unknown sun level " .. tostring(def.defaultSunLevel))
  for i, r in ipairs(def.shadeRegions or {}) do
    local f = "shadeRegions[" .. i .. "]"
    need(sun[r.sunLevel], f .. ".sunLevel: unknown sun level " .. tostring(r.sunLevel))
    need(type(r.polygonEN) == "table" and #r.polygonEN >= 3, f .. ".polygonEN: expected at least three corners")
  end
  if def.teaching then
    local seen = {}
    for i, panel in ipairs(T.panels(def)) do
      local f = "teaching.panels[" .. i .. "]"
      need(type(panel.id) == "string" and panel.id:match("^[A-Z][A-Z_]*$") and not seen[panel.id],
           f .. ".id: missing, duplicate or not UPPER_CASE")
      seen[panel.id or ""] = true
      need(T.TRIGGERS[panel.trigger], f .. ".trigger: unknown trigger " .. tostring(panel.trigger))
      if panel.trigger == "NEAR_POINT" then
        need(ids[panel.pointId], f .. ".pointId: unknown point " .. tostring(panel.pointId))
      elseif panel.pointId ~= nil then
        need(ids[panel.pointId], f .. ".pointId: unknown point " .. tostring(panel.pointId))
      end
    end
    local nearBase = false
    for _, panel in ipairs(T.panels(def)) do nearBase = nearBase or panel.trigger == "NEAR_BASE" end
    if nearBase then positive(errs, "teaching.nearBaseM", def.teaching.nearBaseM) end
  end
  for i, id in ipairs(def.boundaryLine.pointIds) do
    need(ids[id], "boundaryLine.pointIds[" .. i .. "]: unknown point " .. tostring(id))
  end

  -- Difficulty and perils.
  local diffs = def.encounter.difficulties
  for name in pairs(diffs) do need(P.isLevel(name), "encounter.difficulties." .. tostring(name) .. ": unknown difficulty") end
  need(P.isLevel(def.encounter.defaultDifficulty), "encounter.defaultDifficulty: unknown difficulty")
  for _, level in ipairs(P.LEVELS) do
    local d = diffs[level]
    if d then
      need(#P.population(def, level) == d.creatures,
           "encounter.difficulties." .. level .. ".creatures: does not match the patrols for that level")
    end
  end
  local clearing = def.clearing
  local function outsideRing(field, at)
    need(S.distH(at, clearing.centerM) > clearing.penumbraRadiusM, field .. ": inside the bright ring")
  end
  local common = def.encounter.creatureCommon or {}
  need(common.species == nil or V.SPECIES[common.species],
       "encounter.creatureCommon.species: unknown species " .. tostring(common.species))
  for _, patrol in ipairs(def.layout.patrols) do
    for j, n in ipairs(patrol.nodesM) do outsideRing("layout.patrols." .. patrol.id .. ".nodesM[" .. j .. "]", n) end
    need(patrol.species == nil or V.SPECIES[patrol.species],
         "layout.patrols." .. tostring(patrol.id) .. ".species: unknown species " .. tostring(patrol.species))
  end
  -- A pack (specs/bestiary.md#the-ant): written after its first ant, of its
  -- kind and levels, on the same loop moved two to five metres.
  local earlier = {}
  for _, patrol in ipairs(def.layout.patrols) do
    if patrol.pack ~= nil then
      local f, first = "layout.patrols." .. tostring(patrol.id) .. ".pack", earlier[patrol.pack]
      need(first ~= nil and first.pack == nil, f .. ": no such patrol before it, or one of a pack itself: " .. tostring(patrol.pack))
      if first then
        need(first.species == patrol.species and first.minDifficulty == patrol.minDifficulty, f .. ": not of the first one's species and level")
        local dx, dy = patrol.nodesM[1][1] - first.nodesM[1][1], patrol.nodesM[1][2] - first.nodesM[1][2]
        local same = #patrol.nodesM == #first.nodesM
        for j, n in ipairs(patrol.nodesM) do
          local m = first.nodesM[j]
          same = same and m ~= nil and math.abs(n[1] - m[1] - dx) < 1e-6 and math.abs(n[2] - m[2] - dy) < 1e-6
        end
        local d = math.sqrt(dx * dx + dy * dy)
        need(same and d >= 2 and d <= 5, f .. ": expected the first one's loop, moved 2 to 5 m")
      end
    end
    earlier[patrol.id] = patrol
  end
  -- Every creature of a level has its numbers there, and none is as fast as
  -- the Surveyor's run (specs/bestiary.md, BE02).
  for _, level in ipairs(P.LEVELS) do
    for _, id in ipairs(diffs[level] and P.population(def, level) or {}) do
      local species = P.species(def, id)
      local where = "creature " .. tostring(id) .. " (" .. tostring(species) .. ") on " .. level .. ": "
      for _, key in ipairs(V.CREATURE_STATS) do positive(errs, where .. key, P.stat(def, level, species, key)) end
      need(P.stat(def, level, species, "sunTolerance") ~= nil, where .. "sunTolerance: missing")
      local mps = P.stat(def, level, species, "pursueMps")
      need(not isFinite(mps) or mps < def.encounter.player.runMps, where .. "pursueMps: not below the player's run")
    end
  end
  -- The harmless ones (specs/bestiary.md): outside the refuge, off the marks,
  -- and with somewhere to go.
  local known = {}
  for _, patrol in ipairs(def.layout.patrols) do known[patrol.id] = true end
  for _, one in ipairs(def.layout.harmless or {}) do
    local f = "layout.harmless." .. tostring(one.id)
    need(type(one.id) == "string" and not known[one.id], f .. ": ID missing or taken")
    known[one.id or ""] = true
    need(V.HARMLESS_STATS[one.species], f .. ".species: unknown species " .. tostring(one.species))
    local key = one.species == "mantis" and "spotsEN" or "nodesEN"
    local at = one[key] or {}
    need(#at >= 2, f .. "." .. key .. ": expected two or more places")
    for j, n in ipairs(at) do
      local g = f .. "." .. key .. "[" .. j .. "]"
      local finite = isFinite(n[1]) and isFinite(n[2])
      need(finite, g .. ": expected finite east and north")
      if finite then
        outsideRing(g, n)
        for _, p in ipairs(def.points) do need(S.distH(n, p.markM) >= V.HARMLESS_CLEAR_M, g .. ": too near the mark " .. tostring(p.id)) end
      end
    end
  end
  for j, n in ipairs(def.layout.spawnNodesM) do outsideRing("layout.spawnNodesM[" .. j .. "]", n) end
  for j, n in ipairs(def.layout.retreatNodesM) do outsideRing("layout.retreatNodesM[" .. j .. "]", n) end

  local trap = def.encounter.trap
  positive(errs, "encounter.trap.disarmSeconds", trap.disarmSeconds)
  if positive(errs, "encounter.trap.disarmReachM", trap.disarmReachM) then
    need(trap.disarmReachM > trap.triggerRadiusM, "encounter.trap.disarmReachM: must exceed triggerRadiusM")
  end
  local ex = def.encounter.trap.exclusion
  local marks = {}
  for _, p in ipairs(def.points) do marks[#marks + 1] = p.markM end
  for _, p in ipairs(def.suspicion and def.suspicion.points or {}) do marks[#marks + 1] = p.markM end
  marks[#marks + 1] = b.markM
  local sites = def.layout.trapSites
  for i, t in ipairs(sites) do
    local f = "layout.trapSites." .. tostring(t.id)
    need(S.distH(t.centerM, clearing.centerM) >= ex.minFromClearingCenterM, f .. ": too close to the clearing")
    for _, m in ipairs(marks) do
      if S.distH(t.centerM, m) < ex.minFromMarkM then errs[#errs + 1] = f .. ": too close to a survey mark" break end
    end
    for j = i + 1, #sites do
      need(S.distH(t.centerM, sites[j].centerM) >= ex.minBetweenTrapsM, f .. ": too close to " .. sites[j].id)
    end
    outsideRing(f, t.centerM)
  end
  for _, k in ipairs(def.clues) do
    for _, m in ipairs(marks) do
      if S.dist3(k.positionM, m) < 4 then errs[#errs + 1] = "clues." .. k.id .. ": closer than 4 m to a survey mark" break end
    end
    for _, t in ipairs(sites) do
      if S.distH(k.positionM, t.centerM) < 4 then errs[#errs + 1] = "clues." .. k.id .. ": closer than 4 m to trap site " .. t.id break end
    end
  end

  -- The story stage (specs/watchpost.md): the crew's bodies, the drive's
  -- carrier among them, the hut and its terminal, the video's frames, the
  -- checkpoints by known points, and no creature path, spawn node or trap
  -- site near the bodies.
  local st = def.story
  if st ~= nil then
    need(type(st) == "table" and st.kind == "watchpost", "story.kind: unknown story " .. tostring(type(st) == "table" and st.kind))
    st = type(st) == "table" and st or {}
    need(type(st.crew) == "table" and #st.crew >= 1, "story.crew: expected a list")
    local crew = {}
    for i, c in ipairs(type(st.crew) == "table" and st.crew or {}) do
      local f = "story.crew[" .. i .. "]"
      need(type(c.id) == "string" and c.id ~= "" and not crew[c.id] and not ids[c.id],
           f .. ".id: missing, duplicate or a point's id")
      if triple(errs, f .. ".positionM", c.positionM) and type(c.id) == "string" then crew[c.id] = c.positionM end
    end
    need(crew[st.driveCarrierId] ~= nil, "story.driveCarrierId: not one of the crew")
    positive(errs, "story.discoverRadiusM", st.discoverRadiusM)
    triple(errs, "story.hutM", st.hutM)
    triple(errs, "story.terminalM", st.terminalM)
    need(type(st.videoFrames) == "table" and #st.videoFrames >= 1, "story.videoFrames: expected a list")
    need(type(st.loreId) == "string" and st.loreId ~= "", "story.loreId: required")
    -- The planted spoofer (specs/watchpost.md#the-planted-spoofer): its
    -- reach takes in a mark, which waits for the filter; it is no point's,
    -- crew member's or clue's.
    if st.spoofer ~= nil or st.spoof ~= nil or st.filter ~= nil then
      local sf = type(st.spoofer) == "table" and st.spoofer or {}
      need(type(st.spoofer) == "table", "story.spoofer: required with story.spoof")
      local taken = {}
      for _, k in ipairs(def.clues) do taken[k.id] = true end
      need(type(sf.id) == "string" and sf.id ~= "" and not ids[sf.id] and not crew[sf.id] and not taken[sf.id],
           "story.spoofer.id: missing, or a point's, crew member's or clue's id")
      need(type(sf.loreId) == "string" and sf.loreId ~= "" and sf.loreId ~= st.loreId,
           "story.spoofer.loreId: required, and not the story's own")
      if triple(errs, "story.spoofer.positionM", sf.positionM) and positive(errs, "story.spoofer.reachM", sf.reachM) then
        local within = false
        for _, p in ipairs(def.points) do
          if S.distH(p.markM, sf.positionM) <= sf.reachM then within = true end
        end
        need(within, "story.spoofer.reachM: takes in no survey mark")
        need(S.distH(def.base.markM, sf.positionM) > sf.reachM, "story.spoofer.reachM: takes in the base mark")
      end
      spoofRules(errs, "story.spoof", st.spoof, "story.filter", st.filter)
    end
    local cpSeen = { ENTRY = true, ACTIVE_BASE = true }
    for i, cp in ipairs(type(st.checkpoints) == "table" and st.checkpoints or {}) do
      local f = "story.checkpoints[" .. i .. "]"
      need(type(cp.id) == "string" and cp.id ~= "" and not cpSeen[cp.id], f .. ".id: missing, duplicate or a mission checkpoint's")
      if type(cp.id) == "string" then cpSeen[cp.id] = true end
      need((cp.afterPointIds ~= nil) ~= (cp.afterDrive == true), f .. ": expected afterPointIds or afterDrive")
      for j, id in ipairs(cp.afterPointIds or {}) do
        need(ids[id], f .. ".afterPointIds[" .. j .. "]: unknown point " .. tostring(id))
      end
    end
    if positive(errs, "story.creatureClearM", st.creatureClearM) then
      local clear = st.creatureClearM
      for id, at in pairs(crew) do
        for _, patrol in ipairs(def.layout.patrols) do
          local n = patrol.nodesM
          for j = 1, #n do
            if S.distToSegment(at, n[j], n[j % #n + 1]) < clear then
              errs[#errs + 1] = "story.crew." .. id .. ": patrol " .. tostring(patrol.id) .. " passes within story.creatureClearM"
              break
            end
          end
        end
        for j, s in ipairs(def.layout.spawnNodesM) do
          need(S.distH(at, s) >= clear, "story.crew." .. id .. ": layout.spawnNodesM[" .. j .. "] within story.creatureClearM")
        end
        for _, t in ipairs(sites) do
          need(S.distH(at, t.centerM) >= clear, "story.crew." .. id .. ": trap site " .. tostring(t.id) .. " within story.creatureClearM")
        end
      end
    end
  end

  -- The attack of the breach mission (specs/breach.md#the-attack, mission 9):
  -- the fence falls once given points are accepted; its gap and the bridge
  -- have their stated lengths; the houses' doors stand clear of the bright
  -- ring and of the survey marks; every group has a house and adults, and
  -- fits outside at once; every level has its creatures; there is a box near
  -- every door, and a first-aid kit; the beacon stands clear of every mark;
  -- the gap's posts are survey points; the checkpoints name known points or
  -- the charged beacon.
  local at = def.attack
  if at ~= nil then
    need(type(at) == "table" and at.kind == "breach", "attack.kind: unknown attack " .. tostring(type(at) == "table" and at.kind))
    at = type(at) == "table" and at or {}
    local function list(x) return type(x) == "table" and x or {} end
    local function count(field, x, from)
      need(isFinite(x) and x >= from and x % 1 == 0, field .. ": expected a whole number from " .. from)
    end
    need(#list(at.afterPointIds) >= 1, "attack.afterPointIds: expected a list")
    for j, id in ipairs(list(at.afterPointIds)) do
      need(ids[id], "attack.afterPointIds[" .. j .. "]: unknown point " .. tostring(id))
    end
    local function pair(field, ends, width)
      local okEnds = type(ends) == "table" and #ends == 2 and type(ends[1]) == "table" and type(ends[2]) == "table"
                     and isFinite(ends[1][1]) and isFinite(ends[1][2]) and isFinite(ends[2][1]) and isFinite(ends[2][2])
      need(okEnds, field .. ": expected two ends, each with east and north")
      if okEnds and isFinite(width) then
        need(math.abs(S.distH(ends[1], ends[2]) - width) <= 1e-6, field .. ": its ends are not " .. tostring(width) .. " m apart")
      end
    end
    positive(errs, "attack.breachWidthM", at.breachWidthM)
    pair("attack.breachEndsEN", at.breachEndsEN, at.breachWidthM)
    positive(errs, "attack.bridgeLengthM", at.bridgeLengthM)
    pair("attack.bridgeM", at.bridgeM, at.bridgeLengthM)
    triple(errs, "attack.fallenPostM", at.fallenPostM)
    positive(errs, "attack.sightRadiusM", at.sightRadiusM)
    positive(errs, "attack.surviveSeconds", at.surviveSeconds)
    count("attack.packRounds", at.packRounds, 1)
    need(type(at.loreId) == "string" and at.loreId ~= "", "attack.loreId: required")
    local hall, kit, beacon, sold = list(at.hall), list(at.kit), list(at.beacon), list(at.soldiers)
    triple(errs, "attack.hall.doorM", hall.doorM)
    triple(errs, "attack.hall.insideM", hall.insideM)
    positive(errs, "attack.hall.reachM", hall.reachM)
    positive(errs, "attack.kit.health", kit.health)
    positive(errs, "attack.kit.againSeconds", kit.againSeconds)
    positive(errs, "attack.beacon.lightSeconds", beacon.lightSeconds)
    count("attack.soldiers.count", sold.count, 1)
    triple(errs, "attack.soldiers.fromM", sold.fromM)
    for _, k in ipairs({ "afterSeconds", "mps", "rangeM", "shotSeconds", "clearSeconds" }) do
      positive(errs, "attack.soldiers." .. k, sold[k])
    end
    for _, k in ipairs({ "maxOutside", "runMps", "lookMps", "fleeM", "witnessM" }) do
      positive(errs, "attack.people." .. k, list(at.people)[k])
    end
    triple(errs, "attack.people.lookM", list(at.people).lookM)
    for _, k in ipairs({ "drawM", "catchM", "strikeSeconds", "feedSeconds", "slowed", "grudgeSeconds" }) do
      positive(errs, "attack.creatures." .. k, list(at.creatures)[k])
    end
    local function clearOfMarks(f, X)
      for _, m in ipairs(marks) do
        if S.distH(X, m) < 4 then errs[#errs + 1] = f .. ": closer than 4 m to a survey mark" break end
      end
    end
    -- E there would mean two things at once.
    if triple(errs, "attack.beacon.positionM", beacon.positionM) then clearOfMarks("attack.beacon.positionM", beacon.positionM) end
    local boxes, kits = {}, 0
    for i, b in ipairs(list(at.boxes)) do
      local f = "attack.boxes[" .. i .. "]"
      need(type(b.id) == "string" and b.id ~= "" and not ids[b.id], f .. ".id: missing or a point's id")
      if triple(errs, f .. ".positionM", b.positionM) then
        clearOfMarks(f, b.positionM)
        if triple({}, "", beacon.positionM) then
          need(S.distH(b.positionM, beacon.positionM) > 2 * def.rover.targetRadiusM, f .. ": within reach of the beacon too")
        end
        boxes[#boxes + 1] = b.positionM
      end
      if b.kit then kits = kits + 1 end
    end
    need(kits >= 1, "attack.boxes: none with a first-aid kit")
    local houses, seen = {}, {}
    need(#list(at.houses) >= 1, "attack.houses: expected a list")
    for i, h in ipairs(list(at.houses)) do
      local f = "attack.houses[" .. i .. "]"
      need(type(h.id) == "string" and h.id ~= "" and not houses[h.id] and not ids[h.id], f .. ".id: missing, duplicate or a point's id")
      if triple(errs, f .. ".doorM", h.doorM) then
        outsideRing(f .. ".doorM", h.doorM)
        clearOfMarks(f, h.doorM)
        local near = false
        for _, X in ipairs(boxes) do if S.distH(X, h.doorM) <= 20 then near = true end end
        need(near, f .. ": no ammunition box within 20 m")
      end
      if type(h.id) == "string" then houses[h.id] = true end
    end
    need(#list(at.groups) >= 1, "attack.groups: expected a list")
    for i, g in ipairs(list(at.groups)) do
      local f = "attack.groups[" .. i .. "]"
      need(type(g.id) == "string" and g.id ~= "" and not seen[g.id], f .. ".id: missing or duplicate")
      if type(g.id) == "string" then seen[g.id] = true end
      need(houses[g.houseId], f .. ".houseId: unknown house " .. tostring(g.houseId))
      count(f .. ".adults", g.adults, 1)
      count(f .. ".children", g.children, 0)
      need(isFinite(g.outSeconds) and g.outSeconds >= 0, f .. ".outSeconds: expected 0 or more")
      -- They go to look at the gap, and are caught there: never a child.
      need(not (g.toGap and g.children ~= 0), f .. ": a child sent to the gap")
      if isFinite(g.adults) and isFinite(g.children) and isFinite(list(at.people).maxOutside) then
        need(g.adults + g.children <= at.people.maxOutside, f .. ": more people than attack.people.maxOutside")
      end
    end
    for _, level in ipairs(P.LEVELS) do
      local L, f = list(list(at.levels)[level]), "attack.levels." .. level
      count(f .. ".maxAlive", L.maxAlive, 1)
      count(f .. ".first", L.first, 1)
      -- The kinds that come, each with its numbers there, none faster than the
      -- Surveyor's run, and the late ones in their order.
      local coming, before = {}, 0
      need(#list(L.stream) >= 1, f .. ".stream: expected a list")
      for i, species in ipairs(list(L.stream)) do coming[f .. ".stream[" .. i .. "]"] = species end
      for i, late in ipairs(list(L.late)) do
        coming[f .. ".late[" .. i .. "].species"] = late.species
        need(isFinite(late.afterSeconds) and late.afterSeconds > before and late.afterSeconds < at.surviveSeconds,
             f .. ".late[" .. i .. "].afterSeconds: expected a rising time before the beacon is charged")
        before = isFinite(late.afterSeconds) and late.afterSeconds or before
      end
      need(type(L.late) == "table", f .. ".late: expected a list")
      for where, species in pairs(coming) do
        need(V.SPECIES[species], where .. ": unknown species " .. tostring(species))
        if V.SPECIES[species] and diffs[level] then
          for _, key in ipairs(V.CREATURE_STATS) do
            if key ~= "packGapSeconds" then positive(errs, where .. " (" .. species .. ") " .. key, P.stat(def, level, species, key)) end
          end
          local mps = C.raidMps(def, level, species)
          need(isFinite(mps) and mps < def.encounter.player.runMps, where .. ": as fast as the player's run")
        end
      end
      positive(errs, f .. ".everySeconds", L.everySeconds)
    end
    local last = 0
    need(#list(at.rageAt) >= 1, "attack.rageAt: expected a list")
    for i, n in ipairs(list(at.rageAt)) do
      need(isFinite(n) and n > last, "attack.rageAt[" .. i .. "]: expected a rising count")
      last = isFinite(n) and n or last
    end
    local gap = {}
    for j, id in ipairs(list(at.gapPointIds)) do
      need(ids[id], "attack.gapPointIds[" .. j .. "]: unknown point " .. tostring(id))
      gap[id] = true
    end
    for _, id in ipairs(list(at.afterPointIds)) do
      need(not gap[id], "attack.afterPointIds: " .. tostring(id) .. " is one of the gap's points")
    end
    local cpSeen = { ENTRY = true, ACTIVE_BASE = true }
    for i, cp in ipairs(list(at.checkpoints)) do
      local f = "attack.checkpoints[" .. i .. "]"
      need(type(cp.id) == "string" and cp.id ~= "" and not cpSeen[cp.id], f .. ".id: missing, duplicate or a mission checkpoint's")
      if type(cp.id) == "string" then cpSeen[cp.id] = true end
      need((cp.afterPointIds ~= nil) ~= (cp.charged ~= nil), f .. ": expected afterPointIds or charged")
      for j, id in ipairs(cp.afterPointIds or {}) do
        need(ids[id], f .. ".afterPointIds[" .. j .. "]: unknown point " .. tostring(id))
      end
    end
  end

  -- The duel of the final mission (specs/divide.md, mission 10): Kauê comes
  -- once given points are accepted, from beyond his jam's reach of the base,
  -- along a walk that starts where he enters; he holds off out of his
  -- shield's reach and speaks from further; each level gives his shield,
  -- his health and his bash; the account has pages; the checkpoints name
  -- known points or the shield's break. Nothing else hunts the divide.
  local du = def.duel
  if du ~= nil then
    need(type(du) == "table" and du.kind == "divide", "duel.kind: unknown duel " .. tostring(type(du) == "table" and du.kind))
    du = type(du) == "table" and du or {}
    need(def.story == nil and def.attack == nil, "duel: a mission has one of story, attack or duel")
    need(type(du.afterPointIds) == "table" and #du.afterPointIds >= 1, "duel.afterPointIds: expected a list")
    for j, id in ipairs(type(du.afterPointIds) == "table" and du.afterPointIds or {}) do
      need(ids[id], "duel.afterPointIds[" .. j .. "]: unknown point " .. tostring(id))
    end
    for _, k in ipairs({ "walkMps", "holdM", "speakRadiusM", "speakSeconds", "closeUpSeconds", "bashReachM", "kneelReachM", "revealSeconds", "pleaSeconds" }) do
      positive(errs, "duel." .. k, du[k])
    end
    if isFinite(du.holdM) and isFinite(du.bashReachM) then
      need(du.holdM > du.bashReachM, "duel.holdM: must exceed duel.bashReachM")
    end
    if isFinite(du.speakRadiusM) and isFinite(du.holdM) then
      need(du.speakRadiusM > du.holdM, "duel.speakRadiusM: must exceed duel.holdM")
    end
    -- He comes from beyond his voice's reach of the Surveyor.
    if positive(errs, "duel.comesAtM", du.comesAtM) and isFinite(du.speakRadiusM) then
      need(du.comesAtM > du.speakRadiusM, "duel.comesAtM: must exceed duel.speakRadiusM")
    end
    -- He enters out of sight, beyond his voice's reach of the base.
    if triple(errs, "duel.entryM", du.entryM) and isFinite(du.speakRadiusM) then
      need(S.distH(du.entryM, b.markM) > du.speakRadiusM, "duel.entryM: within duel.speakRadiusM of the base")
    end
    -- His shield's spoof, then its jam (domain/spoof.lua, domain/duel.lua).
    spoofRules(errs, "duel.spoof", du.spoof, "duel.filter", du.filter)
    local jam = type(du.jam) == "table" and du.jam or {}
    need(type(du.jam) == "table", "duel.jam: required")
    positive(errs, "duel.jam.lessonSeconds", jam.lessonSeconds)
    local lines = {}
    for _, k in ipairs({ "lineIds", "pleaIds" }) do
      local f = "duel." .. k
      need(type(du[k]) == "table" and #du[k] >= 1, f .. ": expected a list")
      for j, id in ipairs(type(du[k]) == "table" and du[k] or {}) do
        need(type(id) == "string" and id:match("^[a-z]+$") and not lines[id], f .. "[" .. j .. "]: missing, duplicate or not lower case")
        lines[id or ""] = true
      end
    end
    -- His charge: from beyond his bash and from his hold, faster than the
    -- Surveyor runs, and landing nearer than a dodge carries them.
    local ch = type(du.charge) == "table" and du.charge or {}
    need(type(du.charge) == "table", "duel.charge: required")
    for _, k in ipairs({ "minM", "maxM", "mps", "lengthM", "pastM", "hitM", "everySeconds", "knockSeconds", "stumbleSeconds" }) do
      positive(errs, "duel.charge." .. k, ch[k])
    end
    if isFinite(ch.minM) and isFinite(ch.maxM) and isFinite(du.holdM) and isFinite(du.bashReachM) then
      need(ch.minM > du.bashReachM and ch.minM < du.holdM and ch.maxM > du.holdM,
           "duel.charge.minM: duel.holdM must lie between minM and maxM, both beyond duel.bashReachM")
    end
    if isFinite(ch.mps) then
      need(ch.mps > def.encounter.player.runMps, "duel.charge.mps: must exceed encounter.player.runMps")
    end
    if isFinite(ch.hitM) then
      need(ch.hitM < def.encounter.dodge.distanceM, "duel.charge.hitM: a dodge must carry the Surveyor out of it")
    end
    -- The jam's burst into the pack.
    local bu = type(du.burst) == "table" and du.burst or {}
    need(type(du.burst) == "table", "duel.burst: required")
    positive(errs, "duel.burst.seconds", bu.seconds)
    positive(errs, "duel.burst.circleMps", bu.circleMps)
    local health = def.encounter.player.health
    for _, level in ipairs(P.LEVELS) do
      local lv = type(du.levels) == "table" and du.levels[level] or nil
      local f = "duel.levels." .. level
      need(type(lv) == "table", f .. ": required")
      lv = lv or {}
      need(type(lv.shieldStrikes) == "number" and lv.shieldStrikes >= 1 and lv.shieldStrikes % 1 == 0,
           f .. ".shieldStrikes: expected a whole number from 1")
      positive(errs, f .. ".health", lv.health)
      if positive(errs, f .. ".bashDamage", lv.bashDamage) then
        need(lv.bashDamage < health, f .. ".bashDamage: one bash would bring the Surveyor down")
      end
      if positive(errs, f .. ".chargeDamage", lv.chargeDamage) then
        need(lv.chargeDamage < health, f .. ".chargeDamage: one charge would bring the Surveyor down")
      end
      positive(errs, f .. ".windupSeconds", lv.windupSeconds)
      positive(errs, f .. ".recoverySeconds", lv.recoverySeconds)
      need(#P.population(def, level) == 0, f .. ": the divide has no patrols")
    end
    need(type(du.accountPages) == "number" and du.accountPages >= 1 and du.accountPages % 1 == 0,
         "duel.accountPages: expected a whole number from 1")
    local cpSeen = { ENTRY = true, ACTIVE_BASE = true }
    for i, cp in ipairs(type(du.checkpoints) == "table" and du.checkpoints or {}) do
      local f = "duel.checkpoints[" .. i .. "]"
      need(type(cp.id) == "string" and cp.id ~= "" and not cpSeen[cp.id], f .. ".id: missing, duplicate or a mission checkpoint's")
      if type(cp.id) == "string" then cpSeen[cp.id] = true end
      need((cp.afterPointIds ~= nil) ~= (cp.afterShield == true), f .. ": expected afterPointIds or afterShield")
      for j, id in ipairs(cp.afterPointIds or {}) do
        need(ids[id], f .. ".afterPointIds[" .. j .. "]: unknown point " .. tostring(id))
      end
    end
  end

  -- Its puzzle (domain/puzzle.lua): the cards and the right order, each the
  -- section's sites once, the cards not already in order.
  local pz = type(def.truths) == "table" and def.truths.puzzle
  if pz then
    local function isEverySite(list)
      local want, n = {}, 0
      for _, s in ipairs(def.truths.sites or {}) do want[s.id] = true n = n + 1 end
      for _, id in ipairs(type(list) == "table" and list or {}) do
        if not want[id] then return false end
        want[id], n = nil, n - 1
      end
      return n == 0
    end
    need(isEverySite(pz.cards), "truths.puzzle.cards: every site once")
    need(isEverySite(pz.order), "truths.puzzle.order: every site once")
    need(table.concat(pz.cards or {}, ",") ~= table.concat(pz.order or {}, ","), "truths.puzzle.cards: already in order")
  end

  -- The truths of a truth mission (specs/orchard.md, missions 6 to 8): sites
  -- the Surveyor sees on the job. Each lies within its sight radius of a
  -- survey mark, so measuring every mark always shows it, and clear of the
  -- marks and the trap sites as a clue is. Their ids are no point's or clue's.
  local tr = def.truths
  if tr ~= nil then
    need(type(tr) == "table" and V.TRUTHS[tr.kind], "truths.kind: unknown truth " .. tostring(type(tr) == "table" and tr.kind))
    tr = type(tr) == "table" and tr or {}
    need(type(tr.loreId) == "string" and tr.loreId ~= "", "truths.loreId: required")
    local okRadius = positive(errs, "truths.sightRadiusM", tr.sightRadiusM)
    need(type(tr.sites) == "table" and #tr.sites >= 1, "truths.sites: expected a list")
    local taken = {}
    for _, k in ipairs(def.clues) do taken[k.id] = true end
    for i, s in ipairs(type(tr.sites) == "table" and tr.sites or {}) do
      local f = "truths.sites[" .. i .. "]"
      need(type(s.id) == "string" and s.id ~= "" and not taken[s.id] and not ids[s.id],
           f .. ".id: missing, duplicate or a point's or clue's id")
      if type(s.id) == "string" then taken[s.id] = true end
      if triple(errs, f .. ".positionM", s.positionM) then
        local seen = false
        for _, p in ipairs(def.points) do
          if okRadius and S.distH(s.positionM, p.markM) <= tr.sightRadiusM then seen = true end
        end
        need(seen or not okRadius, f .. ": farther than truths.sightRadiusM from every survey mark")
        for _, m in ipairs(marks) do
          if S.dist3(s.positionM, m) < 4 then errs[#errs + 1] = f .. ": closer than 4 m to a survey mark" break end
        end
        for _, t in ipairs(sites) do
          if S.distH(s.positionM, t.centerM) < 4 then errs[#errs + 1] = f .. ": closer than 4 m to trap site " .. t.id break end
        end
      end
    end
  end

  -- Every place with something of its own, for the two lists below.
  local bases, others = nil, {}
  if def.supplies ~= nil or def.layout.hides ~= nil then
    bases = { def.base }
    for _, c in ipairs(def.baseCandidates or {}) do bases[#bases + 1] = c end
    local function other(id, at) others[#others + 1] = { id = id, at = at } end
    for _, b in ipairs(bases) do other(b.id, b.markM) end
    for _, p in ipairs(def.points) do other(p.id, p.markM) end
    for _, p in ipairs(def.suspicion and def.suspicion.points or {}) do other(p.id, p.markM) end
    for _, k in ipairs(def.clues) do other(k.id, k.positionM) end
    for _, s in ipairs(def.truths and def.truths.sites or {}) do other(s.id, s.positionM) end
    for _, t in ipairs(def.layout.trapSites or {}) do other(t.id, t.centerM) end
    if def.outsider then other(def.outsider.id, def.outsider.positionM) end
    for _, c in ipairs(def.story and def.story.crew or {}) do other(c.id, c.positionM) end
    if def.story and def.story.terminalM then other("terminal", def.story.terminalM) end
    if def.story and def.story.spoofer then other(def.story.spoofer.id, def.story.spoofer.positionM) end
  end

  -- The hiding places (domain/hide.lua): square to the map, clear of all the
  -- Surveyor works on and of the refuge's rings.
  local hidden = {}
  for i, z in ipairs(def.layout.hides or {}) do
    local f = "layout.hides." .. tostring(z.id or i)
    need(type(z.id) == "string" and z.id ~= "" and not hidden[z.id], f .. ".id: required, once")
    hidden[z.id or i] = true
    need(Hide.MODELS[z.model] ~= nil, f .. ".model: unknown " .. tostring(z.model))
    need(Hide.TURNS[z.yawDeg] ~= nil, f .. ".yawDeg: expected 0, 90, 180 or 270")
    if triple(errs, f .. ".positionM", z.positionM) then
      for _, o in ipairs(others) do
        need(S.distH(o.at, z.positionM) >= Hide.CLEAR_M, f .. ".positionM: too near to " .. tostring(o.id))
      end
      for _, b in ipairs(def.supplies or {}) do
        need(type(b.positionM) ~= "table" or S.distH(b.positionM, z.positionM) >= Hide.CLEAR_M,
          f .. ".positionM: too near to " .. tostring(b.id))
      end
      for _, base in ipairs(bases) do
        need(S.distH(base.markM, z.positionM) >= def.clearing.penumbraRadiusM + Hide.CLEAR_M,
          f .. ".positionM: too near to the refuge of " .. tostring(base.id))
      end
      -- A fly's smell comes in with the air: none passes by on its round.
      for _, p in ipairs(def.layout.patrols) do
        if p.species == "fly" and type(p.nodesM) == "table" then
          for j, n in ipairs(p.nodesM) do
            local m = p.nodesM[j % #p.nodesM + 1]
            need(S.distToSegment(z.positionM, n, m) >= Hide.CLEAR_M, f .. ".positionM: too near to the round of " .. tostring(p.id))
          end
        end
      end
    end
  end

  -- The bags with bullets (domain/supply.lua): outside every refuge, and far
  -- enough from all else E works on that it never means two things at once.
  if def.supplies ~= nil then
    local reach = 2 * def.rover.targetRadiusM
    local seen = {}
    for i, b in ipairs(def.supplies) do
      local f = "supplies." .. tostring(b.id or i)
      need(type(b.id) == "string" and b.id ~= "" and not seen[b.id], f .. ".id: required, once")
      seen[b.id or i] = true
      need(type(b.rounds) == "number" and b.rounds >= 1 and b.rounds % 1 == 0, f .. ".rounds: expected a whole number")
      if triple(errs, f .. ".positionM", b.positionM) then
        for _, o in ipairs(others) do
          need(S.distH(o.at, b.positionM) >= reach, f .. ".positionM: within reach of " .. tostring(o.id))
        end
        for j = 1, i - 1 do
          local c = def.supplies[j]
          need(type(c.positionM) ~= "table" or S.distH(c.positionM, b.positionM) >= reach, f .. ".positionM: within reach of " .. tostring(c.id))
        end
        for _, base in ipairs(bases) do
          need(S.distH(base.markM, b.positionM) > def.clearing.penumbraRadiusM, f .. ".positionM: inside the refuge of " .. tostring(base.id))
        end
      end
    end
  end

  -- The outsider of mission 6 (domain/outsider.lua): clear of every mark by
  -- more than her reach, so E by her is never a survey action, and near
  -- enough to one that a complete survey hears her call.
  local ou = def.outsider
  if ou ~= nil then
    need(type(ou.id) == "string" and ou.id ~= "", "outsider.id: required")
    need(type(ou.loreId) == "string" and ou.loreId ~= "", "outsider.loreId: required")
    need(type(ou.pages) == "number" and ou.pages >= 1 and ou.pages % 1 == 0, "outsider.pages: expected a whole number")
    local ok = triple(errs, "outsider.positionM", ou.positionM)
    ok = positive(errs, "outsider.callRadiusM", ou.callRadiusM) and ok
    ok = positive(errs, "outsider.reachM", ou.reachM) and ok
    ok = positive(errs, "outsider.leavesBeyondM", ou.leavesBeyondM) and ok
    if ok then
      need(ou.reachM < ou.callRadiusM and ou.callRadiusM < ou.leavesBeyondM,
           "outsider: expected reachM < callRadiusM < leavesBeyondM")
      local heard = false
      local marks = { def.base.markM }
      for _, c in ipairs(def.baseCandidates or {}) do marks[#marks + 1] = c.markM end
      for _, p in ipairs(def.points) do marks[#marks + 1] = p.markM end
      for _, m in ipairs(marks) do
        local d = S.distH(m, ou.positionM)
        need(d >= ou.reachM + def.rover.targetRadiusM, "outsider.positionM: within reach of a survey mark")
        if d <= ou.callRadiusM then heard = true end
      end
      for _, t in ipairs(def.layout.trapSites or {}) do
        need(S.distH(t.centerM, ou.positionM) >= 4, "outsider.positionM: closer than 4 m to trap site " .. tostring(t.id))
      end
      need(heard, "outsider.positionM: farther than outsider.callRadiusM from every survey mark")
    end
  end

  -- The candidate base marks (domain/basechoice.lua): unique ids that are no
  -- point's, one of them the definition's own base, all in one register frame
  -- (registered minus mark the same offset), so the points reduce to the same
  -- ground from any of them.
  if def.baseCandidates ~= nil then
    need(type(def.baseCandidates) == "table" and #def.baseCandidates >= 1, "baseCandidates: expected a list")
    local seen, hasBase = {}, false
    local want = {}
    for k = 1, 3 do want[k] = def.base.registeredM[k] - def.base.markM[k] end
    for i, c in ipairs(type(def.baseCandidates) == "table" and def.baseCandidates or {}) do
      local f = "baseCandidates[" .. i .. "]"
      need(type(c.id) == "string" and c.id ~= "" and not seen[c.id] and not ids[c.id],
           f .. ".id: missing, duplicate or a point's id")
      if type(c.id) == "string" then seen[c.id] = true end
      local okMark = triple(errs, f .. ".markM", c.markM)
      local okReg = triple(errs, f .. ".registeredM", c.registeredM)
      if okMark and okReg then
        local same = true
        for k = 1, 3 do
          if math.abs((c.registeredM[k] - c.markM[k]) - want[k]) > 1e-6 then same = false end
        end
        need(same, f .. ": not in the register frame of base " .. tostring(def.base.id))
        if c.id == def.base.id then
          hasBase = true
          for k = 1, 3 do
            if c.markM[k] ~= def.base.markM[k] then same = false end
          end
          need(same, f .. ": differs from the definition's base")
        end
      end
    end
    need(hasBase, "baseCandidates: must include the definition's base " .. tostring(def.base.id))
  end

  -- The uncle's last job (domain/lastjob.lua): his pouch by his mark, and a
  -- creature asleep for the first reading to wake.
  local lj = def.lastjob
  if lj ~= nil then
    local at = ids[lj.pointId] and S.findPoint(def, lj.pointId).markM or nil
    need(type(lj.kind) == "string" and lj.kind ~= "", "lastjob.kind: required")
    need(type(lj.loreId) == "string" and lj.loreId ~= "", "lastjob.loreId: required")
    need(at ~= nil, "lastjob.pointId: unknown point " .. tostring(lj.pointId))
    positive(errs, "lastjob.seenRadiusM", lj.seenRadiusM)
    for _, k in ipairs({ "rounds", "edgeRounds" }) do
      need(type(lj[k]) == "number" and lj[k] >= 1 and lj[k] % 1 == 0, "lastjob." .. k .. ": expected a whole number")
    end
    if triple(errs, "lastjob.pouchM", lj.pouchM) and at then
      need(S.distH(lj.pouchM, at) <= def.rover.targetRadiusM, "lastjob.pouchM: not by the mark " .. tostring(lj.pointId))
    end
    local sleeps = false
    for _, p in ipairs(def.layout.patrols) do sleeps = sleeps or p.asleepM ~= nil end
    need(sleeps, "lastjob: no patrol with asleepM for the first reading to wake")
  end
  for _, p in ipairs(def.layout.patrols) do
    local f = "layout.patrols." .. tostring(p.id) .. ".asleepM"
    if p.asleepM ~= nil and triple(errs, f, p.asleepM) then
      outsideRing(f, p.asleepM)
      need(lj ~= nil, f .. ": nothing wakes it without a lastjob")
      for _, level in ipairs(P.LEVELS) do
        local on = diffs[level] and P.levelRank(p.minDifficulty) <= P.levelRank(level)
        if on then positive(errs, f .. " on " .. level .. ": wakeSeconds", P.stat(def, level, P.species(def, p.id), "wakeSeconds")) end
      end
    end
  end
  if #errs > 0 then return false, errs end
  return true
end

return V
