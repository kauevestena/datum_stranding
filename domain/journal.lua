-- The pack journal (specs/controls-and-hud.md, J; specs/world-and-story.md#the-mystery):
-- the briefing first, the field note (specs/survey-model.md, N09), then the
-- mission's sample report and the theory panels shown so far
-- (specs/measurement-tutorial.md), then each found clue in fixture order, as
-- string keys
-- of content/l10n/DS. The engine adapter (content/scripts/datum/journal.lua)
-- draws them. Clues are never rolled back, so the journal only grows: its
-- list folds (Q54, specs/controls-and-hud.md#the-journals-list), by J.rows.
local Pz = require("domain.puzzle")

local J = {}

J.BRIEFING = "briefing"
J.FIELD_NOTE = "note"
J.COMMISSION = "commission"
J.SUSPICION = "suspicion"
-- Relay Valley's opening message, the briefing of a mission that names none.
J.DEFAULT_BRIEFING = { "story.briefing.greeting", "story.briefing.body" }
-- A theory panel's three labelled parts, in order (N09).
J.THEORY_PARTS = { "real", "fiction", "sources" }

-- A theory panel as a journal entry: its title and its parts, each with its
-- label ({ id, titleKey, textKeys, labelKeys, group = "theory" }).
function J.panel(panelId)
  local text, labels = {}, {}
  for i, part in ipairs(J.THEORY_PARTS) do
    text[i] = "theory." .. panelId .. "." .. part
    labels[i] = "theory.label." .. part
  end
  return { id = "theory." .. panelId, panelId = panelId, titleKey = "theory." .. panelId .. ".title",
           textKeys = text, labelKeys = labels, group = "theory" }
end

-- A sample report's entry (its id is its string key's stem).
function J.sample(sampleId)
  local key = "report.sample." .. sampleId
  return { id = key, titleKey = "journal.sampleReport", textKeys = { key .. ".title", key .. ".body" }, group = "theory" }
end

-- A lore entry: { id, titleKey, textKeys }. One with records to put together
-- (domain/puzzle.lua) says what they mean once they are, and offers them
-- until then.
function J.lore(id, solved)
  local def = Pz.forLore(id)
  local done = def and solved and solved[id]
  return { id = "lore." .. id, titleKey = "lore." .. id .. ".title",
           textKeys = { "lore." .. id .. (done and ".solved" or ".text") }, puzzle = not done and def or nil }
end

-- Entries for the found clue IDs (a set or a list): { id, titleKey, textKeys }.
-- opts.briefingKeys: the mission's opening message (the campaign's
-- briefingKeys); opts.theory: the panel IDs shown so far, in order;
-- opts.samples: the sample reports to keep (by default the mission's own);
-- opts.lore: the basement's lore IDs revealed (C1.5, group "lore");
-- opts.story: a special mission's story state (domain/story.lua), whose
-- lore entry joins the group once its video is watched;
-- opts.truths: a truth mission's truths state (domain/truths.lua), whose
-- seen sites follow the clues in definition order (group "truth");
-- opts.suspicion: whether mission 8's suspicion has been raised
-- (domain/suspicion.lua), its entry after the truths;
-- opts.solved: the lore IDs whose records have been put together (the
-- campaign's, domain/puzzle.lua): a solved record or lore entry says what
-- they mean, and one that can be put together has `puzzle`, its definition;
-- opts.commission: in the basement, the next commission { nameKey,
-- briefingKeys } or { reason = "NOT_BUILT" }.
function J.entries(def, found, opts)
  opts = opts or {}
  local set = {}
  for k, v in pairs(found or {}) do
    if v == true then set[k] = true else set[v] = true end
  end
  local out = { { id = J.BRIEFING, titleKey = "journal.briefing",
                  textKeys = opts.briefingKeys or J.DEFAULT_BRIEFING },
               -- What is real practice and what is game fiction, apart.
               { id = J.FIELD_NOTE, titleKey = "journal.fieldNote",
                 textKeys = { "story.fieldNote.real", "story.fieldNote.fiction", "story.fieldNote.mission",
                              "story.fieldNote.sources" } } }
  local c = opts.commission
  if c then
    local text = { "basement.commission.none" }
    if c.nameKey then
      text = { c.nameKey }
      for _, k in ipairs(c.briefingKeys or {}) do text[#text + 1] = k end
    end
    out[#out + 1] = { id = J.COMMISSION, titleKey = "basement.commission", textKeys = text }
  end
  -- A special mission's story, once its video is watched (domain/story.lua),
  -- unless the basement has already given the same entry.
  local lore = {}
  for _, id in ipairs(opts.lore or {}) do lore[#lore + 1] = id end
  local st = opts.story
  if st and st.watched and def.story then
    local have = false
    for _, id in ipairs(lore) do if id == def.story.loreId then have = true end end
    if not have then lore[#lore + 1] = def.story.loreId end
  end
  for _, id in ipairs(lore) do
    out[#out + 1] = J.lore(id, opts.solved)
    out[#out].group = "lore"
  end
  local samples = opts.samples
  if not samples then
    samples = {}
    if def.teaching and def.teaching.sampleReport then samples[1] = def.teaching.sampleReport end
  end
  for _, id in ipairs(samples) do out[#out + 1] = J.sample(id) end
  for _, id in ipairs(opts.theory or {}) do out[#out + 1] = J.panel(id) end
  for _, c in ipairs(def.clues) do
    if set[c.id] then
      out[#out + 1] = { id = c.id, titleKey = "story.clue." .. c.id .. ".title",
                        textKeys = { "story.clue." .. c.id .. ".text" }, clue = true }
    end
  end
  local tr = opts.truths
  if tr and def.truths then
    for _, s in ipairs(def.truths.sites) do
      if tr.seen[s.id] then
        out[#out + 1] = { id = s.id, titleKey = "story.truth." .. s.id .. ".title",
                          textKeys = { "story.truth." .. s.id .. ".text" }, group = "truth" }
        local solved = tr.solved or opts.solved and opts.solved[def.truths.loreId]
        if Pz.of(def) and solved then
          out[#out].textKeys[2] = Pz.key(def, "conclusion")
          out[#out].apart = true
        elseif Pz.offered(def, tr) then
          out[#out].puzzle = def
        end
      end
    end
  end
  if opts.suspicion and def.suspicion then
    local stem = "story." .. def.suspicion.kind .. "."
    out[#out + 1] = { id = J.SUSPICION, titleKey = stem .. "title", textKeys = { stem .. "text" }, group = "truth" }
  end
  return out
end

-- The footer: clues found out of the total; none for a mission without clues.
function J.footer(def, entries)
  if #def.clues == 0 then return nil end
  local n = 0
  for _, e in ipairs(entries) do
    if e.clue then n = n + 1 end
  end
  return "journal.clues", { n = n, total = #def.clues }
end

-- The entry to show: the asked one if it is in the journal, else the briefing.
function J.select(entries, id)
  for _, e in ipairs(entries) do
    if e.id == id then return e end
  end
  return entries[1]
end

-- The list's groups, in order: { id, n = its entries }, and their number.
local function groupsOf(entries)
  local out, at = {}, {}
  for _, e in ipairs(entries) do
    if e.group then
      if not at[e.group] then
        at[e.group] = { id = e.group, n = 0 }
        out[#out + 1] = at[e.group]
      end
      at[e.group].n = at[e.group].n + 1
    end
  end
  return out, at
end

-- The group that is open, or nil. `wanted` is the group asked for, false once
-- the player has folded it, or nil while nothing has been asked for: then a
-- lone group is open.
function J.openGroup(entries, wanted)
  local groups, at = groupsOf(entries)
  if wanted == false then return nil end
  if wanted and at[wanted] then return wanted end
  return #groups == 1 and groups[1].id or nil
end

-- What a click on `group`'s heading asks for: it, or false to fold it.
function J.toggle(entries, wanted, group)
  return J.openGroup(entries, wanted) ~= group and group
end

-- The list as it is drawn, in the `capacity` rows of the window: every entry
-- outside the groups, each group's heading, and under the open group's its
-- entries, from its `first` one on, as many as the rest leave room for.
-- Returns the rows, { entry } or { group, n, open, holds = whether the
-- folded group holds the selected entry }, and for an open group its view:
-- { group, first, shown, total, row = the row of its first entry in view }.
function J.rows(entries, capacity, selected, wanted, first)
  local groups, at = groupsOf(entries)
  local open = J.openGroup(entries, wanted)
  local fixed = #groups
  for _, e in ipairs(entries) do
    if not e.group then fixed = fixed + 1 end
  end
  local view
  if open then
    local total = at[open].n
    local shown = math.min(total, math.max(1, capacity - fixed))
    view = { group = open, total = total, shown = shown,
             first = math.max(1, math.min(first or 1, total - shown + 1)) }
  end
  local rows, heading, nth = {}, {}, 0
  for _, e in ipairs(entries) do
    local g = e.group
    if g and not heading[g] then
      heading[g] = { group = g, n = at[g].n, open = g == open, holds = false }
      rows[#rows + 1] = heading[g]
    end
    if not g then
      rows[#rows + 1] = { entry = e }
    elseif g ~= open then
      heading[g].holds = heading[g].holds or e.id == selected
    else
      nth = nth + 1
      if nth >= view.first and nth < view.first + view.shown then
        rows[#rows + 1] = { entry = e }
        view.row = view.row or #rows
      end
    end
  end
  return rows, view
end

-- The group of the entry `id` opened, and its first entry in view so that
-- the entry's row shows: what J.rows is to be asked for next. An entry
-- outside the groups leaves both as they are.
function J.reveal(entries, capacity, id, wanted, first)
  local nth = {}
  for _, e in ipairs(entries) do
    local g = e.group
    if g then nth[g] = (nth[g] or 0) + 1 end
    if e.id == id then
      if not g then return wanted, first end
      if J.openGroup(entries, wanted) ~= g then first = 1 end
      local _, view = J.rows(entries, capacity, id, g, first)
      return g, math.max(math.min(view.first, nth[g]), nth[g] - view.shown + 1)
    end
  end
  return wanted, first
end

return J
