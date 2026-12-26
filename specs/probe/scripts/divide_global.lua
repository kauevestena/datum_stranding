-- C5.8b mission 10 probe, global side (tools/omw_probe.sh --divide): what
-- only the global scripts know of the duel, and the probe's hands on Kauê.
-- - DatumDivideAsk: the duel's state (domain/duel.lua), whether the jam holds,
--   his figure (record, where, dead, whether his own script runs), the
--   shield's halves, the Surveyor's position, and his windups and bashes so
--   far (scripts/datum/kaue.lua's DatumKaueWindup and DatumKaueBash), and
--   his charges by stage (DatumKaueCharge: crouch, charge, hit, stumble).
-- - DatumDivideShoot: a pistol round from the player into his figure, and
--   DatumDivideStrike a facão strike, as the field tools' hits.
-- - DatumDividePlace { at }: his figure put at a point (ENU).
local types = require('openmw.types')
local world = require('openmw.world')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local M = require('domain.mission')

local windups, bashes, lastBash = 0, 0, nil
local charges = { crouch = 0, charge = 0, hit = 0, stumble = 0 }
local lastCharge = nil

local function enuOf(o, def) local p = o.position return V.toEnu({ p.x, p.y, p.z }, def) end

local function ask(e)
  local def = I.DatumMission.definition()
  local state = I.DatumMission.state()
  local du = state and state.duel
  local out = { label = e.label, windups = windups, bashes = bashes, lastBash = lastBash,
    lastCharge = lastCharge, charges = { crouch = charges.crouch, charge = charges.charge, hit = charges.hit, stumble = charges.stumble } }
  if du then
    out.duel = { came = du.came, broken = du.broken, strikes = du.strikes, wounds = du.wounds, down = du.down,
                 kneeled = du.kneeled, line = du.line, jamming = du.jamming, bursts = du.bursts, burstLeft = du.burstLeft }
    out.jammed = M.jammed(state)
    out.spoofed = M.spoofed(state)
    out.satellites = M.satellites(state, def)
  end
  local k = I.DatumDivide.kaue()
  if k then
    out.kaue = { record = k.recordId, at = I.DatumDivide.position(def), dead = types.Actor.isDead(k),
                 lying = I.DatumDivide.lying(), active = I.DatumDivide.active() }
  end
  local h = I.DatumDivide.halves()
  if h and h.cell then out.halves = { at = enuOf(h, def) } end
  local pl = world.players[1]
  out.player = enuOf(pl, def)
  pl:sendEvent('DatumDivideReport', out)
end

local function hit(fields)
  local k = I.DatumDivide.kaue()
  local pl = world.players[1]
  if not (k and pl) then print('DATUM_DV hit missing') return end
  local e = { attacker = pl, successful = true, strength = 1, damage = { health = 1 } }
  for key, v in pairs(fields) do e[key] = v end
  k:sendEvent('Hit', e)
end

local function place(e)
  local def = I.DatumMission.definition()
  local k = I.DatumDivide.kaue()
  if not k then print('DATUM_DV place missing') return end
  local p = V.toEngine(e.at, def)
  local cx, cy = ENU.cellOf(p)
  k:teleport(world.getExteriorCell(cx, cy), util.vector3(p[1], p[2], p[3] + 50), { onGround = true })
end

return {
  eventHandlers = {
    DatumDivideAsk = ask,
    DatumDivideShoot = function() hit({ sourceType = 'ranged', ammo = 'ds_pistol_round' }) end,
    DatumDivideStrike = function()
      local pl = world.players[1]
      local facao = pl and types.Actor.inventory(pl):find('ds_facao')
      hit({ sourceType = 'melee', weapon = facao })
    end,
    DatumDividePlace = place,
    DatumKaueWindup = function() windups = windups + 1 end,
    -- The Surveyor's own script hears of each stage at once, to dodge.
    DatumKaueCharge = function(e)
      charges[e.stage] = charges[e.stage] + 1
      if e.damage then lastCharge = e.damage end
      world.players[1]:sendEvent('DatumDivideCharge', { stage = e.stage, damage = e.damage })
    end,
    DatumKaueBash = function(e) bashes, lastBash = bashes + 1, e.damage end,
  },
}
