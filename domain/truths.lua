-- The truths of a truth mission (specs/orchard.md#the-truths, missions 6 to
-- 8): sites beyond the fence the Surveyor sees on the job, each within the
-- section's sight radius of a survey mark, so a complete survey shows them
-- all. Pure data and rules; domain/mission.lua calls these from its update.
-- What has been seen is knowledge, like a clue: no restore takes it back,
-- and it never blocks a survey action or the report.
local Pz = require("domain.puzzle")
local S = require("domain.survey")

local Tr = {}

-- The truths state of a definition with a `truths` section, else nil.
-- seen: site ID -> the order it was seen in (1, 2, ...). solved: the records
-- put together, for a section with a `puzzle` (domain/puzzle.lua).
function Tr.new(def)
  if not def.truths then return nil end
  return { seen = {}, count = 0 }
end

-- Each site not yet seen within the sight radius of X (horizontal), in
-- definition order: one TRUTH_SEEN event each, once.
function Tr.sight(def, truths, X, events)
  local tr = def.truths
  for _, s in ipairs(tr.sites) do
    if not truths.seen[s.id] and S.distH(X, s.positionM) <= tr.sightRadiusM then
      truths.count = truths.count + 1
      truths.seen[s.id] = truths.count
      events[#events + 1] = { type = "TRUTH_SEEN", truth = tr.kind, siteId = s.id, n = truths.count,
                              total = #tr.sites }
      if Pz.offered(def, truths) then events[#events + 1] = { type = "PUZZLE_READY", truth = tr.kind } end
    end
  end
end

-- The records put in `order`: right, once, and only when they are all seen.
function Tr.solve(def, truths, order, events)
  if not Pz.offered(def, truths) then return false, truths and truths.solved and "ALREADY_SOLVED" or "NOT_OFFERED" end
  if not Pz.isRight(def, order) then return false, "WRONG_ORDER" end
  truths.solved = true
  events[#events + 1] = { type = "PUZZLE_SOLVED", truth = def.truths.kind, loreId = def.truths.loreId }
  return true
end

-- The seen site IDs in definition order.
function Tr.seenIds(def, truths)
  local out = {}
  if not truths then return out end
  for _, s in ipairs(def.truths.sites) do
    if truths.seen[s.id] then out[#out + 1] = s.id end
  end
  return out
end

-- The report's truths summary: how many seen of how many, and whether all.
function Tr.summary(def, truths)
  if not truths then return nil end
  local total = #def.truths.sites
  local out = { seen = truths.count, total = total, all = truths.count == total, loreId = def.truths.loreId }
  if Pz.of(def) then out.puzzle, out.solved = true, truths.solved == true end
  return out
end

return Tr
