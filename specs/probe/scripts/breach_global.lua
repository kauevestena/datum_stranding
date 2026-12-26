-- C6.8 mission 9 probe, global side (tools/omw_probe.sh --breach): what only
-- the global scripts know of the attack, and the probe's hands on its
-- creatures.
-- - DatumBreachAsk: the attack's state (domain/attack.lua) in numbers, the
--   creatures in the world (where, their mode, their health), the quarter's
--   props as scripts/datum/breach.lua shows them, the figures drawn, whether
--   the game may be saved by hand, and the track so far.
-- - The track, sampled each frame: how often a creature in the world stood in
--   the ravine off the bridge or crossed the fence outside the gap; the most
--   creatures alive and the most people outside; how far
--   the figures ran.
-- - DatumBreachPlace { id, at }: a creature put at a point (ENU).
-- - DatumBreachShoot { id }: a pistol round from the player into a creature,
--   as the field tools' hit (creature.lua's hit handler); without an id, the
--   creature in the world nearest the player within e.withinM.
local types = require('openmw.types')
local world = require('openmw.world')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local At = require('domain.attack')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local S = require('domain.survey')

local modes = {}
local function newTrack()
  return { samples = 0, ravine = 0, fence = 0, alive = 0, outside = 0, ran = 0, shown = 0, last = {}, lastRun = {} }
end
local track = newTrack()
-- A creature the probe placed is not tracked for a second: its teleport lands later.
local placed = {}   -- id -> seconds left untracked
local PLACED_SECONDS = 1.0

local function present(o) return o:isValid() and o.count > 0 and o.cell and o.cell.isExterior end
local function enu(o, def) return V.toEnu({ o.position.x, o.position.y, o.position.z }, def) end

local function sample(dt)
  for id, left in pairs(placed) do placed[id] = left > dt and left - dt or nil end
  if not (I.DatumEncounter and I.DatumMission and I.DatumAttack) then return end
  local def, state = I.DatumMission.definition(), I.DatumMission.state()
  local at = state and def.attack and state.attack
  if not at or not at.started or at.ended then return end
  local r = def.attack
  local fenceE = def.layout.fenceEN[1][1]
  local a, b = r.breachEndsEN[1][2], r.breachEndsEN[2][2]
  track.alive, track.outside = math.max(track.alive, At.alive(at)), math.max(track.outside, At.outside(at))
  for id, ant in pairs(I.DatumEncounter.raiders()) do
    if placed[id] or not present(ant) or types.Actor.isDead(ant) then
      track.last[id] = nil
    else
      local X = enu(ant, def)
      track.samples = track.samples + 1
      if X[1] > 143.5 and X[1] < 148.5 and math.abs(X[2] - r.bridgeM[1][2]) > 1.6 then
        track.ravine = track.ravine + 1
        print(('DATUM_BR ravine id=%s at=%.2f,%.2f,%.2f'):format(id, X[1], X[2], X[3]))
      end
      local q = track.last[id]
      if q and q.o == ant.id and (q.X[1] - fenceE) * (X[1] - fenceE) < 0 then
        local n = q.X[2] + (X[2] - q.X[2]) * (fenceE - q.X[1]) / (X[1] - q.X[1])
        if n < a - 0.5 or n > b + 0.5 then
          track.fence = track.fence + 1
          print(('DATUM_BR fence id=%s n=%.2f'):format(id, n))
        end
      end
      track.last[id] = { X = X, o = ant.id }
    end
  end
  local shown = 0
  for id, o in pairs(I.DatumAttack.figures()) do
    local s = at.people[id]
    if present(o) and s and s.s == 'OUT' then
      shown = shown + 1
      local X = enu(o, def)
      local q = track.lastRun[id]
      if q and q.o == o.id then track.ran = track.ran + S.distH(q.X, X) end
      track.lastRun[id] = { X = X, o = o.id }
    end
  end
  track.shown = math.max(track.shown, shown)
end

local function count(list)
  local n, dead = 0, 0
  for _, o in pairs(list) do
    if o:isValid() and o.count > 0 then
      n = n + 1
      if types.Actor.objectIsInstance(o) and types.Actor.isDead(o) then dead = dead + 1 end
    end
  end
  return n, dead
end

