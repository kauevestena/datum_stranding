-- The slice's HUD (M2.1, specs/controls-and-hud.md#hud-layout-at-1280720):
-- top left, the protection state and the health bar with its number; top
-- centre, the reason or event message line; bottom centre, the progress bar
-- during the base setup, a dwell or a disarm. M2.2: top right, the pending
-- point IDs; bottom right, the RTK solution panel in every live phase;
-- bottom left, the drawn tool and the rounds left. domain/hud.lua decides what
-- each region says; this script formats the strings of content/l10n/DS and
-- draws them. Every state has its own icon shape (tools/gen_hud.py), so the
-- HUD reads without color.
--
-- M4b.3: the hunch, on the screen edge: a segment of a ring toward the
-- closest lit trap, relative to the camera, and 1-3 chevrons for how near it
-- is (domain/hud.lua), white shapes that read in monochrome, and a hiss
-- panned toward it when it fires (silent when the game is muted: the arc
-- alone suffices).
--
-- The engine's own HUD (stat bars, weapon and spell icons, minimap) is
-- hidden: its bar textures are missing from the template, and its corners
-- belong to the slice's weapon and RTK panels. The slice's HUD has its own
-- layer, so hiding the engine's does not hide it.
local ambient = require('openmw.ambient')
local async = require('openmw.async')
local camera = require('openmw.camera')
local core = require('openmw.core')
local input = require('openmw.input')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local ENU = require('scripts.datum.enu')
local Sky = require('domain.sky')
local HUD = require('domain.hud')
local V = require('scripts.datum.valley')
local Current = require('scripts.datum.current')
-- The current mission (C1.3b): DatumMissionSet moves it, the save keeps it.
local def = Current.default()

local L = core.l10n('DS')
local LAYER = 'DatumHUD'
if not ui.layers.indexOf(LAYER) then ui.layers.insertAfter('HUD', LAYER, { interactive = false }) end

local TEXT_SIZE = 20   -- at least 18 px at 720 lines
local WHITE = util.color.rgb(1, 1, 1)
local SHADOW = util.color.rgb(0, 0, 0)
local DIM = util.color.rgb(0, 0, 0)   -- drawn at DIM_ALPHA: an Image ignores its color's alpha
local DIM_ALPHA = 0.5
local STATE_COLOR = { PROTECTED = util.color.rgb(0.62, 0.86, 0.55), EXPOSED = util.color.rgb(0.95, 0.72, 0.38) }
local SMELL_COLOR = util.color.rgb(0.72, 0.84, 0.36)
local HEALTH_COLOR = util.color.rgb(0.80, 0.24, 0.20)
local BAR_COLOR = util.color.rgb(0.86, 0.86, 0.80)
local MUTED = util.color.rgb(0.78, 0.80, 0.76)
local RTK_COLOR = {
  GOOD = util.color.rgb(0.62, 0.86, 0.55), USABLE = util.color.rgb(0.93, 0.85, 0.45),
  LOW_QUALITY = util.color.rgb(0.95, 0.62, 0.38), OUT_OF_RANGE = util.color.rgb(0.95, 0.62, 0.38),
  NO_BASE = util.color.rgb(0.78, 0.80, 0.76), JAMMED = util.color.rgb(0.95, 0.45, 0.40),
}
local PANEL_W = 330
local TOOLS = { ds_facao = 'facao', ds_pistol = 'pistol' }
local ROUND = 'ds_pistol_round'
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

-- A cell of the hunch atlas (tools/gen_hud.py): row 0 the arc, row 1 the
-- chevron, column the direction.
local HUNCH_CELL_PX = 64
local atlas = {}
local function hunchTexture(row, cell)
  local key = row * HUD.HUNCH_CELLS + cell
  atlas[key] = atlas[key] or ui.texture { path = 'textures/datum/hud_hunch.png',
    offset = util.vector2(cell * HUNCH_CELL_PX, row * HUNCH_CELL_PX), size = util.vector2(HUNCH_CELL_PX, HUNCH_CELL_PX) }
  return atlas[key]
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
    image('white', { size = util.vector2(width, BAR_H), color = DIM, alpha = DIM_ALPHA }),
    image('white', { name = 'fill', size = util.vector2(0, BAR_H), color = color }),
  } }
