-- The jam turned on the Surveyor (C6.9, specs/divide.md#the-harder-fight):
-- player. While Kauê's shield bursts into the pack (JAM_BURST,
-- scripts/datum/mission.lua sends DatumBurst with its seconds) a haze closes
-- in from the edges of the picture and the earpiece shrieks. The panel's and
-- the map's nonsense are domain/duel.lua's (Du.nonsense). No key changes
-- what it does, and nothing flashes: the haze comes, sways slowly and goes.
--
-- How strong each is, is the player's: Options, Scripts, this game's page,
-- full, low or off, kept for every save.
local ambient = require('openmw.ambient')
local storage = require('openmw.storage')
local ui = require('openmw.ui')
local util = require('openmw.util')
local I = require('openmw.interfaces')

local GROUP = 'SettingsDatumInterference'
local PREFIX = 'interference.'
local STRENGTH = { full = 1, low = 0.35, off = 0 }
local SOUND = 'sound/datum/jam_burst.wav'
local VOLUME = 0.7
local FADE_SECONDS = 0.45      -- in and out
local SWAY = 0.05              -- how far the haze grows and shrinks
local SWAY_SECONDS = 2.0

local items = { PREFIX .. 'full', PREFIX .. 'low', PREFIX .. 'off' }
local function setting(key)
  return { key = key, renderer = 'select', name = 'settings.' .. PREFIX .. key, description = 'settings.' .. PREFIX .. key .. '.description',
           default = items[1], argument = { l10n = 'DS', items = items } }
end
I.Settings.registerGroup {
  key = GROUP, page = 'DatumStranding', l10n = 'DS', name = 'settings.interference.group', permanentStorage = true, order = 1,
  settings = { setting('haze'), setting('noise') },
}
local section = storage.playerSection(GROUP)
local function strength(key) return STRENGTH[tostring(section:get(key)):sub(#PREFIX + 1)] or 1 end

-- Under the slice's own HUD (scripts/datum/hud.lua), which stays as clear as ever.
local LAYER = 'DatumHaze'
if not ui.layers.indexOf(LAYER) then ui.layers.insertAfter('HUD', LAYER, { interactive = false }) end
local texture = ui.texture { path = 'textures/datum/jam_haze.png' }
local burst = nil              -- { t, seconds, haze, noise } while it lasts
local element = nil
local count = 0

local function stop()
  if element then element:destroy() element = nil end
  if burst and ambient.isSoundFilePlaying(SOUND) then ambient.stopSoundFile(SOUND) end
  burst = nil
end

local function start(e)
  stop()
  burst = { t = 0, seconds = e.seconds, haze = strength('haze'), noise = strength('noise') }
  count = count + 1
  if burst.noise > 0 then ambient.playSoundFile(SOUND, { volume = VOLUME * burst.noise }) end
  if burst.haze > 0 then
    element = ui.create { layer = LAYER, type = ui.TYPE.Image, props = { resource = texture, alpha = 0,
      relativePosition = util.vector2(0.5, 0.5), anchor = util.vector2(0.5, 0.5), relativeSize = util.vector2(1, 1) } }
  end
  print(('DATUM_BURST start seconds=%.1f haze=%.2f noise=%.2f'):format(e.seconds, burst.haze, burst.noise))
end

return {
  interfaceName = 'DatumInterference',
  interface = {
    -- For probes: { on, alpha (the haze's now), noise (the shriek's strength), count }.
    view = function()
      return { on = burst ~= nil, alpha = element and element.layout.props.alpha or 0, count = count, noise = burst and burst.noise or 0 }
    end,
    -- Set as the settings page does (probes): key haze or noise, value full, low or off.
    set = function(key, value) section:set(key, PREFIX .. value) end,
  },
  engineHandlers = {
    onFrame = function(dt)
      if not burst or dt <= 0 then return end
      burst.t = burst.t + dt
      if burst.t >= burst.seconds then stop() return end
      if element then
        local fade = math.min(1, burst.t / FADE_SECONDS, (burst.seconds - burst.t) / FADE_SECONDS)
        local size = 1 + SWAY * (1 - math.cos(2 * math.pi * burst.t / SWAY_SECONDS)) / 2
        element.layout.props.alpha = burst.haze * fade
        element.layout.props.relativeSize = util.vector2(size, size)
        element:update()
      end
    end,
  },
  eventHandlers = {
    DatumBurst = function(e) if e.on then start(e) else stop() end end,
    DatumRestored = stop,
  },
}
