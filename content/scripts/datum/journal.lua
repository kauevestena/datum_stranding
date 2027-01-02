-- The pack journal (M3.2): replaces the engine's Journal window, so J and Esc
-- open and close it and the game pauses while it is open. It lists the
-- briefing and each found clue (domain/journal.lua); the selected entry's text
-- shows beside the list. The mission script sends the found clue IDs
-- (DatumJournal) and opens the journal at a clue read with E
-- (DatumJournalOpen). The briefing opens by itself at the start of a new game,
-- once the protagonist is chosen (M5.2): its pt-BR greeting follows the
-- choice (DatumProtagonist).
--
-- C1.4: the briefing is the current mission's, and the journal holds its
-- sample report and the theory panels shown so far under Theory. A panel
-- falls due in the mission script (domain/teaching.lua), which sends
-- DatumTheory { due, shown }; each due panel opens in this window on its own
-- (title and its labelled parts) once nothing else is open, pausing play
-- until Space or Esc, and is then selected for J to read again.
--
-- C6.6: a truth mission's records that belong together (domain/puzzle.lua)
-- are offered under each of them, and afterwards under their lore entry:
-- Space opens them as three cards over three questions, in this window. The
-- right order is told to the mission and the campaign (DatumPuzzleSolved).
--
-- C7.14: the list folds (Q54, specs/controls-and-hud.md#the-journals-list).
-- Its groups' headings open and fold on a click, one open at a time; a group
-- too long for the window scrolls with the wheel, or by clicks on its bar.
-- Which rows show is the domain's (J.rows); the letters keep their size.
local async = require('openmw.async')
local core = require('openmw.core')
local input = require('openmw.input')
local ui = require('openmw.ui')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local J = require('domain.journal')
local Pz = require('domain.puzzle')
local Current = require('scripts.datum.current')
-- The current mission (C1.3b): DatumMissionSet moves it, the save keeps it.
local def = Current.default()

local L = core.l10n('DS')
local W, H = 900, 580
local LIST_W = 250
local PAD = 20
-- The list's rows (C7.14): their height, and how many the window holds.
local LIST_Y = PAD + 50
local ROW_H = 30
local ROWS = math.floor((H - 120) / ROW_H)
local INDENT = 20
local WHEEL_ROWS = 2
local WHITE = util.color.rgb(1, 1, 1)
local MUTED = util.color.rgb(0.78, 0.80, 0.76)
local PAPER = util.color.rgb(0.08, 0.09, 0.08)
local SELECTED = util.color.rgb(0.93, 0.85, 0.45)
local BOX = util.color.rgb(0.16, 0.18, 0.16)
-- The protagonist's gender for pt-BR forms; ICU's other (the masculine
-- form) until the mission says.
local GENDER = 'other'
local chosen = false

local clues = {}
local story = nil   -- C3.4: a special mission's story, { watched }, from the mission script
local truths = nil  -- C4.3b: a truth mission's sites seen, { seen = { [id] = true } }
local suspicion = nil  -- C6.7: mission 8's suspicion raised (domain/suspicion.lua)
local theory = {}     -- the panel IDs shown so far, in definition order
local queue = {}      -- panels due and not yet shown, in order
local panel = nil     -- the panel this window shows, or nil for the journal
-- C1.5: what the campaign adds (scripts/datum/campaign.lua, DatumCampaign):
-- { lore, theory (earlier missions' panels), samples, commission, and the
-- current mission's missionId and briefingKeys }.
local campaign = nil
local spaceHeld = false
local puzzle = nil    -- the records being put together: { def, try = Pz.start(def) }
local KEYS = { { input.KEY._1, input.KEY.NP_1 }, { input.KEY._2, input.KEY.NP_2 }, { input.KEY._3, input.KEY.NP_3 } }
local held = {}
local selected = J.BRIEFING
local group = nil     -- the list's group asked for, false once folded (J.openGroup)
local first = 1       -- its first entry in view
local element = nil
local briefingShown = false
local white = ui.texture { path = 'textures/datum/hud_white.png' }

local function text(props)
  props.textColor = props.textColor or WHITE
  props.textSize = props.textSize or 20
  return { type = ui.TYPE.Text, props = props }
end

local function entries()
  local m = Current.entry(def.missionId)
  local c = campaign or {}
  -- The panels of earlier missions first, then this mission's new ones.
  local all, have = {}, {}
  for _, list in ipairs({ c.theory or {}, theory }) do
    for _, id in ipairs(list) do
      if not have[id] then have[id] = true all[#all + 1] = id end
    end
  end
  -- The campaign's sample reports, and this mission's own in any case (a
  -- mission started by itself is not the campaign's current one).
  local samples, haveSample = {}, {}
  local own = def.teaching and def.teaching.sampleReport
  local list = {}
  for _, id in ipairs(c.samples or {}) do list[#list + 1] = id end
  list[#list + 1] = own
  for _, id in ipairs(list) do
    if not haveSample[id] then haveSample[id] = true samples[#samples + 1] = id end
  end
  -- The opening message as this campaign words it (Campaign.briefingKeys).
  local briefing = c.missionId == def.missionId and c.briefingKeys or m and m.briefingKeys
  return J.entries(def, clues, { briefingKeys = briefing, theory = all, lore = c.lore,
    samples = samples, commission = c.stage == 'BASEMENT' and c.commission or nil, story = story,
    truths = truths, solved = c.solved, suspicion = suspicion })
end

local redraw

-- The records' window (specs/station.md#putting-it-together): the cards
-- across the top, the questions under them, then the first wrong
-- question's hint; once solved, what they mean.
local function putCard(n)
  if not puzzle then return end
  local right = Pz.put(puzzle.try, n)
  if right ~= nil then
    print(('DATUM_PUZZLE tried right=%s hint=%s'):format(tostring(right), tostring(puzzle.try.hint)))
  end
  if right then
    core.sendGlobalEvent('DatumPuzzleSolved', { missionId = puzzle.def.missionId, loreId = puzzle.def.truths.loreId,
      order = puzzle.try.placed })
  end
  redraw()
end

local function puzzleLayout()
  local d, try = puzzle.def, puzzle.try
  local content = {
    { type = ui.TYPE.Image, props = { resource = white, size = util.vector2(W, H), color = PAPER, alpha = 0.95 } },
    text { text = L(Pz.key(d, 'title')), textSize = 26, position = util.vector2(PAD, PAD) },
    text { text = L(try.solved and 'theory.close' or Pz.key(d, 'keys')), textSize = 18, textColor = MUTED,
      relativePosition = util.vector2(1, 0), anchor = util.vector2(1, 0), position = util.vector2(-PAD, H - PAD - 22) },
  }
  local cardW, cardH = (W - PAD * 4) / 3, 176
  for n, id in ipairs(try.cards) do
    local x, used = PAD + (n - 1) * (cardW + PAD), Pz.placeOf(try, id) ~= nil
    local click = { mouseClick = async:callback(function() putCard(n) end) }
    content[#content + 1] = { type = ui.TYPE.Image, events = click, props = { resource = white,
      position = util.vector2(x, PAD + 50), size = util.vector2(cardW, cardH), color = BOX, alpha = used and 0.35 or 1 } }
    local function part(props) props.alpha = used and 0.4 or 1 local w = text(props) w.events = click content[#content + 1] = w end
    part { text = tostring(n), textSize = 24, textColor = SELECTED, position = util.vector2(x + 12, PAD + 60) }
    part { text = L('story.truth.' .. id .. '.title'), textSize = 20, position = util.vector2(x + 40, PAD + 63) }
    part { text = L('story.truth.' .. id .. '.seen'), textSize = 17, textColor = MUTED, multiline = true, wordWrap = true,
      autoSize = false, position = util.vector2(x + 12, PAD + 100), size = util.vector2(cardW - 24, cardH - 56) }
  end
  for i, id in ipairs(try.order) do
    local y = PAD + 50 + cardH + 24 + (i - 1) * 56
    local placed = try.placed[i]
    content[#content + 1] = text { text = L(Pz.questionKey(id)), textSize = 21, position = util.vector2(PAD, y) }
    content[#content + 1] = text { text = placed and L('story.truth.' .. placed .. '.title') or '—', textSize = 21,
      textColor = placed and (try.kept[i] and SELECTED or WHITE) or MUTED, position = util.vector2(W * 0.52, y) }
  end
  local line = try.solved and Pz.key(d, 'conclusion') or try.hint and Pz.hintKey(try.hint)
  if line then
    content[#content + 1] = text { text = L(line), textSize = 20, textColor = SELECTED, multiline = true, wordWrap = true,
      autoSize = false, position = util.vector2(PAD, H - 128), size = util.vector2(W - PAD * 2, 70) }
  end
  return {
    layer = 'Windows',
    props = { relativePosition = util.vector2(0.5, 0.5), anchor = util.vector2(0.5, 0.5), size = util.vector2(W, H) },
    content = ui.content(content),
  }
end

-- Each group's heading in the list (domain/journal.lua groups).
local GROUP_HEADING = { lore = 'journal.lore', theory = 'journal.theory', truth = 'journal.truths' }

-- An entry's text: its parts, each under its label when it has labels.
local function bodyText(entry)
  local body = {}
  for i, k in ipairs(entry.textKeys) do
    local t = L(k, { gender = GENDER })
    if entry.labelKeys then t = L(entry.labelKeys[i]) .. '\n' .. t end
    body[#body + 1] = t
  end
  return table.concat(body, (entry.labelKeys or entry.apart) and '\n\n' or '\n')
end

-- A theory panel on its own (specs/measurement-tutorial.md): its title, then
-- each labelled part.
local function panelLayout()
  local entry = J.panel(panel)
  local parts = {}
  local partH = (H - 150) / #entry.textKeys
  for i, k in ipairs(entry.textKeys) do
    local y = PAD + 80 + (i - 1) * partH
    parts[#parts + 1] = text { text = L(entry.labelKeys[i]), textSize = 20, textColor = SELECTED,
      position = util.vector2(PAD, y) }
    parts[#parts + 1] = text { text = L(k, { gender = GENDER }), textSize = 19, multiline = true, wordWrap = true,
      autoSize = false, position = util.vector2(PAD, y + 28), size = util.vector2(W - PAD * 2, partH - 32) }
  end
  local content = {
    { type = ui.TYPE.Image, props = { resource = white, size = util.vector2(W, H), color = PAPER, alpha = 0.94 } },
    text { text = L('journal.theory'), textSize = 18, textColor = MUTED, position = util.vector2(PAD, PAD) },
    text { text = L(entry.titleKey), textSize = 26, position = util.vector2(PAD, PAD + 30) },
    text { text = L('theory.close'), textSize = 18, textColor = MUTED,
      relativePosition = util.vector2(1, 0), anchor = util.vector2(1, 0), position = util.vector2(-PAD, H - PAD - 22) },
  }
  for _, p in ipairs(parts) do content[#content + 1] = p end
  return {
    layer = 'Windows',
    props = { relativePosition = util.vector2(0.5, 0.5), anchor = util.vector2(0.5, 0.5), size = util.vector2(W, H) },
    content = ui.content(content),
  }
end

-- A filled box of the list: a sign's stroke, the bar and its grip.
local function box(x, y, w, h, color, alpha, click)
  return { type = ui.TYPE.Image, props = { resource = white, position = util.vector2(x, y), size = util.vector2(w, h),
    color = color, alpha = alpha or 1 }, events = click and { mouseClick = async:callback(click) } or nil }
end

-- Scrolls the open group by `by` entries; J.rows holds it to its ends.
local function scroll(by)
  local _, view = J.rows(entries(), ROWS, selected, group, first)
  if not view then return end
  local was = view.first
  first = was + by
  _, view = J.rows(entries(), ROWS, selected, group, first)
  first = view.first
  if first ~= was then redraw() end
end

-- The list's rows, each a strip that takes the click, and the open group's
-- bar where it has more entries than it can show.
local function listContent(all, entry)
  local out = {}
  local rows, view = J.rows(all, ROWS, entry.id, group, first)
  for i, r in ipairs(rows) do
    local parts, click
    if r.group then
      local color = r.holds and SELECTED or WHITE
      -- The sign: a stroke, crossed while the group is folded.
      parts = { box(0, 9, 11, 2, color) }
      if not r.open then parts[2] = box(4.5, 4.5, 2, 11, color) end
      parts[#parts + 1] = text { text = L(GROUP_HEADING[r.group]), textColor = color, position = util.vector2(INDENT, 0) }
      parts[#parts + 1] = text { text = tostring(r.n), textColor = MUTED, position = util.vector2(LIST_W - 12, 0),
        anchor = util.vector2(1, 0) }
      click = function()
        group, first = J.toggle(entries(), group, r.group), 1
        redraw()
      end
    else
      parts = { text { text = L(r.entry.titleKey), textColor = r.entry.id == entry.id and SELECTED or WHITE,
        position = util.vector2(r.entry.group and INDENT or 0, 0) } }
      click = function()
        selected = r.entry.id
        redraw()
      end
    end
    out[#out + 1] = { type = ui.TYPE.Widget, content = ui.content(parts), events = { mouseClick = async:callback(click) },
      props = { position = util.vector2(0, (i - 1) * ROW_H), size = util.vector2(LIST_W - 12, ROW_H) } }
  end
  if view and view.shown < view.total then
    local y, h = (view.row - 1) * ROW_H, view.shown * ROW_H - 8
    local grip = math.max(20, h * view.shown / view.total)
    local above = (h - grip) * (view.first - 1) / (view.total - view.shown)
    out[#out + 1] = box(LIST_W - 7, y, 4, h, BOX, 1)
    out[#out + 1] = box(LIST_W - 7, y + above, 4, grip, MUTED, 0.6)
    -- Above and below the grip, in a strip wide enough to hit: a windowful
    -- back or on.
    local x = LIST_W - 10
    if above > 0 then out[#out + 1] = box(x, y, 10, above, BOX, 0.01, function() scroll(-view.shown) end) end
    if above < h - grip then
      out[#out + 1] = box(x, y + above + grip, 10, h - grip - above, BOX, 0.01, function() scroll(view.shown) end)
    end
  end
  return out
end

local function layout()
  if panel then return panelLayout() end
  if puzzle then return puzzleLayout() end
  local entries = entries()
  local entry = J.select(entries, selected)
  local footerKey, footerArgs = J.footer(def, entries)
  return {
    layer = 'Windows',
    props = { relativePosition = util.vector2(0.5, 0.5), anchor = util.vector2(0.5, 0.5), size = util.vector2(W, H) },
    content = ui.content {
      { type = ui.TYPE.Image, props = { resource = white, size = util.vector2(W, H), color = PAPER, alpha = 0.92 } },
      text { text = L('journal.title'), textSize = 24, position = util.vector2(PAD, PAD) },
      { props = { position = util.vector2(PAD, LIST_Y), size = util.vector2(LIST_W, ROWS * ROW_H) },
        content = ui.content(listContent(entries, entry)) },
      text { text = L(entry.titleKey), textSize = 22, textColor = SELECTED,
        position = util.vector2(PAD * 2 + LIST_W, PAD + 50) },
      text { text = bodyText(entry), multiline = true, wordWrap = true, autoSize = false,
        position = util.vector2(PAD * 2 + LIST_W, PAD + 90),
        size = util.vector2(W - LIST_W - PAD * 3, H - 160) },
      text { text = entry.puzzle and L(Pz.key(entry.puzzle, 'offer')) or '', textSize = 20, textColor = SELECTED,
        position = util.vector2(PAD * 2 + LIST_W, H - PAD - 58) },
      text { text = footerKey and L(footerKey, footerArgs) or '', textSize = 18, textColor = MUTED,
        position = util.vector2(PAD, H - PAD - 22) },
      text { text = L('journal.close'), textSize = 18, textColor = MUTED,
        relativePosition = util.vector2(1, 0), anchor = util.vector2(1, 0), position = util.vector2(-PAD, H - PAD - 22) },
    },
  }
end

redraw = function()
  if element then element.layout = layout() element:update() end
end

-- Space on an entry whose records can be put together.
local function startPuzzle()
  local entry = J.select(entries(), selected)
  if not entry.puzzle then return false end
  puzzle = { def = entry.puzzle, try = Pz.start(entry.puzzle) }
  for i, keys in ipairs(KEYS) do held[i] = input.isKeyPressed(keys[1]) or input.isKeyPressed(keys[2]) end
  held.back = input.isKeyPressed(input.KEY.Backspace)
  print('DATUM_PUZZLE opened truth=' .. entry.puzzle.truths.kind)
  redraw()
  return true
end

local function show()
  if element then element:destroy() end
  element = ui.create(layout())
end
local function hide()
  if element then element:destroy() end
  element = nil
  puzzle = nil
  -- A panel read is kept in the journal, selected for J.
  if panel then
    print('DATUM_THEORY closed id=' .. panel)
    selected, panel = 'theory.' .. panel, nil
    group, first = J.reveal(entries(), ROWS, selected, group, first)
  end
end
I.UI.registerWindow('Journal', show, hide)

local function open(entry)
  selected = entry or selected
  group, first = J.reveal(entries(), ROWS, selected, group, first)
  panel, puzzle = nil, nil
  if I.UI.getMode() == 'Journal' then
    if element then element.layout = layout() element:update() end
  else
    I.UI.addMode('Journal')
  end
end

return {
  interfaceName = 'DatumJournal',
  interface = {
    -- What the journal shows, for probes: { open, entries (IDs), selected,
    -- panel (the theory panel open, or nil), queued (panels waiting),
    -- textKeys (the selected entry's), offered (the IDs of those whose records
    -- can be put together), puzzle (the records' window, or nil), rows (the
    -- list as drawn: each row's entry ID, or its heading's 'group:id', with
    -- '+' while it is folded), scroll (the open group's view, J.rows) and
    -- rowAt(i), the middle of row i in the window }.
    view = function()
      local ids = {}
      local offered = {}
      local rows = {}
      local drawn, scrolled = J.rows(entries(), ROWS, J.select(entries(), selected).id, group, first)
      for i, r in ipairs(drawn) do
        rows[i] = r.entry and r.entry.id or ('group:%s%s'):format(r.group, r.open and '' or '+')
      end
      for _, e in ipairs(entries()) do
        ids[#ids + 1] = e.id
        if e.puzzle then offered[#offered + 1] = e.id end
      end
      return { open = element ~= nil, entries = ids, selected = J.select(entries(), selected).id,
        panel = element ~= nil and panel or nil, queued = #queue, briefingKeys = J.select(entries(), J.BRIEFING).textKeys,
        textKeys = J.select(entries(), selected).textKeys, offered = offered, rows = rows, scroll = scrolled,
        rowAt = function(i) return PAD + LIST_W / 2, LIST_Y + (i - 0.5) * ROW_H end,
        puzzle = puzzle and { cards = puzzle.try.cards, placed = puzzle.try.placed, kept = puzzle.try.kept, hint = puzzle.try.hint,
                              solved = puzzle.try.solved } or nil }
    end,
  },
  engineHandlers = {
    onUpdate = function()
      -- The briefing appears on the pack at the spawn of a new game, after
      -- the protagonist choice.
      -- Nor under a title card (C6.10): it waits until the black has faded.
      if I.DatumTitleCard and I.DatumTitleCard.view().busy then return end
      if not briefingShown and chosen then
        briefingShown = true
        open(J.BRIEFING)
      elseif briefingShown and chosen and #queue > 0 and I.UI.getMode() == nil then
        -- The next panel due, once nothing else is open.
        panel = table.remove(queue, 1)
        print('DATUM_THEORY shown id=' .. panel)
        I.UI.addMode('Journal')
      end
    end,
    -- Space closes a panel (Esc closes it as it closes the journal).
    onFrame = function()
      local down = input.isKeyPressed(input.KEY.Space)
      if down and not spaceHeld and element and I.UI.getMode() == 'Journal' then
        if panel then
          I.UI.removeMode('Journal')
        elseif puzzle and puzzle.try.solved then
          -- What they mean, read: back to the entry, which now says it.
          puzzle = nil
          redraw()
        elseif not puzzle then
          startPuzzle()
        end
      end
      spaceHeld = down
      if puzzle and element and not puzzle.try.solved then
        for i, keys in ipairs(KEYS) do
          local on = input.isKeyPressed(keys[1]) or input.isKeyPressed(keys[2])
          if on and not held[i] then putCard(i) end
          held[i] = on
        end
        local back = input.isKeyPressed(input.KEY.Backspace)
        if back and not held.back and Pz.back(puzzle.try) then redraw() end
        held.back = back
      end
    end,
    onMouseWheel = function(vertical)
      -- A turn towards the player goes on down the list.
      if vertical ~= 0 and element and not panel and not puzzle and I.UI.getMode() == 'Journal' then
        scroll(vertical > 0 and -WHEEL_ROWS or WHEEL_ROWS)
      end
    end,
    onSave = function()
      -- A panel due and not yet read is still due after a load.
      local due = {}
      for _, id in ipairs(queue) do due[#due + 1] = id end
      if panel then table.insert(due, 1, panel) end
      return { clues = clues, briefingShown = briefingShown, missionId = def.missionId,
        baseId = def.chosenBaseId, theory = theory, due = due }
    end,
    onLoad = function(data)
      def = Current.fromSave(data)
      clues = data and data.clues or {}
      story, truths, suspicion = nil, nil, nil
      briefingShown = data == nil or data.briefingShown ~= false
      theory = data and data.theory or {}
      queue = data and data.due or {}
      panel = nil
    end,
  },
  eventHandlers = {
    -- A new mission: its own journal, and its briefing opens at its spawn.
    DatumMissionSet = function(e)
      local nextDef = Current.load(e.missionId, e.baseId)
      if not nextDef or nextDef == def then return end
      def, clues, briefingShown, story, truths, suspicion = nextDef, {}, false, nil, nil, nil
      theory, queue, panel, selected = {}, {}, nil, J.BRIEFING
      group, first = nil, 1
    end,
    DatumCampaign = function(e)
      campaign = e
      if element and not panel then element.layout = layout() element:update() end
    end,
    DatumTheory = function(e)
      theory = e.shown or theory
      for _, id in ipairs(e.due or {}) do queue[#queue + 1] = id end
      if element and not panel then element.layout = layout() element:update() end
    end,
    DatumJournal = function(e)
      clues = e.clues
      story = e.story
      suspicion = e.suspicion
      truths = nil
      if e.truths then
        truths = { seen = {}, solved = e.solved == true }
        for _, id in ipairs(e.truths) do truths.seen[id] = true end
      end
      if element then element.layout = layout() element:update() end
    end,
    DatumJournalOpen = function(e) open(e.entry) end,
    DatumProtagonist = function(e)
      chosen, GENDER = e.gender ~= nil, e.gender or 'other'
      if element then element.layout = layout() element:update() end
    end,
  },
}
