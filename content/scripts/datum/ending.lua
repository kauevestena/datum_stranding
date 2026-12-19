-- The game's end (C5.8c, specs/divide.md#the-end): once Kauê's account is
-- over and he has died (the mission's FINALE), the last frame shows the
-- Surveyor kneeling in the grass of the divide with his body
-- (textures/datum/divide_end.png, tools/gen_video.py) and its line
-- (story.divide.end); then the credits roll over black (Space skips them),
-- the lines of scripts/datum/credits_roll.lua, which tools/gen_menu.py writes
-- in each language's menu directory beside the title art; then the title
-- screen: the engine's main menu (Return, New game, Save, Load, Options,
-- Exit) over the end's title art (textures/datum/title_end.dds, from the same
-- tool), its title drawn in the top band, clear of the menu the engine
-- centres in the game. Return there does not go back to the game: the menu opens again.
-- scripts/datum/mission.lua asks for the end (DatumFinale) once per load of
-- a finished mission, or, once the campaign is over (C5.9), for the title
-- screen alone (DatumTitle): a load of the save made at the end. The frame and the roll open in the engine's Interface
-- mode with none of its own windows, so the game pauses; they are timed on
-- the real clock.
local core = require('openmw.core')
local input = require('openmw.input')
local ui = require('openmw.ui')
local util = require('openmw.util')
local I = require('openmw.interfaces')

local L = core.l10n('DS')
local FRAME_W, FRAME_H = 960, 540
local SUB_H = 110
local WHITE = util.color.rgb(1, 1, 1)
local INK = util.color.rgb(232 / 255, 228 / 255, 214 / 255)
local AMBER = util.color.rgb(240 / 255, 178 / 255, 74 / 255)
local MUTED = util.color.rgb(0.78, 0.80, 0.76)
local BLACK = util.color.rgb(0, 0, 0)
-- The last frame shows for this long (real seconds), the roll scrolls at
-- ROLL_SPEED pixels a second, as the menu's own roll does.
local FRAME_SECONDS = 9.0
local ROLL_SPEED, LINE_H, HEADING_GAP = 60, 40, 14

local white = ui.texture { path = 'textures/datum/hud_white.png' }
local still = ui.texture { path = 'textures/datum/divide_end.png' }
local titleArt = ui.texture { path = 'textures/datum/title_end.dds' }
local okRoll, ROLL = pcall(require, 'scripts.datum.credits_roll')
if not okRoll or type(ROLL) ~= 'table' then ROLL = {} end

local ending = nil      -- { stage = 'frame' | 'credits' | 'title', since } once the end is wanted
local element = nil
local spaceHeld = false

local function gender()
  return I.DatumProtagonist and I.DatumProtagonist.gender() or 'other'
end
local function endLine() return L('story.divide.end', { gender = gender() }) end

local function screen()
  local ok, size = pcall(ui.screenSize)
  if ok and size then return size end
  return util.vector2(1280, 720)
end

local function text(props)
  props.textColor = props.textColor or WHITE
  props.textShadow = true
  props.textShadowColor = BLACK
  return { type = ui.TYPE.Text, props = props }
end

local function rollHeight()
  local h = 0
  for _, line in ipairs(ROLL) do h = h + LINE_H + (line.heading and HEADING_GAP or 0) end
  return h
end

