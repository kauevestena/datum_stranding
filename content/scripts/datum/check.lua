-- The solution check (C5.11, specs/divide.md#the-solution-check): while a
-- counterfeit holds the fix, standing still opens this window over the
-- paused game (DatumCheck, sent by scripts/datum/mission.lua while the
-- domain says the check is open; domain/spoof.lua). It shows the fix
-- against the ground, walking away; the signals, all equally strong; and the
-- correlation's two peaks with a line sweeping across them. Space while the
-- line is in the band around the true peak locks the anti-spoofing filter;
-- outside it is a miss, and the line sweeps again after the retry time. At
-- the watchpost, a tutorial, each part has a numbered step. Esc closes the
-- check with the spoof still on; standing still opens it again. The window
-- waits for the SPOOFING panel, and opens in the engine's Interface mode with
-- none of its own windows, so the game pauses; the line runs on the real
-- clock.
local core = require('openmw.core')
local input = require('openmw.input')
local ui = require('openmw.ui')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local Sp = require('domain.spoof')
local Current = require('scripts.datum.current')

local L = core.l10n('DS')
local W, PAD = 900, 28
local INNER = W - PAD * 2
local WHITE = util.color.rgb(1, 1, 1)
local MUTED = util.color.rgb(0.78, 0.80, 0.76)
local AMBER = util.color.rgb(0.94, 0.70, 0.29)
local GREEN = util.color.rgb(0.55, 0.85, 0.55)
local BLACK = util.color.rgb(0, 0, 0)
local PAPER = util.color.rgb(0.07, 0.08, 0.08)
local COLUMNS = 140           -- the correlation's columns
local CORR_H, BARS_H = 110, 44
local SIGNAL, SKY = 0.92, 0.62  -- the counterfeit's strength, and the most an open sky gives
local LOCKED_SECONDS = 1.0    -- how long the lock shows before the window closes

local white = ui.texture { path = 'textures/datum/hud_white.png' }
local check = nil      -- { v (Sp.check), def, openedAt, sweepFrom, missed, waiting, lockedAt } while wanted
local element = nil
local spaceHeld = false

local function text(props)
  props.textColor = props.textColor or WHITE
  props.textShadow = true
  props.textShadowColor = BLACK
  return { type = ui.TYPE.Text, props = props }
end
local function box(x, y, w, h, color, alpha)
  return { type = ui.TYPE.Image, props = { resource = white, position = util.vector2(x, y), size = util.vector2(w, h),
    color = color, alpha = alpha or 1 } }
end

-- How far the reported position is from the Surveyor now: it goes on
-- walking away while they look at it.
local function offset(now)
  local v = check.v
  return math.min(v.maxOffsetM, v.offsetM + v.driftMps * (now - check.openedAt))
end
-- Where the line is, or nil while the check waits after a miss.
local function sweep(now)
  if check.lockedAt then return check.lockedAtSweep end
  if now < check.sweepFrom then return nil end
  return Sp.sweepAt(check.def, now - check.sweepFrom)
end

local function layout(now)
  local v = check.v
  local c = {}
  local y = PAD
  local function add(w) c[#c + 1] = w end
  add(text { text = L('check.title'), textSize = 26, position = util.vector2(PAD, y) })
  y = y + 44
  -- Each part: its line, the tutorial's step under it, then its drawing.
  local function part(key, args)
    add(text { text = L('check.' .. key, args or {}), textSize = 20, textColor = AMBER, position = util.vector2(PAD, y) })
    y = y + 28
    if v.tutorial then
      add(text { text = L('check.step.' .. key), textSize = 17, multiline = true, wordWrap = true, autoSize = false,
        position = util.vector2(PAD, y), size = util.vector2(INNER, 42) })
      y = y + 44
    end
  end
  -- The fix against the ground: the Surveyor's mark and the reported
  -- position, as far along as it has walked.
  local d = offset(now)
  part('fix', { d = d })
  add(box(PAD, y + 8, INNER, 2, MUTED, 0.5))
  add(box(PAD, y, 4, 18, WHITE))
  add(box(PAD + 4 + (INNER - 18) * d / v.maxOffsetM, y + 2, 14, 14, AMBER))
  y = y + 32
  -- The signals: one bar per satellite, and what an open sky gives at most.
  part('signals')
  local step = (INNER - 230) / v.satellites
  for i = 1, v.satellites do
    add(box(PAD + (i - 1) * step, y + BARS_H * (1 - SIGNAL), step - 12, BARS_H * SIGNAL, MUTED))
  end
  local skyY = y + BARS_H * (1 - SKY)
  add(box(PAD, skyY, INNER - 230, 2, AMBER))
  add(text { text = L('check.sky'), textSize = 15, textColor = AMBER, position = util.vector2(PAD + INNER - 224, skyY - 9) })
  y = y + BARS_H + 14
  -- The correlation: the band, the two peaks and the line.
  part('correlation')
  add(box(PAD, y, INNER, CORR_H, BLACK, 0.6))
  local bandX, bandW = PAD + INNER * (v.truePeak - v.band / 2), INNER * v.band
  add(box(bandX, y, bandW, CORR_H, GREEN, 0.22))
  add(box(bandX, y, 2, CORR_H, GREEN))
  add(box(bandX + bandW - 2, y, 2, CORR_H, GREEN))
  local cw = INNER / COLUMNS
  for i = 1, COLUMNS do
    local h = math.max(2, (CORR_H - 8) * Sp.correlation(check.def, (i - 0.5) / COLUMNS))
    add(box(PAD + (i - 1) * cw, y + CORR_H - h, cw, h, MUTED))
  end
  local at = sweep(now)
  if at then add(box(PAD + INNER * at - 2, y, 4, CORR_H, check.lockedAt and GREEN or AMBER)) end
  y = y + CORR_H + 14
  local line, color = 'check.hint', WHITE
  if check.lockedAt then line, color = 'check.locked', GREEN
  elseif check.missed and not at then line, color = 'check.missed', AMBER end
  check.line = line
  add(text { text = L(line), textSize = 20, textColor = color, position = util.vector2(PAD, y) })
  add(text { text = L('check.close'), textSize = 17, textColor = MUTED, relativePosition = util.vector2(1, 0),
    anchor = util.vector2(1, 0), position = util.vector2(-PAD, y + 2) })
  local h = y + 28 + PAD
  table.insert(c, 1, { type = ui.TYPE.Image, props = { resource = white, size = util.vector2(W, h), color = PAPER, alpha = 0.95 } })
  return { layer = 'Windows',
    props = { relativePosition = util.vector2(0.5, 0.5), anchor = util.vector2(0.5, 0.5), size = util.vector2(W, h) },
    content = ui.content(c) }
end

local function redraw(now)
  if element then element.layout = layout(now) element:update() else element = ui.create(layout(now)) end
end

local function close(why)
  check = nil
  if element then
    element:destroy()
    element = nil
    print('DATUM_CHECK closed why=' .. why)
    if I.UI.getMode() == 'Interface' then I.UI.removeMode('Interface') end
  end
end

-- Space: the filter, with where the line is. Nothing while a press is being
-- answered, after a miss until the line sweeps again, or once locked.
local function press()
  if not (check and element) or check.waiting or check.lockedAt then return false end
  local now = core.getRealTime()
  local at = sweep(now)
  if not at then return false end
  check.waiting, check.pressedAt, check.lockedAtSweep = true, now, at
  print(('DATUM_CHECK press at=%.3f band=%.3f..%.3f'):format(at, check.v.truePeak - check.v.band / 2,
    check.v.truePeak + check.v.band / 2))
  core.sendGlobalEvent('DatumCommand', { action = 'FILTER_PRESS', at = at, t = now - check.openedAt })
  return true
end

local function onFrame()
  local down = input.isKeyPressed(input.KEY.Space)
  local pressed = down and not spaceHeld
  spaceHeld = down
  if not check then return end
  local now = core.getRealTime()
  if not element then
    -- Once nothing else is open or due (the SPOOFING panel comes first).
    if I.UI.getMode() ~= nil then return end
    local J = I.DatumJournal and I.DatumJournal.view()
    if J and (J.open or J.queued > 0) then return end
    I.UI.addMode('Interface', { windows = {} })
    if I.UI.getMode() ~= 'Interface' then return end
    check.openedAt, check.sweepFrom = now, now
    print(('DATUM_CHECK open kind=%s tutorial=%s'):format(check.v.kind, tostring(check.v.tutorial)))
    redraw(now)
    return
  end
  if check.lockedAt and now - check.lockedAt >= LOCKED_SECONDS then return close('locked') end
  if I.UI.getMode() ~= 'Interface' then
    -- Esc: the spoof goes on, unless the filter has just locked.
    local locked = check.lockedAt ~= nil
    close('esc')
    if not locked then core.sendGlobalEvent('DatumCommand', { action = 'CHECK_CLOSED' }) end
    return
  end
  if pressed then press() end
  redraw(now)
end

return {
  interfaceName = 'DatumCheck',
  interface = {
    -- For probes: { open, kind, tutorial, at (the line, or nil), inBand,
    -- offsetM, line (the bottom line's key), missed, locked, seconds (since it
    -- opened), pressedAt (the last press, real time) }.
    view = function()
      if not (check and element) then return { open = false } end
      local now = core.getRealTime()
      local at = sweep(now)
      return { open = true, kind = check.v.kind, tutorial = check.v.tutorial, at = at,
               inBand = at ~= nil and math.abs(at - check.v.truePeak) <= check.v.band / 2,
               offsetM = offset(now), line = check.line, missed = check.missed == true, locked = check.lockedAt ~= nil,
               seconds = now - check.openedAt, pressedAt = check.pressedAt }
    end,
    -- Presses as Space does, where the line is now.
    press = press,
  },
  engineHandlers = {
    onFrame = onFrame,
    -- A load closes the window; the mission asks for it again.
    onLoad = function() check = nil if element then element:destroy() element = nil end end,
  },
  eventHandlers = {
    DatumCheck = function(e)
      if e.check then
        check = check or { v = e.check, def = Current.load(e.missionId) }
      elseif check and not check.lockedAt then
        close('over')
      end
    end,
    DatumMissionEvents = function(e)
      if not (check and element) then return end
      for _, ev in ipairs(e.events) do
        if ev.type == 'FILTER_LOCKED' then
          check.lockedAt, check.waiting = core.getRealTime(), false
        elseif ev.type == 'FILTER_MISSED' then
          check.missed = true
          check.sweepFrom = (check.pressedAt or core.getRealTime()) + check.v.retrySeconds
        end
      end
    end,
    DatumCommandResult = function(r)
      if check and r.action == 'FILTER_PRESS' then check.waiting = false end
    end,
  },
}
