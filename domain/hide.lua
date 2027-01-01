-- Hiding places (C7.6, specs/encounter-tuning.md#crouching-and-hiding-places):
-- shelters with two ways in, each a gap the Surveyor goes through and no
-- creature does. All have one plan, seen from above, in the shelter's own axes:
--
--        +-----------------------+
--        |                     B  ->      LENGTH_M along x, WIDTH_M along y,
--     <- A                       |        the gaps in the two end walls,
--        +-----------------------+        GAP_ASIDE_M to either side of the middle
--
-- A hide in a definition: layout.hides = { { id, model, positionM, yawDeg } }.
-- The Surveyor's collision box never turns, so a shelter stands square to the
-- map: yawDeg is 0, 90, 180 or 270 (clockwise from above, as a prop's).
local H = {}

H.LENGTH_M, H.WIDTH_M, H.WALL_M = 4.8, 2.6, 0.15
H.GAP_M, H.GAP_ASIDE_M = 0.5, 0.85
H.MODELS = { store = "ds_hide_store", shed = "ds_hide_shed", container = "ds_hide_container", logs = "ds_hide_logs" }
H.TURNS = { [0] = { 1, 0 }, [90] = { 0, 1 }, [180] = { -1, 0 }, [270] = { 0, -1 } }   -- cosine and sine
-- Where a creature goes: the gap itself, this far out. It stops a metre short
-- of it (C.ARRIVE_M), and its blow goes in from there.
H.STAND_M = 0.1
-- How long one waits there before it gives up (the cockroach never does; the
-- Rhinoceros Bug, too wide to stand as near, waits gapSeconds: its own numbers).
H.WAIT_SECONDS = 4
-- One that last saw the Surveyor this near to the shelter knows they are in it.
H.BY_M = 1.5
-- Of the two gaps it goes to the one nearer to the Surveyor, and changes only
-- for one that is this much nearer.
H.NEARER_M = 0.5
-- From every mark, clue, bag, site and snare, and from the refuge's outer ring.
H.CLEAR_M = 10

local function distance(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) end

function H.toLocal(hide, P)
  local turn = H.TURNS[hide.yawDeg]
  local dx, dy = P[1] - hide.positionM[1], P[2] - hide.positionM[2]
  return dx * turn[1] - dy * turn[2], dx * turn[2] + dy * turn[1]
end

function H.fromLocal(hide, x, y)
  local turn, at = H.TURNS[hide.yawDeg], hide.positionM
  return { at[1] + x * turn[1] + y * turn[2], at[2] - x * turn[2] + y * turn[1], at[3] }
end

-- Whether P is inside the shelter, or within `by` metres of it.
function H.inside(hide, P, by)
  local x, y = H.toLocal(hide, P)
  return math.abs(x) <= H.LENGTH_M / 2 + (by or 0) and math.abs(y) <= H.WIDTH_M / 2 + (by or 0)
end

-- The shelter P is in, or nil.
function H.at(def, P)
  for _, hide in ipairs(def.layout.hides or {}) do
    if H.inside(hide, P) then return hide end
  end
  return nil
end

-- The middle of gap 1 or 2, `out` metres outside its wall.
function H.gap(hide, i, out)
  local s = i == 1 and -1 or 1
  return H.fromLocal(hide, s * (H.LENGTH_M / 2 + (out or 0)), s * H.GAP_ASIDE_M)
end

-- Which gap one that hunts P goes to. current: the one it is at or on its way
-- to; other: true for one of a pack that leaves the nearer gap to another.
function H.gapFor(hide, P, current, other)
  local a, b = distance(H.gap(hide, 1), P), distance(H.gap(hide, 2), P)
  if other then a, b = b, a end
  if current == 1 and a <= b + H.NEARER_M then return 1 end
  if current == 2 and b <= a + H.NEARER_M then return 2 end
  return a <= b and 1 or 2
end

return H
