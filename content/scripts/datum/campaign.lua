-- The campaign in the engine (C1.5, specs/basement.md): the campaign record
-- (domain/campaign.lua) and the White Dovers' basement between missions.
--
-- A new game starts the campaign at the start mission (scripts/datum/start.lua).
-- After mission 1's report the hatch in the home field's yard delivers the
-- mission once and takes the Surveyor down; the journal opens at What we
-- know. After a later mission's report, closing its debrief takes the
-- Surveyor home the same way (C2.3b, Campaign.returnsHome). The register
-- shows the next commission, and its base-mark choice when it offers one
-- (scripts/datum/basechoice.lua); the stairs start it (DatumStartMission),
-- with the campaign's protagonist, level and chosen mark.
--
-- C7.7 (specs/sawmill.md#in-the-campaign): on the visits that offer an
-- optional job, the register first asks which commission the Surveyor takes,
-- in the same window; its line is struck through once it is closed. Its
-- debrief brings the Surveyor back to the same visit.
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
local Sky = require('domain.sky')
local ENU = require('scripts.datum.enu')
local Current = require('scripts.datum.current')
local B = require('scripts.datum.basement_layout')
local RESUME = require('scripts.datum.resume')

local camp = nil
local sent = false

local function player() return world.players[1] end

local function ensure()
  if camp then return camp end
  local def = I.DatumMission and I.DatumMission.definition()
  camp = Campaign.new({ startMissionId = def and def.missionId or Current.DEFAULT, resume = RESUME })
  print(('DATUM_CAMPAIGN new start=%s%s'):format(Campaign.current(camp).id, RESUME and ' resumed' or ''))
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
    stage = c.stage, lore = c.lore, solved = c.solved, theory = c.theory, samples = samples,
    -- The mission's opening message with what it remembers of a choice.
    missionId = Campaign.current(c).id, briefingKeys = Campaign.briefingKeys(c, Campaign.current(c).id),
    -- What the stairs go to: the next mission, or the optional job picked.
    commission = view and (view.commission or { reason = view.reason }) or nil,
  })
end

local function message(p, key) p:sendEvent('DatumHudMessage', { key = key }) end

-- C7.7: what a closed job left in the basement (scripts/datum/lastjob.lua).
local function keepsakes(c)
  for _, job in pairs(c.side.closed) do
    local lj = job.report.lastjob
    if lj and I.DatumLastJob then I.DatumLastJob.keepsake(lj.loreId) end
  end
end

local function toBasement(p)
  local u, a = ENU.UNITS_PER_METRE, B.arrival
  p:teleport(B.cellId, util.vector3(a[1] * u, a[2] * u, a[3] * u + 10), {
    onGround = true, rotation = util.transform.rotateZ(math.rad(B.arrivalYawDeg)) })
end

-- The delivery of the mission just reported and the way down; the journal
-- opens at the lore this visit reveals, or else at the next commission.
local function descend(p, state)
  local c = ensure()
  local r = Campaign.deliver(c, state)
  print(('DATUM_CAMPAIGN deliver ok=%s reason=%s visit=%d mission=%s'):format(tostring(r.ok), tostring(r.reason),
    c.visits, state.missionId))
  if not r.ok then
    message(p, 'basement.shut')
    return false
  end
  Campaign.noteTheory(c, I.DatumMission.theoryShown())
  keepsakes(c)
  toBasement(p)
  sendCampaign(p)
  local first = nil
  for _, e in ipairs(r.events) do
    if e.type == 'LORE_REVEALED' and e.ids[1] then first = e.ids[1] end
  end
  p:sendEvent('DatumJournalOpen', { entry = first and ('lore.' .. first) or 'commission' })
  return true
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
  return descend(p, state)
end

-- Home after a later mission: once its debrief has been read and closed.
local function home(p)
  local c = ensure()
  if not Campaign.returnsHome(c) then return false end
  local state = I.DatumMission.state()
  if not state or not state.report then return false end
  print('DATUM_CAMPAIGN home mission=' .. tostring(state.missionId))
  message(p, 'basement.home')
  return descend(p, state)
end

