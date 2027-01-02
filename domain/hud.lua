-- What the HUD shows (specs/controls-and-hud.md), as plain data: string keys
-- of content/l10n/DS with their arguments, and the progress bar. The engine
-- adapter (content/scripts/datum/hud.lua) formats and draws them; this module
-- decides them, so headless tests cover every message the slice can show.
local Sky = require("domain.sky")
local M = require("domain.mission")
local Su = require("domain.suspicion")
local At = require("domain.attack")
local Du = require("domain.duel")

local H = {}

-- Seconds a reason or event message stays on the top-centre line, unless the
-- next one replaces it.
H.MESSAGE_SECONDS = 3

-- Command reasons with their own message, beside the hud.reason.* codes.
local COMMAND_MESSAGES = {
  INSTALL_WRONG_PLACE = "hud.message.installWrongPlace",
  SUBMIT_WRONG_PLACE = "hud.message.submitWrongPlace",
  MISSING_POINTS = "hud.message.submitMissing",
}

-- Why a snare cannot be disarmed by hand now.
local DISARM_MESSAGES = { HANDS_BUSY = "hud.message.disarmHandsBusy", RUNNING = "hud.message.disarmRunning" }

-- A special mission's story reasons (domain/story.lua): each a key of the
-- story's own, story.<kind>.<name>.
local STORY_MESSAGES = { STORY_UNFINISHED = "unfinished", NO_DRIVE = "noDrive" }

-- The breach mission's reasons (domain/attack.lua): story.<kind>.<name>.
local ATTACK_MESSAGES = { ATTACK_UNFINISHED = "unfinished", BEACON_CHARGING = "hud.charging" }

-- The final mission's reasons (domain/duel.lua): story.<kind>.<name>.
local DUEL_MESSAGES = { JAMMED = "unfinished" }

-- The spoof's events (domain/spoof.lua), missions 5 and 10:
-- story.<kind>.hud.<name>. The start shows nothing, as a deceived receiver
-- does; a miss is the check window's own line (check.missed). Closing the
-- check with the spoof still on says how to open it again.
local SPOOF_EVENTS = { SPOOF_HINT = "spoofed", CHECK_HINT = "check", CHECK_CLOSED = "check", FILTER_LOCKED = "filter",
                       SPOOFER_FOUND = "spoofer" }

-- The duel's events: story.<kind>.hud.<name>; his lines are
-- story.<kind>.hud.kaue.<lineId>.
local DUEL_EVENTS = { KAUE_CAME = "approach", KAUE_JAMMED = "jammed", DUEL_OBJECTIVE = "objective",
                      KAUE_BLOCKED = "blocked", SHIELD_BROKEN = "shield", NAME_SPOKEN = "name",
                      NAME_ASKED = "ask", KAUE_DOWN = "down", JAM_BURST = "burst" }

-- The attack's events, in the Surveyor's words: story.<kind>.hud.<name>;
-- the rage's lines are story.<kind>.rage.<n>.
local ATTACK_EVENTS = { ATTACK_STARTED = "started", BREACH_SIGHTED = "sighted", BEACON_CHARGED = "charged",
                        BEACON_LIT = "lit", SOLDIERS_CAME = "soldiers", ATTACK_ENDED = "over" }

-- The outsider's lines (domain/outsider.lua): story.outsider.<id>.<name>.
local OUTSIDER_EVENTS = { OUTSIDER_CALLED = "call", OUTSIDER_AGAIN = "again", OUTSIDER_WARNED = "warning" }

-- The suspicion's events (domain/suspicion.lua): story.<kind>.<name>; its
-- thoughts are story.<kind>.thought.<n>.
local SUSPICION_EVENTS = { SUSPICION_JOB_DONE = "done", SUSPICION_ITCHED = "flea", SUSPICION_RAISED = "go", SUSPICION_ANSWERED = "answer" }

-- The uncle's last job (domain/lastjob.lua): story.<kind>.hud.<name>.
local LASTJOB_EVENTS = { TRIPOD_SEEN = "tripod", KEEPSAKE_TAKEN = "taken", KEEPSAKE_KEPT = "kept", SLEEPER_CALLED = "comes" }

-- Reasons a player can meet; every other one (a stale or duplicate command)
-- shows nothing.
local REASONS = {
  INCAPACITATED = true, WRONG_PHASE = true, NO_TARGET = true, ALREADY_RECORDED = true,
  HANDS_BUSY = true, RUNNING = true, OUTSIDE_TOLERANCE = true, NO_BASE = true,
  OUT_OF_RANGE = true, LOW_QUALITY = true,
}

