-- The slice's HUD (M2.1, specs/controls-and-hud.md#hud-layout-at-1280720):
-- top left, the protection state and the health bar with its number; top
-- centre, the reason or event message line; bottom centre, the progress bar
-- during the base setup, a dwell or a disarm. domain/hud.lua decides what
-- each region says; this script formats the strings of content/l10n/DS and
-- draws them. Every state has its own icon shape (tools/gen_hud.py), so the
-- HUD reads without color.
--
-- The engine's own HUD (stat bars, weapon and spell icons, minimap) is
-- hidden: its bar textures are missing from the template, and its corners
-- belong to the slice's weapon and RTK panels. The slice's HUD has its own
-- layer, so hiding the engine's does not hide it.
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local ENU = require('scripts.datum.enu')
local HUD = require('domain.hud')
local def = require('domain.fixtures.relay_01')

local L = core.l10n('DS')
local LAYER = 'DatumHUD'
if not ui.layers.indexOf(LAYER) then ui.layers.insertAfter('HUD', LAYER, { interactive = false }) end

local TEXT_SIZE = 20   -- at least 18 px at 720 lines
local WHITE = util.color.rgb(1, 1, 1)
local SHADOW = util.color.rgb(0, 0, 0)
local DIM = util.color.rgba(0, 0, 0, 0.55)
local STATE_COLOR = { PROTECTED = util.color.rgb(0.62, 0.86, 0.55), EXPOSED = util.color.rgb(0.95, 0.72, 0.38) }
local HEALTH_COLOR = util.color.rgb(0.80, 0.24, 0.20)
local BAR_COLOR = util.color.rgb(0.86, 0.86, 0.80)
-- A dwell shows its bar and point only: its icon is the RTK panel's (M2.2).
local ICONS = { PROTECTED = 'protected', EXPOSED = 'exposed', setup = 'initializing', disarm = 'disarming' }

local textures = {}
local function texture(name)
  textures[name] = textures[name] or ui.texture { path = 'textures/datum/hud_' .. name .. '.png' }
  return textures[name]
end

-- Element names live on the element, not in its props.
local function text(props)
  local name = props.name
  props.name = nil
  props.textSize = props.textSize or TEXT_SIZE
  props.textColor = props.textColor or WHITE
  props.textShadow = true
  props.textShadowColor = SHADOW
  return { type = ui.TYPE.Text, name = name, props = props }
end

local function image(texName, props)
  local name = props.name
  props.name = nil
  props.resource = texture(texName)
  return { type = ui.TYPE.Image, name = name, props = props }
end

-- A bar: a dim track and a fill of `fraction`, at `position` within its parent.
local BAR_W, BAR_H = 220, 12
local function bar(name, props, color, width)
  return { name = name, props = props, content = ui.content {
    image('white', { size = util.vector2(width, BAR_H), color = DIM }),
    image('white', { name = 'fill', size = util.vector2(0, BAR_H), color = color }),
  } }
end

local root = ui.create {
  layer = LAYER,
  props = { relativeSize = util.vector2(1, 1) },
  content = ui.content {
    -- Top left: protection state, then health.
    image('protected', { name = 'stateIcon', position = util.vector2(16, 14), size = util.vector2(32, 32) }),
    text { name = 'state', position = util.vector2(56, 18) },
    bar('health', { position = util.vector2(16, 56), size = util.vector2(BAR_W, BAR_H) }, HEALTH_COLOR, BAR_W),
    text { name = 'healthText', position = util.vector2(24 + BAR_W, 49) },
    -- Top centre: the message line.
    text { name = 'message', relativePosition = util.vector2(0.5, 0), anchor = util.vector2(0.5, 0),
      position = util.vector2(0, 18) },
    -- Bottom centre: progress, only while something counts.
    { name = 'progress', props = { relativePosition = util.vector2(0.5, 1), anchor = util.vector2(0.5, 1),
        position = util.vector2(0, -72), size = util.vector2(320, 64), visible = false },
      content = ui.content {
        image('initializing', { name = 'icon', position = util.vector2(0, 0), size = util.vector2(28, 28) }),
        text { name = 'label', position = util.vector2(36, 2) },
        bar('track', { position = util.vector2(0, 40), size = util.vector2(320, BAR_H) }, BAR_COLOR, 320),
      } },
  },
}

