-- C5.4a mission 9 probe, global side (tools/omw_probe.sh --breach): what only
-- the global scripts know of the rescue, and the probe's hands on the
-- creatures of the breach.
-- - DatumBreachAsk: the rescue's state (domain/rescue.lua), the creatures of
--   the breach (where, their mode, dead or alive), the quarter's props as
--   scripts/datum/breach.lua shows them, and each creature's track so far:
--   how often it stood in the ravine off the bridge or crossed the fence
--   outside the gap, and the nearest it came to the refuge's centre.
-- - DatumBreachPlace { id, at }: a creature of the breach put at a point
--   (ENU), to make a household lost on cue (BR06).
-- - DatumBreachShoot { id }: a pistol round from the player into a creature
--   of the breach, as the field tools' hit (creature.lua's hit handler).
local types = require('openmw.types')
local world = require('openmw.world')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local S = require('domain.survey')

local modes = {}
local track = { samples = 0, ravine = 0, fence = 0, refugeM = nil, last = {} }
-- A creature the probe placed is not tracked for a second: its teleport lands later.
local placed = {}   -- id -> seconds left untracked
local PLACED_SECONDS = 1.0

local function sample(dt)
  for id, left in pairs(placed) do placed[id] = left > dt and left - dt or nil end
  if not (I.DatumEncounter and I.DatumMission) then return end
  local def = I.DatumMission.definition()
  if not def.rescue then return end
  local r = def.rescue
  local fenceE = def.layout.fenceEN[1][1]
  local a, b = r.breachEndsEN[1][2], r.breachEndsEN[2][2]
  for id, ant in pairs(I.DatumEncounter.raiders()) do
    if placed[id] then
      track.last[id] = nil
    elseif ant:isValid() and ant.cell and ant.cell.isExterior and not types.Actor.isDead(ant) then
      local p = ant.position
      local X = V.toEnu({ p.x, p.y, p.z }, def)
      track.samples = track.samples + 1
      if X[1] > 143.5 and X[1] < 148.5 and math.abs(X[2] - r.bridgeM[1][2]) > 1.6 then
        track.ravine = track.ravine + 1
        print(('DATUM_BR ravine id=%s at=%.2f,%.2f,%.2f'):format(id, X[1], X[2], X[3]))
      end
      local q = track.last[id]
      if q and (q[1] - fenceE) * (X[1] - fenceE) < 0 then
        local n = q[2] + (X[2] - q[2]) * (fenceE - q[1]) / (X[1] - q[1])
        if n < a - 0.5 or n > b + 0.5 then
          track.fence = track.fence + 1
          print(('DATUM_BR fence id=%s n=%.2f'):format(id, n))
        end
      end
      track.last[id] = X
      local d = S.distH(X, def.clearing.centerM)
      if not track.refugeM or d < track.refugeM then track.refugeM = d end
    else
      track.last[id] = nil
    end
  end
end

local function ask(e)
  local def = I.DatumMission.definition()
  local state = I.DatumMission.state()
  local rs = state and state.rescue
  local out = { label = e.label }
  if rs then
    out.rescue = { started = rs.started, ended = rs.ended, saved = rs.saved, lost = rs.lost, people = rs.people,
                   households = {}, released = {}, defeated = {}, sighted = rs.sighted }
    for k, v in pairs(rs.households) do out.rescue.households[k] = v end
    for k in pairs(rs.released) do out.rescue.released[#out.rescue.released + 1] = k end
    for k in pairs(rs.defeated) do out.rescue.defeated[#out.rescue.defeated + 1] = k end
    table.sort(out.rescue.released)
    table.sort(out.rescue.defeated)
  end
  out.raiders = {}
  for id, ant in pairs(I.DatumEncounter.raiders()) do
    if ant:isValid() then
      local p = ant.position
      out.raiders[#out.raiders + 1] = { id = id, at = V.toEnu({ p.x, p.y, p.z }, def), mode = modes[id],
        dead = types.Actor.isDead(ant), health = types.Actor.stats.dynamic.health(ant).current }
    end
  end
  table.sort(out.raiders, function(x, y) return x.id < y.id end)
  out.dismissed = #I.DatumEncounter.dismissed()
  out.props = I.DatumBreach and I.DatumBreach.counts() or {}
  out.windows = {}
  for _, h in ipairs(def.rescue and def.rescue.households or {}) do
    out.windows[h.id] = I.DatumBreach and I.DatumBreach.window(h.id)
  end
  out.track = { samples = track.samples, ravine = track.ravine, fence = track.fence, refugeM = track.refugeM }
  world.players[1]:sendEvent('DatumBreachReport', out)
end

local function place(e)
  local def = I.DatumMission.definition()
  local ant = I.DatumEncounter.raiders()[e.id]
  if not (ant and ant:isValid()) then print('DATUM_BR place missing id=' .. tostring(e.id)) return end
  local p = V.toEngine(e.at, def)
  local cx, cy = ENU.cellOf(p)
  track.last[e.id] = nil
  placed[e.id] = PLACED_SECONDS
  ant:teleport(world.getExteriorCell(cx, cy), util.vector3(p[1], p[2], p[3] + 50), { onGround = true })
end

local function shoot(e)
  local ant = I.DatumEncounter.raiders()[e.id]
  local pl = world.players[1]
  if not (ant and ant:isValid() and pl) then return end
  ant:sendEvent('Hit', { attacker = pl, successful = true, strength = 1, sourceType = 'ranged',
    ammo = 'ds_pistol_round', damage = { health = 1 } })
end

return {
  engineHandlers = { onUpdate = sample },
  eventHandlers = {
    DatumBreachAsk = ask, DatumBreachPlace = place, DatumBreachShoot = shoot,
    DatumCreatureMode = function(e) modes[e.id] = e.mode end,
  },
}
