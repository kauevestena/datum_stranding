-- Putting a truth mission's records together (specs/station.md#putting-it-together,
-- mission 7): once every record is seen, the journal offers them as cards, in
-- the definition's mixed order (truths.puzzle.cards), and asks one question
-- for each place of the right order (truths.puzzle.order). A wrong order
-- costs nothing: the right cards stay, the others come back, and the first
-- wrong question gives its hint. Pure data and rules: domain/mission.lua
-- keeps the solution during the mission, domain/campaign.lua after it, and
-- content/scripts/datum/journal.lua draws the window.
local Pz = {}

-- The missions whose truths have a puzzle, by the lore entry that remembers
-- them: the campaign offers it there once the mission is over.
Pz.BY_LORE = { STATION_RECORDS = "station_07" }

function Pz.of(def) return def and def.truths and def.truths.puzzle or nil end

-- The definition behind a lore entry's puzzle, or nil.
function Pz.forLore(loreId)
  local name = Pz.BY_LORE[loreId]
  return name and require("domain.fixtures." .. name) or nil
end

-- Whether the journal offers it: every record seen, and not solved yet.
function Pz.offered(def, truths)
  if not (Pz.of(def) and truths) or truths.solved then return false end
  for _, s in ipairs(def.truths.sites) do
    if not truths.seen[s.id] then return false end
  end
  return true
end

-- An attempt: which record stands at each question (placed), which of them
-- are known to be right (kept), and the question whose hint shows.
function Pz.start(def)
  return { cards = def.truths.puzzle.cards, order = def.truths.puzzle.order, placed = {}, kept = {}, hint = nil, solved = false }
end

local function placeOf(p, id)
  for i = 1, #p.order do if p.placed[i] == id then return i end end
  return nil
end
Pz.placeOf = placeOf

-- Card number `n` goes to the first empty question. The last one is the
-- answer: right (true), or wrong (false) with its hint. nil: nothing done.
function Pz.put(p, n)
  local id = p.cards[n]
  if p.solved or not id or placeOf(p, id) then return nil end
  local at
  for i = 1, #p.order do if not p.placed[i] then at = i break end end
  p.placed[at] = id
  p.last = at
  p.hint = nil
  for i = 1, #p.order do if not p.placed[i] then return nil end end
  local wrong
  for i, right in ipairs(p.order) do
    if p.placed[i] == right then
      p.kept[i] = true
    else
      wrong = wrong or i
      p.placed[i] = nil
    end
  end
  p.last = nil
  p.hint = wrong and p.order[wrong] or nil
  p.solved = wrong == nil
  return p.solved
end

-- Takes back the last card put down that is not known to be right.
function Pz.back(p)
  if p.solved then return false end
  for i = #p.order, 1, -1 do
    if p.placed[i] and not p.kept[i] then p.placed[i] = nil return true end
  end
  return false
end

-- Whether `order` is the right one.
function Pz.isRight(def, order)
  local pz = Pz.of(def)
  if not pz or type(order) ~= "table" or #order ~= #pz.order then return false end
  for i, id in ipairs(pz.order) do if order[i] ~= id then return false end end
  return true
end

-- Text keys: a question and its hint by its right record, and the rest by
-- the truth's kind.
function Pz.questionKey(id) return "story.puzzle." .. id .. ".question" end
function Pz.hintKey(id) return "story.puzzle." .. id .. ".hint" end
function Pz.key(def, name) return "story.puzzle." .. def.truths.kind .. "." .. name end

return Pz
