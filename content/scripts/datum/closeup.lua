-- Kauê's close-up (C6.3, specs/divide.md#the-close-up): player. When he says
-- his first line the camera shows his face for the duel's closeUpSeconds, so
-- that the Surveyor knows the man of the flash drive's video, then returns
-- to where it was. The mission says when (KAUE_SPOKE with closeUp, once a
-- mission, domain/duel.lua); scripts/datum/divide.lua sends his figure.
--
-- He walks on meanwhile, so the camera goes with him, a little to one side
-- of the line to the Surveyor, with a long lens. The Surveyor stands: the
-- engine's Controls switch is off, the mouse's turns are cancelled, and the
-- slice's own keys ask active() first. The HUD is away and its lines wait; his line stands in
-- the lower of two black bars. A save cannot fall inside it, but a load can:
-- the engine's camera script starts over by itself, and onLoad turns the
-- switch on.
local camera = require('openmw.camera')
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local ENU = require('scripts.datum.enu')

local L = core.l10n('DS')
local U = ENU.UNITS_PER_METRE
local FACE_M = 1.66           -- the middle of the picture, over his feet: his face and scarf
local AWAY_M = 1.75           -- the lens, from his face
local SIDE_RAD = math.rad(-20) -- off the line to the Surveyor, on the side of his scarred brow
local ROOM_RAD = 0.035        -- aimed ahead of him, where he looks
local FOV = math.rad(16.5)
local FOLLOW = 20             -- how fast the lens takes up his steps, a second
local BAR = 0.12              -- each black bar's share of the screen's height
local TEXT_SIZE = 24
local TAG = 'datum_closeup'

local shot = nil              -- { object, left, key, at } while it runs
local element = nil
local count = 0

local white = ui.texture { path = 'textures/datum/hud_white.png' }

local function lineText(key)
  local gender = I.DatumProtagonist and I.DatumProtagonist.gender() or 'other'
  return L(key, { gender = gender })
end

local function bars(key)
  local black = util.color.rgb(0, 0, 0)
  local function bar(y)
    return { type = ui.TYPE.Image, props = { resource = white, color = black,
      relativePosition = util.vector2(0, y), relativeSize = util.vector2(1, BAR) } }
  end
  return { layer = 'DatumHUD', props = { relativeSize = util.vector2(1, 1) }, content = ui.content {
    bar(0), bar(1 - BAR),
    { type = ui.TYPE.Text, props = { text = lineText(key), textSize = TEXT_SIZE, textColor = util.color.rgb(1, 1, 1),
      relativePosition = util.vector2(0.5, 1 - BAR / 2), anchor = util.vector2(0.5, 0.5) } },
  } }
end

local function hold(on)
  types.Player.setControlSwitch(self, types.Player.CONTROL_SWITCH.Controls, not on)
  core.sendGlobalEvent('DatumFillLight', { on = on })
  if on then self.controls.use = self.ATTACK_TYPE.NoAttack end
end

local function frame(dt)
  -- The mouse turns nobody. Not by the engine's Looking switch: turning it off
  -- faces the player north.
  self.controls.yawChange, self.controls.pitchChange = 0, 0
  local face = shot.object.position + util.vector3(0, 0, FACE_M * U)
  shot.at = shot.at and shot.at + (face - shot.at) * (1 - math.exp(-FOLLOW * dt)) or face
  local to = self.position - shot.object.position
  local a = math.atan2(to.x, to.y) + SIDE_RAD
  local eye = shot.at + util.vector3(math.sin(a), math.cos(a), 0) * (AWAY_M * U)
  camera.setStaticPosition(eye)
  camera.setYaw(a + math.pi - ROOM_RAD)
  camera.setPitch(0)
end

local function stop(why)
  if not shot then return end
  shot = nil
  if element then element:destroy() element = nil end
  camera.setFieldOfView(camera.getBaseFieldOfView())
  camera.setMode(camera.MODE.ThirdPerson)
  camera.setYaw(self.rotation:getYaw())
  I.Camera.enableModeControl(TAG)
  hold(false)
  print('DATUM_CLOSEUP end ' .. why)
end

local function start(e)
  if shot or not (e.object and e.object:isValid()) then return end
  shot = { object = e.object, left = e.seconds, key = e.key }
  count = count + 1
  hold(true)
  I.Camera.disableModeControl(TAG)
  camera.setMode(camera.MODE.Static)
  camera.setFieldOfView(FOV)
  frame(0)
  element = ui.create(bars(e.key))
  print(('DATUM_CLOSEUP start key=%s seconds=%.1f'):format(e.key, e.seconds))
end

return {
  interfaceName = 'DatumCloseUp',
  interface = {
    -- Whether the close-up runs: the slice's own keys do nothing then.
    active = function() return shot ~= nil end,
    -- For probes: { open, key, text, count }.
    view = function()
      return { open = shot ~= nil, key = shot and shot.key, text = shot and lineText(shot.key), count = count }
    end,
  },
  engineHandlers = {
    onLoad = function() hold(false) end,
    onFrame = function(dt)
      if not shot or dt <= 0 then return end
      shot.left = shot.left - dt
      if not shot.object:isValid() then stop('gone') return end
      if shot.left <= 0 then stop('done') return end
      frame(dt)
    end,
  },
  eventHandlers = {
    DatumCloseUp = start,
    -- A checkpoint's restore moves the Surveyor and him.
    DatumRestored = function() stop('restored') end,
  },
}
