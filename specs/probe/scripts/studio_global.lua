-- The wiki's portrait studio (tools/gen_wiki_images.py, tools/omw_probe.sh
-- --studio): puts one sitter at a time in the light, and the ranging pole
-- beside those that need one. U: engine units per metre.
local world = require('openmw.world')
local util = require('openmw.util')
local types = require('openmw.types')
local U = 69.99125109
local CELL = 'ds_studio'
local here = {}

local function place(id, at, turn)
  local o = world.createObject(id)
  o:teleport(CELL, at * U, util.transform.rotateZ(math.rad(turn)))
  if types.Actor.objectIsInstance(o) then o:addScript('scripts/studio_still.lua') end
  here[#here + 1] = o
end
return { eventHandlers = {
  StudioEnter = function(e)
    e.player:teleport(CELL, util.vector3(e.x, e.y, 0) * U, util.transform.rotateZ(math.rad(e.turn)))
  end,
  StudioSit = function(e)
    for _, o in ipairs(here) do if o:isValid() then o:remove() end end
    here = {}
    if e.id then place(e.id, util.vector3(0, 0, 0), e.turn) end
    if e.pole then place('ds_studio_pole', util.vector3(e.pole, -0.35, 0), 0) end
  end,
} }
