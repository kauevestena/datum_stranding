-- Photographs everyone the wiki shows in the portrait studio: a static camera
-- in front of the sitter, one capture each (tools/omw_probe.sh --studio).
-- tall: what the picture shows from top to bottom, metres; look: the height
-- at its middle; side: metres the camera stands to its left; turn: degrees the
-- sitter turns from the camera; pole: where the two-metre ranging pole stands,
-- at the picture's edge. U: units per metre.
local core = require('openmw.core')
local camera = require('openmw.camera')
local self = require('openmw.self')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local surveyor = require('scripts.probe_surveyor')
local U = 69.99125109
local FOV = math.rad(28)

local function bug(name, id, tall, turn, side, look)
  return { name = name, id = id, tall = tall, look = look or tall * 0.45, turn = turn, side = side, pole = side + tall * 0.75 / 2 - 0.09 }
end
local function person(name, id, turn, tall, look) return { name = name, id = id, tall = tall or 1.02, look = look or 1.42, turn = turn } end
local sitters
if surveyor == 'fem' then
  sitters = { person('lua', nil, 205, 1.16, 1.38) }
else
  sitters = {
    person('luan', nil, 205, 1.16, 1.38),
    bug('ant', 'ds_mutant_ant', 2.45, 38, 0.0), bug('ant-b', 'ds_mutant_ant_b', 2.45, 38, 0.0), bug('ant-c', 'ds_mutant_ant_c', 2.45, 38, 0.0),
    bug('wasp', 'ds_winged_mutant', 2.45, 34, -0.10), bug('wasp-b', 'ds_winged_mutant_b', 2.45, 34, -0.10), bug('wasp-c', 'ds_winged_mutant_c', 2.45, 34, -0.10),
    bug('ladybug', 'ds_ladybug', 2.45, 42, -0.10), bug('ladybug-b', 'ds_ladybug_b', 2.45, 42, -0.10), bug('ladybug-c', 'ds_ladybug_c', 2.45, 42, -0.10),
    bug('bee', 'ds_bee', 2.45, 40, -0.12), bug('bee-b', 'ds_bee_b', 2.45, 40, -0.12), bug('bee-c', 'ds_bee_c', 2.45, 40, -0.12),
    bug('cricket', 'ds_cricket', 3.00, 50, -0.22, 1.26), bug('fly', 'ds_fly', 2.45, 38, -0.14),
    bug('termite', 'ds_termite', 2.90, 50, 0.10, 0.98), bug('termite-b', 'ds_termite_b', 2.95, 50, 0.10, 1.00), bug('termite-c', 'ds_termite_c', 2.80, 50, 0.10, 0.94),
    bug('cockroach', 'ds_cockroach', 3.75, 34, 0.08, 1.45),
    bug('mantis', 'ds_concept_mantis', 3.10, 30, 0.12, 1.40), bug('butterfly', 'ds_concept_butterfly', 2.45, 38, -0.24, 0.98),
    bug('rhinoceros-bug', 'ds_concept_rhinoceros-bug', 5.00, 36, 0.16, 2.05),
    person('kaue', 'ds_kaue_bare', 20, 0.84, 1.52), person('kaue-shield', 'ds_kaue', 20, 1.55, 1.24), person('dalva', 'ds_dalva', 18, 0.84, 1.34),
    person('soldiers', 'ds_soldier', 22, 1.20, 1.38),
    { name = 'watchpost-crew', id = 'ds_watchpost_hut', tall = 8.6, look = 1.9, turn = 28 },
    person('townsman-a', 'ds_townsman_a', 20, 0.84, 1.50), person('townsman-b', 'ds_townsman_b', 20, 0.84, 1.42),
    person('townswoman-a', 'ds_townswoman_a', 20, 0.84, 1.36), person('townswoman-b', 'ds_townswoman_b', 20, 0.84, 1.42),
  }
end

local t0, stage, at, k = nil, 'wake', 0, 0
local function frame(s)
  local d = s.tall / 2 / math.tan(FOV / 2)
  local rise = 0.06 * s.tall
  camera.setMode(camera.MODE.Static)
  camera.setFieldOfView(FOV)
  camera.setStaticPosition(util.vector3(s.side or 0, d, s.look + rise) * U)
  camera.setYaw(math.pi)
  camera.setPitch(math.atan(rise / d))
end
local function onFrame()
  local now = core.getRealTime()
  t0 = t0 or now
  local P = I.DatumProtagonist
  local v = P and P.view()
  if not v then return end
  if v.open and not v.pending then P.choose(surveyor) end
  local J = I.DatumJournal
  if J and J.view().open and now - t0 > 3 then I.UI.removeMode('Journal') end
  if stage == 'wake' and v.body and now - t0 > 6 then
    -- The sitters face +Y, where the camera is; the player waits out of the picture.
    core.sendGlobalEvent('StudioEnter', { player = self.object, x = 12, y = 8, turn = 0 })
    stage, at = 'enter', now
  elseif stage == 'enter' and now - at > 2.5 and self.cell and not self.cell.isExterior then
    stage, k = 'next', 0
  elseif stage == 'next' then
    k = k + 1
    local s = sitters[k]
    if not s then print('DATUM_STUDIO done ok=true') print('DATUM_VIEWS done') core.quit() return end
    core.sendGlobalEvent('StudioSit', { id = s.id, turn = s.turn, pole = s.pole })
    if not s.id then core.sendGlobalEvent('StudioEnter', { player = self.object, x = 0, y = 0, turn = s.turn })
    elseif k == 1 or not sitters[k - 1].id then core.sendGlobalEvent('StudioEnter', { player = self.object, x = 12, y = 8, turn = 0 }) end
    stage, at = 'settle', now
  elseif stage == 'settle' then
    frame(sitters[k])
    if now - at > 2.0 then print('DATUM_SHOT wiki-' .. sitters[k].name) stage, at = 'shot', now end
  elseif stage == 'shot' then
    frame(sitters[k])
    if now - at > 1.6 then stage = 'next' end
  end
end
return { engineHandlers = { onFrame = onFrame } }
