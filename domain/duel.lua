-- The duel of the final mission (specs/divide.md, mission 10): once given
-- points are accepted his shield's spoofer takes the fix (domain/spoof.lua);
-- when the Surveyor's filter locks, its jammer drowns every signal, the
-- satellites falling to none; a few seconds after the jam's lesson Kauê
-- comes. He talks, blocks every round and bashes while the shield holds, facão
-- strikes break it, then hits wound him; he falls, the Surveyor kneels by
-- him for his account, and the game ends. Pure data and rules;
-- domain/mission.lua calls these from its commands and its update. The
-- engine tells the domain where Kauê is in each update and reports the
-- Surveyor's hits on him. Du.step is Kauê's own conduct, which the engine's
-- script for him runs each frame, as creatures run domain/creature.lua.
local S = require("domain.survey")

local Du = {}

-- Within this horizontal distance (m) of a goal, Kauê has reached it.
Du.ARRIVE_M = 1.0

-- The duel's numbers on a level.
function Du.level(def, level)
  return def.duel.levels[level] or def.duel.levels[def.encounter.defaultDifficulty]
end

-- The duel state of a definition with a `duel` section, else nil.
--   spoofed   afterPointIds accepted: the spoof has been started
--   jamStarted the filter locked: the jam holds the whole divide until the break
--   jamClock  seconds of the jam's lesson so far
--   jamSeen   the satellites are down to none (KAUE_JAMMED, its line shown)
--   revealClock seconds since then, until he comes
--   came      Kauê has come, revealSeconds after the jam's lesson
--   jamming   the jam holds the Surveyor now (the last update's reading)
--   broken    his shield is broken
--   strikes   facão strikes on the shield so far
--   wounds    damage taken once the shield is broken
--   down      he has fallen, mortally wounded
--   kneeled   the Surveyor kneels by him and his account is open
--   ended     his account is over and he has died: the game's end
--   line      the last of duel.lineIds he said (0: none yet)
--   closeUp   his first line's close-up has been shown: once a mission, whatever is restored
function Du.new(def)
  if not def.duel then return nil end
  return { spoofed = false, jamStarted = false, jamClock = 0, jamSeen = false, revealClock = 0,
           came = false, jamming = false, broken = false, strikes = 0, wounds = 0,
           down = false, kneeled = false, ended = false, line = 0, speakClock = 0, closeUp = false,
           checkpoints = {} }
end

local function copy3(X) return { X[1], X[2], X[3] or 0 } end

-- Once every point of afterPointIds is accepted, the spoof is due: true
-- when it is due now (domain/mission.lua starts it, domain/spoof.lua).
-- observations: the mission's accepted observations by ID.
function Du.afterObservation(def, du, observations, events)
  if du.spoofed or du.came then return false end
  for _, id in ipairs(def.duel.afterPointIds) do
    if not observations[id] then return false end
  end
  du.spoofed = true
  return true
end

-- The filter has locked (FILTER_LOCKED): at once the jam drowns every
-- signal, and its lesson begins, the satellites falling to none.
function Du.filterLocked(def, du, events)
  if du.jamStarted then return false end
  du.jamStarted, du.jamClock = true, 0
  events[#events + 1] = { type = "JAM_STARTED", duel = def.duel.kind, satellites = def.duel.jam.satellites }
  return true
end

-- Whether the jam holds the Surveyor: from the filter's lock until the
-- shield breaks, anywhere on the divide (his shield's jammer covers the
-- crest). The refuge does not keep it off: he is a man, not a creature.
function Du.jammed(def, du)
  return du.jamStarted and not du.broken
end

-- The satellites the pack tracks while the jam holds: from duel.jam's
-- count down to none over its lesson. nil when no jam holds.
function Du.satellites(def, du)
  if not du or not Du.jammed(def, du) then return nil end
  local j = def.duel.jam
  local left = 1 - du.jamClock / j.lessonSeconds
  if left <= 1e-9 then return 0 end
  return math.ceil(j.satellites * left - 1e-9)
end

-- One update at X, dt seconds on, with Kauê at kaueX. The jam's lesson runs
-- to none (KAUE_JAMMED, its line; the JAMMING panel's trigger, and where the
-- engine puts him, behind the panel, already on his way); then, after
-- revealSeconds of running time (the panel pauses the game, so they count
-- from its close), he comes (KAUE_CAME, DUEL_OBJECTIVE). Within
-- speakRadiusM, until he falls, he says the next of his lines every
-- speakSeconds, the first at once, in order and then from the start again.
-- The mission's first line of all carries closeUp, the seconds the camera
-- shows his face (scripts/datum/closeup.lua).
-- Returns whether the jam holds now.
function Du.update(def, du, dt, X, kaueX, events)
  local d = def.duel
  if du.ended then
    du.jamming = false
    return false
  end
  local jam = Du.jammed(def, du)
  du.jamming = jam
  if jam and not du.jamSeen then
    du.jamClock = du.jamClock + dt
    if du.jamClock >= d.jam.lessonSeconds - 1e-9 then
      du.jamSeen, du.revealClock = true, 0
      events[#events + 1] = { type = "KAUE_JAMMED", duel = d.kind, atM = Du.comingPoint(def, X) }
    end
  elseif du.jamSeen and not du.came then
    du.revealClock = du.revealClock + dt
    if du.revealClock >= d.revealSeconds - 1e-9 then
      du.came = true
      events[#events + 1] = { type = "KAUE_CAME", duel = d.kind, atM = kaueX and copy3(kaueX) or Du.comingPoint(def, X) }
      events[#events + 1] = { type = "DUEL_OBJECTIVE", duel = d.kind }
    end
  end
  if not du.came then return jam end
  if not du.down and kaueX and S.distH(X, kaueX) <= d.speakRadiusM then
    du.speakClock = du.speakClock + dt
    if du.line == 0 or du.speakClock >= d.speakSeconds then
      du.line = du.line % #d.lineIds + 1
      du.speakClock = 0
      events[#events + 1] = { type = "KAUE_SPOKE", duel = d.kind, lineId = d.lineIds[du.line],
                              closeUp = not du.closeUp and d.closeUpSeconds or nil }
      du.closeUp = true
    end
  end
  return jam
end

-- The engine reports a hit of the Surveyor's on Kauê, with the tool
-- ("pistol" or "facao"), on a level. While the shield holds, a round is
-- blocked and a facão strike counts; at the level's shieldStrikes the shield
-- breaks, the jam ends, and he cries out the Surveyor's name. After that,
-- each hit takes its damage from his health; at none he falls, once.
-- Returns ok, reason.
function Du.hit(def, du, level, tool, events)
  local d = def.duel
  if not du.came or du.down or (tool ~= "pistol" and tool ~= "facao") then return false, "NO_TARGET" end
  local lv = Du.level(def, level)
  if not du.broken then
    if tool == "pistol" then
      events[#events + 1] = { type = "KAUE_BLOCKED", duel = d.kind }
      return true
    end
    du.strikes = du.strikes + 1
    events[#events + 1] = { type = "SHIELD_STRUCK", duel = d.kind, strikes = du.strikes, of = lv.shieldStrikes }
    if du.strikes >= lv.shieldStrikes then
      du.broken = true
      du.jamming = false
      events[#events + 1] = { type = "SHIELD_BROKEN", duel = d.kind }
      events[#events + 1] = { type = "NAME_SPOKEN", duel = d.kind }
      events[#events + 1] = { type = "NAME_ASKED", duel = d.kind }
    end
    return true
  end
  local damage = def.encounter[tool].damage
  du.wounds = du.wounds + damage
  events[#events + 1] = { type = "KAUE_WOUNDED", duel = d.kind, wounds = du.wounds, health = lv.health }
  if du.wounds >= lv.health - 1e-9 then
    du.down = true
    events[#events + 1] = { type = "KAUE_DOWN", duel = d.kind }
  end
  return true
end

-- Whether E at X kneels by Kauê at kaueX: he is down, the account not yet
-- open, and he is within kneelReachM.
function Du.kneelAt(def, du, X, kaueX)
  return du ~= nil and du.down and not du.kneeled and kaueX ~= nil and S.distH(X, kaueX) <= def.duel.kneelReachM
end

-- E by him once he is down: the account opens. Returns ok, reason.
function Du.kneel(def, du, X, kaueX, events)
  if not du.down then return false, "NO_TARGET" end
  if du.kneeled then return false, "ALREADY_RECORDED" end
  if not Du.kneelAt(def, du, X, kaueX) then return false, "NO_TARGET" end
  du.kneeled = true
  events[#events + 1] = { type = "ACCOUNT_STARTED", duel = def.duel.kind, pages = def.duel.accountPages }
  return true
end

-- The engine reports the account's last page closed: he dies, and the
-- mission ends the campaign. Returns ok, reason.
function Du.accountEnded(def, du, events)
  if not du.kneeled or du.ended then return false, "NO_TARGET" end
  du.ended = true
  events[#events + 1] = { type = "KAUE_DIED", duel = def.duel.kind }
  events[#events + 1] = { type = "FINALE", duel = def.duel.kind }
  return true
end

-- The duel's checkpoints due now and not yet made, in definition order:
-- afterPointIds once he has come and every one is accepted, afterShield
-- once his shield is broken.
function Du.dueCheckpoints(def, du, observations)
  local due = {}
  if not du.came or du.down then return due end
  for _, cp in ipairs(def.duel.checkpoints or {}) do
    if not du.checkpoints[cp.id] then
      local ready
      if cp.afterShield then
        ready = du.broken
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

-- What a checkpoint keeps of the duel: whether he had come and whether his
-- shield was broken.
function Du.snapshot(du)
  if not du then return nil end
  return { came = du.came, broken = du.broken }
end

-- Where Kauê comes from towards a Surveyor at P: comesAtM from them on the
-- valley's side (towards entryM), or his way in when that is nearer. The
-- height is the Surveyor's: the engine stands him on the ground.
function Du.comingPoint(def, P)
  local d = def.duel
  local dx, dy = d.entryM[1] - P[1], d.entryM[2] - P[2]
  local len = math.sqrt(dx * dx + dy * dy)
  if len <= d.comesAtM then return copy3(d.entryM) end
  local k = d.comesAtM / len
  return { P[1] + dx * k, P[2] + dy * k, P[3] or 0 }
end

-- Where Kauê holds off the Surveyor at P, coming from X: holdM from P on
-- the line towards X (towards his way in when they stand together).
function Du.holdPoint(def, P, X)
  local dx, dy = X[1] - P[1], X[2] - P[2]
  local len = math.sqrt(dx * dx + dy * dy)
  if len < 1e-6 then
    dx, dy = def.duel.entryM[1] - P[1], def.duel.entryM[2] - P[2]
    len = math.sqrt(dx * dx + dy * dy)
  end
  local k = def.duel.holdM / len
  return { P[1] + dx * k, P[2] + dy * k, X[3] or P[3] or 0 }
end

-- A checkpoint's restore, until he has fallen. Before the break he goes back
-- to comesAtM off the checkpoint's spawn, his shield whole and his strikes
-- uncounted; after it, to his hold off the checkpoint's spawn, the shield broken and his health
-- whole. A checkpoint made before he came sends him away. The spoof's
-- start, the jam and its lesson, the jam's line, the close-up and the checkpoints
-- made are kept: the filter stays locked and the jam on.
function Du.restore(def, du, snap, events)
  if not du or du.down or du.ended then return end
  snap = snap or {}
  local was = du.came
  du.came, du.broken = snap.came == true, snap.broken == true
  du.strikes, du.wounds, du.line, du.speakClock, du.jamming = 0, 0, 0, 0, false
  if not du.came then du.revealClock = 0 end
  if du.came then
    local at = du.broken and Du.holdPoint(def, def.checkpointSpawnM, def.duel.entryM)
      or Du.comingPoint(def, def.checkpointSpawnM)
    events[#events + 1] = { type = "KAUE_RESET", duel = def.duel.kind, atM = at, broken = du.broken }
  elseif was or du.jamSeen then   -- jamSeen: his figure is in the world before he has come
    events[#events + 1] = { type = "KAUE_WITHDRAWN", duel = def.duel.kind }
  end
end

-- What the campaign keeps of the finale.
function Du.summary(def, du)
  if not du then return nil end
  return { ended = du.ended, broken = du.broken, down = du.down }
end

-- Kauê's own conduct (C5.8 runs it in the engine): ks from Du.newKaue,
-- sense = { X = his position, player = the Surveyor's position or nil,
-- broken, down } from the duel state, on a level, dt seconds on.
-- Returns the command for the adapter:
--   goal      where to walk (nil: stand still), at duel.walkMps
--   windup    true on the step a bash starts (play it)
--   strike    true on the step the bash lands (deal damage)
--   damage    the bash's damage on that step
-- While the shield holds he closes to holdM from the Surveyor, wherever they
-- stand, and holds there, never shooting; within bashReachM he bashes after the level's windup, landing only if the
-- Surveyor is still within reach (a dodge escapes it), then steps back to
-- his hold for the recovery. Once the shield is broken he only backs away to
-- his hold; once down, he does nothing.
function Du.newKaue(def)
  return { phase = "close", timer = 0 }
end

function Du.step(def, level, ks, sense, dt)
  local d = def.duel
  local lv = Du.level(def, level)
  local X, P = sense.X, sense.player
  local cmd = { speed = d.walkMps }
  if sense.down then return cmd end
  if sense.broken then
    ks.phase, ks.timer = "close", 0
    if P and S.distH(X, P) < d.holdM - Du.ARRIVE_M then cmd.goal = Du.holdPoint(def, P, X) end
    return cmd
  end
  if ks.phase == "windup" then
    ks.timer = ks.timer + dt
    if ks.timer >= lv.windupSeconds then
      cmd.strike = P ~= nil and S.distH(X, P) <= d.bashReachM
      if cmd.strike then cmd.damage = lv.bashDamage end
      ks.phase, ks.timer = "recover", 0
    end
    return cmd
  end
  if ks.phase == "recover" then
    ks.timer = ks.timer + dt
    if P then cmd.goal = Du.holdPoint(def, P, X) end
    if ks.timer >= lv.recoverySeconds then ks.phase, ks.timer = "close", 0 end
    return cmd
  end
  if P and S.distH(X, P) <= d.bashReachM then
    ks.phase, ks.timer = "windup", 0
    cmd.windup = true
    return cmd
  end
  -- Closing: to his hold off the Surveyor, then standing there.
  if P then
    local hold = Du.holdPoint(def, P, X)
    if S.distH(X, hold) > Du.ARRIVE_M then cmd.goal = hold end
  end
  return cmd
end

return Du
