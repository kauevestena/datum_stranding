-- Mission definition validation. Fails before play, naming the field.
local S = require("domain.survey")
local P = require("domain.perils")
local T = require("domain.teaching")

local V = {}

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
  for _, patrol in ipairs(def.layout.patrols) do
    for j, n in ipairs(patrol.nodesM) do outsideRing("layout.patrols." .. patrol.id .. ".nodesM[" .. j .. "]", n) end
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

  if #errs > 0 then return false, errs end
  return true
end

return V
