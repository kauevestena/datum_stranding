-- Test-only (tools/omw_probe.sh --snares): arms four trap sites of Relay
-- Valley, the first of each kind of snare, whatever the epoch selects; keeps
-- the valley's creatures out of it; moves the Surveyor; and reports how the
-- traps stand, which snare the world shows at a site and what has been heard
-- from it. Never ships.
local core = require('openmw.core')
local util = require('openmw.util')
local world = require('openmw.world')
local I = require('openmw.interfaces')
local ENU = require('scripts.datum.enu')
local Sn = require('domain.snares')
local V = require('scripts.datum.valley')

local quiet, clock = false, 0
local heard, playing = {}, {}      -- site ID -> the sounds begun there, in order

-- Every frame: which of the four sounds begins at which snare.
local function listen()
  if not I.DatumSnares or not I.DatumMission.state() then return end
  for _, site in ipairs(I.DatumMission.definition().layout.trapSites) do
    local o = I.DatumSnares.object(site.id)
    for _, kind in ipairs(Sn.KINDS) do
      local key = site.id .. kind
      local now = o ~= nil and core.sound.isSoundPlaying('ds_snare_' .. kind .. '_off', o)
      if now and not playing[key] then
        heard[site.id] = (heard[site.id] and heard[site.id] .. ' ' or '') .. kind
      end
      playing[key] = now
    end
  end
end

return {
  engineHandlers = { onUpdate = function(dt)
    if quiet then listen() end
    clock = clock - dt
    if not quiet or clock > 0 then return end
    clock = 0.5
    for _, ant in pairs(I.DatumEncounter.ants()) do
      if ant:isValid() then ant:sendEvent('DatumShotDown', {}) end
    end
  end },
  eventHandlers = {
    DatumSnaresBegin = function()
      quiet = true
      local state = I.DatumMission.state()
      local def, had = I.DatumMission.definition(), {}
      state.armedTraps = {}
      for _, site in ipairs(def.layout.trapSites) do
        local kind = Sn.kind(def, site.id)
        if not had[kind] then had[kind], state.armedTraps[#state.armedTraps + 1] = true, site.id end
      end
      state.traps = { lit = {}, spotted = {}, waiting = {}, sprung = {} }
    end,
    DatumSnaresGo = function(e)
      local p = V.toEngine(e.at)
      world.players[1]:teleport(world.getExteriorCell(ENU.cellOf(p)), util.vector3(p[1], p[2], p[3] + 100),
        { onGround = true, rotation = util.transform.rotateZ(V.yawTowards(e.at, e.towards)) })
    end,
    DatumSnaresAsk = function(e)
      local state, o = I.DatumMission.state(), I.DatumSnares.object(e.id)
      local armed = false
      for _, id in ipairs(state.armedTraps) do armed = armed or id == e.id end
      local ups = o and o.rotation * util.vector3(0, 0, 1)
      world.players[1]:sendEvent('DatumSnaresTold', { id = e.id, armed = armed, spotted = state.traps.spotted[e.id] == true,
        record = o and o.recordId or nil, position = o and o.position or nil, rotation = o and o.rotation or nil,
        heard = heard[e.id] or 'nothing', leanDeg = ups and math.deg(math.acos(math.min(1, ups.z))) or nil,
        triggered = state.trapStats.triggered, hand = state.trapStats.disarmedByHand, shot = state.trapStats.disarmedByShot })
    end,
  },
}