end

-- The satellites the pack tracks, as one bar each along the panel's title
-- (C5.11b): lit while tracked, dark once lost (C6.10) or as the jam drowns them.
local SAT_W, SAT_H, SAT_STEP, SATS = 10, 14, 14, Sky.FULL
local function satelliteBars()
  local items = {}
  for i = 1, SATS do
    items[i] = image('white', { name = 'sat' .. i, position = util.vector2((i - 1) * SAT_STEP, 0),
      size = util.vector2(SAT_W, SAT_H), color = MUTED })
  end
  return { name = 'sats', props = { position = util.vector2(PANEL_W - 10 - SATS * SAT_STEP + SAT_STEP - SAT_W, 9),
    size = util.vector2(SATS * SAT_STEP, SAT_H), visible = false }, content = ui.content(items) }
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
    -- Under it, only while a fly's smell reaches the Surveyor (C7.3).
    image('smell', { name = 'smellIcon', position = util.vector2(16, 78), size = util.vector2(28, 28), color = SMELL_COLOR, visible = false }),
    text { name = 'smell', position = util.vector2(52, 80), textColor = SMELL_COLOR, visible = false },
    -- Top right: the pending point IDs.
    text { name = 'pending', relativePosition = util.vector2(1, 0), anchor = util.vector2(1, 0),
      position = util.vector2(-16, 18) },
    -- Bottom right: the RTK solution panel, in every live phase.
    { name = 'rtk', props = { relativePosition = util.vector2(1, 1), anchor = util.vector2(1, 1),
        position = util.vector2(-16, -16), size = util.vector2(PANEL_W, 92), visible = false },
      content = ui.content {
        image('white', { size = util.vector2(PANEL_W, 92), color = DIM, alpha = DIM_ALPHA }),
        text { name = 'title', position = util.vector2(10, 6), textSize = 18, textColor = MUTED },
        image('no_corrections', { name = 'icon', position = util.vector2(10, 32), size = util.vector2(26, 26) }),
        text { name = 'status', position = util.vector2(44, 34) },
        text { name = 'base', position = util.vector2(44, 62), textSize = 18, textColor = MUTED },
        satelliteBars(),
      } },
    -- Bottom left: the drawn tool and the rounds left.
    text { name = 'weapon', relativePosition = util.vector2(0, 1), anchor = util.vector2(0, 1),
      position = util.vector2(16, -44) },
    text { name = 'rounds', relativePosition = util.vector2(0, 1), anchor = util.vector2(0, 1),
      position = util.vector2(16, -16), textSize = 18, textColor = MUTED },
    -- Centre: why no mission runs, for good: content that failed its check
    -- before play (N07), or a save this version cannot continue (N06).
    text { name = 'blocked', relativePosition = util.vector2(0.5, 0.4), anchor = util.vector2(0.5, 0.5),
      textColor = STATE_COLOR.EXPOSED, visible = false },
    -- Top centre: the message line.
    text { name = 'message', relativePosition = util.vector2(0.5, 0), anchor = util.vector2(0.5, 0),
      position = util.vector2(0, 18) },
    -- Screen edge: the hunch's arc and chevrons, placed each frame.
    { type = ui.TYPE.Image, name = 'hunchArc', props = { size = util.vector2(HUD.HUNCH_ARC_PX, HUD.HUNCH_ARC_PX),
        anchor = util.vector2(0.5, 0.5), visible = false, resource = hunchTexture(0, 0) } },
    { type = ui.TYPE.Image, name = 'hunchChevron1', props = { size = util.vector2(HUD.HUNCH_CHEVRON_PX, HUD.HUNCH_CHEVRON_PX),
        anchor = util.vector2(0.5, 0.5), visible = false, resource = hunchTexture(1, 0) } },
    { type = ui.TYPE.Image, name = 'hunchChevron2', props = { size = util.vector2(HUD.HUNCH_CHEVRON_PX, HUD.HUNCH_CHEVRON_PX),
        anchor = util.vector2(0.5, 0.5), visible = false, resource = hunchTexture(1, 0) } },
    { type = ui.TYPE.Image, name = 'hunchChevron3', props = { size = util.vector2(HUD.HUNCH_CHEVRON_PX, HUD.HUNCH_CHEVRON_PX),
        anchor = util.vector2(0.5, 0.5), visible = false, resource = hunchTexture(1, 0) } },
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
local smelling = false      -- inside a fly's smell (scripts/datum/player.lua)
local dark = false          -- the refuge gives no protection now (domain/attack.lua)
local panel = { rtk = nil, pendingKey = nil, pendingArgs = nil }
local hunch = { shown = nil, radius = 1, cues = 0 }   -- the lit trap the mission shows (DatumHudHunch)
local shown = true   -- F11 hides and shows the slice's HUD
local blocked = nil   -- why no mission runs (DatumBlocked): { key, args }, or nil
local dirty = true

