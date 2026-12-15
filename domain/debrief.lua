-- The debrief (specs/field-mission.md F10, F15; specs/survey-model.md Report),
-- as plain data: string keys of content/l10n/DS with their arguments, in the
-- order the debrief window shows them. The report is frozen on delivery and
-- holds codes and numbers only (L04), so the debrief renders it in the
-- language of the moment. The engine adapter (content/scripts/datum/plan.lua)
-- draws it; this module decides it.
--
-- A line is { key, args, sub = { arg = key } }: each arg in sub is itself a
-- string key the adapter translates first (a class, a level, yes or no).
local P = require("domain.perils")

local D = {}

local function minSec(seconds)
  local s = math.floor((seconds or 0) + 0.5)
  return math.floor(s / 60), s % 60
end

local function kindOf(def, id)
  for _, p in ipairs(def.points) do
    if p.id == id then return p.kind end
  end
  return "control"
end

-- The run's own consequence (field-mission.md "Debrief consequence"): its
-- line, with the numbers it names.
local function consequence(report, def)
  local code = report.consequences[1]
  local base = def.base.id
  if code == "PATCH_OBSTRUCTION" then
    return { key = "report.consequence.PATCH_OBSTRUCTION", args = { point = def.obstructedPatch.pointId } }
  elseif code == "OUT_OF_RANGE_FOOTPRINT" then
    return { key = "report.consequence.OUT_OF_RANGE_FOOTPRINT", args = { base = base, range = def.base.rangeM } }
  end
  -- The longest baseline against the shortest: the precision each gave.
  local far, near
  for _, o in ipairs(report.observations) do
    if not far or o.baselineM > far.baselineM then far = o end
    if not near or o.baselineM < near.baselineM then near = o end
  end
  return { key = "report.consequence.LONGEST_BASELINE", args = {
    base = base, point = far.pointId, d = far.baselineM, h = far.H,
    near = near.pointId, dNear = near.baselineM, hNear = near.H } }
end

-- The debrief of a report: { title, left = { lines }, right = { lines } }.
-- left holds the figures, right the paragraphs (the consequence, the
-- reference-bias note, the planning comparison and the closing message).
-- gender: the protagonist's, for Portuguese forms ('masc', 'fem' or 'other');
-- by default the one the report was delivered by.
function D.view(report, def, gender)
  local left, right = {}, {}
  local function add(list, key, args, sub, tone)
    list[#list + 1] = { key = key, args = args or {}, sub = sub, tone = tone }
  end
  local accepted = #report.observations
  add(left, "report.completion", { accepted = accepted, required = #def.points, pct = report.completionPct })
  add(left, "report.points", nil, nil, "heading")
  for _, o in ipairs(report.observations) do
    add(left, "report.point." .. kindOf(def, o.pointId),
      { point = o.pointId, h = o.H, v = o.V, d = o.baselineM, base = o.baseId },
      { class = "plan.class." .. o.class })
  end
  add(left, "report.worst", { h = report.worstHMm, v = report.worstVMm })
  add(left, "report.longest", { d = report.longestBaselineM, base = report.longestBaselineBaseId })
  if report.fenceLine then
    add(left, "report.fenceLine", { length = report.fenceLine.lengthM, worstH = report.fenceLine.worstHMm })
  end
  add(left, "report.field", nil, nil, "heading")
  local min, sec = minSec(report.activeSeconds)
  add(left, "report.time", { min = min, sec = sec })
  add(left, "report.incapacitations", { n = report.incapacitations })
  for _, level in ipairs(P.LEVELS) do
    -- A level held under half a second (the start's default, switched at
    -- once) would read 0 min 0 s: it is left out.
    local s = report.difficultySeconds[level] or 0
    if math.floor(s + 0.5) > 0 then
      local m, ss = minSec(s)
      add(left, "report.difficulty.row", { min = m, sec = ss }, { level = "difficulty." .. level })
    end
  end
  add(left, "report.difficulty.lowest", nil, { level = "difficulty." .. report.lowestDifficulty })
  local t = report.traps
  add(left, "report.traps", { triggered = t.triggered, hand = t.disarmedByHand, shot = t.disarmedByShot })
  add(left, "report.kit", nil, { rover = report.kit.roverReturned and "report.yes" or "report.no",
                                 base = report.kit.baseOperational and "report.yes" or "report.no" })
  add(left, "report.clues", { found = report.cluesFound, total = report.cluesTotal })

  add(right, "report.lesson", nil, nil, "heading")
  local c = consequence(report, def)
  add(right, c.key, c.args)
  add(right, "report.consequence.REFERENCE_BIAS", { base = def.base.id })
  local pl = report.planning
  if pl then
    add(right, "report.planning", { alt = pl.baseId, altGood = pl.goodCount, altLongest = pl.longestBaselineM,
                                    longest = report.longestBaselineM })
  end
  add(right, "report.closing", nil, nil, "heading")
  add(right, "story.closing", { length = report.fenceLine and report.fenceLine.lengthM or 0, gender = gender or report.protagonist or "other" })
  return { title = { key = "report.title" }, left = left, right = right }
end

return D
