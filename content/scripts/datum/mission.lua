-- Mission coordinator (global, M0b.3): owns the mission state of the pure
-- domain (domain/mission.lua), feeds it the player's position and actions
-- every frame, runs its commands and keeps it in the save. It also decides
-- whether the engine may save: manual saves are accepted only while the
-- player is protected (specs/field-mission.md#saving).
--
-- The engine refuses every save, quick save and menu save alike, while the
-- CharGenState global is not -1 (M0b.3). The template's start script used to
-- reset it to -1; the generated addon overrides that (tools/gen_valley.py),
-- so this script owns the value: -1 inside the refuge, 1 outside.
local core = require('openmw.core')
local types = require('openmw.types')
local world = require('openmw.world')
local ENU = require('scripts.datum.enu')
local M = require('domain.mission')
local def = require('domain.fixtures.relay_01')

local CAN_SAVE, CANNOT_SAVE = -1, 1

local state = nil
local commandId = 0
local dodging, damaged = false, false
local allowed = nil   -- the CharGenState last written

local function enu(p) return ENU.toEnu(ENU.VALLEY_ORIGIN, { p.x, p.y, p.z }) end

local function publish(player, events)
  if player and #events > 0 then player:sendEvent('DatumMissionEvents', { events = events }) end
  for _, e in ipairs(events) do
    print(('DATUM_MISSION event=%s%s'):format(e.type, e.cause and (' cause=' .. e.cause) or ''))
  end
end

-- Saving is allowed exactly while the player is protected.
local function updateSaving(player)
  local value = M.canSave(def, enu(player.position)) and CAN_SAVE or CANNOT_SAVE
  if value == allowed then return end
  world.mwscript.getGlobalVariables(player).chargenstate = value
  allowed = value
end

local function onUpdate(dt)
  local player = world.players[1]
  if not player or not state then return end
  updateSaving(player)
  if dt <= 0 then return end
  local running = types.Actor.getCurrentSpeed(player) / ENU.UNITS_PER_METRE
    > (def.encounter.player.walkMps + def.encounter.player.runMps) / 2
  local events = M.update(state, def, {
    dt = dt, X = enu(player.position), running = running, dodging = dodging,
    weaponDrawn = types.Actor.getStance(player) ~= types.Actor.STANCE.Nothing,
    damaged = damaged,
  })
  damaged = false
  publish(player, events)
end

-- A player action: { action = 'INSTALL' | 'OBSERVE' | 'SUBMIT' | ..., targetId }.
local function command(e)
  local player = world.players[1]
  if not player or not state then return end
  commandId = commandId + 1
  local result = M.command(state, def,
    { missionId = state.missionId, epoch = state.epoch, id = commandId, action = e.action, targetId = e.targetId },
    { X = enu(player.position), weaponDrawn = types.Actor.getStance(player) ~= types.Actor.STANCE.Nothing,
      running = false, dodging = dodging })
  print(('DATUM_MISSION command=%s ok=%s reason=%s'):format(e.action, tostring(result.ok), tostring(result.reason)))
  publish(player, result.events)
  player:sendEvent('DatumCommandResult', { action = e.action, ok = result.ok, reason = result.reason })
end

return {
  interfaceName = 'DatumMission',
  interface = {
    -- The live state, for probes and HUD adapters: read it, never change it.
    state = function() return state end,
  },
  engineHandlers = {
    onInit = function() state = M.new(def) end,
    onUpdate = onUpdate,
    onPlayerAdded = function(player) allowed = nil updateSaving(player) end,
    onSave = function() return { mission = M.save(state), commandId = commandId } end,
    onLoad = function(data)
      local events
      state, events = M.load(def, data and data.mission)
      if not state then
        print('DATUM_MISSION load refused reason=' .. tostring(events))
        state, events = M.new(def), {}
      end
      commandId = data and data.commandId or 0
      dodging, damaged, allowed = false, false, nil
      -- The player may not be in the world yet: tell them next frame.
      for _, e in ipairs(events) do print('DATUM_MISSION event=' .. e.type .. ' cause=' .. tostring(e.cause)) end
    end,
  },
  eventHandlers = {
    DatumCommand = command,
    DatumDodge = function(e) dodging = e.phase == 'start' end,
    DatumPlayerHurt = function() damaged = true end,
  },
}