-- The message for a failed command (domain/mission.lua M.command's result):
-- key, args; or nil when it shows nothing.
function H.commandMessage(def, result)
  if result.ok or result.ignored then return nil end
  -- A clue read again opens its journal entry and needs no message.
  if result.action == "COLLECT_CLUE" then return nil end
  -- The common reasons say "to observe": disarming a snare has its own.
  if result.action == "DISARM" and DISARM_MESSAGES[result.reason] then return DISARM_MESSAGES[result.reason], {} end
  if STORY_MESSAGES[result.reason] and def.story then
    return "story." .. def.story.kind .. "." .. STORY_MESSAGES[result.reason], {}
  end
  if ATTACK_MESSAGES[result.reason] and def.attack then
    return "story." .. def.attack.kind .. "." .. ATTACK_MESSAGES[result.reason], {}
  end
  -- A counterfeit holds the fix (domain/spoof.lua): story.<kind>.spoofed.
  if result.reason == "SPOOFED" and (def.story or def.duel) then
    return "story." .. (def.story or def.duel).kind .. ".spoofed", {}
  end
  if DUEL_MESSAGES[result.reason] and def.duel then
    return "story." .. def.duel.kind .. "." .. DUEL_MESSAGES[result.reason], {}
  end
  if result.reason == "OLD_LINE_UNMEASURED" and def.suspicion then
    return "story." .. def.suspicion.kind .. ".unfinished", {}
  end
  local key = COMMAND_MESSAGES[result.reason]
  if key then
    if result.reason == "MISSING_POINTS" then return key, { ids = table.concat(result.missing, ", ") } end
    return key, {}
  end
  if not REASONS[result.reason] then return nil end
  return "hud.reason." .. result.reason, { point = result.pointId or "", base = def.base.id }
end

-- The message a mission event makes out of date, or nil: a Surveyor already
-- standing still opens the check before the line that says how has shown.
function H.supersededMessage(e)
  if e.type == "KAUE_SPOKE" and e.closeUp then return "story." .. e.duel .. ".hud." .. DUEL_EVENTS.KAUE_CAME end
  if e.type == "CHECK_OPENED" and e.spoof then return "story." .. e.spoof .. ".hud." .. SPOOF_EVENTS.CHECK_HINT end
  -- The outsider heard: her call, on screen or waiting, is over.
  if e.type ~= "OUTSIDER_CALLED" and (OUTSIDER_EVENTS[e.type] or e.type == "TALK_STARTED") then
    return "story.outsider." .. e.outsiderId .. ".call"
  end
  return nil
end

-- Whether an event's line cannot wait for the one on screen to be read: the
-- outsider's warning of a creature, and in the attack the fence down and the
-- beacon charged.
local URGENT = { OUTSIDER_WARNED = true, ATTACK_STARTED = true, BEACON_CHARGED = true }
function H.isUrgent(e) return URGENT[e.type] == true end

-- The message for a mission event, or nil.
function H.eventMessage(e)
  if e.type == "SETUP_RESET" then return "hud.message.setupReset", {} end
  if e.type == "DWELL_CANCELLED" then return "hud.message.dwellCancelled", { point = e.pointId } end
  if e.type == "RETURN_PROMPT" then return "hud.message.returnPrompt", { base = e.baseId } end
  if e.type == "DWELL_INTERRUPTED" then return "hud.message.dwellInterrupted", { cause = e.cause } end
  if e.type == "DISARM_INTERRUPTED" then return "hud.message.disarmInterrupted", { cause = e.cause } end
  if e.type == "OBSERVATION_ACCEPTED" then return "hud.state.ACCEPTED", { point = e.pointId } end
  if e.type == "CLUE_FOUND" then return "hud.state.CLUE_FOUND", { id = e.clueId } end
  if e.type == "TRAP_DISARMED" then return "hud.state.TRAP_DISARMED", {} end
  if e.type == "TRAP_TRIGGERED" then return "hud.state.SNARED", {} end
  -- The story's lines (domain/story.lua), in the Surveyor's words.
  if e.type == "CREW_SIGHTED" then return "story." .. e.story .. ".sighted", {} end
  if e.type == "BODY_FOUND" then return "story." .. e.story .. ".crew." .. e.lineId, {} end
  if e.type == "DRIVE_TAKEN" then return "story." .. e.story .. ".drive", {} end
  -- A truth site seen (domain/truths.lua), in the Surveyor's words.
  if e.type == "TRUTH_SEEN" then return "story.truth." .. e.siteId .. ".seen", {} end
  -- Every record of a truth mission seen: they can be put together (domain/puzzle.lua).
  if e.type == "PUZZLE_READY" then return "story.puzzle." .. e.truth .. ".ready", {} end
  -- The suspicion of mission 8 (domain/suspicion.lua).
  if e.type == "SUSPICION_GREW" then return "story." .. e.suspicion .. ".thought." .. e.n, {} end
  if SUSPICION_EVENTS[e.type] then return "story." .. e.suspicion .. "." .. SUSPICION_EVENTS[e.type], {} end
  -- The outsider of mission 6 (domain/outsider.lua).
  if OUTSIDER_EVENTS[e.type] then return "story.outsider." .. e.outsiderId .. "." .. OUTSIDER_EVENTS[e.type], {} end
  -- The uncle's last job (domain/lastjob.lua): what has been said is not said again.
  if LASTJOB_EVENTS[e.type] and e.lastjob then
    if e.again then return nil end
    return "story." .. e.lastjob .. ".hud." .. LASTJOB_EVENTS[e.type], {}
  end
  -- The breach's attack (domain/attack.lua).
  if ATTACK_EVENTS[e.type] and e.attack then return "story." .. e.attack .. ".hud." .. ATTACK_EVENTS[e.type], {} end
  if e.type == "RAGE" then return "story." .. e.attack .. ".rage." .. e.n, {} end
  if e.type == "BOX_OPENED" then return e.health and "hud.message.boxKit" or "hud.message.box", { n = e.rounds } end
  if e.type == "SUPPLY_TAKEN" then return "hud.message.box", { n = e.rounds } end
  if e.type == "BEACON_INTERRUPTED" then return "hud.message.beaconInterrupted", { cause = e.cause } end
  -- The spoof and the filter (domain/spoof.lua).
  if SPOOF_EVENTS[e.type] and e.spoof then return "story." .. e.spoof .. ".hud." .. SPOOF_EVENTS[e.type], {} end
  -- The final mission's duel (domain/duel.lua).
  -- In his close-up the line stands under his face (scripts/datum/closeup.lua).
  if e.type == "KAUE_SPOKE" and e.closeUp then return nil end
  if e.type == "KAUE_SPOKE" and e.duel then return "story." .. e.duel .. ".hud.kaue." .. e.lineId, {} end
  if DUEL_EVENTS[e.type] and e.duel then return "story." .. e.duel .. ".hud." .. DUEL_EVENTS[e.type], {} end
  if e.type == "CHECKPOINT_RESTORED" then
    return "hud.message.checkpointRestored." .. e.checkpoint, { n = e.lost or 0 }
  end
  return nil
end

-- The cause label inside an interruption message.
function H.causeKey(cause) return "hud.cause." .. cause end

-- The top-left protection state at X: "PROTECTED" or "EXPOSED". dark: the
-- refuge's lamps are out (domain/attack.lua).
function H.protection(def, X, dark)
  return not dark and M.isProtected(def, X) and "PROTECTED" or "EXPOSED"
end

-- The bottom-centre progress bar, only during the base setup, a dwell, a
-- disarm or the breach's attack (its beacon charging, then being lit):
-- { kind, key, t, total } with whole seconds shown, or nil.
function H.progress(state, def)
  local b = state.base
  if b.state == "INITIALIZING" then
    return { kind = "setup", key = "hud.state.INITIALIZING", t = b.setupElapsed, total = def.base.setupSeconds }
  end
  if state.dwell then
    return { kind = "dwell", key = "hud.state.OBSERVING", t = state.dwell.elapsed, total = Sky.dwellAt(def, state.dwell.pointId),
             point = state.dwell.pointId }
  end
  if state.disarm then
    return { kind = "disarm", key = "hud.state.DISARMING", t = state.disarm.elapsed,
             total = def.encounter.trap.disarmSeconds }
  end
  local at = state.attack
  if at and at.lighting then
    return { kind = "beacon", key = "story." .. def.attack.kind .. ".hud.lighting", t = at.lighting,
             total = def.attack.beacon.lightSeconds }
  end
  if at and at.started and not at.charged then
    return { kind = "charge", key = "story." .. def.attack.kind .. ".hud.charge", t = at.clock,
             total = def.attack.surviveSeconds, left = math.ceil(At.left(def, at)) }
  end
  return nil
end

-- The whole seconds a timer shows: elapsed time rounded down, so the bar
-- reads 30 / 30 only once it completes.
function H.shownSeconds(t, total)
  return math.min(total, math.floor(t + 1e-6))
end

-- The bottom-right RTK solution panel (specs/controls-and-hud.md#rtk-solution-panel)
-- for one passive coverage sample (domain/mission.lua M.update's second
-- result). jammed: the scripted interference of the finale; satellites:
-- while it holds, the count the pack still tracks (domain/mission.lua
-- M.satellites), which the base line shows falling to none. Returns
-- { status, icon, key, args, base = { key, args } or nil }, or nil when the
-- panel hides (after the report). Live H/V shows only for a valid solution.
local RTK = {
  NO_BASE = { icon = "no_corrections", key = "hud.state.NO_CORRECTIONS" },
  OUT_OF_RANGE = { icon = "out_of_range", key = "hud.rtk.OUT_OF_RANGE" },
  LOW_QUALITY = { icon = "obstructed", key = "hud.rtk.OBSTRUCTED" },
  GOOD = { icon = "corrected", key = "hud.state.CORRECTED" },
  USABLE = { icon = "marginal", key = "hud.state.USABLE" },
  JAMMED = { icon = "jammed", key = "hud.rtk.JAMMED" },
}
H.RTK = RTK

function H.rtkPanel(state, def, coverage, jammed, satellites)
  if state.phase == "REPORT" or state.phase == "FINALE" or not coverage then return nil end
  -- The jam turned on the pack (domain/duel.lua): a fix, a count and a base
  -- line that mean nothing.
  local wild = jammed and Du.nonsense(def, state.duel)
  if wild then
    local r = RTK[wild.n % 2 == 0 and "GOOD" or "USABLE"]
    return { status = wild.n % 2 == 0 and "GOOD" or "USABLE", icon = r.icon, key = r.key, nonsense = true,
             args = { h = math.floor(wild.h * 100) / 100, v = math.floor(wild.v * 100) / 100 },
             base = { key = "hud.rtk.baseline", args = { base = def.base.id, d = wild.d } },
             satellites = { n = wild.n, total = Sky.FULL } }
  end
  local status = jammed and "JAMMED" or coverage.status
  local r = RTK[status]
  -- One bar per satellite of mission 1's sky, lit while it is tracked (C6.10).
  local panel = { status = status, icon = r.icon, key = r.key, args = {},
                  satellites = { n = jammed and satellites or Sky.tracked(def), total = Sky.FULL } }
  if status == "GOOD" or status == "USABLE" then
    -- Hundredths of a millimetre, as the strings show them (L06, P1).
    panel.args = { h = math.floor(coverage.H * 100 + 0.5) / 100, v = math.floor(coverage.V * 100 + 0.5) / 100 }
  end
  if jammed and satellites ~= nil then
    panel.base = satellites > 0 and { key = "hud.rtk.satellites", args = { n = satellites } }
      or { key = "hud.rtk.noSatellites", args = {} }
  elseif status == "NO_BASE" then
    panel.base = { key = "hud.rtk.noBase", args = {} }
  elseif status == "OUT_OF_RANGE" then
    panel.base = { key = "hud.rtk.outOfRange", args = { base = def.base.id, range = def.base.rangeM } }
  elseif coverage.baseId and not jammed then
    panel.base = { key = "hud.rtk.baseline", args = { base = coverage.baseId, d = coverage.d } }
  end
  return panel
end

-- The top-right pending point IDs, in fixture order, or the all-recorded line.
-- During the breach's attack, what it asks of the Surveyor instead.
function H.pending(state, def)
  local ids = {}
  local at = state.attack
  if At.dark(at) then
    local stem = "story." .. def.attack.kind .. ".objective."
    return stem .. (at.lit and "clear" or at.charged and "light" or "survive"), {}, ids
  end
  for _, p in ipairs(Su.points(def, state.suspicion)) do
    if not state.observations[p.id] then ids[#ids + 1] = p.id end
  end
  if #ids == 0 then return "hud.pending.none", {}, ids end
  return "hud.pending.ids", { ids = table.concat(ids, " ") }, ids
end

-- The bottom-left weapon line: the drawn tool ("facao", "pistol" or nil
-- when stowed) and the rounds left.
function H.weapon(drawn, rounds)
  local key = drawn and ("hud.weapon." .. drawn) or "hud.weapon.stowed"
  return key, {}, "hud.weapon.rounds", { n = rounds }
end

-- The hunch (specs/difficulty.md#the-hunch, M4b.3): a segment of a ring
-- around the screen edge toward the closest lit trap, relative to the
-- camera, and 1-3 chevrons for its proximity, so it reads without color or
-- sound. The arc and chevron images are pre-rotated in HUNCH_CELLS directions
-- (tools/gen_hud.py's atlas, textures/datum/hud_hunch.png).
H.HUNCH_CELLS = 24
-- The ring: an ellipse inset from the screen edge by these margins (px), so
-- neither the arc nor its chevrons cover another region (top left, the
-- message line, the pending IDs, the bottom-centre bar, the weapon line, the
-- RTK panel); H.HUNCH_REGIONS lists them at 1280 x 720 for the tests.
H.HUNCH_MARGIN = { side = 60, top = 112, bottom = 190 }
H.HUNCH_ARC_PX, H.HUNCH_CHEVRON_PX = 72, 30
H.HUNCH_CHEVRON_STEP = { first = 42, next = 24 }
H.HUNCH_REGIONS = {
  { "state and health", 16, 14, 300, 70 }, { "message", 360, 14, 920, 46 }, { "pending", 980, 14, 1264, 46 },
  { "progress", 480, 584, 800, 648 }, { "weapon", 16, 652, 300, 704 }, { "rtk", 934, 612, 1264, 704 },
}

-- Chevrons for s, the distance to the trigger edge: 1 beyond 2 m, 2 from
-- 1 to 2 m, 3 within 1 m.
function H.hunchChevrons(s)
  if s > 2 then return 1 end
  if s >= 1 then return 2 end
  return 3
end

-- The trap's bearing from X relative to the camera's yaw (radians, 0 north,
-- pi/2 east): 0 straight ahead, positive to the right, in (-pi, pi].
function H.hunchBearing(X, center, yaw)
  local b = math.atan2(center[1] - X[1], center[2] - X[2]) - yaw
  b = (b + math.pi) % (2 * math.pi) - math.pi
  if b <= -math.pi + 1e-12 then b = math.pi end
  return b
end

-- The atlas cell for a bearing: cell k points k * 15 degrees clockwise from
-- straight up (ahead).
function H.hunchCell(bearing)
  local step = 2 * math.pi / H.HUNCH_CELLS
  return math.floor(bearing / step + 0.5) % H.HUNCH_CELLS
end

-- What the hunch shows: nil when no trap is lit, else its cell, chevrons
-- and bearing.
function H.hunch(X, center, s, yaw)
  if not center then return nil end
  local b = H.hunchBearing(X, center, yaw)
  return { cell = H.hunchCell(b), chevrons = H.hunchChevrons(s), bearing = b }
end

-- The directional hiss for a bearing (tools/gen_audio.py): one of
-- HUNCH_SOUNDS files, pre-panned every 45 degrees clockwise from ahead.
H.HUNCH_SOUNDS = 8
function H.hunchSound(bearing)
  local k = math.floor(bearing / (2 * math.pi / H.HUNCH_SOUNDS) + 0.5) % H.HUNCH_SOUNDS
  return ("sound/datum/hunch_%d.wav"):format(k), k
end

-- Where the arc and its chevrons go on a w x h screen (px, y down): the
-- arc's centre on the inset ellipse along the cell's direction, the
-- chevrons inward from it toward the screen centre.
function H.hunchLayout(cell, chevrons, w, h)
  local a = cell * 2 * math.pi / H.HUNCH_CELLS
  local dx, dy = math.sin(a), -math.cos(a)
  local m = H.HUNCH_MARGIN
  local rx = w / 2 - m.side
  local ry = dy < 0 and (h / 2 - m.top) or (h / 2 - m.bottom)
  local arc = { w / 2 + rx * dx, h / 2 + ry * dy }
  local out = { arc = arc, chevrons = {} }
  for i = 1, chevrons do
    local d = H.HUNCH_CHEVRON_STEP.first + (i - 1) * H.HUNCH_CHEVRON_STEP.next
    out.chevrons[i] = { arc[1] - dx * d, arc[2] - dy * d }
  end
  return out
end

return H
