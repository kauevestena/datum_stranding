-- The outsider in the world (C6.5, specs/orchard.md#the-outsider): global.
-- The mission coordinator (scripts/datum/mission.lua) tells it every frame
-- what the meeting is now (sync) and hands it the meeting's events (events).
-- Her figure (tools/gen_people.py) stands on her place while the mission has
-- her and she has not left; her own script (scripts/datum/person.lua) turns
-- her towards the Surveyor. E by her is the survey action alone (TALK), and
-- she cannot be looted. Out of a mission with an outsider there is no figure.
local core = require('openmw.core')
local I = require('openmw.interfaces')
local types = require('openmw.types')
local util = require('openmw.util')
local world = require('openmw.world')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')

local RECORDS = { DALVA = 'ds_dalva' }
local IS_PERSON = {}
for _, record in pairs(RECORDS) do IS_PERSON[record] = true end
local SCRIPT = 'scripts/datum/person.lua'

local figure = nil            -- her figure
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
  if valid(figure) then leaving[#leaving + 1] = figure end
  if figure then print('DATUM_OUTSIDER cleared') end
  figure = nil
end

local function spawn(def)
  local o = def.outsider
  figure = world.createObject(RECORDS[o.id])
  figure:addScript(SCRIPT, { missionId = def.missionId, baseId = def.chosenBaseId, noticeM = o.callRadiusM })
  local p = V.toEngine(o.positionM, def)
  local cx, cy = ENU.cellOf(p)
  local cell = world.getExteriorCell(cx, cy)
  local z = core.land.getHeightAt(util.vector3(p[1], p[2], 0), cell) + 20
  figure:teleport(cell, util.vector3(p[1], p[2], z), { onGround = true,
    rotation = util.transform.rotateZ(V.yawTowards(o.positionM, def.base.markM)) })
  print(('DATUM_OUTSIDER figure record=%s at=%.1f,%.1f'):format(figure.recordId, o.positionM[1], o.positionM[2]))
end

-- Every frame of a mission: her figure as the meeting is now (nil: no outsider).
local function sync(def, ou)
  removeWhenPlaced()
  local wanted = def.outsider ~= nil and ou ~= nil and not ou.gone
  if not wanted then
    if figure then clear() end
  elseif not valid(figure) then
    spawn(def)
  end
end

-- She gestures as she calls, warns or speaks.
local GESTURES = { OUTSIDER_CALLED = true, OUTSIDER_WARNED = true, OUTSIDER_AGAIN = true, OUTSIDER_TALKED = true }
local function events(_, list)
  if not valid(figure) then return end
  for _, e in ipairs(list) do
    if GESTURES[e.type] then figure:sendEvent('DatumPersonGesture', { kind = 'talk' }) end
  end
end

I.Activation.addHandlerForType(types.Creature, function(object)
  if IS_PERSON[object.recordId] then return false end
end)

return {
  interfaceName = 'DatumOutsider',
  interface = {
    -- Her figure, or nil.
    figure = function() return valid(figure) and figure or nil end,
    sync = sync,
    events = events,
  },
  engineHandlers = {
    onSave = function() return { figure = figure } end,
    onLoad = function(data)
      figure = data and data.figure or nil
      leaving = {}
    end,
  },
}