local function layout(now)
  local black = { type = ui.TYPE.Image, props = { resource = white, relativeSize = util.vector2(1, 1), color = BLACK } }
  if ending.stage == 'frame' then
    return { layer = 'Windows', props = { relativeSize = util.vector2(1, 1) }, content = ui.content {
      black,
      { type = ui.TYPE.Image, props = { resource = still, size = util.vector2(FRAME_W, FRAME_H),
        relativePosition = util.vector2(0.5, 0.45), anchor = util.vector2(0.5, 0.5) } },
      text { text = endLine(), textSize = 24, multiline = true, wordWrap = true, autoSize = false,
             textAlignH = ui.ALIGNMENT.Center, size = util.vector2(FRAME_W, SUB_H),
             relativePosition = util.vector2(0.5, 0.45), anchor = util.vector2(0.5, 0),
             position = util.vector2(0, FRAME_H / 2 + 16) },
    } }
  elseif ending.stage == 'credits' then
    local H = screen().y
    local y = H - (now - ending.since) * ROLL_SPEED
    local content = { black }
    for _, line in ipairs(ROLL) do
      if line.text ~= '' and y > -LINE_H and y < H then
        content[#content + 1] = text { text = line.text, textSize = line.heading and 34 or 28,
          textColor = line.heading and AMBER or INK, relativePosition = util.vector2(0.5, 0),
          anchor = util.vector2(0.5, 0), position = util.vector2(0, y) }
      end
      y = y + LINE_H + (line.heading and HEADING_GAP or 0)
    end
    content[#content + 1] = text { text = L('story.divide.credits.skip'), textSize = 18, textColor = MUTED,
      relativePosition = util.vector2(0.97, 0.96), anchor = util.vector2(1, 1) }
    return { layer = 'Windows', props = { relativeSize = util.vector2(1, 1) }, content = ui.content(content) }
  end
  -- The title: its art at 4:3, the shape the engine shows it in, on black
  -- behind the engine's main menu.
  local size = screen()
  local h = math.min(size.y, size.x * 3 / 4)
  return { layer = 'MainMenuBackground', props = { relativeSize = util.vector2(1, 1) }, content = ui.content {
    black,
    { type = ui.TYPE.Image, props = { resource = titleArt, size = util.vector2(h * 4 / 3, h),
      relativePosition = util.vector2(0.5, 0.5), anchor = util.vector2(0.5, 0.5) } },
  } }
end

local function redraw(now)
  if element then element.layout = layout(now) element:update() else element = ui.create(layout(now)) end
end

local function stage(name, now)
  ending.stage, ending.since = name, now
  print(('DATUM_ENDING stage=%s'):format(name))
  if name == 'title' then
    if element then element:destroy() element = nil end
    if I.UI.getMode() == 'Interface' then I.UI.removeMode('Interface') end
  end
  redraw(now)
end

-- The roll's end: its last line has scrolled past the top.
local function rollDone(now)
  return (now - ending.since) * ROLL_SPEED >= screen().y + rollHeight()
end

-- Space on the roll: the title screen now.
local function skip()
  if not (ending and ending.stage == 'credits') then return false end
  stage('title', core.getRealTime())
  return true
end

local function onFrame()
  if not ending then return end
  local now = core.getRealTime()
  if ending.stage == 'title' then
    -- Return closes the menu: the game is over, so it opens again.
    if I.UI.getMode() ~= 'MainMenu' then I.UI.setMode('MainMenu') end
    return
  end
  if I.UI.getMode() ~= 'Interface' then
    if I.UI.getMode() == nil then I.UI.addMode('Interface', { windows = {} }) end
    if I.UI.getMode() ~= 'Interface' then return end
  end
  if not ending.since then
    stage('frame', now)
  elseif ending.stage == 'frame' and now - ending.since >= FRAME_SECONDS then
    stage('credits', now)
  elseif ending.stage == 'credits' then
    if rollDone(now) then stage('title', now) else redraw(now) end
  end
  local down = input.isKeyPressed(input.KEY.Space)
  if down and not spaceHeld then skip() end
  spaceHeld = down
end

return {
  interfaceName = 'DatumEnding',
  interface = {
    -- For probes: { stage, line (the last frame's, in the language of the
    -- moment), lines (the roll's), mode (the engine's UI mode) }, or
    -- { stage = nil } before the end.
    view = function()
      if not ending then return { stage = nil } end
      return { stage = ending.stage, line = endLine(), lines = #ROLL, open = element ~= nil, mode = I.UI.getMode() }
    end,
    -- Skips the roll as Space does; false outside it.
    skip = skip,
  },
  engineHandlers = {
    onFrame = onFrame,
    onLoad = function() ending = nil if element then element:destroy() element = nil end end,
  },
  eventHandlers = {
    DatumTitle = function()
      if ending and ending.stage == 'title' then return end
      ending = ending or {}
      print('DATUM_ENDING title after load')
      stage('title', core.getRealTime())
    end,
    DatumFinale = function()
      if ending then return end
      ending = { stage = 'frame' }
      spaceHeld = input.isKeyPressed(input.KEY.Space)
      print(('DATUM_ENDING started roll=%d'):format(#ROLL))
    end,
  },
}
