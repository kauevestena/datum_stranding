-- How the snares of Survival look and what a shot of them hits (C7.11,
-- specs/difficulty.md#how-a-snare-looks). Pure Lua: the rules that arm, spot,
-- trigger and disarm them are the mission's (domain/mission.lua); this says
-- which of the four hand-made kinds stands at a site, which snares show and
-- how, and whether the line of a shot passes close enough to one.
local Sn = {}

-- Two made with care, two not. tools/gen_snares.py makes a model of each, as
-- it is set and once sprung.
Sn.KINDS = { "wire", "sapling", "cloth", "scrap" }

-- Which kind stands at each of a mission's trap sites, in their order, as its
-- place in KINDS. With the sites that the first three attempts arm
-- (P.selectTraps) this order gives one of each kind every time.
Sn.ORDER = { 1, 2, 1, 3, 4, 2, 3, 4 }

-- A shot hits a snare when its line passes this near to it.
Sn.SHOT_M = 0.35

-- What there is to hit, in the model's own axes (metres): from the middle of
-- the snare up what holds it. The models are made round these points.
Sn.BODY = {
  wire = { { 0, 0, 0.08 }, { -0.60, 0, 0.15 }, { -0.60, 0, 0.50 } },
  sapling = { { 0, 0, 0.08 }, { -0.04, 0, 0.50 }, { -0.55, 0.06, 0.94 }, { -1.05, 0.10, 0.30 } },
  cloth = { { 0, 0, 0.08 }, { -0.62, -0.08, 0.20 }, { -0.50, 0.03, 0.80 } },
  scrap = { { 0, -0.30, 0.10 }, { 0, 0.30, 0.10 } },
}

local function indexOf(def, id)
  for k, site in ipairs(def.layout.trapSites) do
    if site.id == id then return k end
  end
  return nil
end

-- The kind at a site: the same one every time.
function Sn.kind(def, id)
  local k = indexOf(def, id)
  return k and Sn.KINDS[Sn.ORDER[(k - 1) % #Sn.ORDER + 1]] or nil
end

-- Which way it is turned, degrees: each its own way, and always the same.
function Sn.yawDeg(def, id) return (137.5 * indexOf(def, id)) % 360 end

-- The snares to draw: trap ID -> "SET" (spotted and still armed) or "SPRUNG"
-- (it went off or was disarmed since the traps were selected).
function Sn.shown(state)
  local out = {}
  local traps = state.traps or {}
  for id, yes in pairs(traps.sprung or {}) do
    if yes then out[id] = "SPRUNG" end
  end
  for _, id in ipairs(state.armedTraps or {}) do
    if (traps.spotted or {})[id] and not (traps.waiting or {})[id] then out[id] = "SET" end
  end
  return out
end

-- The snare that an event of the mission sets off, or nil: as it catches the
-- Surveyor and as a shot springs it, never by hand, which is the quiet way
-- (C7.15, specs/difficulty.md#how-a-snare-sounds).
function Sn.goesOff(e)
  if e.type == "TRAP_TRIGGERED" or (e.type == "TRAP_DISARMED" and e.method == "SHOT") then return e.trapId end
  return nil
end

-- The nearest that the stretch p to p + d * reach (d a unit vector) comes to
-- the stretch a to b: the distance, and how far along p's it is.
local function nearest(p, d, reach, a, b)
  local v = { b[1] - a[1], b[2] - a[2], b[3] - a[3] }
  local w = { p[1] - a[1], p[2] - a[2], p[3] - a[3] }
  local function dot(x, y) return x[1] * y[1] + x[2] * y[2] + x[3] * y[3] end
  local vv, dv, dw, vw = dot(v, v), dot(d, v), dot(d, w), dot(v, w)
  local function clamp(x, hi) return math.max(0, math.min(hi, x)) end
  local den = vv - dv * dv
  local s = den > 1e-9 and clamp((dv * vw - vv * dw) / den, reach) or 0
  local u = vv > 0 and clamp((vw + s * dv) / vv, 1) or 0
  s = clamp(u * dv - dw, reach)
  local q = { w[1] + d[1] * s - v[1] * u, w[2] + d[2] * s - v[2] * u, w[3] + d[3] * s - v[3] * u }
  return math.sqrt(dot(q, q)), s
end

-- Does a shot from p along the unit vector d, no farther than reach, pass
-- within `near` of a body given as its points? How far along it does, or nil.
-- Any unit of length will do, the same for all.
function Sn.struck(p, d, reach, body, near)
  local best, at = nil, nil
  for k = 1, #body - 1 do
    local dist, s = nearest(p, d, reach, body[k], body[k + 1])
    if dist <= near and (best == nil or dist < best) then best, at = dist, s end
  end
  return at
end

return Sn
