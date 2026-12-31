-- Survey geometry and decision rules (specs/survey-model.md).
-- Inputs are ENU metre triples {east, north, up}; outputs are numbers and
-- codes, never player-facing text.
local H = require("domain.hide")
local S = {}

local sqrt = math.sqrt

function S.dist3(a, b)
  local dx, dy, dz = a[1] - b[1], a[2] - b[2], a[3] - b[3]
  return sqrt(dx * dx + dy * dy + dz * dz)
end

function S.distH(a, b)
  local dx, dy = a[1] - b[1], a[2] - b[2]
  return sqrt(dx * dx + dy * dy)
end

-- Horizontal distance from p to the segment a-c.
function S.distToSegment(p, a, c)
  local dx, dy = c[1] - a[1], c[2] - a[2]
  local len2 = dx * dx + dy * dy
  local t = len2 > 0 and math.max(0, math.min(1, ((p[1] - a[1]) * dx + (p[2] - a[2]) * dy) / len2)) or 0
  return sqrt((p[1] - a[1] - dx * t) ^ 2 + (p[2] - a[2] - dy * t) ^ 2)
end

-- Rule 4: horizontal and vertical precision estimates in millimetres.
function S.estimate(d, c, quality)
  local h, v = quality.horizontalMm, quality.verticalMm
  return h.intercept + h.perMetre * d + h.perCoverClass * c,
         v.intercept + v.perMetre * d + v.perCoverClass * c
end

function S.classify(H, V, quality)
  local good, usable = quality.goodMaxMm, quality.usableMaxMm
  if H <= good[1] and V <= good[2] then return "GOOD" end
  if H <= usable[1] and V <= usable[2] then return "USABLE" end
  return "LOW_QUALITY"
end

function S.isAccepted(class)
  return class == "GOOD" or class == "USABLE"
end

function S.inPolygon(x, y, poly)
  local inside = false
  local n = #poly
  local j = n
  for i = 1, n do
    local xi, yi = poly[i][1], poly[i][2]
    local xj, yj = poly[j][1], poly[j][2]
    if (yi > y) ~= (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi then
      inside = not inside
    end
    j = i
  end
  return inside
end

-- Cover class from the regions alone: the last listed region containing X
-- wins, untagged terrain is open (0).
function S.regionCover(def, X)
  local c = 0
  for _, r in ipairs(def.coverRegions or {}) do
    if r.polygonEN and S.inPolygon(X[1], X[2], r.polygonEN) then c = r.coverClass end
    if r.circleEN and S.distH(X, r.circleEN.center) <= r.circleEN.radiusM then c = r.coverClass end
  end
  return c
end

function S.findPoint(def, id)
  for _, p in ipairs(def.points) do
    if p.id == id then return p end
  end
  -- The marks the Surveyor adds to the job (mission 8, domain/suspicion.lua).
  for _, p in ipairs(def.suspicion and def.suspicion.points or {}) do
    if p.id == id then return p end
  end
  return nil
end

-- Under a roof: past the classes a map can have (0 to 2), since class 2 still
-- gives a usable solution within 100 m of the base.
S.ROOF_CLASS = 3

-- Cover class at X. Within occupation tolerance of pointId the point's own
-- class applies, overridden inside its obstructed patch (horizontal, boundary
-- included). Elsewhere the cover regions apply.
function S.coverAt(def, X, pointId)
  if pointId then
    local p = S.findPoint(def, pointId)
    if p and S.dist3(X, p.markM) <= def.rover.occupyRadiusM then
      local patch = def.obstructedPatch
      if patch and patch.pointId == pointId and S.distH(X, patch.centerM) <= patch.radiusM then
        return patch.coverClass
      end
      return p.coverClass
    end
  end
  -- Under the roof of a hiding place nothing is seen of the sky (C7.6).
  if H.at(def, X) then return S.ROOF_CLASS end
  return S.regionCover(def, X)
end

function S.inPatch(def, X)
  local patch = def.obstructedPatch
  return patch ~= nil and S.distH(X, patch.centerM) <= patch.radiusM
end

-- Rule 2: choose the active base with the shortest eligible baseline,
-- breaking ties by ascending ID. bases: list of {id, markM, rangeM, active}.
function S.selectBase(bases, X)
  local anyActive, best, bestD = false, nil, nil
  for _, b in ipairs(bases) do
    if b.active then
      anyActive = true
      local d = S.dist3(X, b.markM)
      if d <= b.rangeM then
        if best == nil or d < bestD or (d == bestD and b.id < best.id) then
          best, bestD = b, d
        end
      end
    end
  end
  if not anyActive then return nil, "NO_BASE" end
  if best == nil then return nil, "OUT_OF_RANGE" end
  return best, bestD
end

-- Grade a sample at X against one base (the base locked for an occupation).
function S.gradeWithBase(base, X, cover, quality)
  if not base.active then return { status = "NO_BASE" } end
  local d = S.dist3(X, base.markM)
  if d > base.rangeM then return { status = "OUT_OF_RANGE", baseId = base.id, d = d } end
  local H, V = S.estimate(d, cover, quality)
  return { status = S.classify(H, V, quality), baseId = base.id, d = d, H = H, V = V }
end

-- Grade a sample at X against every active base.
function S.grade(bases, X, cover, quality)
  local base, dOrReason = S.selectBase(bases, X)
  if not base then return { status = dOrReason } end
  return S.gradeWithBase(base, X, cover, quality)
end

-- Rule 5: reduce the rover antenna observation to the ground mark.
function S.reduce(M, R, B, h)
  local A = { M[1], M[2], M[3] + h }
  return { R[1] + (A[1] - B[1]), R[2] + (A[2] - B[2]), R[3] + (A[3] - B[3]) - h }
end

-- Debrief planning comparison: each listed point measured from an
-- alternative mark, graded with the point's cover class.
function S.planning(def, alt, pointIds)
  local rows, longest, good = {}, 0, 0
  for _, id in ipairs(pointIds) do
    local p = S.findPoint(def, id)
    local d = S.dist3(alt.markM, p.markM)
    local H, V = S.estimate(d, p.coverClass, def.quality)
    local class = S.classify(H, V, def.quality)
    rows[#rows + 1] = { pointId = id, baselineM = d, H = H, V = V, class = class }
    if d > longest then longest = d end
    if class == "GOOD" then good = good + 1 end
  end
  return { baseId = alt.id, points = rows, longestBaselineM = longest, goodCount = good }
end

-- Fence line through the boundary points in ID order, from the observations'
-- reduced ground coordinates. Returns nil if a boundary point is missing.
function S.fenceLine(def, observations)
  local ids = def.boundaryLine.pointIds
  local length, worstH = 0, 0
  for i, id in ipairs(ids) do
    local o = observations[id]
    if not o then return nil end
    if o.H > worstH then worstH = o.H end
    if i > 1 then length = length + S.distH(observations[ids[i - 1]].groundM, o.groundM) end
  end
  return { pointIds = ids, lengthM = length, worstHMm = worstH }
end

return S
