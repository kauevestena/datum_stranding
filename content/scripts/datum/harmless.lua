-- The harmless ones in the world (C7.5, specs/bestiary.md): global. A
-- mission's mantis or butterfly (layout.harmless) is there on every level, put
-- on its first place when the mission is loaded and again at a checkpoint
-- restore, each with bystander.lua on it. Nothing about them is told to the
-- mission: no event of theirs leaves this script and that one.
local core = require('openmw.core')
local types = require('openmw.types')
local util = require('openmw.util')
local world = require('openmw.world')
local ENU = require('scripts.datum.enu')
local H = require('domain.harmless')
local V = require('scripts.datum.valley')
local Current = require('scripts.datum.current')
local def = Current.default()

local SCRIPT = 'scripts/datum/bystander.lua'
local RECORD = { mantis = 'ds_mantis', butterfly = 'ds_butterfly' }

local here = {}               -- ID -> its object
local placed = {}             -- ID -> true once it was put there: a dead one is not replaced
local leaving = {}            -- objects to remove once their teleport has landed

local function valid(o) return o ~= nil and o:isValid() and o.count > 0 end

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

-- On the ground at its first place, looking at its second.
local function place(o, id)
  local at, towards = H.start(def, id)
  local p = V.toEngine({ at[1], at[2], 0 }, def)
  local cell = world.getExteriorCell(ENU.cellOf(p))
  local z = core.land.getHeightAt(util.vector3(p[1], p[2], 0), cell)
  o:teleport(cell, util.vector3(p[1], p[2], z + 10), { onGround = true, rotation = util.transform.rotateZ(V.yawTowards(at, towards)) })
end

local function spawn(one)
  local o = world.createObject(RECORD[one.species])
  o:addScript(SCRIPT, { id = one.id, missionId = def.missionId, baseId = def.chosenBaseId })
  place(o, one.id)
  here[one.id], placed[one.id] = o, true
  print(('DATUM_HARMLESS placed id=%s species=%s'):format(one.id, one.species))
end

local function clear()
  for _, o in pairs(here) do leaving[#leaving + 1] = o end
  here, placed = {}, {}
end

-- A checkpoint restore: each back where it began, a dead one too.
local function reset()
  for _, one in ipairs(H.all(def)) do
    local o = here[one.id]
    if valid(o) and not types.Actor.isDead(o) then
      place(o, one.id)
      o:sendEvent('DatumHarmlessReset', {})
    else
      if o then leaving[#leaving + 1] = o end
      here[one.id], placed[one.id] = nil, nil
    end
  end
end

return {
  interfaceName = 'DatumHarmless',
  interface = { reset = reset, all = function() return here end },
  engineHandlers = {
    onUpdate = function()
      if #leaving > 0 then removeWhenPlaced() end
      if not world.players[1] then return end
      for _, one in ipairs(H.all(def)) do
        if not placed[one.id] then spawn(one) end
      end
    end,
    onSave = function() return { missionId = def.missionId, baseId = def.chosenBaseId, here = here, placed = placed } end,
    onLoad = function(data)
      if not data then return end
      def = Current.fromSave(data)
      here, placed = data.here or {}, data.placed or {}
    end,
  },
  eventHandlers = {
    DatumMissionSet = function(e)
      local nextDef = Current.load(e.missionId, e.baseId)
      if not nextDef or nextDef == def then return end
      clear()
      def = nextDef
    end,
    -- A shot that goes its way finds a mantis already elsewhere.
    DatumNoise = function(e)
      if e.kind ~= 'shot' then return end
      local yaw = math.deg(world.players[1].rotation:getYaw())
      for _, o in pairs(here) do
        if valid(o) then
          local p = o.position
          if H.shotNear(V.toEnu({ p.x, p.y, p.z }, def), e.at, yaw) then o:sendEvent('DatumStartled', {}) end
        end
      end
    end,
  },
}
