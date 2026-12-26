-- Kauê in the world (C5.8b, specs/divide.md#kauê-and-the-duel): global. The
-- mission coordinator (scripts/datum/mission.lua) asks it where he is for
-- each update and command (position), hands it the duel's events (events)
-- and, every frame, what the duel is now (sync); this script puts his
-- figure where the duel says:
--
--   KAUE_JAMMED     his figure with the shield (ds_kaue) off the Surveyor on the
--                   valley's side, put there behind the JAMMING panel so nobody sees him appear
--   KAUE_CAME       the same, for a save from before C5.12
--   KAUE_RESET      a fresh figure where the restore puts him, with or without the shield
--   KAUE_WITHDRAWN  no figure
--   SHIELD_BROKEN   the figure without it (ds_kaue_bare) in his place, and the
--                   shield's two halves (ds_dv_shield_broken) on the ground where it broke
--   JAM_BURST       the jam into the pack (C6.9): he runs round the Surveyor, and the
--                   haze and the shriek (scripts/datum/interference.lua) until it ends
--   KAUE_SPOKE      his talk, the first of all in close-up (scripts/datum/closeup.lua); KAUE_DOWN his fall, breathing
--
-- His own script (scripts/datum/kaue.lua) runs his conduct. A script runs only
-- while its object's cell is loaded, and the engine moves an actor only
-- within its actor processing range of the player (7168 units, about 102 m).
-- When the Surveyor leaves him behind, his cell not loaded or he beyond
-- PROCESS_M of them, this script walks him on after them itself, a step every
-- WALK_PERIOD at the duel's walk speed, until his own script can take him on. His body cannot be
-- looted, and E by it is the survey action alone (KNEEL). Out of a mission
-- with a duel, there is no figure.
local core = require('openmw.core')
local I = require('openmw.interfaces')
local types = require('openmw.types')
local util = require('openmw.util')
local world = require('openmw.world')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local Du = require('domain.duel')

local RECORD, BARE, HALVES = 'ds_kaue', 'ds_kaue_bare', 'ds_dv_shield_broken'
local SCRIPT = 'scripts/datum/kaue.lua'
local WALK_PERIOD = 0.25      -- seconds between the steps of his walk while the engine does not move him
local PROCESS_M = 100         -- within this of the Surveyor the engine moves him (its processing range, less a margin)
local HALVES_LEFT_M = 0.5     -- the halves lie this far to his left, where the shield was

local kaue, halves = nil, nil -- his figure, the shield's halves
local pendingAt = nil         -- where a figure created this frame will stand (ENU), until it is placed
local level = nil             -- the level his figure was last given
local active = false          -- his own script runs (his cell is loaded)
local downSent = false        -- his figure was told it fell
local lies = false            -- his figure lies on the ground, breathing
local chargeTold = false      -- the line on how to meet his charge has been shown
local walker, walkClock = nil, 0
local leaving = {}            -- objects to remove once their teleport has landed

local function valid(o) return o ~= nil and o:isValid() end
local function enuOf(o, def) local p = o.position return V.toEnu({ p.x, p.y, p.z }, def) end

-- An object created this frame is not in a cell until its teleport lands
-- and cannot be removed yet (scripts/datum/encounter.lua).
local function drop(o) if valid(o) then leaving[#leaving + 1] = o end end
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

local function teleportTo(o, def, at, yaw, onGround)
  local p = V.toEngine(at, def)
  local cx, cy = ENU.cellOf(p)
  local cell = world.getExteriorCell(cx, cy)
  local z = p[3]
  -- The duel gives the Surveyor's height: the ground's own is under him.
  if onGround then z = core.land.getHeightAt(util.vector3(p[1], p[2], 0), cell) + 50 end
  o:teleport(cell, util.vector3(p[1], p[2], z),
    { onGround = onGround, rotation = util.transform.rotateZ(yaw) })
end

local function spawn(def, at, broken, towards)
  drop(kaue)
  kaue = world.createObject(broken and BARE or RECORD)
  kaue:addScript(SCRIPT, { missionId = def.missionId, baseId = def.chosenBaseId, level = level, broken = broken })
  teleportTo(kaue, def, at, V.yawTowards(at, towards), true)
  lies = false
  pendingAt, active, downSent, walker = { at[1], at[2], at[3] or 0 }, false, false, nil
  print(('DATUM_DIVIDE kaue record=%s at=%.1f,%.1f'):format(kaue.recordId, at[1], at[2]))
end

local function clearHalves()
  drop(halves)
  halves = nil
end

local function clear()
  if kaue or halves then print('DATUM_DIVIDE cleared') end
  drop(kaue)
  kaue, pendingAt, active, walker = nil, nil, false, nil
  clearHalves()
end

-- Where he stands now (ENU), or nil without a figure.
local function position(def)
  if not valid(kaue) then return nil end
  if pendingAt and not kaue.cell then return pendingAt end
  pendingAt = nil
  return enuOf(kaue, def)
end

-- The break: the figure without the shield in his place, facing as he did,
-- and the shield's halves at his left on the ground.
local function breakShield(def)
  if not valid(kaue) or kaue.recordId == BARE then return end
  local X = position(def) or def.duel.entryM
  local yaw = kaue.cell and kaue.rotation:getYaw() or V.yawTowards(X, def.base.markM)
  local old = kaue
  kaue = world.createObject(BARE)
  kaue:addScript(SCRIPT, { missionId = def.missionId, baseId = def.chosenBaseId, level = level, broken = true })
  if old.cell then
    kaue:teleport(old.cell, old.position, { rotation = util.transform.rotateZ(yaw) })
  else
    teleportTo(kaue, def, X, yaw, true)
  end
  drop(old)
  pendingAt, active, downSent, walker = X, false, false, nil
  clearHalves()
  halves = world.createObject(HALVES)
  local left = { X[1] - math.cos(yaw) * HALVES_LEFT_M, X[2] + math.sin(yaw) * HALVES_LEFT_M, X[3] }
  if old.cell then
    local p = V.toEngine(left, def)
    halves:teleport(old.cell, util.vector3(p[1], p[2], old.position.z), { rotation = util.transform.rotateZ(yaw) })
  else
    teleportTo(halves, def, left, yaw, false)
  end
  print(('DATUM_DIVIDE shield broken at=%.1f,%.1f'):format(X[1], X[2]))
end

local function surveyorAt(def)
  local pl = world.players[1]
  return pl and enuOf(pl, def) or nil
end

-- The duel's events, from an update or a command.
local function events(def, list)
  if not def.duel then return end
  for _, e in ipairs(list) do
    if e.type == 'KAUE_JAMMED' or (e.type == 'KAUE_CAME' and not valid(kaue)) then
      spawn(def, e.atM, false, surveyorAt(def) or def.base.markM)
    end
    if e.type == 'KAUE_RESET' then
      if not e.broken then clearHalves() end
      spawn(def, e.atM, e.broken, def.checkpointSpawnM)
    end
    if e.type == 'KAUE_WITHDRAWN' then clear() end
    if e.type == 'JAM_BURST' then
      if valid(kaue) then kaue:sendEvent('DatumKaueBurst', { seconds = e.seconds }) end
      world.players[1]:sendEvent('DatumBurst', { on = true, seconds = e.seconds })
      print(('DATUM_DIVIDE burst n=%d seconds=%.1f'):format(e.n, e.seconds))
    end
    if e.type == 'JAM_BURST_ENDED' or e.type == 'SHIELD_BROKEN' then world.players[1]:sendEvent('DatumBurst', { on = false }) end
    if e.type == 'SHIELD_BROKEN' then breakShield(def) end
    if e.type == 'KAUE_SPOKE' and valid(kaue) then
      kaue:sendEvent('DatumKaueSpoke', { lineId = e.lineId })
      -- C6.3: his first line, in close-up.
      if e.closeUp then
        world.players[1]:sendEvent('DatumCloseUp', { object = kaue, seconds = e.closeUp,
          key = 'story.' .. e.duel .. '.hud.kaue.' .. e.lineId })
      end
    end
    if e.type == 'KAUE_DOWN' and valid(kaue) then
      downSent = true
      kaue:sendEvent('DatumKaueDown', {})
      print('DATUM_DIVIDE kaue down')
    end
  end
end

-- While the engine does not move him (his cell not loaded, or the Surveyor
-- beyond PROCESS_M): a step after them, as his conduct would take.
local function walkUnloaded(def, du, dt)
  if du.broken or du.down or not valid(kaue) or not kaue.cell then return end
  local X = enuOf(kaue, def)
  local P = surveyorAt(def)
  local far = not P or math.sqrt((P[1] - X[1]) ^ 2 + (P[2] - X[2]) ^ 2) > PROCESS_M
  if active and not far then
    walker, walkClock = nil, 0
    return
  end
  walkClock = walkClock + dt
  if walkClock < WALK_PERIOD then return end
  local step = walkClock
  walkClock = 0
  walker = walker or Du.newKaue(def)
  local cmd = Du.step(def, level, walker, { X = X, player = P, broken = false, down = false }, step)
  if not cmd.goal then return end
  local dx, dy, dz = cmd.goal[1] - X[1], cmd.goal[2] - X[2], (cmd.goal[3] or X[3]) - X[3]
  local d = math.sqrt(dx * dx + dy * dy)
  if d < 1e-6 then return end
  local k = math.min(1, cmd.speed * step / d)
  local to = { X[1] + dx * k, X[2] + dy * k, X[3] + dz * k }
  teleportTo(kaue, def, to, V.yawTowards(X, cmd.goal), true)
end

-- Every frame of a mission: the world as the duel is now (nil: no duel).
local function sync(def, du, lvl, dt)
  removeWhenPlaced()
  if not (def.duel and du and (du.came or du.jamSeen)) then
    if kaue or halves then clear() end
    return
  end
  if lvl ~= level then
    level = lvl
    if valid(kaue) then kaue:sendEvent('DatumLevel', { level = lvl }) end
  end
  if not valid(kaue) then
    if not du.came then return end
    -- A figure lost (or never made): back where the duel has him.
    local at = du.broken and Du.holdPoint(def, def.checkpointSpawnM, def.duel.entryM)
      or Du.comingPoint(def, surveyorAt(def) or def.checkpointSpawnM)
    spawn(def, at, du.broken, def.checkpointSpawnM)
  elseif du.broken and kaue.recordId == RECORD then
    breakShield(def)
  end
  if not du.broken and halves then clearHalves() end
  if du.down and not downSent and valid(kaue) then
    downSent = true
    kaue:sendEvent('DatumKaueDown', {})
  end
  walkUnloaded(def, du, dt)
end

local function isKaue(o) return o.recordId == RECORD or o.recordId == BARE end

-- His figure is never looted or spoken to: E by him is the survey action
-- (scripts/datum/player.lua sends it whatever the engine activates).
I.Activation.addHandlerForType(types.Creature, function(object)
  if isKaue(object) then return false end
end)

return {
  interfaceName = 'DatumDivide',
  interface = {
    -- His figure, or nil.
    kaue = function() return valid(kaue) and kaue or nil end,
    -- The shield's halves on the ground, or nil.
    halves = function() return valid(halves) and halves or nil end,
    -- Whether his own script runs now (his cell is loaded).
    active = function() return active end,
    -- Whether he lies on the ground, breathing.
    lying = function() return valid(kaue) and lies end,
    position = position,
    events = events,
    sync = sync,
  },
  engineHandlers = {
    onSave = function() return { kaue = kaue, halves = halves, level = level, downSent = downSent,
      chargeTold = chargeTold } end,
    onLoad = function(data)
      data = data or {}
      kaue, halves, level, downSent = data.kaue, data.halves, data.level, data.downSent == true
      chargeTold = data.chargeTold == true
      pendingAt, active, walker, walkClock, leaving = nil, false, nil, 0, {}
      lies = false
    end,
  },
  eventHandlers = {
    DatumKaueActive = function(e)
      if e.object == kaue then
        active = e.active
        walker = nil
        print(('DATUM_DIVIDE kaue active=%s'):format(tostring(e.active)))
      end
    end,
    DatumKaueWindup = function(e) print(('DATUM_DIVIDE windup seconds=%s'):format(tostring(e.seconds))) end,
    -- C6.9: his charge, crouch to hit or stumble; the first time, how to meet it.
    DatumKaueCharge = function(e)
      print(('DATUM_DIVIDE charge stage=%s damage=%s'):format(e.stage, tostring(e.damage)))
      if e.stage == 'crouch' and not chargeTold then
        chargeTold = true
        world.players[1]:sendEvent('DatumHudMessage', { key = 'story.divide.hud.charge' })
      end
    end,
    DatumKaueLies = function(e) if e.object == kaue then lies = true end end,
    DatumDodge = function(e)
      if valid(kaue) then kaue:sendEvent('DatumSurveyorDodge', { on = e.phase == 'start' }) end
    end,
    DatumKaueBash = function(e) print(('DATUM_DIVIDE bash damage=%s'):format(tostring(e.damage))) end,
  },
}
