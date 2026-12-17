-- Kauê's frame (C3.3b, tools/omw_probe.sh --kaue): picks the second surveyor,
-- asks kaue_global.lua to spawn the bust 2.5 m ahead, and holds a static
-- camera on its face, straight on and a little to one side, one capture
-- each. tools/gen_video.py grades the straight-on capture into the video's
-- last frame (specs/watchpost.md#the-video). U: engine units per metre.
local core = require('openmw.core')
local camera = require('openmw.camera')
local self = require('openmw.self')
local util = require('openmw.util')
local interfaces = require('openmw.interfaces')
local U = 69.99125109
local t0, stage, at, spawned = nil, 0, 0, nil
local shots = { { name = 'kaue-frame', side = 0.0 }, { name = 'kaue-side', side = 0.18 } }
local function frame(s)
  local head = spawned.at + util.vector3(0, 0, 1.66 * U)
  camera.setMode(camera.MODE.Static)
  camera.setStaticPosition(head - spawned.fwd * (0.50 * U) + spawned.right * (s.side * U))
  camera.setYaw(spawned.yaw - math.atan(s.side / 0.50)) camera.setPitch(0)
end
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
    core.sendGlobalEvent('KaueSpawn', { player = self.object }) stage, at = 1, now
  elseif stage >= 1 and spawned and stage <= #shots then
    local s = shots[stage]
    if not s.framed then frame(s) s.framed, at = true, now
    elseif not s.done and now - at > 1.5 then print('DATUM_SHOT ' .. s.name) s.done, at = true, now
    elseif s.done and now - at > 1.5 then stage, at = stage + 1, now end
  elseif stage > #shots and now - at > 1 then
    print('DATUM_VIEWS done') core.quit()
  end
end
return { engineHandlers = { onFrame = onFrame },
  eventHandlers = { KaueSpawned = function(e) spawned = e end } }