local function find(layout, ...)
  for _, name in ipairs({ ... }) do layout = layout.content[name] end
  return layout
end

local message = { key = nil, args = nil, left = 0 }
local progress = nil
local dirty = true

local function show(key, args)
  if not key then return end
  if args.cause then args.cause = L(HUD.causeKey(args.cause)) end
  message.key, message.args, message.left = key, args, HUD.MESSAGE_SECONDS
  dirty = true
end

local function enu()
  local p = self.position
  return ENU.toEnu(ENU.VALLEY_ORIGIN, { p.x, p.y, p.z })
end

-- What the regions show now, as plain strings: for the probe and the draw.
local function view()
  local health = types.Actor.stats.dynamic.health(self)
  local state = HUD.protection(def, enu())
  local v = {
    state = state, stateText = L('hud.state.' .. state),
    health = health.current, healthBase = health.base,
    message = message.left > 0 and message.key and L(message.key, message.args) or '',
    messageKey = message.left > 0 and message.key or nil,
  }
  if progress then
    local shown = HUD.shownSeconds(progress.t, progress.total)
    v.progressKind = progress.kind
    v.progressText = L(progress.key, { t = shown, total = progress.total, point = progress.point })
    v.progressFraction = math.min(1, progress.t / progress.total)
  end
  return v
end

local last = {}
local function draw()
  local v = view()
  local l = root.layout
  if v.state ~= last.state then
    find(l, 'stateIcon').props.resource = texture(ICONS[v.state])
    find(l, 'stateIcon').props.color = STATE_COLOR[v.state]
    find(l, 'state').props.text = v.stateText
    find(l, 'state').props.textColor = STATE_COLOR[v.state]
    dirty = true
  end
  local shownHealth = math.ceil(v.health)
  if shownHealth ~= last.shownHealth or v.healthBase ~= last.healthBase then
    local f = v.healthBase > 0 and math.max(0, math.min(1, v.health / v.healthBase)) or 0
    find(l, 'health', 'fill').props.size = util.vector2(math.floor(BAR_W * f + 0.5), BAR_H)
    find(l, 'healthText').props.text = ('%d / %d'):format(shownHealth, v.healthBase)
    dirty = true
  end
  if v.message ~= last.message then
    find(l, 'message').props.text = v.message
    dirty = true
  end
  local p = find(l, 'progress')
  if v.progressText ~= last.progressText or v.progressFraction ~= last.progressFraction then
    p.props.visible = v.progressText ~= nil
    if v.progressText then
      if v.progressKind ~= last.progressKind then
        local icon = ICONS[v.progressKind]
        find(p, 'icon').props.visible = icon ~= nil
        if icon then find(p, 'icon').props.resource = texture(icon) end
      end
      find(p, 'label').props.text = v.progressText
      find(p, 'track', 'fill').props.size = util.vector2(math.floor(320 * v.progressFraction + 0.5), BAR_H)
    end
    dirty = true
  end
  last = v
  last.shownHealth = shownHealth
  if dirty then root:update() dirty = false end
end

local function hideEngineHud() I.UI.setHudVisibility(false) end

return {
  interfaceName = 'DatumHud',
  interface = {
    -- The strings each region shows now (for the probe).
    view = view,
    -- A message on the top-centre line: a DS string key and its arguments.
    show = function(key, args) show(key, args or {}) end,
  },
  engineHandlers = {
    onInit = hideEngineHud,
    onLoad = hideEngineHud,
    onFrame = function(dt)
      if message.left > 0 then message.left = message.left - dt end
      draw()
    end,
  },
  eventHandlers = {
    DatumMissionEvents = function(e)
      for _, ev in ipairs(e.events) do show(HUD.eventMessage(ev)) end
    end,
    DatumCommandResult = function(r) show(HUD.commandMessage(def, r)) end,
    DatumHudProgress = function(e) progress = e.bar end,
    DatumHudMessage = function(e) show(e.key, e.args or {}) end,
  },
}
