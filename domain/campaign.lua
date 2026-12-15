-- The campaign (specs/world-and-story.md#campaign): the missions built so far,
-- in order, the White Dovers' basement between them, what each visit
-- reveals, and the campaign record the save keeps beside the mission state.
-- Pure data and rules; the engine adapter draws the basement and loads
-- each mission's definition from domain.fixtures.
local M = require("domain.mission")
local U = require("domain.util")

local C = {}

C.SAVE_VERSION = 1
C.TOTAL_MISSIONS = 10

-- The built missions in campaign order. `fixture` names the module under
-- domain.fixtures; the briefing keys are the pack's opening message; `texts`
-- are the debrief's own (domain/debrief.lua): the report's title, the
-- closing message and any lesson worded for this mission's ground.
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
}

-- What the basement visit after each mission reveals, in journal order
-- (strings lore.<ID>.title and lore.<ID>.text). The first visit gives only
-- what survivors already share: never the Waking's cause, why sunlight
-- works, the Surveyor's name or Kauê.
C.LORE = {
  ["tutorial-01"] = { "WAKING", "SUNLIGHT", "CARBOLIFE", "WIRE", "NO_NAMES", "SURVEYORS", "TWILIGHT" },
  ["relay-01"] = {},
}

C.STAGES = { MISSION = true, BASEMENT = true }

local function indexOf(missionId)
  for i, m in ipairs(C.MISSIONS) do
    if m.id == missionId then return i end
  end
  return nil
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

-- opts.startMissionId: begin at a later built mission (the standalone Relay
-- Valley slice); nothing earlier counts as revealed. opts.protagonist and
-- opts.difficulty carry into every mission started from this campaign.
function C.new(opts)
  opts = opts or {}
  local index = 1
  if opts.startMissionId then
    index = assert(indexOf(opts.startMissionId), "unknown mission " .. tostring(opts.startMissionId))
  end
  return {
    saveVersion = C.SAVE_VERSION,
    missionIndex = index,
    startIndex = index,
    stage = "MISSION",
    visits = 0,
    completed = {},
    lore = {},
    theory = {},
    protagonist = opts.protagonist,
    difficulty = opts.difficulty,
  }
end

function C.current(camp) return C.MISSIONS[camp.missionIndex] end

function C.next(camp) return C.MISSIONS[camp.missionIndex + 1] end

-- The current mission's definition.
function C.definition(camp)
  return require("domain.fixtures." .. C.current(camp).fixture)
end

-- A fresh mission state for the current mission, with the campaign's
-- protagonist and level.
function C.startMission(camp)
  if camp.stage ~= "MISSION" then return nil, "WRONG_STAGE" end
  local def = C.definition(camp)
  local state = M.new(def, { difficulty = camp.difficulty })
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
  camp.completed[#camp.completed + 1] = {
    missionId = current.id,
    report = U.deepcopy(state.report),
    difficulty = state.difficulty,
    incapacitations = state.incapacitations,
  }
  camp.difficulty = state.difficulty
  camp.protagonist = camp.protagonist or state.protagonist
  camp.stage = "BASEMENT"
  camp.visits = camp.visits + 1
  local revealed = appendUnique(camp.lore, C.LORE[current.id] or {})
  return { ok = true, events = {
    { type = "BASEMENT_ENTERED", visit = camp.visits, missionId = current.id },
    { type = "LORE_REVEALED", ids = revealed },
  } }
end

-- What the basement shows on this visit: the mission just delivered with its
-- report, the lore revealed now, and the next commission if it is built.
function C.basement(camp)
  if camp.stage ~= "BASEMENT" then return nil end
  local last = camp.completed[#camp.completed]
  local nxt = C.next(camp)
  return {
    visit = camp.visits,
    delivered = last.missionId,
    report = last.report,
    revealed = U.deepcopy(C.LORE[last.missionId] or {}),
    nextMission = nxt and nxt.id or nil,
    nextNameKey = nxt and nxt.nameKey or nil,
    nextBriefingKeys = nxt and U.deepcopy(nxt.briefingKeys) or nil,
    reason = (not nxt) and "NOT_BUILT" or nil,
  }
end

-- Leave the basement for the next commission.
function C.leaveBasement(camp)
  if camp.stage ~= "BASEMENT" then return { ok = false, reason = "WRONG_STAGE", events = {} } end
  local nxt = C.next(camp)
  if not nxt then return { ok = false, reason = "NOT_BUILT", events = {} } end
  camp.missionIndex = camp.missionIndex + 1
  camp.stage = "MISSION"
  return { ok = true, events = { { type = "MISSION_STARTED", missionId = nxt.id, number = nxt.number } } }
end

-- The campaign journal: the revealed lore in order, then the theory panels
-- seen, then the sample reports of the missions reached.
function C.journal(camp)
  local out = {}
  for _, id in ipairs(camp.lore) do
    out[#out + 1] = { id = "lore." .. id, titleKey = "lore." .. id .. ".title", textKeys = { "lore." .. id .. ".text" } }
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
  local camp = U.deepcopy(data)
  camp.completed = camp.completed or {}
  camp.lore = camp.lore or {}
  camp.theory = camp.theory or {}
  camp.visits = camp.visits or #camp.completed
  camp.startIndex = camp.startIndex or 1
  return camp
end

return C
