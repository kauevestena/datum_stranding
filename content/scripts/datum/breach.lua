-- The lower quarter's props follow the rescue (C5.4, specs/breach.md):
-- global. tools/gen_breach.py places them all; this script enables and
-- disables them from the mission's rescue state (domain/rescue.lua):
--
--   the gap's own fence bays and glow   until the fence falls
--   the fallen and the chalked posts    from the fall
--   the guards' cart and two lamps      from the rescue's end
--   each house's window light           until its household is lost
--
-- Out of mission 9 the script does nothing: nobody is there to see the
-- quarter, which the addon places with every prop enabled. In it, before the
-- fall, the quarter stands whole. The objects are found as their cells become active (onObjectActive)
-- and, since a disabled object never becomes active again, in the cells
-- they stand in (cell:getAll) whenever what they should show changes. Each
-- is set to what it should show then. The engine keeps an object's enabled
-- state in the save.
local I = require('openmw.interfaces')
local world = require('openmw.world')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local S = require('domain.survey')
local quarter = require('domain.fixtures.breach_09')

local GROUP = {
  ds_br_gap_fence = 'intact', ds_br_gap_glow = 'intact',
  ds_br_fallen = 'fallen', ds_br_chalk = 'fallen',
  ds_br_cart = 'guards', ds_br_guard_lamp = 'guards', ds_br_guard_light = 'guards',
  ds_br_window = 'window',
}

local objects = {}   -- object id -> { object, group, householdId }
local shown = nil    -- the last state applied, as a signature

-- The exterior cells the switched props stand in: the gap's and the houses'.
local CELLS = {}
do
  local seen = {}
  local r = quarter.rescue
  local at = { r.fallenPostM, { r.breachEndsEN[1][1] - 5, r.breachEndsEN[1][2] - 7, 0 },
               { r.breachEndsEN[2][1] - 5, r.breachEndsEN[2][2] + 7, 0 } }
  for _, h in ipairs(r.households) do at[#at + 1] = h.doorM end
  for _, p in ipairs(at) do
    for _, de in ipairs({ -8, 8 }) do
      for _, dn in ipairs({ -8, 8 }) do
        local cx, cy = ENU.cellOf(V.toEngine({ p[1] + de, p[2] + dn, p[3] or 0 }, quarter))
        local key = cx .. ',' .. cy
        if not seen[key] then seen[key] = true CELLS[#CELLS + 1] = { cx, cy } end
      end
    end
  end
end

-- The household whose house a window light stands in: the nearest door.
local function householdOf(object)
  local p = object.position
  local X = V.toEnu({ p.x, p.y, p.z }, quarter)
  local best, bestD = nil, nil
  for _, h in ipairs(quarter.rescue.households) do
    local d = S.distH(X, h.doorM)
    if not bestD or d < bestD then best, bestD = h.id, d end
  end
  return best
end

-- What the rescue shows now: started, ended and the households lost.
local function current()
  local state = I.DatumMission and I.DatumMission.state()
  local def = I.DatumMission and I.DatumMission.definition()
  local rs = state and def and def.rescue and state.rescue or nil
  if not rs then return nil end
  local lost = {}
  if rs then
    for id, v in pairs(rs.households) do if v == 'LOST' then lost[id] = true end end
  end
  return { started = rs.started, ended = rs.ended, lost = lost }
end

local function signature(now)
  local ids = {}
  for id in pairs(now.lost) do ids[#ids + 1] = id end
  table.sort(ids)
  return tostring(now.started) .. tostring(now.ended) .. table.concat(ids, ',')
end

local function wanted(entry, now)
  if entry.group == 'intact' then return not now.started end
  if entry.group == 'fallen' then return now.started end
  if entry.group == 'guards' then return now.ended end
  return not now.lost[entry.householdId]
end

local function register(object)
  local group = GROUP[object.recordId]
  if not group or objects[object.id] then return end
  local entry = { object = object, group = group }
  if group == 'window' then entry.householdId = householdOf(object) end
  objects[object.id] = entry
  return entry
end

local function scan()
  for _, c in ipairs(CELLS) do
    for _, o in ipairs(world.getExteriorCell(c[1], c[2]):getAll()) do register(o) end
  end
end

local function apply(entry, now)
  local o = entry.object
  if not o:isValid() then return false end
  local want = wanted(entry, now)
  if o.enabled ~= want then o.enabled = want end
  return true
end

local function applyAll(now)
  local n = { intact = 0, fallen = 0, guards = 0, window = 0 }
  for id, entry in pairs(objects) do
    if apply(entry, now) then
      if wanted(entry, now) then n[entry.group] = n[entry.group] + 1 end
    else
      objects[id] = nil
    end
  end
  print(('DATUM_BREACH props started=%s ended=%s intact=%d fallen=%d guards=%d windows=%d'):format(
    tostring(now.started), tostring(now.ended), n.intact, n.fallen, n.guards, n.window))
end

return {
  interfaceName = 'DatumBreach',
  interface = {
    -- The props found so far, by group: how many are enabled and how many in all.
    counts = function()
      local out = {}
      for _, entry in pairs(objects) do
        local o = entry.object
        if o:isValid() then
          local c = out[entry.group] or { enabled = 0, total = 0 }
          c.total = c.total + 1
          if o.enabled then c.enabled = c.enabled + 1 end
          out[entry.group] = c
        end
      end
      return out
    end,
    -- Whether a household's window light is on (nil while none is found).
    window = function(householdId)
      for _, entry in pairs(objects) do
        if entry.group == 'window' and entry.householdId == householdId and entry.object:isValid() then
          return entry.object.enabled
        end
      end
      return nil
    end,
  },
  engineHandlers = {
    onObjectActive = function(object)
      local entry = register(object)
      local now = current()
      if entry and now then apply(entry, now) end
    end,
    onUpdate = function()
      local now = current()
      if not now then shown = nil return end
      local sig = signature(now)
      if sig == shown then return end
      shown = sig
      scan()
      applyAll(now)
    end,
  },
}
