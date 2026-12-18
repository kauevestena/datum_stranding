-- Field tools (M0b.2): the surveyor arrives with the facão, the pistol, the
-- fixture's rounds and (M2.3) the base receiver (field mission), and a facão cut clears the BR01 brush
-- patch: the tangle is disabled and the cut stubble placed in its stead.
-- M4a.1: a checkpoint restore hands back the brush and the rounds it stored:
-- a patch cut since grows back, and the pack holds the stored rounds again.
-- C1.3b: the brush patches are the current mission's; a new mission keeps
-- the kit and starts with none of its patches cut.
local world = require('openmw.world')
local types = require('openmw.types')
local util = require('openmw.util')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local Current = require('scripts.datum.current')
local def = Current.default()

local TOOLS = { facao = 'ds_facao', pistol = 'ds_pistol', round = 'ds_pistol_round' }
local BASE_ITEM = 'ds_base_receiver'   -- M2.3: the base, carried until installed (scripts/datum/mission.lua)
local BRUSH, BRUSH_CUT = 'ds_brush_patch', 'ds_brush_cut'

local equipped = false
local cleared = {}   -- brush patch id -> true
local stubble = {}   -- brush patch id -> the cut stubble placed for it
local tangles = {}   -- brush patch id -> its tangle, disabled while cut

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
  local e = V.toEngine(p.centerM, def)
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
  stubble[e.id] = cut
  tangles[e.id] = brush
  if not e.restore then world.players[1]:sendEvent('DatumBrushCleared', { id = e.id }) end
end

-- A patch cut after the checkpoint grows back: the tangle returns and its
-- stubble goes.
local function regrow(id)
  local p = patch(id)
  if not p or not cleared[id] then return end
  cleared[id] = nil
  local brush = tangles[id]
  if brush and brush:isValid() then brush.enabled = true end
  tangles[id] = nil
  local cut = stubble[id]
  if cut and cut:isValid() and cut.count > 0 then cut:remove() end
  stubble[id] = nil
end

-- The pack holds exactly n rounds.
local function setRounds(player, n)
  local inv = types.Actor.inventory(player)
  local have = inv:countOf(TOOLS.round)
  if have > n then
    local left = have - n
    for _, item in ipairs(inv:findAll(TOOLS.round)) do
      local take = math.min(left, item.count)
      if take > 0 then item:remove(take) left = left - take end
    end
  elseif have < n then
    world.createObject(TOOLS.round, n - have):moveInto(inv)
  end
end

-- A checkpoint's kit: the patches cleared then ({ id = true }) and its rounds.
local function restore(player, brushCleared, rounds)
  for _, p in ipairs(def.layout.brushPatches) do
    if brushCleared[p.id] and not cleared[p.id] then cutBrush({ id = p.id, restore = true })
    elseif not brushCleared[p.id] and cleared[p.id] then regrow(p.id) end
  end
  setRounds(player, rounds)
end

return {
  interfaceName = 'DatumField',
  interface = {
    cleared = function(id) return cleared[id] == true end,
    -- The patches cleared now, as a set of patch IDs.
    clearedSet = function()
      local set = {}
      for id in pairs(cleared) do set[id] = true end
      return set
    end,
    rounds = function(player) return types.Actor.inventory(player):countOf(TOOLS.round) end,
    -- C5.4b: the pack holds exactly n rounds (a mission's kit handed over).
    setRounds = setRounds,
    restore = restore,
  },
  engineHandlers = {
    onPlayerAdded = function(player)
      if not equipped then
        equipped = true
        giveTools(player)
      end
    end,
    onSave = function()
      return { equipped = equipped, cleared = cleared, stubble = stubble, tangles = tangles, missionId = def.missionId,
        baseId = def.chosenBaseId }
    end,
    onLoad = function(data)
      if not data then return end
      def = Current.fromSave(data)
      equipped, cleared = data.equipped == true, data.cleared or {}
      stubble, tangles = data.stubble or {}, data.tangles or {}
    end,
  },
  eventHandlers = {
    DatumCutBrush = cutBrush,
    DatumMissionSet = function(e)
      local nextDef = Current.load(e.missionId, e.baseId)
      if nextDef and nextDef ~= def then def, cleared = nextDef, {} end
    end,
  },
}
