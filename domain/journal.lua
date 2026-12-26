-- The pack journal (specs/controls-and-hud.md, J; specs/world-and-story.md#the-mystery):
-- the briefing first, the field note (specs/survey-model.md, N09), then the
-- mission's sample report and the theory panels shown so far
-- (specs/measurement-tutorial.md), then each found clue in fixture order, as
-- string keys
-- of content/l10n/DS. The engine adapter (content/scripts/datum/journal.lua)
-- draws them. Clues are never rolled back, so the journal only grows.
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

return J
