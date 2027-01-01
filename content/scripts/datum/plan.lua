-- The pack status page (Tab) and the map (M) (M3.3, specs/field-mission.md F04,
-- specs/controls-and-hud.md). They replace the engine's Stats and Map windows
-- and open in its Interface mode with only that window, so the game pauses
-- and Esc closes them; Tab and M close them too. domain/plan.lua decides what
-- they show from the mission state the mission script sends (DatumPlan) and
-- the player's own position.
--
-- The engine's own Interface mode (the inventory) shows every window it holds:
-- there the map shows and the pack status does not, so they never overlap.
local async = require('openmw.async')
local core = require('openmw.core')
local input = require('openmw.input')
local self = require('openmw.self')
local storage = require('openmw.storage')
local ui = require('openmw.ui')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local ENU = require('scripts.datum.enu')
local P = require('domain.plan')
local Campaign = require('domain.campaign')
local D = require('domain.debrief')
local V = require('scripts.datum.valley')
local Current = require('scripts.datum.current')
-- The current mission (C1.3b): DatumMissionSet moves it, the save keeps it.
local def = Current.default()

local L = core.l10n('DS')
local PAD = 20
local WHITE = util.color.rgb(1, 1, 1)
local MUTED = util.color.rgb(0.78, 0.80, 0.76)
local PAPER = util.color.rgb(0.08, 0.09, 0.08)
local TITLE = util.color.rgb(0.93, 0.85, 0.45)
local SHADOW = util.color.rgb(0, 0, 0)
local REFUGE = util.color.rgb(1.0, 0.82, 0.42)
local RANGE_ON = util.color.rgb(0.62, 0.90, 1.0)
local RANGE_OFF = util.color.rgb(0.62, 0.62, 0.62)
local COVERAGE_LABEL_W = 160
local SPOOFER = util.color.rgb(0.95, 0.45, 0.40)
-- Both windows fit between the HUD's top and bottom rows at 1280 x 720.
local MAP_BOX_W, MAP_BOX_H = 516, 380  -- the room for the relief (Relay Valley's 570 x 420, scaled down)
local MAP_W, MAP_H = MAP_BOX_W, MAP_BOX_H -- the relief drawn, fitted to the mission's map bounds
local SIDE_W = 240
local MAP_WIN_W, MAP_WIN_H = PAD * 3 + MAP_BOX_W + SIDE_W, MAP_BOX_H + 110
local PACK_W, PACK_H = 760, 490
-- The debrief (M5.1) is taller than the room between the HUD's rows: it
-- covers them, in two columns of figures and paragraphs.
local DEBRIEF_W, DEBRIEF_H = 1220, 680
local DEBRIEF_COL = (DEBRIEF_W - PAD * 3) / 2
local DEBRIEF_SIZE, DEBRIEF_LINE = 16, 23

local function tex(path) return ui.texture { path = path } end
local white = tex('textures/datum/hud_white.png')
-- Each mission's relief (tools/gen_valley.py, gen_home.py, gen_quarry.py, gen_flats.py, gen_watchpost.py,
-- gen_orchard.py, gen_station.py, gen_boundary.py, gen_breach.py, gen_divide.py, gen_sawmill.py), by frame.
local RELIEF = { ['relay-valley-enu'] = 'textures/datum/map_relay.png', ['home-field-enu'] = 'textures/datum/map_home.png',
  ['quarry-enu'] = 'textures/datum/map_quarry.png', ['flats-enu'] = 'textures/datum/map_flats.png',
  ['watchpost-enu'] = 'textures/datum/map_watchpost.png', ['orchard-enu'] = 'textures/datum/map_orchard.png',
  ['station-enu'] = 'textures/datum/map_station.png', ['boundary-enu'] = 'textures/datum/map_boundary.png',
  ['breach-enu'] = 'textures/datum/map_breach.png',
  ['divide-enu'] = 'textures/datum/map_divide.png', ['sawmill-enu'] = 'textures/datum/map_sawmill.png' }
local relief
local function useDefinition(d)
  def = d
  relief = tex(RELIEF[def.frameId] or RELIEF['relay-valley-enu'])
  local b = def.layout.mapBoundsEN
  local aspect = (b[2][1] - b[1][1]) / (b[2][2] - b[1][2])
  MAP_W, MAP_H = MAP_BOX_W, MAP_BOX_H
  if aspect < MAP_BOX_W / MAP_BOX_H then MAP_W = math.floor(MAP_BOX_H * aspect + 0.5)
  else MAP_H = math.floor(MAP_BOX_W / aspect + 0.5) end
