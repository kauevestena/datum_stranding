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

-- Engine position of the Relay Valley ENU origin (B01's mark). It sits in the
-- middle of exterior cell (0, 0), 2048 units above the water plane, so the
-- generated land (tools/gen_valley.py reads this line) never dips into it.
E.VALLEY_ORIGIN = { 4096, 4096, 2048 }

-- Engine position of the home field's ENU origin (B00's mark, mission 1,
-- specs/measurement-tutorial.md): the middle of exterior cell (20, 0), far
-- east of the valley's cells, at the same height above the water plane.
E.HOME_ORIGIN = { 167936, 4096, 2048 }

-- Engine position of the old quarry's ENU origin (B31's mark in the yard,
-- mission 3, specs/quarry.md): the middle of exterior cell (32, 0), east of
-- the home field's cells, at the same height above the water plane.
E.QUARRY_ORIGIN = { 266240, 4096, 2048 }

-- Engine position of the reed flats' ENU origin (B41's mark by the fishing
-- hut, mission 4, specs/reed-flats.md): the middle of exterior cell (42, 0),
-- east of the quarry's cells, only 84 units (1.2 m) above the water plane,
-- so the flats' open water is the engine's own.
E.FLATS_ORIGIN = { 348160, 4096, 84 }

-- Engine position of the watchpost's ENU origin (B51's mark, the post's
-- benchmark, mission 5, specs/watchpost.md): the middle of exterior cell
-- (52, 0), east of the flats' cells, as high above the water as the valley.
E.WATCHPOST_ORIGIN = { 430080, 4096, 2048 }

-- Engine position of the far orchard's ENU origin (B61's mark, at the
-- orchard's gate, mission 6, specs/orchard.md): the middle of exterior cell
-- (62, 0), east of the watchpost's cells, as high above the water as the valley.
E.ORCHARD_ORIGIN = { 512000, 4096, 2048 }

-- Engine position of the monitor station's ENU origin (B71's mark, at the
-- hill's lower gate, mission 7, specs/station.md): the middle of exterior
-- cell (72, 0), east of the orchard's cells, as high above the water as the valley.
E.STATION_ORIGIN = { 593920, 4096, 2048 }

-- Engine position of the old boundary's ENU origin (B81's mark, at the
-- crossroads, mission 8, specs/boundary.md): the middle of exterior cell
-- (82, 0), east of the station's cells, as high above the water as the valley.
E.BOUNDARY_ORIGIN = { 675840, 4096, 2048 }

-- Engine position of the lower quarter's ENU origin (B91's mark, in the
-- hall's yard, mission 9, specs/breach.md): the middle of exterior cell
-- (92, 0), east of the boundary's cells, as high above the water as the valley.
E.BREACH_ORIGIN = { 757760, 4096, 2048 }

-- Engine position of the divide's ENU origin (B101's mark, by the crest's
-- pillar, mission 10, specs/divide.md): the middle of exterior cell (102, 0),
-- east of the lower quarter's cells, as high above the water as the valley.
E.DIVIDE_ORIGIN = { 839680, 4096, 2048 }

-- Engine position of the old sawmill's ENU origin (B111's mark, by the yard's
-- gate, the open job, specs/sawmill.md): in exterior cell (112, 0), east of
-- the divide's cells, as high above the water as the valley. Off the middle
-- of its cell, so the whole yard lies in two cells by two and the creature is
-- awake wherever the Surveyor is in it (only the cells round the player run).
E.SAWMILL_ORIGIN = { 924032, 4864, 2048 }

-- The origin of each mission frame (a definition's frameId).
E.ORIGINS = {
  ['relay-valley-enu'] = E.VALLEY_ORIGIN,
  ['home-field-enu'] = E.HOME_ORIGIN,
  ['quarry-enu'] = E.QUARRY_ORIGIN,
  ['flats-enu'] = E.FLATS_ORIGIN,
  ['watchpost-enu'] = E.WATCHPOST_ORIGIN,
  ['orchard-enu'] = E.ORCHARD_ORIGIN,
  ['station-enu'] = E.STATION_ORIGIN,
  ['boundary-enu'] = E.BOUNDARY_ORIGIN,
  ['breach-enu'] = E.BREACH_ORIGIN,
  ['divide-enu'] = E.DIVIDE_ORIGIN,
  ['sawmill-enu'] = E.SAWMILL_ORIGIN,
}

-- Engine exterior cell size in units.
E.CELL_UNITS = 8192

-- Exterior cell grid coordinates of an engine position.
function E.cellOf(p)
  return math.floor(p[1] / E.CELL_UNITS), math.floor(p[2] / E.CELL_UNITS)
end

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
