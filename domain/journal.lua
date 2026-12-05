-- The pack journal (specs/controls-and-hud.md, J; specs/world-and-story.md#the-mystery):
-- the briefing first, then each found clue in fixture order, as string keys
-- of content/l10n/DS. The engine adapter (content/scripts/datum/journal.lua)
-- draws them. Clues are never rolled back, so the journal only grows.
local J = {}

J.BRIEFING = "briefing"

-- Entries for the found clue IDs (a set or a list): { id, titleKey, textKeys }.
function J.entries(def, found)
  local set = {}
  for k, v in pairs(found or {}) do
    if v == true then set[k] = true else set[v] = true end
  end
  local out = { { id = J.BRIEFING, titleKey = "journal.briefing",
                  textKeys = { "story.briefing.greeting", "story.briefing.body" } } }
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
  return "journal.clues", { n = #entries - 1, total = #def.clues }
end

-- The entry to show: the asked one if it is in the journal, else the briefing.
function J.select(entries, id)
  for _, e in ipairs(entries) do
    if e.id == id then return e end
  end
  return entries[1]
end

return J