end
useDefinition(def)
local ICON = {}
for _, n in ipairs({ 'map_pending', 'map_accepted', 'map_base', 'map_base_off', 'map_you', 'map_repeater', 'map_spoofer' }) do
  ICON[n] = tex('textures/datum/hud_' .. n .. '.png')
end

-- The mission state as the mission script last sent it (a new game until then).
local plan = { phase = 'APPROACH', base = { state = 'CARRIED' }, observations = {}, observationCount = 0,
               coverage = { status = 'NO_BASE' } }
local want = { map = false, pack = false }   -- what the engine asked to show
local element = nil
local showing = nil                          -- 'map', 'pack' or nil

local function enu() return V.enuOf(self, def) end

local function text(props)
  props.textColor = props.textColor or WHITE
  props.textSize = props.textSize or 20
  props.textShadow = true
  props.textShadowColor = SHADOW
  return { type = ui.TYPE.Text, props = props }
end

local function image(res, x, y, w, h, color, alpha)
  return { type = ui.TYPE.Image, props = { resource = res, position = util.vector2(x, y),
    size = util.vector2(w, h), color = color or WHITE, alpha = alpha or 1 } }
end

local function frame(w, h, titleKey, closeKey, content, alpha, titleArgs)
  local items = {
    image(white, 0, 0, w, h, PAPER, alpha or 0.92),
    text { text = L(titleKey, titleArgs), textSize = 24, position = util.vector2(PAD, PAD) },
    text { text = L(closeKey), textSize = 18, textColor = MUTED,
      relativePosition = util.vector2(1, 0), anchor = util.vector2(1, 0), position = util.vector2(-PAD, h - PAD - 22) },
  }
  for _, c in ipairs(content) do items[#items + 1] = c end
  return {
    layer = 'Windows',
    props = { relativePosition = util.vector2(0.5, 0.5), anchor = util.vector2(0.5, 0.5), size = util.vector2(w, h) },
    content = ui.content(items),
  }
end

-- The map window's title names the mission's own ground: until C5.9's fix
-- every map read “Relay Valley”.
local function mapTitleArgs()
  return { name = L(Campaign.nameKey(def.missionId) or 'mission.name') }
end

local function packView()
  return P.pack(plan, def, plan.coverage, enu())
end

local function packLayout()
  local pack = packView()
  local lines = { { L(pack.base.key, pack.base.args) } }
  if pack.baseline then lines[#lines + 1] = { L(pack.baseline.key, pack.baseline.args) } end
  lines[#lines + 1] = { L(pack.corrections.key, pack.corrections.args) }
  lines[#lines + 1] = { '' }
  lines[#lines + 1] = { L('plan.ledger.title'), TITLE }
  for _, r in ipairs(pack.rows) do
    lines[#lines + 1] = { L('plan.ledger.row', { point = r.id, class = L('plan.class.' .. r.class), h = r.H, v = r.V,
                                                 d = r.d }) }
  end
  if #pack.pending > 0 then
    lines[#lines + 1] = { L('plan.ledger.pending', { ids = table.concat(pack.pending, ' ') }), MUTED }
  end
  lines[#lines + 1] = { L(pack.worst.key, pack.worst.args) }
  local content = {}
  for i, l in ipairs(lines) do
    content[#content + 1] = text { text = l[1], textColor = l[2], position = util.vector2(PAD, PAD + 30 + i * 32) }
  end
  return frame(PACK_W, PACK_H, 'plan.pack.title', 'plan.close.pack', content)
end

-- The debrief of the delivered report, as data (domain/debrief.lua).
local function debriefView()
  -- The closing message takes the form of the protagonist who delivered it,
  -- and the report the mission's own words (C1.4).
  local m = Current.entry(def.missionId)
  return plan.report and D.view(plan.report, def, nil, m and m.texts, plan.echoKey) or nil
end

-- One debrief line in the language of the moment: its sub-arguments are
-- string keys, translated first.
local function lineText(l)
  local args = {}
  for k, v in pairs(l.args or {}) do args[k] = v end
  for k, key in pairs(l.sub or {}) do args[k] = L(key) end
  return L(l.key, args)
end

-- Rows a paragraph takes in a column: a rough average glyph width, rounded
-- up, so a paragraph never runs into the next.
local function rows(str, width)
  local perRow = math.floor(width / (DEBRIEF_SIZE * 0.42))
  return math.max(1, math.ceil(#str / perRow))
end

local debriefBottom = nil   -- the lowest edge of its text, for probes
local function debriefLayout()
  local view = debriefView()
  local content = {}
  debriefBottom = 0
  local function column(lines, x, width)
    local y = PAD + 50
    for _, l in ipairs(lines) do
      local str = lineText(l)
      local heading = l.tone == 'heading'
      if heading and y > PAD + 50 then y = y + 8 end
      local n = rows(str, width)
      content[#content + 1] = text { text = str, textSize = heading and 18 or DEBRIEF_SIZE,
        textColor = heading and TITLE or WHITE, multiline = true, wordWrap = true, autoSize = false,
        size = util.vector2(width, n * DEBRIEF_LINE), position = util.vector2(x, y) }
      y = y + n * DEBRIEF_LINE + (heading and 2 or (n > 1 and 8 or 0))
      debriefBottom = math.max(debriefBottom, y)
    end
  end
  column(view.left, PAD, DEBRIEF_COL)
  column(view.right, PAD * 2 + DEBRIEF_COL, DEBRIEF_COL)
  return frame(DEBRIEF_W, DEBRIEF_H, view.title.key, 'report.close', content, 0.97)
end

local function mapLayout()
  local map = P.map(plan, def, enu())
  local b = map.bounds
  local ox, oy = PAD + (MAP_BOX_W - MAP_W) / 2, PAD + 50 + (MAP_BOX_H - MAP_H) / 2
  local function at(e, n)
    local x, y = P.project(b, MAP_W, MAP_H, e, n)
    return ox + x, oy + y
  end
  local content = { image(relief, ox, oy, MAP_W, MAP_H) }
  local function dots(list, size, color)
    for _, d in ipairs(list) do
      local x, y = at(d[1], d[2])
      content[#content + 1] = image(white, x - size / 2, y - size / 2, size, size, color)
    end
  end
  -- A symbol with its label to the right, or placed by labelAt(x, y) as a
  -- position and an anchor.
  local function symbol(name, e, n, size, label, color, labelAt)
    local x, y = at(e, n)
    content[#content + 1] = image(ICON[name], x - size / 2, y - size / 2, size, size, color)
    if label then
      local pos, anchor = util.vector2(x + size / 2 + 3, y - 11), util.vector2(0, 0)
      if labelAt then pos, anchor = labelAt(x, y) end
      content[#content + 1] = text { text = label, textSize = 18, position = pos, anchor = anchor }
    end
  end
  local cov = map.coverage
  local ring = P.circle(b, cov.centerM, cov.radiusM, 5)
  dots(ring, 3, cov.active and RANGE_ON or RANGE_OFF)
  if #ring > 0 then
    -- Label the boundary where it crosses nearest the map's top edge, on the
    -- left of that point when the map ends too soon on its right.
    local top = ring[1]
    for _, d in ipairs(ring) do if d[2] > top[2] then top = d end end
    local x, y = at(top[1], top[2])
    local left = x + COVERAGE_LABEL_W > ox + MAP_W
    content[#content + 1] = text { text = L('plan.map.coverage'), textSize = 18,
      textColor = cov.active and RANGE_ON or RANGE_OFF, position = util.vector2(x + (left and -6 or 6), y + 4),
      anchor = util.vector2(left and 1 or 0, 0) }
  end
  dots(P.circle(b, map.refuge.centerM, map.refuge.radiusM, 2.5), 3, REFUGE)
  local rx, ry = at(map.refuge.centerM[1], map.refuge.centerM[2] - map.refuge.radiusM)
  content[#content + 1] = text { text = L('plan.map.refuge'), textSize = 18, textColor = REFUGE,
    position = util.vector2(rx - 24, ry + 4) }
  -- B01 sits in the refuge: its label goes left of the refuge's edge.
  local refugePx = map.refuge.radiusM / (b[2][1] - b[1][1]) * MAP_W
  symbol(map.base.status == 'ACTIVE' and 'map_base' or 'map_base_off', map.base.markM[1], map.base.markM[2], 22,
    map.base.id, nil, function(x, y) return util.vector2(x - refugePx - 6, y - 11), util.vector2(1, 0) end)
  for _, m in ipairs(map.marks) do
    symbol(m.status == 'ACCEPTED' and 'map_accepted' or 'map_pending', m.markM[1], m.markM[2], 16, m.id)
  end
  -- The repeater stands near the map's east edge: its label goes left.
  if map.repeaterM then
    symbol('map_repeater', map.repeaterM[1], map.repeaterM[2], 22, L('plan.map.repeater'), nil,
      function(x, y) return util.vector2(x - 14, y - 11), util.vector2(1, 0) end)
  end
  -- Where the counterfeit came from (C5.11b), muted once switched off.
  if map.spoofer then
    symbol('map_spoofer', map.spoofer.positionM[1], map.spoofer.positionM[2], 22,
      L(map.spoofer.found and 'plan.map.spooferOff' or 'plan.map.spoofer'), map.spoofer.found and RANGE_OFF or SPOOFER,
      function(x, y) return util.vector2(x - 14, y - 11), util.vector2(1, 0) end)
  end
  -- The player where the pack says they are: off their true position while a
  -- counterfeit holds the fix (C5.11b).
  local X = map.you.markM
  local px, py = at(X[1], X[2])
  if px >= ox and px <= ox + MAP_W and py >= oy and py <= oy + MAP_H then
    -- Below the player's symbol, clear of the label of a mark they stand on.
    symbol('map_you', X[1], X[2], 20, L(map.you.key), map.you.jammed and RANGE_OFF or TITLE,
      function(x, y) return util.vector2(x, y + 12), util.vector2(0.5, 0) end)
  end
  -- The objectives beside the map.
  local sx = PAD + MAP_BOX_W + PAD
  content[#content + 1] = text { text = L('plan.objectives'), textColor = TITLE, position = util.vector2(sx, oy) }
  for i, o in ipairs(map.objectives) do
    content[#content + 1] = text { text = L('plan.objective.' .. o.status) .. ' ' .. L(o.key, o.args),
      textColor = o.status == 'PENDING' and MUTED or WHITE, multiline = true, wordWrap = true, autoSize = false,
      size = util.vector2(SIDE_W, 60), position = util.vector2(sx, oy + 6 + i * 64 - 30) }
  end
  return frame(MAP_WIN_W, MAP_WIN_H, 'plan.map.title', 'plan.close.map', content, nil, mapTitleArgs())
end

-- Show what the engine asked for: the map wins when both are asked.
local function refresh()
  local which = want.map and 'map' or (want.pack and 'pack' or nil)
  if element then element:destroy() element = nil end
  showing = which
  if which == 'map' then element = ui.create(mapLayout())
  elseif which == 'pack' then
    -- After delivery the pack page is the debrief.
    if plan.report then showing = 'debrief' element = ui.create(debriefLayout())
    else element = ui.create(packLayout()) end
  end
end

I.UI.registerWindow('Map', function() want.map = true refresh() end, function() want.map = false refresh() end)
I.UI.registerWindow('Stats', function() want.pack = true refresh() end, function() want.pack = false refresh() end)
-- The engine's own inventory and spell windows carry English labels from the
-- template's settings and would open over the map on a right click (L03). The
-- pack page above lists what the surveyor carries, so they never show.
local function never() end
I.UI.registerWindow('Inventory', never, never)
I.UI.registerWindow('Magic', never, never)

-- Tab and M: open the window alone, switch from the other one, or close it.
-- Out of a menu the engine's bindings fire the triggers below. In a menu the
-- engine sends no key presses to scripts, so while a window is open onFrame
-- watches the bound keys itself (pollKeys).
local function toggle(window, which)
  local mode = I.UI.getMode()
  if mode == nil then
    I.UI.addMode('Interface', { windows = { window } })
  elseif mode == 'Interface' then
    if showing == which or (showing == 'debrief' and which == 'pack') then
      I.UI.removeMode('Interface')
    else
      I.UI.setMode('Interface', { windows = { window } })
    end
  end
end

-- Two triggers of the slice, bound by default to M and Tab through the
-- engine's binding storage, so they can be remapped like the engine's own.
local BINDINGS = {
  DatumMap = { name = 'controls.map', key = input.KEY.M, window = 'Map', which = 'map' },
  DatumPack = { name = 'controls.pack', key = input.KEY.Tab, window = 'Stats', which = 'pack' },
}
local bindingSection = storage.playerSection('OMWInputBindings')
local held = {}   -- whether each bound key was down at the last frame
for id, b in pairs(BINDINGS) do
  input.registerTrigger { key = id, l10n = 'DS', name = b.name, description = b.name }
  input.registerTriggerHandler(id, async:callback(function()
    if I.DatumCloseUp and I.DatumCloseUp.active() then return end
    -- The key that opened a window is still down: it must be released before
    -- it closes the window again.
    held[id] = true
    toggle(b.window, b.which)
  end))
end

-- The keyboard key bound to a trigger now (nil when it is bound elsewhere).
local function boundKey(id)
  local binding = bindingSection:get(id)
  if binding and binding.device == 'keyboard' then return binding.button end
  return nil
end

-- While one of the windows is open: a fresh press of Tab or M closes it or
-- switches to the other one.
local function pollKeys()
  for id, b in pairs(BINDINGS) do
    local key = boundKey(id)
    local down = key ~= nil and input.isKeyPressed(key)
    if down and not held[id] and showing ~= nil and I.UI.getMode() == 'Interface' then
      toggle(b.window, b.which)
    end
    held[id] = down
  end
end

local debriefOpened = false
-- The debrief is due but another window is open (a theory panel): it opens
-- once that closes.
local debriefDue = false
-- The debrief has been on screen since the last time no window was open:
-- once all are closed, the campaign hears it was read (C2.3b), and after a
-- later mission takes the Surveyor home.
local debriefRead = false
local bound = false
local function bindDefaults()
  for id, b in pairs(BINDINGS) do
    if bindingSection:get(id) == nil then
      bindingSection:set(id, { device = 'keyboard', button = b.key, type = 'trigger', key = id })
    end
  end
end

return {
  interfaceName = 'DatumPlan',
  interface = {
    -- What the windows show, for probes.
    view = function()
      local pack = packView()
      local map = P.map(plan, def, enu())
      local objectives, marks = {}, {}
      for _, o in ipairs(map.objectives) do objectives[#objectives + 1] = o.status end
      for _, m in ipairs(map.marks) do marks[#marks + 1] = m.id .. '=' .. m.status end
      local debrief = debriefView()
      local lines = nil
      if debrief then
        lines = {}
        for _, col in ipairs({ debrief.left, debrief.right }) do
          for _, l in ipairs(col) do lines[#lines + 1] = { key = l.key, args = l.args, sub = l.sub, text = lineText(l) } end
        end
      end
      return { showing = showing, debriefRoom = showing == 'debrief' and DEBRIEF_H - debriefBottom or nil, pack = pack, objectives = objectives, marks = marks,
               coverageActive = map.coverage.active, you = map.you, youText = L(map.you.key), spoofer = map.spoofer, debrief = lines, mapTitle = L('plan.map.title', mapTitleArgs()),
               debriefTitle = debrief and L(debrief.title.key) or nil, debriefTitleKey = debrief and debrief.title.key or nil }
    end,
  },
  engineHandlers = {
    onSave = function() return Current.ref(def) end,
    onLoad = function(data) useDefinition(Current.fromSave(data)) end,
    onFrame = function()
      if not bound then
        bound = true
        bindDefaults()
      end
      pollKeys()
      if debriefDue and I.UI.getMode() == nil then
        debriefDue = false
        I.UI.addMode('Interface', { windows = { 'Stats' } })
      elseif showing == 'debrief' then
        debriefRead = true
      elseif debriefRead and I.UI.getMode() == nil then
        debriefRead = false
        core.sendGlobalEvent('DatumDebriefClosed', { missionId = def and def.missionId })
      end
    end,
  },
  eventHandlers = {
    DatumMissionSet = function(e)
      local nextDef = Current.load(e.missionId, e.baseId)
      if nextDef and nextDef ~= def then
        useDefinition(nextDef)
        debriefOpened, debriefDue, debriefRead = false, false, false
      end
    end,
    DatumPlan = function(e)
      plan = e
      if element then refresh() end
      -- The debrief opens by itself once a script lifetime: on delivery, and
      -- on loading a save made after it.
      if plan.report and not debriefOpened then
        debriefOpened = true
        debriefDue = true
      end
    end,
  },
}
