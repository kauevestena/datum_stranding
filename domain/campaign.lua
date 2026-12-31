-- The campaign (specs/world-and-story.md#campaign): the missions built so far,
-- in order, the White Dovers' basement between them, what each visit
-- reveals, and the campaign record the save keeps beside the mission state.
-- Pure data and rules; the engine adapter draws the basement and loads
-- each mission's definition from domain.fixtures.
local M = require("domain.mission")
local BC = require("domain.basechoice")
local J = require("domain.journal")
local Pz = require("domain.puzzle")
local T = require("domain.teaching")
local U = require("domain.util")

local C = {}

C.SAVE_VERSION = 1
C.TOTAL_MISSIONS = 10

-- The built missions in campaign order. `fixture` names the module under
-- domain.fixtures; the briefing keys are the pack's opening message; `texts`
-- are the debrief's own (domain/debrief.lua): the report's title, the
-- closing message and any lesson worded for this mission's ground.
-- `built = false` lists a mission whose definition exists but whose ground
-- is not in the engine yet: the basement does not hand it over.
C.MISSIONS = {
  { id = "tutorial-01", number = 1, fixture = "tutorial_01", nameKey = "mission.tutorial.name",
    briefingKeys = { "story.briefing.greeting", "story.tutorial.briefing.body" },
    texts = { reportTitleKey = "report.tutorial.title", closingKey = "story.tutorial.closing",
              consequenceKeys = { PATCH_OBSTRUCTION = "report.tutorial.consequence.PATCH_OBSTRUCTION" },
              checkpointKeys = { ENTRY = "save.checkpoint.tutorial.ENTRY",
                                 ACTIVE_BASE = "save.checkpoint.tutorial.ACTIVE_BASE" } } },
  { id = "relay-01", number = 2, fixture = "relay_01", nameKey = "mission.name",
    briefingKeys = { "story.briefing.greeting", "story.briefing.body" },
    texts = { reportTitleKey = "report.title", closingKey = "story.closing" } },
  { id = "quarry-03", number = 3, fixture = "quarry_03", nameKey = "mission.quarry.name",
    briefingKeys = { "story.briefing.greeting", "story.quarry.briefing.body" },
    texts = { reportTitleKey = "report.quarry.title", closingKey = "story.quarry.closing" } },
  { id = "flats-04", number = 4, fixture = "flats_04", nameKey = "mission.flats.name",
    briefingKeys = { "story.briefing.greeting", "story.flats.briefing.body" },
    texts = { reportTitleKey = "report.flats.title", closingKey = "story.flats.closing" } },
  { id = "watchpost-05", number = 5, fixture = "watchpost_05", nameKey = "mission.watchpost.name",
    briefingKeys = { "story.briefing.greeting", "story.watchpost.briefing.body" },
    texts = { reportTitleKey = "report.watchpost.title", closingKey = "story.watchpost.closing",
              storyKey = "report.watchpost.crew",
              checkpointKeys = { ENTRY = "save.checkpoint.watchpost.ENTRY",
                                 ACTIVE_BASE = "save.checkpoint.watchpost.ACTIVE_BASE",
                                 WEST_FENCE = "save.checkpoint.watchpost.WEST_FENCE",
                                 DRIVE = "save.checkpoint.watchpost.DRIVE" } } },
  { id = "orchard-06", number = 6, fixture = "orchard_06", nameKey = "mission.orchard.name",
    briefingKeys = { "story.briefing.greeting", "story.orchard.briefing.body" },
    echo = { choice = "DRIVE", briefing = "story.orchard.briefing.drive" },
    texts = { reportTitleKey = "report.orchard.title", closingKey = "story.orchard.closing",
              truthKey = "report.orchard.truth", outsiderKey = "report.orchard.outsider" } },
  { id = "station-07", number = 7, fixture = "station_07", nameKey = "mission.station.name",
    briefingKeys = { "story.briefing.greeting", "story.station.briefing.body" },
    texts = { reportTitleKey = "report.station.title", closingKey = "story.station.closing",
              truthKey = "report.station.truth", truthOpenKey = "report.station.open" } },
  { id = "boundary-08", number = 8, fixture = "boundary_08", nameKey = "mission.boundary.name",
    briefingKeys = { "story.briefing.greeting", "story.boundary.briefing.body" },
    echo = { choice = "DRIVE", report = "report.boundary.drive" },
    texts = { reportTitleKey = "report.boundary.title", closingKey = "story.boundary.closing",
              truthKey = "report.boundary.truth" } },
  { id = "breach-09", number = 9, fixture = "breach_09", nameKey = "mission.breach.name",
    briefingKeys = { "story.briefing.greeting", "story.breach.briefing.body" },
    echo = { choice = "DRIVE", report = "report.breach.drive" },
    texts = { reportTitleKey = "report.breach.title", closingKey = "story.breach.closing",
              storyKey = "report.breach.rage",
              checkpointKeys = { ENTRY = "save.checkpoint.breach.ENTRY",
                                 ACTIVE_BASE = "save.checkpoint.breach.ACTIVE_BASE",
                                 BREACH = "save.checkpoint.breach.BREACH",
                                 BEACON = "save.checkpoint.breach.BEACON" } } },
  -- C5.5: the final mission (specs/divide.md). It files no report: it ends
  -- with Kauê's last account and the game's last frame (endKey). Built and
  -- handed over after the breach since C5.9; its ENDED checkpoint is the
  -- save made once the campaign is over (C.finish), whose load goes to the
  -- title screen.
  { id = "divide-10", number = 10, fixture = "divide_10", nameKey = "mission.divide.name",
    briefingKeys = { "story.briefing.greeting", "story.divide.briefing.body" },
    echo = { choice = "DRIVE", account = "story.divide.account.drive" },
    -- After the account's page on the raid, one on each outsider met (C6.5).
    raidPage = 8,
    texts = { endKey = "story.divide.end",
              checkpointKeys = { ENTRY = "save.checkpoint.divide.ENTRY",
                                 ACTIVE_BASE = "save.checkpoint.divide.ACTIVE_BASE",
                                 KAUE = "save.checkpoint.divide.KAUE",
                                 SHIELD = "save.checkpoint.divide.SHIELD",
                                 ENDED = "save.checkpoint.divide.ENDED" } } },
}

-- The optional jobs beside the ten missions (C7.7, specs/sawmill.md#in-the-campaign).
-- `after`: the visits whose register offers it, until it is closed. The stairs
-- go to it when it is picked; its debrief ends on the same visit, so nothing
-- of the campaign's course depends on it. What closing it is worth is its
-- definition's (domain/lastjob.lua): a lore entry, and bullets at the start of
-- every mission after it. noteKey: what its line on the register adds.
C.SIDE = {
  { id = "sawmill-11", fixture = "sawmill_11", nameKey = "mission.sawmill.name", noteKey = "register.side",
    after = { "station-07", "boundary-08" },
    briefingKeys = { "story.briefing.greeting", "story.sawmill.briefing.body" },
    texts = { reportTitleKey = "report.sawmill.title", closingKey = "story.sawmill.closing",
              storyKey = "report.sawmill.story", keepsakeKey = "report.sawmill.keepsake" } },
}

-- What the basement visit after each mission reveals, in journal order
-- (strings lore.<ID>.title and lore.<ID>.text). The first visit gives only
-- what survivors already share: never the Waking's cause, why sunlight
-- works, the Surveyor's name or Kauê.
C.LORE = {
  ["tutorial-01"] = { "WAKING", "SUNLIGHT", "CARBOLIFE", "WIRE", "NO_NAMES", "SURVEYORS", "TWILIGHT", "SKY_15" },
  ["relay-01"] = { "SKY_14" },
  ["quarry-03"] = { "RHINOCEROS", "SKY_13" },
  ["flats-04"] = { "SKY_12" },
  ["watchpost-05"] = { "FLASH_DRIVE" },
  ["orchard-06"] = { "OUTSIDERS" },
  ["station-07"] = { "STATION_RECORDS", "UNCLES_JOB" },
  ["boundary-08"] = { "OLD_LINES" },
  ["breach-09"] = { "THE_BREACH" },
  -- The final mission has no basement after it: its account is the revelation.
  ["divide-10"] = {},
}

-- What the Surveyor decides in the basement (C6.4, specs/basement.md#the-flash-drive):
-- once, on the visit after `missionId`, before the stairs go up. `options` in
-- the window's order (strings choice.<ID>.<OPTION>); each adds its own lore
-- entry. The campaign's course is the same whatever is chosen: a later
-- mission's `echo` (C.MISSIONS) names the texts that remember it, by place
-- (briefing, report, account), as a stem the option's name completes.
-- `default`: a campaign past that visit with nothing decided (a save from
-- before the choice, or the playtest package taken up later).
C.CHOICES = {
  { id = "DRIVE", missionId = "watchpost-05", options = { "GIVEN", "KEPT" }, default = "KEPT",
    lore = { GIVEN = "DRIVE_GIVEN", KEPT = "DRIVE_KEPT" } },
}

-- ENDED: the final mission's account is over, and the campaign with it
-- (C.finish); a load of it goes to the title screen.
C.STAGES = { MISSION = true, BASEMENT = true, ENDED = true }

local function fixtureOf(entry) return require("domain.fixtures." .. entry.fixture) end

local function indexOf(missionId)
  for i, m in ipairs(C.MISSIONS) do
    if m.id == missionId then return i end
  end
  return nil
end

local function sideOf(id)
  for _, s in ipairs(C.SIDE) do
    if s.id == id then return s end
  end
  return nil
end

-- The entry of a mission or of an optional job, by its id; nil for an unknown id.
function C.entry(id)
  local i = indexOf(id)
  return i and C.MISSIONS[i] or sideOf(id)
end

local function appendUnique(list, ids)
  local have, added = {}, {}
  for _, id in ipairs(list) do have[id] = true end
  for _, id in ipairs(ids) do
    if not have[id] then
      have[id] = true
      list[#list + 1] = id
      added[#added + 1] = id
    end
  end
  return added
end

local function choiceBy(field, value)
  for _, ch in ipairs(C.CHOICES) do
    if ch[field] == value then return ch end
  end
  return nil
end

local function isOption(ch, option)
  for _, o in ipairs(ch.options) do if o == option then return true end end
  return false
end

-- opts.startMissionId: begin at a later built mission (the standalone Relay
-- Valley slice); nothing earlier counts as revealed. opts.protagonist and
-- opts.difficulty carry into every mission started from this campaign.
-- opts.resume, with a start mission: the campaign begun at mission 1 and now
-- there (the playtest package): the earlier visits' lore and theory panels
-- are known, and every report goes home to the basement. The missions passed
-- over have no report, so they are not in `completed`.
-- An optional job as the start mission: going on, from the first visit that offers it.
function C.new(opts)
  opts = opts or {}
  local index = 1
  local side = opts.startMissionId and sideOf(opts.startMissionId)
  if opts.startMissionId then
    index = assert(indexOf(side and side.after[1] or opts.startMissionId), "unknown mission " .. tostring(opts.startMissionId))
  end
  local lore, theory, choices = {}, {}, {}
  if opts.resume then
    for i = 1, side and index or index - 1 do
      appendUnique(lore, C.LORE[C.MISSIONS[i].id] or {})
      local ch = choiceBy("missionId", C.MISSIONS[i].id)
      if ch then
        choices[ch.id] = ch.default
        appendUnique(lore, { ch.lore[ch.default] })
      end
      local ids = {}
      for _, p in ipairs(T.panels(fixtureOf(C.MISSIONS[i]))) do ids[#ids + 1] = p.id end
      appendUnique(theory, ids)
    end
  end
  return {
    saveVersion = C.SAVE_VERSION,
    missionIndex = index,
    startIndex = opts.resume and 1 or index,
    stage = "MISSION",
    visits = opts.resume and (side and index or index - 1) or 0,
    completed = {},
    bases = {},
    choices = choices,
    -- C6.6: the truths whose records have been put together, by lore ID.
    solved = {},
    -- C7.7: the optional job picked at the register, the one going on, and
    -- the record of each one closed.
    side = { going = side and side.id or nil, closed = {} },
    lore = lore,
    theory = theory,
    protagonist = opts.protagonist,
    difficulty = opts.difficulty,
  }
end

function C.current(camp)
  return camp.side and camp.side.going and sideOf(camp.side.going) or C.MISSIONS[camp.missionIndex]
end

-- A mission's name key, by its id (the map window's title); nil for an
-- unknown id.
function C.nameKey(missionId)
  local e = C.entry(missionId)
  return e and e.nameKey or nil
end

-- The next commission: the next mission, if it is built.
function C.next(camp)
  local m = C.MISSIONS[camp.missionIndex + 1]
  if m and m.built == false then return nil end
  return m
end

-- The optional job on this visit's register, and whether its line is struck
-- through already; nil on the other visits.
local function sideHere(camp)
  local visit = C.MISSIONS[camp.missionIndex].id
  for _, s in ipairs(C.SIDE) do
    for _, id in ipairs(s.after) do
      local closed = camp.side.closed[s.id]
      -- Closed on the visit after mission 7, it is not on the next one's.
      if id == visit and (not closed or closed.visitOf == visit) then return s, closed ~= nil end
    end
  end
  return nil
end

-- Pick the next commission at the register: the next mission, or the optional
-- job while its line is open. The pick can be changed until the Surveyor leaves.
function C.pick(camp, missionId)
  if camp.stage ~= "BASEMENT" then return { ok = false, reason = "WRONG_STAGE", events = {} } end
  local nxt = C.next(camp)
  local side, closed = sideHere(camp)
  if nxt and missionId == nxt.id then
    camp.side.picked = nil
  elseif side and missionId == side.id then
    if closed then return { ok = false, reason = "ALREADY_CLOSED", events = {} } end
    camp.side.picked = side.id
  else
    return { ok = false, reason = "NOT_OFFERED", events = {} }
  end
  return { ok = true, events = { { type = "COMMISSION_PICKED", missionId = missionId } } }
end

-- The bullets that the jobs closed put in the pack at the start of every
-- mission after them.
function C.extraRounds(camp)
  local n = 0
  for id in pairs(camp.side and camp.side.closed or {}) do
    local def = fixtureOf(sideOf(id))
    n = n + (def.lastjob and def.lastjob.edgeRounds or 0)
  end
  return n
end

-- The current mission's definition, run from the base mark chosen for it
-- (C2.2, specs/quarry.md#the-choice-of-base) when it offers a choice.
function C.definition(camp)
  local entry = C.current(camp)
  local def = fixtureOf(entry)
  local chosen = camp.bases and camp.bases[entry.id]
  if chosen and BC.offersChoice(def) then return (BC.apply(def, chosen)) end
  return def
end

-- The base mark chosen for mission `missionId`, or nil.
function C.chosenBase(camp, missionId) return camp.bases and camp.bases[missionId] end

-- In the basement, choose the base mark of the next commission. Refused
-- outside the basement, when the next mission offers no choice, or for a
-- mark it does not list. The choice can be changed until the Surveyor
-- leaves; it is kept with the campaign, so a reload keeps it.
function C.chooseBase(camp, baseId)
  if camp.stage ~= "BASEMENT" then return { ok = false, reason = "WRONG_STAGE", events = {} } end
  local nxt = C.next(camp)
  if not nxt then return { ok = false, reason = "NOT_BUILT", events = {} } end
  local def = fixtureOf(nxt)
  if not BC.offersChoice(def) then return { ok = false, reason = "NO_CHOICE", events = {} } end
  if not BC.find(def, baseId) then return { ok = false, reason = "UNKNOWN_BASE", events = {} } end
  camp.bases = camp.bases or {}
  camp.bases[nxt.id] = baseId
  return { ok = true, events = { { type = "BASE_CHOSEN", missionId = nxt.id, baseId = baseId } } }
end

-- What the Surveyor has still to decide on this visit (C.CHOICES), or nil.
function C.pending(camp)
  if camp.stage ~= "BASEMENT" then return nil end
  local ch = choiceBy("missionId", C.current(camp).id)
  if not ch or (camp.choices and camp.choices[ch.id]) then return nil end
  return ch
end

-- Decide it: once, for good. Its lore entry is revealed.
function C.decide(camp, choiceId, option)
  if camp.stage ~= "BASEMENT" then return { ok = false, reason = "WRONG_STAGE", events = {} } end
  if camp.choices and camp.choices[choiceId] then return { ok = false, reason = "ALREADY_DECIDED", events = {} } end
  local ch = C.pending(camp)
  if not ch or ch.id ~= choiceId then return { ok = false, reason = "NO_CHOICE", events = {} } end
  if not isOption(ch, option) then return { ok = false, reason = "UNKNOWN_OPTION", events = {} } end
  camp.choices = camp.choices or {}
  camp.choices[choiceId] = option
  return { ok = true, events = {
    { type = "CHOICE_MADE", choiceId = choiceId, option = option },
    { type = "LORE_REVEALED", ids = appendUnique(camp.lore, { ch.lore[option] }) },
  } }
end

-- The text of mission `missionId` that remembers a choice, at `where`
-- (briefing, report or account); nil when it has none there, or when nothing
-- was decided (a mission run on its own).
function C.echo(camp, missionId, where)
  local i = indexOf(missionId)
  local e = i and C.MISSIONS[i].echo
  local option = e and camp.choices and camp.choices[e.choice]
  return e and e[where] and option and (e[where] .. "." .. option) or nil
end

-- A mission's opening message in this campaign.
function C.briefingKeys(camp, missionId)
  local entry = C.entry(missionId)
  if not entry then return nil end
  local keys = U.deepcopy(entry.briefingKeys)
  keys[#keys + 1] = C.echo(camp, missionId, "briefing")
  return keys
end

-- The outsiders whose talk the Surveyor finished, in mission order (the
-- reports the campaign keeps; domain/outsider.lua).
function C.outsidersMet(camp)
  local out = {}
  for _, c in ipairs(camp.completed or {}) do
    local ou = c.report and c.report.outsider
    if ou and ou.talked then out[#out + 1] = ou.id end
  end
  return out
end

-- The pages of the final mission's account, as text keys: its own (n of
-- them, <stem>.1 .. n), after the one on the raid one for each outsider met,
-- and before the last the one on what the Surveyor did.
function C.accountKeys(camp, missionId, n)
  local out = {}
  local i = indexOf(missionId)
  local raidPage = i and C.MISSIONS[i].raidPage
  for k = 1, n do
    if k == n then out[#out + 1] = C.echo(camp, missionId, "account") end
    out[#out + 1] = "story.divide.account." .. k
    if k == raidPage then
      for _, id in ipairs(C.outsidersMet(camp)) do out[#out + 1] = "story.divide.account.outsider." .. id end
    end
  end
  return out
end

-- A fresh mission state for the current mission, with the campaign's
-- protagonist and level.
function C.startMission(camp)
  if camp.stage ~= "MISSION" then return nil, "WRONG_STAGE" end
  local def = C.definition(camp)
  local state = M.new(def, { difficulty = camp.difficulty, extraRounds = C.extraRounds(camp) })
  state.protagonist = camp.protagonist
  return state, def
end

-- Record theory panels the player has seen (domain.teaching), so the
-- journal keeps them in later missions. Returns the newly added IDs.
function C.noteTheory(camp, ids)
  return appendUnique(camp.theory, ids or {})
end

-- Delivery of the finished mission: the report is kept, the Surveyor goes
-- down to the basement and its lore is revealed. A repeat is refused, so
-- a reload or a second input cannot deliver twice.
function C.deliver(camp, state)
  local current = C.current(camp)
  if camp.stage ~= "MISSION" then return { ok = false, reason = "ALREADY_DELIVERED", events = {} } end
  if type(state) ~= "table" or state.missionId ~= current.id then
    return { ok = false, reason = "WRONG_MISSION", events = {} }
  end
  if not state.progression or not state.report then
    return { ok = false, reason = "NOT_COMPLETE", events = {} }
  end
  local record = {
    missionId = current.id,
    report = U.deepcopy(state.report),
    difficulty = state.difficulty,
    incapacitations = state.incapacitations,
  }
  camp.difficulty = state.difficulty
  camp.protagonist = camp.protagonist or state.protagonist
  camp.stage = "BASEMENT"
  if camp.side.going then
    -- An optional job: its line is struck through, and the visit is the one it was taken on.
    record.visitOf = C.MISSIONS[camp.missionIndex].id
    camp.side.closed[current.id], camp.side.going = record, nil
    local lj = state.report.lastjob
    return { ok = true, events = {
      { type = "BASEMENT_ENTERED", visit = camp.visits, missionId = current.id },
      { type = "LORE_REVEALED", ids = appendUnique(camp.lore, { lj and lj.loreId }) },
    } }
  end
  camp.completed[#camp.completed + 1] = record
  camp.visits = camp.visits + 1
  local ids = U.deepcopy(C.LORE[current.id] or {})
  -- C5.10: mission 5's planted spoofer, when found, adds its own entry.
  local sp = state.report.spoof
  if sp and sp.spooferFound and sp.loreId then ids[#ids + 1] = sp.loreId end
  -- C6.5: and mission 6's outsider, when they spoke, hers.
  local ou = state.report.outsider
  if ou and ou.talked and ou.loreId then ids[#ids + 1] = ou.loreId end
  -- C6.6: and the records put together during the mission stay so.
  local tr = state.report.truths
  if tr and tr.solved then camp.solved[tr.loreId] = true end
  local revealed = appendUnique(camp.lore, ids)
  return { ok = true, events = {
    { type = "BASEMENT_ENTERED", visit = camp.visits, missionId = current.id },
    { type = "LORE_REVEALED", ids = revealed },
  } }
end

-- C6.6: the records of a mission already delivered put in `order`
-- (domain/puzzle.lua), in the basement or during a later mission: the lore
-- entry says what they mean from then on.
function C.solve(camp, loreId, order)
  local def = Pz.forLore(loreId)
  local known = false
  for _, id in ipairs(camp.lore) do if id == loreId then known = true end end
  if not def or not known then return { ok = false, reason = "NOT_OFFERED", events = {} } end
  if camp.solved[loreId] then return { ok = false, reason = "ALREADY_SOLVED", events = {} } end
  if not Pz.isRight(def, order) then return { ok = false, reason = "WRONG_ORDER", events = {} } end
  camp.solved[loreId] = true
  return { ok = true, events = { { type = "PUZZLE_SOLVED", truth = def.truths.kind, loreId = loreId } } }
end

-- The end of the final mission (specs/divide.md): once Kauê's account is
-- over (the mission's FINALE phase), the campaign ends. It files no report;
-- the record keeps the missions delivered, the finale and the level. A
-- repeat is refused.
function C.finish(camp, state)
  local current = C.current(camp)
  if camp.stage ~= "MISSION" then return { ok = false, reason = "ALREADY_DELIVERED", events = {} } end
  if type(state) ~= "table" or state.missionId ~= current.id then
    return { ok = false, reason = "WRONG_MISSION", events = {} }
  end
  if state.phase ~= "FINALE" or not state.finale then return { ok = false, reason = "NOT_COMPLETE", events = {} } end
  camp.completed[#camp.completed + 1] = {
    missionId = current.id,
    finale = U.deepcopy(state.finale),
    difficulty = state.difficulty,
    incapacitations = state.incapacitations,
  }
  camp.difficulty = state.difficulty
  camp.protagonist = camp.protagonist or state.protagonist
  camp.stage = "ENDED"
  return { ok = true, events = { { type = "CAMPAIGN_ENDED", missionId = current.id, missions = #camp.completed } } }
end

-- Whether filing the current mission's report takes the Surveyor home to
-- the basement once its debrief is read (C2.3b): every mission after the
-- first, in a campaign begun at mission 1. Mission 1 goes down by the hatch
-- in the home field; a standalone slice (begun later) ends at its report.
function C.returnsHome(camp)
  return camp.stage == "MISSION" and (camp.startIndex or 1) == 1 and (camp.missionIndex > 1 or camp.side.going ~= nil)
end

-- What the basement shows on this visit: the mission just delivered with its
-- report, the lore revealed now, and the next commission if it is built.
function C.basement(camp)
  if camp.stage ~= "BASEMENT" then return nil end
  -- The visit's mission; it has no report when the campaign was taken up at an optional job after it.
  local last, delivered = camp.completed[#camp.completed], C.MISSIONS[camp.missionIndex].id
  local nxt = C.next(camp)
  local choice = nil
  if nxt and BC.offersChoice(fixtureOf(nxt)) then choice = BC.compare(fixtureOf(nxt)) end
  local side, closed = sideHere(camp)
  -- The commission the stairs go to: the optional job when it was picked.
  local going = camp.side.picked and sideOf(camp.side.picked) or nxt
  return {
    visit = camp.visits,
    delivered = delivered,
    report = last and last.report or nil,
    revealed = U.deepcopy(C.LORE[delivered] or {}),
    nextMission = nxt and nxt.id or nil,
    nextNameKey = nxt and nxt.nameKey or nil,
    nextBriefingKeys = nxt and C.briefingKeys(camp, nxt.id) or nil,
    -- The optional job on this visit's register, if there is one, and what
    -- the stairs go to now.
    side = side and { missionId = side.id, nameKey = side.nameKey, noteKey = side.noteKey, closed = closed } or nil,
    commission = going and { missionId = going.id, nameKey = going.nameKey, briefingKeys = C.briefingKeys(camp, going.id) } or nil,
    -- What is to be decided first (C.CHOICES): { id, options }.
    pending = C.pending(camp) and { id = C.pending(camp).id, options = U.deepcopy(C.pending(camp).options) } or nil,
    -- The candidate base marks of the next commission, compared, when it
    -- offers a choice (BC.compare), and the one chosen so far.
    choice = choice,
    chosenBaseId = nxt and C.chosenBase(camp, nxt.id) or nil,
    reason = (not nxt) and "NOT_BUILT" or nil,
  }
end

-- Leave the basement for the next commission.
function C.leaveBasement(camp)
  if camp.stage ~= "BASEMENT" then return { ok = false, reason = "WRONG_STAGE", events = {} } end
  local nxt = C.next(camp)
  if C.pending(camp) then return { ok = false, reason = "DECIDE_FIRST", events = {} } end
  if camp.side.picked then
    camp.side.going, camp.side.picked = camp.side.picked, nil
    camp.stage = "MISSION"
    return { ok = true, events = { { type = "MISSION_STARTED", missionId = camp.side.going, side = true } } }
  end
  if not nxt then return { ok = false, reason = "NOT_BUILT", events = {} } end
  if BC.offersChoice(fixtureOf(nxt)) and not C.chosenBase(camp, nxt.id) then
    return { ok = false, reason = "CHOOSE_BASE", events = {} }
  end
  camp.missionIndex = camp.missionIndex + 1
  camp.stage = "MISSION"
  return { ok = true, events = { { type = "MISSION_STARTED", missionId = nxt.id, number = nxt.number,
                                   baseId = C.chosenBase(camp, nxt.id) } } }
end

-- The campaign journal: the revealed lore in order, then the theory panels
-- seen, then the sample reports of the missions reached.
function C.journal(camp)
  local out = {}
  for _, id in ipairs(camp.lore) do
    local e = J.lore(id, camp.solved)
    out[#out + 1] = { id = e.id, titleKey = e.titleKey, textKeys = e.textKeys }
  end
  for _, id in ipairs(camp.theory) do
    out[#out + 1] = { id = "theory." .. id, titleKey = "theory." .. id .. ".title",
                      textKeys = { "theory." .. id .. ".real", "theory." .. id .. ".fiction", "theory." .. id .. ".sources" } }
  end
  -- Sample reports of the missions this campaign has reached.
  for i = camp.startIndex or 1, camp.missionIndex do
    local def = require("domain.fixtures." .. C.MISSIONS[i].fixture)
    if def.teaching and def.teaching.sampleReport then
      local key = "report.sample." .. def.teaching.sampleReport
      out[#out + 1] = { id = key, titleKey = key .. ".title", textKeys = { key .. ".body" } }
    end
  end
  return out
end

function C.save(camp)
  local data = U.deepcopy(camp)
  data.saveVersion = C.SAVE_VERSION
  return data
end

-- Load a campaign record: an unknown version, stage or mission is refused
-- and the data left untouched.
function C.load(data)
  if type(data) ~= "table" or data.saveVersion ~= C.SAVE_VERSION then return nil, "UNSUPPORTED_SAVE" end
  if not C.STAGES[data.stage] or not C.MISSIONS[data.missionIndex] then return nil, "UNSUPPORTED_SAVE" end
  for _, c in ipairs(data.completed or {}) do
    if not indexOf(c.missionId) then return nil, "UNSUPPORTED_SAVE" end
  end
  for missionId, baseId in pairs(data.bases or {}) do
    local i = indexOf(missionId)
    if not i or not BC.find(fixtureOf(C.MISSIONS[i]), baseId) then return nil, "UNSUPPORTED_SAVE" end
  end
  -- C7.7: a save from before the optional job has none, taken or closed.
  local side = data.side or {}
  if side.going and not sideOf(side.going) or side.picked and not sideOf(side.picked) then return nil, "UNSUPPORTED_SAVE" end
  for id in pairs(side.closed or {}) do
    if not sideOf(id) then return nil, "UNSUPPORTED_SAVE" end
  end
  for id, option in pairs(data.choices or {}) do
    local ch = choiceBy("id", id)
    if not ch or not isOption(ch, option) then return nil, "UNSUPPORTED_SAVE" end
  end
  local camp = U.deepcopy(data)
  camp.choices = camp.choices or {}
  camp.completed = camp.completed or {}
  camp.bases = camp.bases or {}
  camp.lore = camp.lore or {}
  camp.side = camp.side or {}
  camp.side.closed = camp.side.closed or {}
  -- A save from before C6.6 has read the records' conclusion already.
  if not camp.solved then
    camp.solved = {}
    for _, id in ipairs(camp.lore) do if Pz.forLore(id) then camp.solved[id] = true end end
  end
  camp.theory = camp.theory or {}
  camp.visits = camp.visits or #camp.completed
  camp.startIndex = camp.startIndex or 1
  -- A save from before a choice, already past its visit.
  for _, ch in ipairs(C.CHOICES) do
    local i = indexOf(ch.missionId)
    if not camp.choices[ch.id] and camp.startIndex <= i and camp.missionIndex > i then
      camp.choices[ch.id] = ch.default
      appendUnique(camp.lore, { ch.lore[ch.default] })
    end
  end
  return camp
end

return C
