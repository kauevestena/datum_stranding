-- ENU metres <-> OpenMW world units. Pure Lua: no openmw.* requires, so
-- busted tests it headless and the adapters use it unchanged.
--
-- Axes (calibrated in M0a, specs/openmw.md#enu-calibration):
--   east  = +X, north = +Y, up = +Z (right-handed, gravity along -Z).
-- Scale: a project convention, 69.99125109 units per metre. The API exposes
-- no metre to measure
-- against; an exterior cell is 8192 units, 117.0 m.
local E = {}

E.UNITS_PER_METRE = 69.99125109

-- origin: engine position {x, y, z} of the ENU origin (B01's mark).
function E.toEngine(origin, enu)
  local u = E.UNITS_PER_METRE
  return { origin[1] + enu[1] * u, origin[2] + enu[2] * u, origin[3] + enu[3] * u }
end

function E.toEnu(origin, p)
  local u = E.UNITS_PER_METRE
  return { (p[1] - origin[1]) / u, (p[2] - origin[2]) / u, (p[3] - origin[3]) / u }
end

-- Heading in degrees clockwise from north for a horizontal displacement.
function E.bearing(dEast, dNorth)
  local deg = math.deg(math.atan2(dEast, dNorth))
  if deg < 0 then deg = deg + 360 end
  return deg
end

return E