local storyQueue = {}  -- C3.4: story lines waiting for the one on screen
local function show(key, args)
  if not key then return end
  if args.cause then args.cause = L(HUD.causeKey(args.cause)) end
  message.key, message.args, message.left = key, args, HUD.MESSAGE_SECONDS
  dirty = true
end
-- A story line (the last body, then its drive) waits for the story line
-- on screen to be read, instead of replacing it. Any event line waits while
-- story lines do (C5.4a), so a batch keeps its order: the breach's failure
-- before the restore it causes; so does one after a story line shown this
-- very moment (C6.7: the old line's answer before the prompt to return).
local function isStory(key) return key ~= nil and key:sub(1, 6) == 'story.' end
-- C5.8b: the same line again (a round blocked by Kauê's shield after
-- another) does not wait behind itself: on screen it stays for its full
-- time, and waiting it is not queued twice.
local function sameLine(a, b)
  if a == nil or b == nil or a.key ~= b.key then return false end
  for k, v in pairs(a.args or {}) do if (b.args or {})[k] ~= v then return false end end
  for k, v in pairs(b.args or {}) do if (a.args or {})[k] ~= v then return false end end
  return true
end
local function showEvent(key, args)
  if not key then return end
  local line = { key = key, args = args }
  if #storyQueue > 0 and sameLine(storyQueue[#storyQueue], line) then return end
  if #storyQueue == 0 and isStory(key) and message.left > 0 and sameLine(message, line) then
    message.left = HUD.MESSAGE_SECONDS
    return
  end
  if #storyQueue > 0 or (isStory(message.key) and (isStory(key) and message.left > 0 or message.left >= HUD.MESSAGE_SECONDS)) then
    storyQueue[#storyQueue + 1] = { key = key, args = args }
    return
  end
  show(key, args)
end

-- A warning (C6.5) shows at once; the story line it interrupts is read after it.
local function showUrgent(key, args)
  if not key then return end
  if message.left > 0 and isStory(message.key) and message.key ~= key then
    table.insert(storyQueue, 1, { key = message.key, args = message.args })
  end
  show(key, args)
end

-- A line out of date (C5.11), on screen or waiting, is dropped.
local function drop(key)
  if not key then return end
  if message.key == key then message.left = 0 end
  for i = #storyQueue, 1, -1 do
    if storyQueue[i].key == key then table.remove(storyQueue, i) end
  end
end

local function enu() return V.enuOf(self, def) end

-- The tool in hand, if a weapon is drawn: 'facao', 'pistol' or nil.
local function drawnTool()
  if types.Actor.getStance(self) ~= types.Actor.STANCE.Weapon then return nil end
  local w = types.Actor.getEquipment(self, types.Actor.EQUIPMENT_SLOT.CarriedRight)
  return w and TOOLS[w.recordId] or nil
end

local function cameraYaw() return camera.getYaw() + camera.getExtraYaw() end

-- The hunch for the shown trap, from here and the camera: cell, chevrons,
-- bearing; nil when no trap is lit.
local function hunchView()
  local h = hunch.shown
  if not h then return nil end
  local X = enu()
  local s = math.sqrt((h.center[1] - X[1]) ^ 2 + (h.center[2] - X[2]) ^ 2) - hunch.radius
  local v = HUD.hunch(X, h.center, s, cameraYaw())
  v.id, v.s = h.id, s
  return v
end

-- A hunch fired: the hiss panned toward the trap.
local function hunchCue(fired)
  local X = enu()
  local file = HUD.hunchSound(HUD.hunchBearing(X, fired.center, cameraYaw()))
  ambient.playSoundFile(file, { volume = 0.8 })
  hunch.cues = hunch.cues + 1
  hunch.lastCue, hunch.firedS = file, fired.s
end

-- C6.3: Kauê's close-up is on: the HUD is away and its lines wait.
local function closeUp() return I.DatumCloseUp ~= nil and I.DatumCloseUp.active() end

-- A message in the Surveyor's gender form, for the lines that speak to them.
local function lineText(key, args)
  local a = { gender = I.DatumProtagonist and I.DatumProtagonist.gender() or 'other' }
  for k, v in pairs(args or {}) do a[k] = v end
  return L(key, a)
end

-- What the regions show now, as plain strings: for the probe and the draw.
local function view()
  local health = types.Actor.stats.dynamic.health(self)
  local state = HUD.protection(def, enu(), dark)
  local weaponKey, weaponArgs, roundsKey, roundsArgs = HUD.weapon(drawnTool(),
    types.Actor.inventory(self):countOf(ROUND))
  local v = {
    visible = shown and not closeUp(),
    state = state, stateText = L('hud.state.' .. state),
    health = health.current, healthBase = health.base,
    message = message.left > 0 and message.key and lineText(message.key, message.args) or '',
    messageKey = message.left > 0 and message.key or nil,
    pendingKey = panel.pendingKey, pending = panel.pendingKey and L(panel.pendingKey, panel.pendingArgs) or '',
    weapon = L(weaponKey, weaponArgs), weaponKey = weaponKey, rounds = L(roundsKey, roundsArgs),
    blocked = blocked and L(blocked.key, blocked.args or {}) or nil,
    smell = smelling and L('hud.state.SMELL') or '',
  }
  local hv = hunchView()
  if hv then
    v.hunchId, v.hunchCell, v.hunchChevrons, v.hunchBearing, v.hunchS = hv.id, hv.cell, hv.chevrons, hv.bearing, hv.s
  end
  v.hunchCues, v.hunchLastCue, v.hunchFiredS = hunch.cues, hunch.lastCue, hunch.firedS
  local rtk = panel.rtk
  if rtk then
    v.rtkStatus, v.rtkIcon = rtk.status, rtk.icon
    v.rtkText = L(rtk.key, rtk.args)
    v.rtkBase = rtk.base and L(rtk.base.key, rtk.base.args) or ''
    v.rtkSats = rtk.satellites and rtk.satellites.n or nil
  end
  if progress then
    local shown = HUD.shownSeconds(progress.t, progress.total)
    v.progressKind = progress.kind
    -- The breach's beacon says the time left, as minutes and seconds.
    local left = progress.left or 0
    v.progressText = L(progress.key, { t = shown, total = progress.total, point = progress.point,
      min = tostring(math.floor(left / 60)), sec = ('%02d'):format(left % 60) })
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
  if v.smell ~= last.smell then
    find(l, 'smell').props.text = v.smell
    find(l, 'smell').props.visible = v.smell ~= ''
    find(l, 'smellIcon').props.visible = v.smell ~= ''
    dirty = true
  end
  if v.blocked ~= last.blocked then
    find(l, 'blocked').props.text = v.blocked or ''
    find(l, 'blocked').props.visible = v.blocked ~= nil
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
  if v.pending ~= last.pending then
    find(l, 'pending').props.text = v.pending
    dirty = true
  end
  if v.weapon ~= last.weapon or v.rounds ~= last.rounds then
    find(l, 'weapon').props.text = v.weapon
    find(l, 'rounds').props.text = v.rounds
    dirty = true
  end
  local r = find(l, 'rtk')
  if v.rtkText ~= last.rtkText or v.rtkBase ~= last.rtkBase or v.rtkStatus ~= last.rtkStatus
    or v.rtkSats ~= last.rtkSats then
    r.props.visible = v.rtkStatus ~= nil
    if v.rtkStatus then
      find(r, 'title').props.text = L('hud.rtk.title')
      find(r, 'icon').props.resource = texture(v.rtkIcon)
      find(r, 'icon').props.color = RTK_COLOR[v.rtkStatus]
      find(r, 'status').props.text = v.rtkText
      find(r, 'status').props.textColor = RTK_COLOR[v.rtkStatus]
      find(r, 'base').props.text = v.rtkBase
      local sats = find(r, 'sats')
      sats.props.visible = v.rtkSats ~= nil
      for i = 1, SATS do
        local lit = i <= (v.rtkSats or 0)
        find(sats, 'sat' .. i).props.color = lit and STATE_COLOR.PROTECTED or MUTED
        find(sats, 'sat' .. i).props.alpha = lit and 1 or 0.25
      end
    end
    dirty = true
  end
  if v.hunchCell ~= last.hunchCell or v.hunchChevrons ~= last.hunchChevrons then
    local arc = find(l, 'hunchArc')
    arc.props.visible = v.hunchCell ~= nil
    local size = ui.screenSize()
    local at = v.hunchCell and HUD.hunchLayout(v.hunchCell, v.hunchChevrons, size.x, size.y)
    if at then
      arc.props.resource = hunchTexture(0, v.hunchCell)
      arc.props.position = util.vector2(at.arc[1], at.arc[2])
    end
    for i = 1, 3 do
      local c = find(l, 'hunchChevron' .. i)
      c.props.visible = at ~= nil and at.chevrons[i] ~= nil
      if c.props.visible then
        c.props.resource = hunchTexture(1, v.hunchCell)
        c.props.position = util.vector2(at.chevrons[i][1], at.chevrons[i][2])
      end
    end
    dirty = true
  end
  if v.visible ~= last.visible then
    l.props.visible = v.visible
    dirty = true
  end
  last = v
  last.shownHealth = shownHealth
  if dirty then root:update() dirty = false end
end

local function hideEngineHud() I.UI.setHudVisibility(false) end

-- F11 (Toggle HUD) hides and shows the slice's HUD. The engine toggles its
-- own HUD on the same key, so it is hidden again on the next frame.
input.registerTriggerHandler('ToggleHUD', async:callback(function() shown = not shown end))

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
    onSave = function() return Current.ref(def) end,
    onLoad = function(data)
      def = Current.fromSave(data)
      hideEngineHud()
    end,
    onFrame = function(dt)
      if I.UI.isHudVisible() then hideEngineHud() end
      if closeUp() then draw() return end
      if message.left > 0 then message.left = message.left - dt end
      if message.left <= 0 and #storyQueue > 0 then
        local m = table.remove(storyQueue, 1)
        show(m.key, m.args)
      end
      draw()
    end,
  },
  eventHandlers = {
    DatumMissionSet = function(e) def = Current.load(e.missionId, e.baseId) or def storyQueue = {} end,
    DatumMissionEvents = function(e)
      for _, ev in ipairs(e.events) do
        drop(HUD.supersededMessage(ev))
        if HUD.isUrgent(ev) then showUrgent(HUD.eventMessage(ev)) else showEvent(HUD.eventMessage(ev)) end
      end
    end,
    DatumCommandResult = function(r) show(HUD.commandMessage(def, r)) end,
    DatumHudProgress = function(e) progress = e.bar end,
    DatumHudPanel = function(e) panel = e end,
    DatumHudMessage = function(e) show(e.key, e.args or {}) end,
    -- The refuge's lamps are out (mission 9's attack), or back.
    DatumDark = function(e) dark = e.dark == true end,
    DatumSmelling = function(e) smelling = e.on == true end,
    DatumBlocked = function(e) blocked = { key = e.key, args = e.args } end,
    DatumHudHunch = function(e)
      hunch.shown, hunch.radius = e.shown, e.radius or hunch.radius
      for _, f in ipairs(e.fired or {}) do hunchCue(f) end
    end,
  },
}
