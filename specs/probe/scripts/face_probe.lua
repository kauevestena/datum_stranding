-- The facial feasibility probe (A02, tools/omw_probe.sh --face): picks the
-- second surveyor, then asks face_global.lua to spawn the test heads 2.5 m
-- ahead, holds a static camera on them and plays each facial group frozen
-- at its peak (speed 0.001 from a start point), one capture each. Then talk
-- runs live and the morph heads are captured at four moments.
-- U: engine units per metre (tools/gen_valley.py UNITS_PER_METRE).
local core = require('openmw.core')
local camera = require('openmw.camera')
local self = require('openmw.self')
local util = require('openmw.util')
local interfaces = require('openmw.interfaces')
local U = 69.99125109
local t0, stage, at, spawned = nil, 0, 0, nil
local FREEZE = 0.001
local steps = {
  { group = 'blink', point = 0.0, speed = FREEZE, shot = 'face-open' },
  { group = 'blink', point = 0.5, speed = FREEZE, shot = 'face-blink' },
  { group = 'turn', point = 0.25, speed = FREEZE, shot = 'face-turn' },
  { group = 'turn', point = 0.75, speed = FREEZE, shot = 'face-turn-b' },
  { group = 'talk', point = 0.3125, speed = FREEZE, shot = 'face-talk' },
  { group = 'smile', point = 0.5, speed = FREEZE, shot = 'face-smile' },
  { group = 'talk', point = 0.0, speed = 1, loops = 20, shot = 'face-live', time = true },
  { group = 'idle', point = 0.0, speed = 1, loops = 20, shot = 'face-morph-a', time = true },
  { group = 'time', shot = 'face-morph-b', time = true },
  { group = 'time', shot = 'face-morph-c', time = true },
  { group = 'time', shot = 'face-morph-d', time = true },
}
local function onFrame()
  local now = core.getRealTime()
  t0 = t0 or now
  local P = interfaces.DatumProtagonist
  local v = P and P.view()
  if not v then return end
  if v.open and not v.pending then P.choose('fem') end
  local J = interfaces.DatumJournal
  if J and J.view().open and now - t0 > 3 then interfaces.UI.removeMode('Journal') end
  if stage == 0 and v.body and now - t0 > 6 then
    core.sendGlobalEvent('FaceSpawn', { player = self.object }) stage, at = 1, now
  elseif stage == 1 and spawned and now - at > 2 then
    local head = spawned.at + util.vector3(0, 0, 1.66 * U)
    camera.setMode(camera.MODE.Static)
    camera.setStaticPosition(head - spawned.fwd * (0.75 * U) + spawned.right * (0.15 * U))
    camera.setYaw(spawned.yaw) camera.setPitch(0)
    stage, at = 2, now
  elseif stage >= 2 and stage - 1 <= #steps then
    local s = steps[stage - 1]
    if not s.sent then
      core.sendGlobalEvent('FacePlay', { group = s.group, point = s.point, speed = s.speed, loops = s.loops })
      s.sent, at = true, now
    elseif not s.shot_done and now - at > 1.5 then
      print('DATUM_SHOT ' .. s.shot) s.shot_done = true
      if s.time then core.sendGlobalEvent('FacePlay', { group = 'time' }) end
    elseif now - at > 3.0 then
      if s.time then core.sendGlobalEvent('FacePlay', { group = 'time' }) end
      stage, at = stage + 1, now
    end
  elseif stage - 1 > #steps and now - at > 1 then
    print('DATUM_VIEWS done') core.quit()
  end
end
return { engineHandlers = { onFrame = onFrame },
  eventHandlers = { FaceSpawned = function(e) spawned = e end } }
