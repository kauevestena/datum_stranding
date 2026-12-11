-- The pack journal (specs/controls-and-hud.md, J; specs/world-and-story.md#the-mystery):
-- the briefing first, the field note (specs/survey-model.md, N09), then each
-- found clue in fixture order, as string keys
-- of content/l10n/DS. The engine adapter (content/scripts/datum/journal.lua)
-- draws them. Clues are never rolled back, so the journal only grows.
local J = {}

J.BRIEFING = "briefing"
J.FIELD_NOTE = "note"

-- Entries for the found clue IDs (a set or a list): { id, titleKey, textKeys }.
function J.entries(def, found)
  local set = {}
  for k, v in pairs(found or {}) do
    if v == true then set[k] = true else set[v] = true end
  end
  local out = { { id = J.BRIEFING, titleKey = "journal.briefing",
                  textKeys = { "story.briefing.greeting", "story.briefing.body" } },
               -- What is real practice and what is game fiction, apart.
               { id = J.FIELD_NOTE, titleKey = "journal.fieldNote",
                 textKeys = { "story.fieldNote.real", "story.fieldNote.fiction", "story.fieldNote.mission",
                              "story.fieldNote.sources" } } }
  for _, c in ipairs(def.clues) do
    if set[c.id] then
      out[#out + 1] = { id = c.id, titleKey = "story.clue." .. c.id .. ".title",
                        textKeys = { "story.clue." .. c.id .. ".text" } }
    end
  end
  return out
end

-- The footer: clues found out of the total.
function J.footer(def, entries)
  local n = 0
  for _, e in ipairs(entries) do
    if e.id ~= J.BRIEFING and e.id ~= J.FIELD_NOTE then n = n + 1 end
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