local function ask(e)
  local def = I.DatumMission.definition()
  local state = I.DatumMission.state()
  local at = state and state.attack
  local out = { label = e.label }
  if at then
    local saved, killed, total = At.count(def, at)
    out.attack = { started = at.started, clock = at.clock, charged = at.charged, lit = at.lit, litFor = at.litFor,
                   soldiers = at.soldiers, ended = at.ended, saved = saved, killed = killed, total = total,
                   outside = At.outside(at), alive = At.alive(at), seen = at.seen, kids = 0 }
    for _, p in ipairs(At.people(def)) do
      local s = at.people[p.id]
      if s and s.s == 'KILLED' and not p.adult then out.attack.kids = out.attack.kids + 1 end
    end
  end
  -- Who is out, person and creature, and where: for the log.
  out.who = {}
  for id, p in pairs(at and at.people or {}) do
    if p.s == 'OUT' then
      out.who[#out.who + 1] = ('%s@%.0f,%.0f>%.0f,%.0f%s'):format(id, p.X[1], p.X[2], p.goal and p.goal[1] or 0,
        p.goal and p.goal[2] or 0, p.held and '!' or '')
    end
  end
  for id, c in pairs(at and at.creatures or {}) do
    out.who[#out.who + 1] = ('%s@%.0f,%.0f>%s/%s'):format(id, c.X[1], c.X[2], tostring(c.target), tostring(modes[id]))
  end
  table.sort(out.who)
  out.raiders = {}
  for id, ant in pairs(I.DatumEncounter.raiders()) do
    if present(ant) then
      out.raiders[#out.raiders + 1] = { id = id, at = enu(ant, def), mode = modes[id],
        dead = types.Actor.isDead(ant), health = types.Actor.stats.dynamic.health(ant).current }
    end
  end
  table.sort(out.raiders, function(x, y) return x.id < y.id end)
  local A = I.DatumAttack
  out.figures, out.down = count(A.figures())
  out.soldiers = count(A.soldiers())
  out.after = count(A.after())
  local onGround = {}
  for _, m in pairs(A.marks()) do onGround[#onGround + 1] = m.object end
  out.marks = count(onGround)
  out.corpses = count(A.corpses())
  out.bells, out.black, out.settled = A.bells(), A.black(), A.settled()
  out.props = I.DatumBreach.counts()
  out.maySave = world.mwscript.getGlobalVariables(world.players[1]).chargenstate == -1
  out.track = {}
  for k, v in pairs(track) do if type(v) == 'number' then out.track[k] = v end end
  world.players[1]:sendEvent('DatumBreachReport', out)
end

local function place(e)
  local def = I.DatumMission.definition()
  local ant = I.DatumEncounter.raiders()[e.id]
  if not (ant and present(ant)) then print('DATUM_BR place missing id=' .. tostring(e.id)) return end
  local p = V.toEngine(e.at, def)
  local cx, cy = ENU.cellOf(p)
  track.last[e.id] = nil
  placed[e.id] = PLACED_SECONDS
  ant:teleport(world.getExteriorCell(cx, cy), util.vector3(p[1], p[2], p[3] + 50), { onGround = true })
end

local function shoot(e)
  local pl = world.players[1]
  local def = I.DatumMission.definition()
  local X = V.enuOf(pl, def)
  local ant = e.id and I.DatumEncounter.raiders()[e.id]
  if not e.id then
    local bestD = e.withinM
    for _, o in pairs(I.DatumEncounter.raiders()) do
      if present(o) and not types.Actor.isDead(o) then
        local d = S.distH(enu(o, def), X)
        if d <= bestD then ant, bestD = o, d end
      end
    end
  end
  if not (ant and present(ant)) then return end
  ant:sendEvent('Hit', { attacker = pl, successful = true, strength = 1, sourceType = 'ranged',
    ammo = 'ds_pistol_round', damage = { health = 1 } })
end

return {
  engineHandlers = {
    onUpdate = sample,
    onLoad = function() track, placed, modes = newTrack(), {}, {} end,
  },
  eventHandlers = {
    DatumBreachAsk = ask, DatumBreachPlace = place, DatumBreachShoot = shoot,
    DatumBreachTrack = function() track = newTrack() end,
    DatumCreatureMode = function(e) modes[e.id] = e.mode end,
  },
}
