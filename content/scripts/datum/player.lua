-- Player adapter: input, tuned speeds and HUD. All rules are in the domain.
local camera = require('openmw.camera')
local core = require('openmw.core')
local input = require('openmw.input')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local util = require('openmw.util')
local ENU = require('scripts.datum.enu')
local def = require('domain.fixtures.relay_01')
local l = core.l10n('DS')

local WALK = def.encounter.player.walkMps * ENU.UNITS_PER_METRE
local RUN = def.encounter.player.runMps * ENU.UNITS_PER_METRE
local view, message, messageUntil = nil, '', 0
local ready, running = false, false
local elements = {}

local function text(pos, anchor, size)
  return ui.create { layer = 'HUD', type = ui.TYPE.Text, props = {
    relativePosition = util.vector2(pos[1], pos[2]), anchor = util.vector2(anchor[1], anchor[2]), text = '',
    textSize = size, textColor = util.color.rgb(1, 1, 1), textShadow = true, textShadowColor = util.color.rgb(0, 0, 0),
    multiline = true, textAlignH = anchor[1] == 1 and ui.ALIGNMENT.End or anchor[1] == 0.5 and ui.ALIGNMENT.Center or ui.ALIGNMENT.Start,
  } }
end

local function set(name, value)
  local e = elements[name]
  if e.layout.props.text ~= value then
    e.layout.props.text = value
    e:update()
  end
end

-- Shrinking bar: full when setup starts, empty when the base is online.
local BAR_W, BAR_H = 320, 14
local function setBar(fraction)
  local e = elements.bar
  e.layout.props.visible = fraction ~= nil
  if fraction then e.layout.content[2].props.size = util.vector2(BAR_W * fraction, BAR_H) end
  e:update()
end

local function start()
  ready = true
  elements.left = text({ 0.02, 0.03 }, { 0, 0 }, 20)
  elements.message = text({ 0.5, 0.12 }, { 0.5, 0 }, 24)
  elements.right = text({ 0.98, 0.03 }, { 1, 0 }, 20)
  elements.progress = text({ 0.5, 0.86 }, { 0.5, 0 }, 24)
  local white = ui.texture { path = 'white' }
  local function rect(color, alpha)
    return { type = ui.TYPE.Image, props = { resource = white, color = color, alpha = alpha, size = util.vector2(BAR_W, BAR_H) } }
  end
  elements.bar = ui.create { layer = 'HUD', props = { relativePosition = util.vector2(0.5, 0.91), anchor = util.vector2(0.5, 0),
    size = util.vector2(BAR_W, BAR_H), visible = false },
    content = ui.content { rect(util.color.rgb(0, 0, 0), 0.6), rect(util.color.rgb(1, 0.85, 0.2), 1) } }
  elements.report = text({ 0.5, 0.2 }, { 0.5, 0 }, 22)
  camera.setMode(camera.MODE.ThirdPerson)
  types.Player.setControlSwitch(self, types.Player.CONTROL_SWITCH.Jumping, false)
  -- The template runs a little below the target; raise Speed until it is
  -- above it, then scale the stick down in onFrame.
  types.Actor.stats.attributes.speed(self).modifier = 20
end

local function say(s) message, messageUntil = s, core.getRealTime() + 3 end

local function reasonText(e)
  local args = { point = e.pointId or '', base = def.base.id }
  if e.reason == 'INSTALL_WRONG_PLACE' then return l('hud.message.installWrongPlace') end
  if e.reason == 'SUBMIT_WRONG_PLACE' then return l('hud.message.submitWrongPlace') end
  if e.reason == 'MISSING_POINTS' then return l('hud.message.submitMissing', { ids = table.concat(e.missing, ', ') }) end
  if e.reason == 'ALREADY_INSTALLED' then return l('hud.reason.WRONG_PHASE') end
  if e.reason == 'ALREADY_SUBMITTED' then return nil end
  return l('hud.reason.' .. e.reason, args)
end

