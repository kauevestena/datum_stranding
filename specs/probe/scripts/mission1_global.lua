-- C1.3b mission 1 probe, global side (tools/omw_probe.sh --mission1): moves
-- the surveyor for the player side, and reports what only the global
-- scripts know: the mission's definition, the deployed base, the report,
-- and (C1.5, --campaign) the campaign record and the player's cell.
local world = require('openmw.world')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')

local function player() return world.players[1] end

-- Stand at an ENU position of the current mission, facing a point.
local function teleport(e)
  local def = I.DatumMission.definition()
  local p = V.toEngine(e.at, def)
  local cx, cy = ENU.cellOf(p)
  player():teleport(world.getExteriorCell(cx, cy), util.vector3(p[1], p[2], p[3] + 60), {
    onGround = true, rotation = util.transform.rotateZ(V.yawTowards(e.at, e.towards or def.clearing.centerM)) })
end

local function report(e)
  local def = I.DatumMission.definition()
  local state = I.DatumMission.state()
  local station = I.DatumMission.station()
  local out = { label = e.label, missionId = def.missionId, frameId = def.frameId,
                phase = state and state.phase or 'none', base = state and state.base.state or 'none',
                observations = state and state.observationCount or 0, level = state and state.difficulty or 'none',
                encounter = I.DatumEncounter and I.DatumEncounter.missionId() or 'none',
                ants = 0 }
  if I.DatumEncounter then for _ in pairs(I.DatumEncounter.ants()) do out.ants = out.ants + 1 end end
  if station and station:isValid() then
    local p = V.toEnu({ station.position.x, station.position.y, station.position.z }, def)
    out.stationOffsetM = math.sqrt((p[1] - def.base.markM[1]) ^ 2 + (p[2] - def.base.markM[2]) ^ 2)
  end
  local r = state and state.report
  if r then
    out.completionPct, out.fenceM, out.planning = r.completionPct, r.fenceLine and r.fenceLine.lengthM, r.planning ~= nil
  end
  local pl = player()
  if pl then
    out.here = V.toEnu({ pl.position.x, pl.position.y, pl.position.z }, def)
    out.cellX, out.cellY = ENU.cellOf({ pl.position.x, pl.position.y })
  end
  out.hour = (world.getGameTime() / 3600) % 24
  out.protagonist = state and state.protagonist or 'none'
  -- C1.5: where the player is, and the campaign record.
  if pl then out.interior, out.cellId = not pl.cell.isExterior, pl.cell.id end
  local c = I.DatumCampaign and I.DatumCampaign.record()
  if c then
    out.campaign = { stage = c.stage, missionIndex = c.missionIndex, visits = c.visits, lore = #c.lore,
                     theory = #c.theory, delivered = #c.completed }
  end
  pl:sendEvent('DatumM1Report', out)
end

return {
  eventHandlers = { DatumM1Teleport = teleport, DatumM1Ask = report },
}
