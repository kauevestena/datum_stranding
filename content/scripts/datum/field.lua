-- Field tools (M0b.2): the surveyor arrives with the facão, the pistol, the
-- fixture's rounds and (M2.3) the base receiver (field mission), and a facão cut clears the BR01 brush
-- patch: the tangle is disabled and the cut stubble placed in its stead.
local world = require('openmw.world')
local types = require('openmw.types')
local util = require('openmw.util')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local def = require('domain.fixtures.relay_01')

local TOOLS = { facao = 'ds_facao', pistol = 'ds_pistol', round = 'ds_pistol_round' }
local BASE_ITEM = 'ds_base_receiver'   -- M2.3: the base, carried until installed (scripts/datum/mission.lua)
local BRUSH, BRUSH_CUT = 'ds_brush_patch', 'ds_brush_cut'

local equipped = false
local cleared = {}   -- brush patch id -> true

local function giveTools(player)
  local inv = types.Actor.inventory(player)
  world.createObject(TOOLS.facao):moveInto(inv)
  world.createObject(TOOLS.pistol):moveInto(inv)
  world.createObject(TOOLS.round, def.encounter.pistol.rounds):moveInto(inv)
  world.createObject(BASE_ITEM):moveInto(inv)
end

local function patch(id)
  for _, p in ipairs(def.layout.brushPatches) do if p.id == id then return p end end
end

-- The placed tangle of a patch: the brush static nearest its centre.
local function tangle(p)
  local e = V.toEngine(p.centerM)
  local cx, cy = ENU.cellOf(e)
  local best, bestD = nil, nil
  for _, o in ipairs(world.getExteriorCell(cx, cy):getAll(types.Static)) do
    if o.recordId == BRUSH then
      local d = (o.position - util.vector3(e[1], e[2], e[3])):length()
      if not bestD or d < bestD then best, bestD = o, d end
    end
  end
  return best
end

local function cutBrush(e)
  local p = patch(e.id)
  if not p or cleared[e.id] then return end
  local brush = tangle(p)
  if not brush then return end
  cleared[e.id] = true
  brush.enabled = false
  local cut = world.createObject(BRUSH_CUT)
  cut:teleport(brush.cell, brush.position, { rotation = brush.rotation })
  world.players[1]:sendEvent('DatumBrushCleared', { id = e.id })
end

return {
  interfaceName = 'DatumField',
  interface = {
    cleared = function(id) return cleared[id] == true end,
  },
  engineHandlers = {
    onPlayerAdded = function(player)
      if not equipped then
        equipped = true
        giveTools(player)
      end
    end,
    onSave = function() return { equipped = equipped, cleared = cleared } end,
    onLoad = function(data)
      if not data then return end
      equipped, cleared = data.equipped == true, data.cleared or {}
    end,
  },
  eventHandlers = { DatumCutBrush = cutBrush },
}
