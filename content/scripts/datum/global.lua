-- Global coordinator: builds the greybox, owns the mission and runs the pure
-- domain once per update. The player script only sends input and draws.
local world = require('openmw.world')
local types = require('openmw.types')
local util = require('openmw.util')
local core = require('openmw.core')
local M = require('domain.mission')
local S = require('domain.survey')
local def = require('domain.fixtures.relay_01')
local ENU = require('scripts.datum.enu')
local PLACES = require('scripts.datum.greybox')

-- ENU origin: centre of an empty exterior cell, well above the water.
local CELL = 20
local ORIGIN = { CELL * 8192 + 4096, CELL * 8192 + 4096, 2000 }

local state, built, baseObject
local input = {}
local cmdId = 0
local lastEvents = {}

local function vec(enu)
  local p = ENU.toEngine(ORIGIN, enu)
  return util.vector3(p[1], p[2], p[3])
end

local records = {}
local function spawn(model, enu)
  if not records[model] then
    records[model] = world.createRecord(types.Static.createRecordDraft({ model = 'meshes/datum/' .. model .. '.dae' })).id
  end
  local o = world.createObject(records[model])
  o:teleport('', vec(enu))
  return o
end

local function movePlayer(enu, yaw)
  local e = { enu[1], enu[2], enu[3] + 0.3 }
  world.players[1]:teleport('', vec(e), { rotation = util.transform.rotateZ(yaw or 0) })
end

local function build()
  built = true
  for _, p in ipairs(PLACES) do spawn(p[1], { p[2], p[3], p[4] }) end
  state = M.new(def, { difficulty = 'easy' })
  -- Face the clearing from the road.
  movePlayer(def.spawnM, math.atan2(-def.spawnM[1], -def.spawnM[2]))
end

local function handle(events)
  for _, e in ipairs(events) do
    if e.type == 'BASE_DEPLOYED' and not baseObject then baseObject = spawn('base', def.base.markM) end
    if e.type == 'CHECKPOINT_RESTORED' then
      movePlayer(e.spawnM)
      if state.base.state == 'CARRIED' and baseObject then baseObject:remove(); baseObject = nil end
    end
    lastEvents[#lastEvents + 1] = e
  end
end

local function playerEnu()
  local p = world.players[1].position
  return ENU.toEnu(ORIGIN, { p.x, p.y, p.z })
end

local function view(X, coverage)
  local pending, nearest, nearestD = {}, nil, nil
  for _, p in ipairs(def.points) do
    if not state.observations[p.id] then
      pending[#pending + 1] = p.id
      local d = S.distH(X, p.markM)
      if not nearestD or d < nearestD then nearest, nearestD = p, d end
    end
  end
  local target = def.base
  if state.phase == 'SURVEY' and nearest then target = nearest end
  local context
  local dBase = S.dist3(X, def.base.markM)
  if state.phase == 'APPROACH' and dBase <= def.base.installRadiusM then context = 'INSTALL'
  elseif state.phase == 'RETURN' and dBase <= def.base.submitRadiusM then context = 'SUBMIT'
  elseif state.phase == 'SURVEY' then
    for _, p in ipairs(def.points) do
      if not state.observations[p.id] and S.dist3(X, p.markM) <= def.rover.targetRadiusM then context = 'OBSERVE' end
    end
  end
  return {
    phase = state.phase, X = X, protected = M.isProtected(def, X), coverage = coverage, pending = pending,
    target = { id = target.id, distance = S.distH(X, target.markM),
               bearing = ENU.bearing(target.markM[1] - X[1], target.markM[2] - X[2]) },
    context = context,
    setup = state.phase == 'COMMISSION' and state.base.setupElapsed or nil, setupTotal = def.base.setupSeconds,
    dwell = state.dwell and state.dwell.elapsed or nil, dwellTotal = def.rover.dwellSeconds,
    report = state.report, events = lastEvents,
  }
end

local function onUpdate(dt)
  if #world.players == 0 then return end
  if not built then build() return end
  if dt <= 0 then return end
  local X = playerEnu()
  -- Ignore the template cell until the opening teleport has happened.
  if math.abs(X[1]) > 2000 or math.abs(X[2]) > 2000 then return end
  local events, coverage = M.update(state, def, { dt = dt, X = X, running = input.running })
  handle(events)
  world.players[1]:sendEvent('DatumView', view(X, coverage))
  lastEvents = {}
end

local function onAction()
  if not state then return end
  local X = playerEnu()
  local action = 'OBSERVE'
  if state.phase == 'APPROACH' or state.phase == 'COMMISSION' then action = 'INSTALL'
  elseif S.dist3(X, def.base.markM) <= def.base.submitRadiusM then action = 'SUBMIT' end
  cmdId = cmdId + 1
  local r = M.command(state, def, { missionId = state.missionId, epoch = state.epoch, id = 'g' .. cmdId, action = action },
    { X = X, running = input.running })
  handle(r.events)
  if not r.ok then lastEvents[#lastEvents + 1] = { type = 'REFUSED', reason = r.reason, pointId = r.pointId, missing = r.missing } end
end

return {
  engineHandlers = {
    onUpdate = onUpdate,
    onSave = function()
      return { built = built, mission = state and M.save(state), records = records, base = baseObject, cmdId = cmdId }
    end,
    onLoad = function(d)
      if not d then return end
      built, records, baseObject, cmdId = d.built, d.records or {}, d.base, d.cmdId or 0
      if d.mission then state = M.load(def, d.mission) end
    end,
  },
  eventHandlers = {
    DatumInput = function(e) input = e end,
    DatumAction = onAction,
    DatumTestMove = function(e) movePlayer(e.enu, e.yaw) end,
  },
}
