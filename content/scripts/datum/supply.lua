-- The bags with bullets in the world (C7.1b, specs/bestiary.md#the-bags):
-- global. The mission coordinator (scripts/datum/mission.lua) tells it every
-- frame which are empty now (sync). A bag (tools/gen_props.py) lies on its
-- place while its mission is played, closed and with its bullets showing, or
-- open and empty once searched: after a restore or a load it is as the state
-- says. E beside one is the survey action (SEARCH_BAG).
local core = require('openmw.core')
local util = require('openmw.util')
local world = require('openmw.world')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')

local FULL, EMPTY = 'ds_patrol_bag', 'ds_patrol_bag_open'

local mission = nil           -- the mission the bags are of
local bags = {}               -- bag ID -> its object
local leaving = {}            -- objects to remove once their teleport has landed

local function valid(o) return o ~= nil and o:isValid() end

-- An object created this frame is not in a cell until its teleport lands
-- and cannot be removed yet (scripts/datum/encounter.lua).
local function removeWhenPlaced()
  for i = #leaving, 1, -1 do
    local o = leaving[i]
    if not o:isValid() then
      table.remove(leaving, i)
    elseif o.count > 0 and o.cell then
      o:remove()
      table.remove(leaving, i)
    end
  end
end

local function clear()
  for _, o in pairs(bags) do
    if valid(o) then leaving[#leaving + 1] = o end
  end
  bags = {}
end

-- On the ground, its front towards the base.
local function place(def, bag, record)
  local o = world.createObject(record)
  local p = V.toEngine(bag.positionM, def)
  local cell = world.getExteriorCell(ENU.cellOf(p))
  local z = core.land.getHeightAt(util.vector3(p[1], p[2], 0), cell)
  o:teleport(cell, util.vector3(p[1], p[2], z), {
    rotation = util.transform.rotateZ(V.yawTowards(bag.positionM, def.base.markM)) })
  bags[bag.id] = o
  print(('DATUM_SUPPLY placed id=%s record=%s at=%.1f,%.1f'):format(bag.id, record, bag.positionM[1], bag.positionM[2]))
end

-- Every frame of a mission: its bags as the state has them (nil: none).
local function sync(def, sy)
  removeWhenPlaced()
  if mission ~= def.missionId then
    clear()
    mission = def.missionId
  end
  if not sy then return end
  for _, bag in ipairs(def.supplies) do
    local want = sy.taken[bag.id] and EMPTY or FULL
    local o = bags[bag.id]
    if not valid(o) or o.recordId ~= want then
      if valid(o) then leaving[#leaving + 1] = o end
      place(def, bag, want)
    end
  end
end

return {
  interfaceName = 'DatumSupply',
  interface = {
    -- The object of a bag, or nil.
    bag = function(id) return valid(bags[id]) and bags[id] or nil end,
    sync = sync,
  },
  engineHandlers = {
    onSave = function() return { mission = mission, bags = bags } end,
    onLoad = function(data)
      mission, bags, leaving = data and data.mission or nil, data and data.bags or {}, {}
    end,
  },
}
