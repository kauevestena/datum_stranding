-- Mission definition validation. Fails before play, naming the field.
local S = require("domain.survey")
local P = require("domain.perils")
local T = require("domain.teaching")

local V = {}

-- The creature species a patrol may name (specs/quarry.md#crooked-winged-mutants).
V.SPECIES = { ["mutant-ant"] = true, ["winged-mutant"] = true }
-- The truths a truth mission may show (specs/world-and-story.md#campaign).
V.TRUTHS = { outsiders = true, waking = true, contradictions = true }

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
    if T.panels(def)[1] then positive(errs, "teaching.nearBaseM", def.teaching.nearBaseM) end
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
      local function segDist(p, a, c)
        local dx, dy = c[1] - a[1], c[2] - a[2]
        local len2 = dx * dx + dy * dy
        local t = len2 > 0 and math.max(0, math.min(1, ((p[1] - a[1]) * dx + (p[2] - a[2]) * dy) / len2)) or 0
        return math.sqrt((p[1] - a[1] - dx * t) ^ 2 + (p[2] - a[2] - dy * t) ^ 2)
      end
      for id, at in pairs(crew) do
        for _, patrol in ipairs(def.layout.patrols) do
          local n = patrol.nodesM
          for j = 1, #n do
            if segDist(at, n[j], n[j % #n + 1]) < clear then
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

  if #errs > 0 then return false, errs end
  return true
end

return V
