-- The soundtrack's cue (specs/soundtrack.md): reads the campaign, the
-- mission and the creatures, asks domain/music.lua what the moment calls
-- for, and tells the player script (scripts/datum/musicplayer.lua) when it
-- changes. Nothing is saved: a load asks again.
local core = require('openmw.core')
local world = require('openmw.world')
local I = require('openmw.interfaces')
local Mu = require('domain.music')
local M = require('domain.mission')
local V = require('scripts.datum.valley')

local EVERY_S = 0.25
local ms, last, sent = Mu.new(), nil, nil   -- sent: the last cue, 'none' for silence
local restores = nil                        -- the mission's incapacitations at the last look

local function hunted()
  local E = I.DatumEncounter
  if not E then return false end
  for _, group in ipairs({ E.ants(), E.raiders() }) do
    for id, a in pairs(group) do
      if a:isValid() and a.count > 0 and Mu.hunts(E.mode(id)) then return true end
    end
  end
  return false
end

return {
  engineHandlers = {
    -- Real time: the account's window and the end pause the game.
    onUpdate = function()
      local now = core.getRealTime()
      if last and now - last < EVERY_S then return end
      local dt = last and now - last or 0
      last = now
      local player = world.players[1]
      local state = I.DatumMission and I.DatumMission.state()
      if not (player and state) then return end
      local def = I.DatumMission.definition()
      local camp = I.DatumCampaign and I.DatumCampaign.record()
      local p = player.position
      local restored = restores ~= nil and state.incapacitations ~= restores
      restores = state.incapacitations
      local cue = Mu.step(ms, {
        finale = state.phase == 'FINALE' or (camp and camp.stage == 'ENDED') or false,
        basement = camp and camp.stage == 'BASEMENT' or false,
        duel = state.duel, attack = state.attack, reported = state.phase == 'REPORT', restored = restored,
        hunted = hunted(), refuge = M.protects(state, def, V.toEnu({ p.x, p.y, p.z }, def)),
      }, dt) or 'none'
      if cue == sent then return end
      sent = cue
      print('DATUM_MUSIC cue=' .. cue)
      player:sendEvent('DatumMusic', { cue = cue })
    end,
  },
}
