-- The story stage of a special mission (specs/watchpost.md, mission 5): the
-- crew's bodies found one by one, the drive one of them carries, the video
-- the crew's terminal plays, and the checkpoints between the stages.
-- Pure data and rules; domain/mission.lua calls these from its commands and
-- its update. What the story has shown the Surveyor is knowledge, like a
-- clue: it is kept across a checkpoint's restore.
local S = require("domain.survey")

local St = {}

-- The story state of a definition with a `story` section, else nil.
function St.new(def)
  if not def.story then return nil end
  return { sighted = false, found = {}, foundCount = 0, otherFound = 0, drive = false, playing = false,
           watched = false, checkpoints = {} }
end

local function crewMember(def, id)
  for _, c in ipairs(def.story.crew) do
    if c.id == id then return c end
  end
  return nil
end

-- The HUD line for a body found next. The carrier has its own line, the
-- story's last; the others say the crew's lines in definition order, in the
-- order they are found, so the realisation builds whichever is found first.
function St.lineFor(def, story, id)
  local carrier = def.story.driveCarrierId
  if id == carrier then return carrier end
  local k = 0
  for _, c in ipairs(def.story.crew) do
    if c.id ~= carrier then
      k = k + 1
      if k == story.otherFound + 1 then return c.id end
    end
  end
  return nil
end

-- The first time the Surveyor comes within the discovery radius of a body.
function St.sight(def, story, X, events)
  if story.sighted then return end
  for _, c in ipairs(def.story.crew) do
    if S.distH(X, c.positionM) <= def.story.discoverRadiusM then
      story.sighted = true
      events[#events + 1] = { type = "CREW_SIGHTED", story = def.story.kind, bodyId = c.id }
      return
    end
  end
end

-- E on a body (cmd.targetId) at X. Returns ok, reason.
function St.findBody(def, story, id, X, events)
  local c = crewMember(def, id)
  if not c or S.dist3(X, c.positionM) > def.rover.targetRadiusM then return false, "NO_TARGET" end
  if story.found[c.id] then return false, "ALREADY_RECORDED" end
  local line = St.lineFor(def, story, c.id)
  story.found[c.id] = line
  story.foundCount = story.foundCount + 1
  if c.id ~= def.story.driveCarrierId then story.otherFound = story.otherFound + 1 end
  story.sighted = true
  events[#events + 1] = { type = "BODY_FOUND", story = def.story.kind, bodyId = c.id, lineId = line,
                          n = story.foundCount, total = #def.story.crew }
  if c.id == def.story.driveCarrierId then
    story.drive = true
    events[#events + 1] = { type = "DRIVE_TAKEN", story = def.story.kind, bodyId = c.id }
  end
  return true
end

-- E on the terminal at X: the drive plays, once it has been taken.
function St.play(def, story, X, events)
  if S.dist3(X, def.story.terminalM) > def.rover.targetRadiusM then return false, "NO_TARGET" end
  if not story.drive then return false, "NO_DRIVE" end
  if story.playing then return false, "ALREADY_PLAYING" end
  story.playing = true
  local frames = {}
  for i, f in ipairs(def.story.videoFrames) do frames[i] = f end
  events[#events + 1] = { type = "VIDEO_STARTED", story = def.story.kind, frames = frames, replay = story.watched }
  return true
end

-- The engine reports the video's window closed after its last frame.
function St.ended(def, story, events)
  if not story.playing then return false, "NOT_PLAYING" end
  story.playing = false
  local first = not story.watched
  story.watched = true
  events[#events + 1] = { type = "VIDEO_ENDED", story = def.story.kind, first = first, loreId = def.story.loreId }
  return true
end

-- A video cut short (a knockout or a load) is not watched.
function St.interrupt(def, story, events, cause)
  if story and story.playing then
    story.playing = false
    events[#events + 1] = { type = "VIDEO_INTERRUPTED", story = def.story.kind, cause = cause }
  end
end

-- The story checkpoints due now and not yet made, in definition order:
-- afterPointIds once every one is accepted, afterDrive once the drive is
-- taken. observations: the mission's accepted observations by point ID.
function St.dueCheckpoints(def, story, observations)
  local due = {}
  for _, cp in ipairs(def.story.checkpoints or {}) do
    if not story.checkpoints[cp.id] then
      local ready
      if cp.afterDrive then
        ready = story.drive
      else
        ready = true
        for _, id in ipairs(cp.afterPointIds) do
          if not observations[id] then ready = false end
        end
      end
      if ready then due[#due + 1] = cp.id end
    end
  end
  return due
end

-- The report's story summary.
function St.summary(def, story)
  if not story then return nil end
  return { found = story.foundCount, total = #def.story.crew, drive = story.drive, watched = story.watched }
end

return St
