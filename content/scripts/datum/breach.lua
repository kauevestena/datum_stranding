-- The lower quarter's props follow the attack (C5.4, C6.8, specs/breach.md):
-- global. tools/gen_breach.py places them all; this script enables and
-- disables them from the mission's attack state (domain/attack.lua):
--
--   the gap's own fence bays and glow   until the fence falls
--   the fallen and the chalked posts    from the fall
--   the hall's lamps, the strip's glow  dark from the fall to the quiet after
--     and the houses' windows
--   the beacon's small red light        while it charges
--   its small green light               charged, until it is lit
--   its white light                     lit, until the quiet after
--   the soldiers' cart and two lamps    in the quiet after
--
-- The quiet after begins in the moment of black at the attack's end
-- (scripts/datum/attack.lua). Out of mission 9 the script does nothing:
-- nobody is there to see the quarter, which the addon places with every prop
-- enabled. In it, before the fall, the quarter stands whole. The objects are
-- found in the quarter's cells (cell:getAll), since a disabled object never
-- becomes active again, once a game or load, and set whenever what they
-- should show changes. The engine keeps an object's enabled state in the save.
local I = require('openmw.interfaces')
local world = require('openmw.world')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local quarter = require('domain.fixtures.breach_09')

local GROUP = {
  ds_br_gap_fence = 'intact', ds_br_gap_glow = 'intact',
  ds_br_fallen = 'fallen', ds_br_chalk = 'fallen',
  ds_br_cart = 'guards', ds_br_guard_lamp = 'guards', ds_br_guard_light = 'guards',
  ds_br_yard_light = 'lamps', ds_br_lamp_light = 'lamps', ds_br_glow = 'lamps', ds_br_window = 'lamps',
  ds_br_beacon_red = 'red', ds_br_beacon_green = 'green', ds_br_beacon_white = 'white',
}
local GROUPS = { 'intact', 'fallen', 'guards', 'lamps', 'red', 'green', 'white' }

local objects = {}   -- object id -> { object, group }
local scanned = false
local shown = nil    -- the last state applied, as a signature

-- The quarter's cells: tools/gen_breach.py CELLS_X and CELLS_Y, about B91's.
local CX, CY = ENU.cellOf(V.toEngine(quarter.base.markM, quarter))
local WEST, EAST, SOUTH, NORTH = -2, 3, -2, 3

-- What the attack shows now.
local function current()
  local state = I.DatumMission and I.DatumMission.state()
  local def = I.DatumMission and I.DatumMission.definition()
  local at = state and def and def.attack and state.attack or nil
  if not at then return nil end
  return { started = at.started, charged = at.charged, lit = at.lit,
           quiet = at.ended and (not I.DatumAttack or I.DatumAttack.settled()) }
end

local function signature(now)
  return ('%s,%s,%s,%s'):format(tostring(now.started), tostring(now.charged), tostring(now.lit), tostring(now.quiet))
end

local function wanted(group, now)
  local attacked = now.started and not now.quiet
  if group == 'intact' then return not now.started end
  if group == 'fallen' then return now.started end
  if group == 'guards' then return now.quiet == true end
  if group == 'lamps' then return not attacked end
  if group == 'red' then return attacked and not now.charged end
  if group == 'green' then return attacked and now.charged and not now.lit end
  return attacked and now.lit
end

local function register(object)
  local group = GROUP[object.recordId]
  if group and not objects[object.id] then objects[object.id] = { object = object, group = group } end
end

local function scan()
  scanned = true
  for cx = CX + WEST, CX + EAST do
    for cy = CY + SOUTH, CY + NORTH do
      for _, o in ipairs(world.getExteriorCell(cx, cy):getAll()) do register(o) end
    end
  end
end

local function applyAll(now)
  local n = {}
  for _, g in ipairs(GROUPS) do n[g] = 0 end
  for id, entry in pairs(objects) do
    local o = entry.object
    if o:isValid() then
      local want = wanted(entry.group, now) == true
      if o.enabled ~= want then o.enabled = want end
      if want then n[entry.group] = n[entry.group] + 1 end
    else
      objects[id] = nil
    end
  end
  local parts = {}
  for _, g in ipairs(GROUPS) do parts[#parts + 1] = g .. '=' .. n[g] end
  print(('DATUM_BREACH props state=%s %s'):format(signature(now), table.concat(parts, ' ')))
end

return {
  interfaceName = 'DatumBreach',
  interface = {
    -- The props by group: how many are enabled and how many in all.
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
  },
  engineHandlers = {
    onLoad = function() objects, scanned, shown = {}, false, nil end,
    onUpdate = function()
      local now = current()
      if not now then shown = nil return end
      local sig = signature(now)
      if sig == shown then return end
      shown = sig
      if not scanned then scan() end
      applyAll(now)
    end,
  },
}