-- The base-mark choice of the next commission, for the register's window.
local function sendChoice(p, open)
  local view = Campaign.basement(ensure())
  if not (view and view.choice) then return false end
  local rows = {}
  for _, r in ipairs(view.choice) do
    rows[#rows + 1] = { id = r.id, place = r.place, protected = r.protected, good = r.goodCount,
                        count = #r.points, h = r.fenceWorstHMm }
  end
  p:sendEvent('DatumBaseChoice', { open = open, rows = rows, chosen = view.chosenBaseId, nameKey = view.nextNameKey })
  return true
end

-- C7.7: the commissions of a visit with an optional job: the next mission and
-- the job, its line struck through once it is closed.
local function sendCommissions(p)
  local view = Campaign.basement(ensure())
  if not (view and view.side) then return false end
  local rows = {}
  if view.nextMission then rows[1] = { id = view.nextMission, key = view.nextNameKey } end
  rows[#rows + 1] = { id = view.side.missionId, key = view.side.nameKey, noteKey = not view.side.closed and view.side.noteKey or nil,
                      struck = view.side.closed }
  p:sendEvent('DatumBaseChoice', { open = true, rows = rows, commission = true, titleKey = 'basement.commission',
    chosen = view.commission and view.commission.missionId })
  return true
end

-- C6.4: what the Surveyor has still to decide on this visit (the flash
-- drive), in the same window.
local function sendPending(p)
  local view = Campaign.basement(ensure())
  if not (view and view.pending) then return false end
  local rows, stem = {}, 'choice.' .. view.pending.id
  for _, o in ipairs(view.pending.options) do rows[#rows + 1] = { id = o, key = stem .. '.' .. o } end
  p:sendEvent('DatumBaseChoice', { open = true, rows = rows, choiceId = view.pending.id, titleKey = stem .. '.title',
    hintKey = stem .. '.hint' })
  return true
end

-- An option picked in the window: decided for good; the journal opens at
-- what the Surveyor did.
local function decide(p, choiceId, option)
  local c = ensure()
  local r = Campaign.decide(c, choiceId, option)
  print(('DATUM_CAMPAIGN decide ok=%s reason=%s choice=%s option=%s'):format(tostring(r.ok), tostring(r.reason),
    tostring(choiceId), tostring(option)))
  if not r.ok then return false end
  sendCampaign(p)
  p:sendEvent('DatumJournalOpen', { entry = 'lore.' .. r.events[2].ids[1] })
  return true
end

-- The commission picked, or the only one: its base-mark choice when it is the
-- next mission and offers one, else its message in the journal.
local function commission(p)
  local c = ensure()
  local view = Campaign.basement(c)
  local choice = view.commission and view.commission.missionId == view.nextMission and sendChoice(p, true)
  if not choice then p:sendEvent('DatumJournalOpen', { entry = 'commission' }) end
  print(('DATUM_CAMPAIGN register next=%s choice=%s'):format(tostring(view.commission and view.commission.missionId),
    tostring(choice)))
end

local function pick(p, missionId)
  local r = Campaign.pick(ensure(), missionId)
  print(('DATUM_CAMPAIGN pick ok=%s reason=%s mission=%s'):format(tostring(r.ok), tostring(r.reason), tostring(missionId)))
  if not r.ok then return false end
  sendCampaign(p)
  commission(p)
  return true
end

-- The register: what is to be decided first, then which commission on a visit
-- with an optional job (C7.7), then the commission itself.
local function register(p)
  local c = ensure()
  if c.stage ~= 'BASEMENT' then return false end
  sendCampaign(p)
  if sendPending(p) then
    print('DATUM_CAMPAIGN register pending=' .. Campaign.pending(c).id)
    return true
  end
  if sendCommissions(p) then
    print('DATUM_CAMPAIGN register commissions')
    return true
  end
  commission(p)
  return true
end

-- A base mark picked in the register's window.
local function chooseBase(p, baseId)
  local c = ensure()
  local r = Campaign.chooseBase(c, baseId)
  print(('DATUM_CAMPAIGN choose ok=%s reason=%s base=%s'):format(tostring(r.ok), tostring(r.reason), tostring(baseId)))
  sendChoice(p, false)
  if not r.ok then return false end
  sendCampaign(p)
  p:sendEvent('DatumHudMessage', { key = 'basechoice.chosen', args = { base = baseId } })
  p:sendEvent('DatumJournalOpen', { entry = 'commission' })
  return true
end

-- The stairs: up to the next commission, when there is one.
local function stairs(p)
  local c = ensure()
  local r = Campaign.leaveBasement(c)
  print(('DATUM_CAMPAIGN leave ok=%s reason=%s mission=%s'):format(tostring(r.ok), tostring(r.reason),
    Campaign.current(c).id))
  if not r.ok then
    message(p, r.reason == 'DECIDE_FIRST' and 'basement.decide' or r.reason == 'CHOOSE_BASE' and 'basement.choose'
      or 'basement.none')
    return false
  end
  core.sendGlobalEvent('DatumStartMission', { missionId = Campaign.current(c).id,
    baseId = Campaign.chosenBase(c, Campaign.current(c).id), extraRounds = Campaign.extraRounds(c) })
  sent = false
  -- C6.10: the time gone by and the satellites left, on a title card.
  local card = Sky.card(Current.load(Campaign.current(c).id))
  if card then p:sendEvent('DatumTitleCard', card) end
  return true
end

-- C5.9: the end of the final mission. Once Kauê's account is over (the
-- mission's FINALE), the campaign ends (Campaign.finish) and the game saves
-- it (the ENDED checkpoint), so a load of that save goes to the title screen
-- (scripts/datum/mission.lua asks for it, scripts/datum/ending.lua shows it).
-- The divide run on its own (a campaign begun elsewhere) is refused here and
-- saves nothing.
local function finish()
  local c = ensure()
  local state = I.DatumMission and I.DatumMission.state()
  if not state then return false end
  local r = Campaign.finish(c, state)
  print(('DATUM_CAMPAIGN finish ok=%s reason=%s missions=%d'):format(tostring(r.ok), tostring(r.reason),
    #c.completed))
  if r.ok then I.DatumMission.autosave('ENDED') end
  return r.ok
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
    -- The mission's account is over: the campaign's end (C5.9).
    finish = finish,
    -- The text of a mission that remembers a choice (Campaign.echo), and the
    -- pages of the final account.
    echo = function(missionId, where) return Campaign.echo(ensure(), missionId, where) end,
    accountKeys = function(missionId, n) return Campaign.accountKeys(ensure(), missionId, n) end,
  },
  engineHandlers = {
    onUpdate = function()
      local p = player()
      if p and not sent and I.DatumMission and I.DatumMission.state() then
        sent = true
        sendCampaign(p)
        keepsakes(ensure())
      end
    end,
    onSave = function() return camp and { campaign = Campaign.save(camp) } or nil end,
    onLoad = function(data)
      camp, sent = nil, false
      if data and data.campaign then
        local loaded, why = Campaign.load(data.campaign)
        if loaded then
          camp = loaded
          print(('DATUM_CAMPAIGN loaded stage=%s mission=%s'):format(camp.stage, Campaign.current(camp).id))
        else
          print('DATUM_CAMPAIGN load refused reason=' .. tostring(why))
        end
      end
    end,
  },
  eventHandlers = {
    -- The probe's way to use the hatch, the register or the stairs.
    DatumBasementUse = function(e)
      local p, use = player(), USE[e.what]
      if p and use then use(p) end
    end,
    -- The player's script: a base mark picked in the register's window.
    DatumChooseBase = function(e)
      local p = player()
      if p then chooseBase(p, e.baseId) end
    end,
    -- The player's script: a commission picked in the same window (C7.7).
    DatumPickCommission = function(e)
      local p = player()
      if p then pick(p, e.missionId) end
    end,
    -- The player's script: what the Surveyor decided in the same window.
    DatumDecide = function(e)
      local p = player()
      if p then decide(p, e.choiceId, e.option) end
    end,
    -- C6.6: records put in the right order in the journal: the lore entry of
    -- a mission already delivered says what they mean from now on.
    DatumPuzzleSolved = function(e)
      local p = player()
      if not p then return end
      local r = Campaign.solve(ensure(), e.loreId, e.order)
      print(('DATUM_CAMPAIGN solve ok=%s reason=%s lore=%s'):format(tostring(r.ok), tostring(r.reason), tostring(e.loreId)))
      if r.ok then sendCampaign(p) end
    end,
    -- The player's script: the debrief has been read and closed.
    DatumDebriefClosed = function()
      local p = player()
      if p then home(p) end
    end,
  },
}
