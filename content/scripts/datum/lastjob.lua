-- The uncle's things in the world (C7.7, specs/sawmill.md): global.
--
-- In the open job, his tripod with his hat on it stands over the mark he
-- measured, and his pouch lies at its feet, until the Surveyor takes them
-- along with that mark's reading. The mission coordinator
-- (scripts/datum/mission.lua) tells this script every frame whether they are
-- still there (sync), so after a restore or a load they are as the state says.
--
-- Once the job is closed the tripod stands in the basement, from the visit it
-- was closed on until the end: the campaign (scripts/datum/campaign.lua) says
-- so (keepsake). E on it opens the journal at the closed line. Its name on
-- the engine's tooltip is the player's language's, unlike the other props'
-- (M6): its record is made here, from the addon's, with the text of the
-- string table, and made again when a save is loaded in the other language.
local core = require('openmw.core')
local types = require('openmw.types')
local util = require('openmw.util')
local world = require('openmw.world')
local I = require('openmw.interfaces')
local ENU = require('scripts.datum.enu')
local S = require('domain.survey')
local V = require('scripts.datum.valley')
local B = require('scripts.datum.basement_layout')

local L = core.l10n('DS')
local TRIPOD, POUCH = 'ds_sw_tripod', 'ds_sw_pouch'

local mission = nil           -- the mission the things are of
local things = {}             -- name -> object
local leaving = {}            -- objects to remove once their teleport has landed
local kept = nil              -- { object, name, loreId } in the basement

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
  for _, o in pairs(things) do
    if valid(o) then leaving[#leaving + 1] = o end
  end
  things = {}
end

-- On the ground at `at`, facing the base.
local function place(def, name, record, at)
  local o = world.createObject(record)
  local p = V.toEngine(at, def)
  local cell = world.getExteriorCell(ENU.cellOf(p))
  local z = core.land.getHeightAt(util.vector3(p[1], p[2], 0), cell)
  o:teleport(cell, util.vector3(p[1], p[2], z), { rotation = util.transform.rotateZ(V.yawTowards(at, def.base.markM)) })
  things[name] = o
end

-- Every frame of a mission: his things on their mark, or taken (nil: a mission without them).
local function sync(def, lj)
  removeWhenPlaced()
  if mission ~= def.missionId then
    clear()
    mission = def.missionId
  end
  if not lj then return end
  local there = valid(things.tripod)
  if lj.taken and there then
    clear()
    print('DATUM_LASTJOB taken')
  elseif not lj.taken and not there then
    place(def, 'tripod', TRIPOD, S.findPoint(def, def.lastjob.pointId).markM)
    place(def, 'pouch', POUCH, def.lastjob.pouchM)
    print('DATUM_LASTJOB placed point=' .. def.lastjob.pointId)
  end
end

-- The keepsake in the basement: loreId names the journal entry it opens.
local function keepsake(loreId)
  local name = L('basement.keepsake')
  if kept and valid(kept.object) and kept.name == name then return end
  if kept and valid(kept.object) then leaving[#leaving + 1] = kept.object end
  local template = types.Activator.records[B.keepsakeId]
  local record = world.createRecord(types.Activator.createRecordDraft({ template = template, name = name }))
  local o = world.createObject(record.id)
  local u, at = ENU.UNITS_PER_METRE, B.keepsake
  o:teleport(B.cellId, util.vector3(at[1] * u, at[2] * u, at[3] * u), { rotation = util.transform.rotateZ(math.rad(B.keepsakeYawDeg)) })
  kept = { object = o, name = name, loreId = loreId }
  print(('DATUM_LASTJOB keepsake name=%s'):format(name))
end

I.Activation.addHandlerForType(types.Activator, function(object, actor)
  if not (kept and object == kept.object and types.Player.objectIsInstance(actor)) then return end
  actor:sendEvent('DatumJournalOpen', { entry = 'lore.' .. kept.loreId })
  return false
end)

return {
  interfaceName = 'DatumLastJob',
  interface = {
    sync = sync,
    keepsake = keepsake,
    -- For probes: his things on the mark, by name, and the keepsake's object.
    things = function() return things end,
    kept = function() return kept and valid(kept.object) and kept.object or nil end,
  },
  engineHandlers = {
    onSave = function() return { mission = mission, things = things, kept = kept, leaving = leaving } end,
    onLoad = function(data)
      data = data or {}
      mission, things, kept, leaving = data.mission, data.things or {}, data.kept, data.leaving or {}
    end,
  },
}
