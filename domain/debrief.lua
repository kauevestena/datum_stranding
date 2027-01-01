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

-- A mission's own texts (the campaign's `texts`, domain/campaign.lua):
-- reportTitleKey, closingKey and consequenceKeys by code. Relay Valley's
-- by default.
local function consequenceKey(texts, code)
  return (texts.consequenceKeys and texts.consequenceKeys[code]) or ("report.consequence." .. code)
end

-- The run's own consequence (field-mission.md "Debrief consequence"): its
-- line, with the numbers it names.
local function consequence(report, def, texts)
  local code = report.consequences[1]
  local base = def.base.id
  if code == "PATCH_OBSTRUCTION" then
    return { key = consequenceKey(texts, code), args = { point = def.obstructedPatch.pointId } }
  elseif code == "OUT_OF_RANGE_FOOTPRINT" then
    return { key = consequenceKey(texts, code), args = { base = base, range = def.base.rangeM } }
  end
  -- The longest baseline against the shortest: the precision each gave.
  local far, near
  for _, o in ipairs(report.observations) do
    if not far or o.baselineM > far.baselineM then far = o end
    if not near or o.baselineM < near.baselineM then near = o end
  end
  return { key = consequenceKey(texts, "LONGEST_BASELINE"), args = {
    base = base, point = far.pointId, d = far.baselineM, h = far.H,
    near = near.pointId, dNear = near.baselineM, hNear = near.H } }
end

-- The debrief of a report: { title, left = { lines }, right = { lines } }.
-- left holds the figures, right the paragraphs (the consequence, the
-- reference-bias note, the planning comparison and the closing message).
-- gender: the protagonist's, for Portuguese forms ('masc', 'fem' or 'other');
-- by default the one the report was delivered by. texts: the mission's own
-- texts (above); Relay Valley's when nil. The snare and clue rows are left
-- out of a mission that has no trap sites or no clues. echoKey: the line that
-- remembers what the Surveyor decided in the basement (C.echo), after the
-- mission's own last line and only with it.
function D.view(report, def, gender, texts, echoKey)
  texts = texts or {}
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
    add(left, "report.fenceLine", { line = table.concat(def.boundaryLine.pointIds, "–"),
                                    length = report.fenceLine.lengthM, worstH = report.fenceLine.worstHMm })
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
  if #def.layout.trapSites > 0 then
    add(left, "report.traps", { triggered = t.triggered, hand = t.disarmedByHand, shot = t.disarmedByShot })
  end
  add(left, "report.kit", nil, { rover = report.kit.roverReturned and "report.yes" or "report.no",
                                 base = report.kit.baseOperational and "report.yes" or "report.no" })
  if #def.clues > 0 then
    add(left, "report.clues", { found = report.cluesFound, total = report.cluesTotal })
  end
  -- The breach's people who reached the hall (domain/attack.lua).
  if report.attack and def.attack then
    add(left, "report." .. def.attack.kind .. ".people", { saved = report.attack.saved, total = report.attack.total })
  end

  -- What the Surveyor measured for themself and keeps from the report
  -- (mission 8's old line, domain/suspicion.lua).
  local su = report.suspicion
  if su then
    local stem = "report." .. su.kind .. "."
    add(left, stem .. "heading", nil, nil, "heading")
    for _, o in ipairs(su.observations) do
      add(left, "report.point." .. su.kind, { point = o.pointId, h = o.H, v = o.V, d = o.baselineM, base = o.baseId },
        { class = "plan.class." .. o.class })
    end
    add(left, stem .. "length", { length = su.lengthM, ha = su.landM2 / 10000, houses = su.houses, wells = su.wells })
  end

  add(right, "report.lesson", nil, nil, "heading")
  local c = consequence(report, def, texts)
  add(right, c.key, c.args)
  add(right, consequenceKey(texts, "REFERENCE_BIAS"), { base = def.base.id })
  local pl = report.planning
  if pl and pl.status == "unchosen" then
    -- The candidate the Surveyor left in the register (C2.2).
    add(right, "report.planning.unchosen", { base = pl.chosenBaseId, alt = pl.baseId, altGood = pl.goodCount,
      good = report.goodCount, count = #report.observations,
      altLongest = pl.longestBaselineM, longest = report.longestBaselineM })
  elseif pl then
    add(right, "report.planning", { alt = pl.baseId, altGood = pl.goodCount, altLongest = pl.longestBaselineM,
                                    longest = report.longestBaselineM })
  end
  -- C5.10: mission 5's counterfeit, beaten by the filter, and its planted
  -- spoofer, found and switched off or left broadcasting (domain/spoof.lua).
  local sp = report.spoof
  if sp and sp.spoofer and def.story then
    local kind = def.story.kind
    if sp.locked then add(right, "report." .. kind .. ".spoofed", { misses = sp.misses }) end
    add(right, "report." .. kind .. (sp.spooferFound and ".spoofer" or ".spooferLeft"))
  end
  add(right, "report.closing", nil, nil, "heading")
  add(right, texts.closingKey or "story.closing",
    { length = report.fenceLine and report.fenceLine.lengthM or 0, gender = gender or report.protagonist or "other" })
  -- A special mission's own last line, in the Surveyor's words.
  local own = false
  if texts.storyKey and (report.story or report.attack or report.lastjob) then
    add(right, texts.storyKey, { gender = gender or report.protagonist or "other" })
    own = true
  end
  -- What the open job is worth (domain/lastjob.lua).
  if texts.keepsakeKey and report.lastjob then add(right, texts.keepsakeKey, { n = report.lastjob.edgeRounds }) end
  -- A truth mission's, once every truth site has been seen (domain/truths.lua).
  if texts.truthKey and report.truths and report.truths.all then
    -- With a puzzle, what it means only once the player has worked it out.
    local open = report.truths.puzzle and not report.truths.solved
    add(right, open and texts.truthOpenKey or texts.truthKey, { gender = gender or report.protagonist or "other" })
    own = true
  end
  -- The outsider's, once her talk was finished (domain/outsider.lua).
  if texts.outsiderKey and report.outsider and report.outsider.talked then
    add(right, texts.outsiderKey, { gender = gender or report.protagonist or "other" })
    own = true
  end
  if own and echoKey then add(right, echoKey, { gender = gender or report.protagonist or "other" }) end
  return { title = { key = texts.reportTitleKey or "report.title" }, left = left, right = right }
end

return D
