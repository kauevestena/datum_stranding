-- Encounter director (M0b.1): keeps the level's patrols populated at runtime.
-- Each active patrol has one mutant ant, created when the level gains the
-- patrol and removed when it loses it (perils.populationChange); ants that
-- stay get the new level's stats live. Each ant runs scripts/datum/creature.lua.
-- M4a.1: a checkpoint restore puts every ant back at its patrol's start.
local types = require('openmw.types')
local world = require('openmw.world')
local util = require('openmw.util')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local P = require('domain.perils')
local S = require('domain.survey')
local F = require('domain.field')
local def = require('domain.fixtures.relay_01')

local RECORD = 'ds_mutant_ant'
local SCRIPT = 'scripts/datum/creature.lua'

local level = def.encounter.defaultDifficulty
local populated = false
local ants = {}    -- patrol id -> ant object
local leaving = {} -- ants to remove once they are in the world
local modes = {}   -- patrol id -> last reported mode

local function patrol(id)
  for _, p in ipairs(def.layout.patrols) do if p.id == id then return p end end
end

local function playerEnu()
  local pl = world.players[1]
  if not pl then return def.spawnM end
  local p = pl.position
  return ENU.toEnu(ENU.VALLEY_ORIGIN, { p.x, p.y, p.z })
end

-- The first node of the patrol at least spawnMinDistanceM from the player,
-- else the farthest one.
local function spawnNode(id, from)
  local nodes = patrol(id).nodesM
  local minD = def.encounter.creatureCommon.spawnMinDistanceM
  local far, farD = 1, -1
  for i, n in ipairs(nodes) do
    local d = S.distH(n, from)
    if d >= minD then return i end
    if d > farD then far, farD = i, d end
  end
  return far
end

local function place(ant, at, towards)
  local p = V.toEngine(at)
  local cx, cy = ENU.cellOf(p)
  ant:teleport(world.getExteriorCell(cx, cy), util.vector3(p[1], p[2], p[3] + 50),
    { onGround = true, rotation = util.transform.rotateZ(V.yawTowards(at, towards)) })
end

local function spawn(id, at)
  local nodes = patrol(id).nodesM
  local i = at or spawnNode(id, playerEnu())
  local ant = world.createObject(RECORD)
  ant:addScript(SCRIPT, { patrolId = id, level = level, node = i % #nodes + 1 })
  place(ant, nodes[i], nodes[i % #nodes + 1])
  ants[id], modes[id] = ant, 'patrol'
end

-- An ant created this frame is not in a cell until its teleport lands and
-- cannot be removed yet, so removal waits for that.
local function removeWhenPlaced()
  for i = #leaving, 1, -1 do
    local ant = leaving[i]
    if not ant:isValid() then
      table.remove(leaving, i)
    elseif ant.count > 0 and ant.cell then
      ant:remove()
      table.remove(leaving, i)
    end
  end
end

local function despawn(id)
  local ant = ants[id]
  if ant then leaving[#leaving + 1] = ant end
  ants[id], modes[id] = nil, nil
  removeWhenPlaced()
end

local function populate()
  populated = true
  for _, id in ipairs(P.population(def, level)) do
    if not ants[id] then spawn(id) end
  end
end

-- A checkpoint restore (M4a.1): every ant of the level back at the first node
-- of its patrol, patrolling, at full health; a defeated ant comes back.
local function resetPatrols()
  for _, id in ipairs(P.population(def, level)) do
    local ant = ants[id]
    if ant and (not ant:isValid() or types.Actor.isDead(ant)) then
      despawn(id)
      ant = nil
    end
    if ant then
      local nodes = patrol(id).nodesM
      place(ant, nodes[1], nodes[2])
      modes[id] = 'patrol'
      ant:sendEvent('DatumCreatureReset', { node = 2, heal = true })
    else
      spawn(id, 1)
    end
  end
end

local function setLevel(newLevel)
  assert(P.isLevel(newLevel), 'unknown difficulty ' .. tostring(newLevel))
  local change = P.populationChange(def, level, newLevel)
  level = newLevel
  for _, id in ipairs(change.remove) do despawn(id) end
  for id, ant in pairs(ants) do
    if ant:isValid() then ant:sendEvent('DatumLevel', { level = level }) end
  end
  for _, id in ipairs(change.add) do spawn(id) end
end

return {
  interfaceName = 'DatumEncounter',
  interface = {
    level = function() return level end,
    resetPatrols = resetPatrols,
    setLevel = setLevel,
    ants = function() return ants end,
    mode = function(id) return modes[id] end,
    -- Move an ant (ENU) facing a point and send it back to patrol from `node`.
    place = function(id, at, towards, node)
      local ant = ants[id]
      place(ant, at, towards)
      modes[id] = 'patrol'
      ant:sendEvent('DatumCreatureReset', { node = node or 1 })
    end,
  },
  engineHandlers = {
    onUpdate = function()
      if #leaving > 0 then removeWhenPlaced() end
      if not populated and world.players[1] then populate() end
    end,
    onSave = function() return { level = level, ants = ants, populated = populated } end,
    onLoad = function(data)
      if not data then return end
      level, ants, populated = data.level or level, data.ants or {}, data.populated == true
      for id in pairs(ants) do modes[id] = 'patrol' end
    end,
  },
  eventHandlers = {
    DatumSetDifficulty = function(e) setLevel(e.level) end,
    DatumCreatureMode = function(e) modes[e.id] = e.mode end,
    -- A noise from the player: every ant that hears it investigates.
    DatumNoise = function(e)
      for _, ant in pairs(ants) do
        if ant:isValid() and ant.count > 0 then
          local p = ant.position
          if F.hears(def, ENU.toEnu(ENU.VALLEY_ORIGIN, { p.x, p.y, p.z }), e.kind, e.at) then
            ant:sendEvent('DatumNoise', { at = e.at, kind = e.kind })
          end
        end
      end
    end,
  },
}
