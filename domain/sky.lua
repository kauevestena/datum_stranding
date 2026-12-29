-- The satellites' twilight (C6.10, specs/twilight.md): how many satellites a
-- mission's pack tracks under an open sky, and what the lost ones cost.
--   def.sky = { satellites, season }   season only where the campaign shows
--   a title card, six months after the mission before (missions 2 to 5).
-- Only readings under canopy (cover class 1) take longer: the trees hide
-- part of a sky already thinner. Precision never changes.
local S = require("domain.survey")
local Sky = {}

-- The satellites of mission 1, the panel's bars; and the fewest a mission
-- may track (what RTK usually needs to initialize on one constellation).
Sky.FULL = 16
Sky.FEWEST = 5
-- What each satellite lost since adds to a reading under canopy.
Sky.SECONDS_EACH = 0.5
Sky.SEASONS = { spring = true, autumn = true }

function Sky.tracked(def) return def.sky.satellites end

-- How long a reading takes on a mark of this cover class.
function Sky.dwellSeconds(def, coverClass)
  local s = def.rover.dwellSeconds
  if coverClass ~= 1 then return s end
  return s + Sky.SECONDS_EACH * (Sky.FULL - def.sky.satellites)
end

-- The same for a mark by its ID.
function Sky.dwellAt(def, pointId)
  local p = S.findPoint(def, pointId)
  return Sky.dwellSeconds(def, p and p.coverClass or 0)
end

-- The title card at the mission's start in the campaign, or nil.
function Sky.card(def)
  if not def.sky.season then return nil end
  return { seasonKey = "sky.season." .. def.sky.season, satellites = def.sky.satellites }
end

return Sky
