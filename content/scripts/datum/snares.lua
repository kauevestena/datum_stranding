-- The snares of Survival in the world (C7.11,
-- specs/difficulty.md#how-a-snare-looks): global. The mission coordinator
-- (scripts/datum/mission.lua) tells it every frame how the traps stand
-- (sync). A snare is drawn once it is spotted, lies sprung once it has gone
-- off or been disarmed, and is gone when the traps are selected again
-- (domain/snares.lua). The player's script gets the bodies of those still
-- set, for the line of a shot (scripts/datum/player.lua). A snare that goes
-- off is heard, each kind its own way (C7.15): the coordinator hands over the
-- mission's events (hear).
local core = require('openmw.core')
local util = require('openmw.util')
local world = require('openmw.world')
local ENU = require('scripts.datum.enu')
local Sn = require('domain.snares')
local V = require('scripts.datum.valley')

local U = ENU.UNITS_PER_METRE

local mission = nil           -- the mission the snares are of
local snares = {}             -- trap ID -> its object
local leaving = {}            -- objects to remove once their teleport has landed
local told = nil              -- what the player's script was last told
local going = {}              -- trap ID -> it has just gone off and is yet to be heard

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

local function drop(id)
  if valid(snares[id]) then leaving[#leaving + 1] = snares[id] end
  snares[id] = nil
end

local function ground(x, y)
  return core.land.getHeightAt(util.vector3(x, y, 0), world.getExteriorCell(ENU.cellOf({ x, y })))
end

-- Lying with the ground: turned its own way, then leant as the slope does.
local function lie(x, y, yaw)
  local d = 0.5 * U
  local n = util.vector3(ground(x - d, y) - ground(x + d, y), ground(x, y - d) - ground(x, y + d), 2 * d):normalize()
  local up = util.vector3(0, 0, 1)
  local turn = util.transform.rotateZ(yaw)
  local axis = up:cross(n)
  if axis:length() < 1e-4 then return turn end
  local angle = math.acos(math.max(-1, math.min(1, n.z)))
  local lean = util.transform.rotate(angle, axis:normalize())
  if (lean * up - n):length() > 0.01 then lean = util.transform.rotate(-angle, axis:normalize()) end
  return lean * turn
end

local function place(def, id, record)
  local o = world.createObject(record)
  local centre
  for _, site in ipairs(def.layout.trapSites) do
    if site.id == id then centre = site.centerM end
  end
  local p = V.toEngine(centre, def)
  o:teleport(world.getExteriorCell(ENU.cellOf(p)), util.vector3(p[1], p[2], ground(p[1], p[2])), {
    rotation = lie(p[1], p[2], math.rad(Sn.yawDeg(def, id))) })
  snares[id] = o
  told = nil
  print(('DATUM_SNARE placed id=%s record=%s at=%.1f,%.1f'):format(id, record, centre[1], centre[2]))
end

-- The sound is the sprung snare's, so that it comes from where it lies and
-- lasts as long as it does: played once it is in the world.
local function hear(events)
  for _, e in ipairs(events) do
    local id = Sn.goesOff(e)
    if id then going[id] = true end
  end
end
local function goOff(def, shown)
  for id in pairs(going) do
    local o = snares[id]
    if shown[id] ~= 'SPRUNG' then
      going[id] = nil
    elseif valid(o) and o.cell then
      going[id] = nil
      local sound = 'ds_snare_' .. Sn.kind(def, id) .. '_off'
      core.sound.playSound3d(sound, o)
      print(('DATUM_SNARE heard id=%s sound=%s'):format(id, sound))
    end
  end
end

-- Every frame of a mission: the snares as its state has them.
local function sync(def, state, player)
  removeWhenPlaced()
  if mission ~= def.missionId then
    for id in pairs(snares) do leaving[#leaving + 1] = valid(snares[id]) and snares[id] or nil end
    snares, told, going = {}, nil, {}
    mission = def.missionId
  end
  local shown = Sn.shown(state)
  for id in pairs(snares) do
    if not shown[id] then drop(id) told = nil end
  end
  for id, how in pairs(shown) do
    local want = 'ds_snare_' .. Sn.kind(def, id) .. (how == 'SPRUNG' and '_sprung' or '')
    if not valid(snares[id]) or snares[id].recordId ~= want then
      drop(id)
      place(def, id, want)
    end
  end
  goOff(def, shown)
  if told then return end
  -- A snare placed this frame stands where it will once its teleport lands.
  told = true
  local bodies = {}
  for id, how in pairs(shown) do
    local o = snares[id]
    if how == 'SET' and o.cell then
      local body = {}
      for k, q in ipairs(Sn.BODY[Sn.kind(def, id)]) do
        body[k] = o.position + o.rotation * (util.vector3(q[1], q[2], q[3]) * U)
      end
      bodies[id] = body
    elseif how == 'SET' then
      told = nil
    end
  end
  if told then player:sendEvent('DatumSnares', { bodies = bodies }) end
end

return {
  interfaceName = 'DatumSnares',
  interface = {
    -- The object of a snare that shows, or nil.
    object = function(id) return valid(snares[id]) and snares[id] or nil end,
    sync = sync,
    hear = hear,
  },
  engineHandlers = {
    onSave = function() return { mission = mission, snares = snares } end,
    onLoad = function(data)
      mission, snares, leaving, told = data and data.mission or nil, data and data.snares or {}, {}, nil
      going = {}
    end,
  },
}
