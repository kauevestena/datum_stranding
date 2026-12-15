-- The pack journal (specs/controls-and-hud.md, J; specs/world-and-story.md#the-mystery):
-- the briefing first, the field note (specs/survey-model.md, N09), then the
-- mission's sample report and the theory panels shown so far
-- (specs/measurement-tutorial.md), then each found clue in fixture order, as
-- string keys
-- of content/l10n/DS. The engine adapter (content/scripts/datum/journal.lua)
-- draws them. Clues are never rolled back, so the journal only grows.
local J = {}

J.BRIEFING = "briefing"
J.FIELD_NOTE = "note"
J.SAMPLE = "sample"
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

-- Entries for the found clue IDs (a set or a list): { id, titleKey, textKeys }.
-- opts.briefingKeys: the mission's opening message (the campaign's
-- briefingKeys); opts.theory: the panel IDs shown so far, in definition order.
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
  local sample = def.teaching and def.teaching.sampleReport
  if sample then
    local key = "report.sample." .. sample
    out[#out + 1] = { id = J.SAMPLE, titleKey = "journal.sampleReport", textKeys = { key .. ".title", key .. ".body" },
                      group = "theory" }
  end
  for _, id in ipairs(opts.theory or {}) do out[#out + 1] = J.panel(id) end
  for _, c in ipairs(def.clues) do
    if set[c.id] then
      out[#out + 1] = { id = c.id, titleKey = "story.clue." .. c.id .. ".title",
                        textKeys = { "story.clue." .. c.id .. ".text" }, clue = true }
    end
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