local function onEvent(e)
  print('DATUM_EVENT ' .. e.type .. ' ' .. tostring(e.reason or e.pointId or e.cause or ''))
  if e.type == 'REFUSED' then
    local s = reasonText(e)
    if s then say(s) end
  elseif e.type == 'OBSERVATION_ACCEPTED' then say(l('hud.state.ACCEPTED', { point = e.pointId }))
  elseif e.type == 'DWELL_INTERRUPTED' then say(l('hud.message.dwellInterrupted', { cause = l('hud.cause.' .. e.cause) }))
  elseif e.type == 'SETUP_RESET' then say(l('hud.message.setupReset')) end
end

local COMPASS = { 'N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW' }

local function draw()
  local v = view
  set('message', core.getRealTime() < messageUntil and message or '')
  if v.report then
    local r, lines = v.report, { l('report.title'), '' }
    for _, o in ipairs(r.observations) do
      lines[#lines + 1] = l('report.point', { point = o.pointId, class = o.class, h = o.H, v = o.V, d = o.baselineM })
    end
    lines[#lines + 1] = ''
    lines[#lines + 1] = l('report.fenceLine', { length = r.fenceLine.lengthM, worstH = r.fenceLine.worstHMm })
    lines[#lines + 1] = l('report.time', { t = r.activeSeconds })
    set('report', table.concat(lines, '\n'))
    set('left', '') set('right', '') set('progress', '') setBar(nil)
    return
  end
  set('report', '')
  local t = v.target
  set('left', l(v.protected and 'hud.state.PROTECTED' or 'hud.state.EXPOSED') .. '\n' .. l('hud.objective.' .. v.phase) .. '\n' ..
    l('hud.target', { id = t.id, d = t.distance, dir = COMPASS[math.floor((t.bearing + 22.5) / 45) % 8 + 1] }))
  local c, right = v.coverage, nil
  if c and c.H then
    if c.status == 'LOW_QUALITY' then right = l('hud.state.REJECTED', { reason = l('hud.cause.LOW_QUALITY') })
    else right = l(c.status == 'GOOD' and 'hud.state.CORRECTED' or 'hud.state.USABLE', { h = c.H, v = c.V }) end
  else right = l('hud.state.NO_CORRECTIONS') end
  local yaw = math.deg(camera.getYaw()) % 360
  set('right', right .. '\n' .. table.concat(v.pending, ' ') .. '\n' .. l('hud.facing', { dir = COMPASS[math.floor((yaw + 22.5) / 45) % 8 + 1] }))
  local p = ''
  if v.setup then p = l('hud.state.INITIALIZING')
  elseif v.dwell then p = l('hud.observing', { t = v.dwell, total = v.dwellTotal })
  elseif v.context then p = l('hud.prompt.' .. v.context) end
  set('progress', p)
  setBar(v.setup and math.max(0, 1 - v.setup / v.setupTotal) or nil)
end

local function surveyAction()
  if core.isWorldPaused() then return end
  core.sendGlobalEvent('DatumAction')
end

return {
  interfaceName = 'DatumPlayer',
  interface = { version = 1, surveyAction = surveyAction, getView = function() return view end },
  engineHandlers = {
    onFrame = function(dt)
      if not ready or dt <= 0 then return end
      -- Walk by default, hold Shift to run, at the tuned speeds.
      local c = self.controls
      local moving = c.movement ~= 0 or c.sideMovement ~= 0
      local run = input.isShiftPressed()
      c.run = run
      running = moving and run
      local top = run and types.Actor.getRunSpeed(self) or types.Actor.getWalkSpeed(self)
      local k = math.min(1, (run and RUN or WALK) / top)
      local n = math.max(1, math.sqrt(c.movement ^ 2 + c.sideMovement ^ 2))
      c.movement, c.sideMovement = c.movement / n * k, c.sideMovement / n * k
      c.jump = false
    end,
    onUpdate = function(dt)
      if not ready then start() end
      if dt > 0 then core.sendGlobalEvent('DatumInput', { running = running }) end
    end,
    onKeyPress = function(key) if key.symbol == 'e' then surveyAction() end end,
  },
  eventHandlers = {
    DatumView = function(v)
      view = v
      for _, e in ipairs(v.events) do onEvent(e) end
      draw()
    end,
  },
}
