-- The campaign in the engine (C1.5, specs/basement.md): the campaign record
-- (domain/campaign.lua) and the White Dovers' basement between missions.
--
-- A new game starts the campaign at the start mission (scripts/datum/start.lua).
-- After mission 1's report the hatch in the home field's yard delivers the
-- mission once and takes the Surveyor down; the journal opens at What we
-- know. The register shows the next commission; the stairs start it
-- (DatumStartMission), with the campaign's protagonist and level.
--
-- The record is saved here. A save without one, from before the campaign,
-- continues as the standalone slice of the mission it holds: the record is
-- made at the first update, starting at that mission.
local core = require('openmw.core')
local types = require('openmw.types')
local util = require('openmw.util')
local world = require('openmw.world')
local I = require('openmw.interfaces')
local Campaign = require('domain.campaign')
local ENU = require('scripts.datum.enu')
local Current = require('scripts.datum.current')
local B = require('scripts.datum.basement_layout')

local camp = nil
local sent = false

local function player() return world.players[1] end

local function ensure()
  if camp then return camp end
  local def = I.DatumMission and I.DatumMission.definition()
  camp = Campaign.new({ startMissionId = def and def.missionId or Current.DEFAULT })
  print(('DATUM_CAMPAIGN new start=%s'):format(Campaign.current(camp).id))
  return camp
end

-- What the journal shows of the campaign: the lore revealed, the theory
-- panels of earlier missions, their sample reports and, in the basement,
-- the next commission.
local function sendCampaign(p)
  local c = ensure()
  local samples = {}
  for i = c.startIndex or 1, c.missionIndex do
    local d = Current.load(Campaign.MISSIONS[i].id)
    if d and d.teaching and d.teaching.sampleReport then samples[#samples + 1] = d.teaching.sampleReport end
  end
  local view = Campaign.basement(c)
  p:sendEvent('DatumCampaign', {
    stage = c.stage, lore = c.lore, theory = c.theory, samples = samples,
    commission = view and { nameKey = view.nextNameKey, briefingKeys = view.nextBriefingKeys, reason = view.reason } or nil,
  })
end

local function message(p, key) p:sendEvent('DatumHudMessage', { key = key }) end

local function toBasement(p)
  local u, a = ENU.UNITS_PER_METRE, B.arrival
  p:teleport(B.cellId, util.vector3(a[1] * u, a[2] * u, a[3] * u + 10), {
    onGround = true, rotation = util.transform.rotateZ(math.rad(B.arrivalYawDeg)) })
end

-- The hatch: shut before the report; after it, the delivery and the way down.
local function hatch(p)
  local c = ensure()
  if c.stage == 'BASEMENT' then toBasement(p) return true end
  local state = I.DatumMission.state()
  if not state or not state.report then
    message(p, 'basement.shut')
    print('DATUM_CAMPAIGN hatch shut')
    return false
  end
  local r = Campaign.deliver(c, state)
  print(('DATUM_CAMPAIGN deliver ok=%s reason=%s visit=%d mission=%s'):format(tostring(r.ok), tostring(r.reason),
    c.visits, state.missionId))
  if not r.ok then
    message(p, 'basement.shut')
    return false
  end
  Campaign.noteTheory(c, I.DatumMission.theoryShown())
  toBasement(p)
  sendCampaign(p)
  local first = c.lore[1]
  for _, e in ipairs(r.events) do
    if e.type == 'LORE_REVEALED' and e.ids[1] then first = e.ids[1] end
  end
  if first then p:sendEvent('DatumJournalOpen', { entry = 'lore.' .. first }) end
  return true
end

-- The register: the next commission, in the journal.
local function register(p)
  local c = ensure()
  if c.stage ~= 'BASEMENT' then return false end
  sendCampaign(p)
  p:sendEvent('DatumJournalOpen', { entry = 'commission' })
  print('DATUM_CAMPAIGN register next=' .. tostring(Campaign.next(c) and Campaign.next(c).id))
  return true
end

-- The stairs: up to the next commission, when there is one.
local function stairs(p)
  local c = ensure()
  local r = Campaign.leaveBasement(c)
  print(('DATUM_CAMPAIGN leave ok=%s reason=%s mission=%s'):format(tostring(r.ok), tostring(r.reason),
    Campaign.current(c).id))
  if not r.ok then
    message(p, 'basement.none')
    return false
  end
  core.sendGlobalEvent('DatumStartMission', { missionId = Campaign.current(c).id,
    baseId = Campaign.chosenBase(c, Campaign.current(c).id) })
  sent = false
  return true
end

local USE = { hatch = hatch, register = register, stairs = stairs }
local BY_RECORD = { [B.hatchId] = hatch, [B.registerId] = register, [B.stairsId] = stairs }

I.Activation.addHandlerForType(types.Activator, function(object, actor)
  local use = BY_RECORD[object.recordId]
  if not use or not types.Player.objectIsInstance(actor) then return end
  use(actor)
  return false
end)

return {
  interfaceName = 'DatumCampaign',
  interface = {
    -- The campaign record, for probes: read it, never change it.
    record = function() return ensure() end,
  },
  engineHandlers = {
    onUpdate = function()
      local p = player()
      if p and not sent and I.DatumMission and I.DatumMission.state() then
        sent = true
        sendCampaign(p)
      end
    end,
    onSave = function() return camp and { campaign = Campaign.save(camp) } or nil end,
    onLoad = function(data)
      camp, sent = nil, false
      if data and data.campaign then
        local loaded, why = Campaign.load(data.campaign)
        if loaded then camp = loaded else print('DATUM_CAMPAIGN load refused reason=' .. tostring(why)) end
      end
    end,
  },
  eventHandlers = {
    -- The probe's way to use the hatch, the register or the stairs.
    DatumBasementUse = function(e)
      local p, use = player(), USE[e.what]
      if p and use then use(p) end
    end,
  },
}
