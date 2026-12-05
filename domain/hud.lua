-- What the HUD shows (specs/controls-and-hud.md), as plain data: string keys
-- of content/l10n/DS with their arguments, and the progress bar. The engine
-- adapter (content/scripts/datum/hud.lua) formats and draws them; this module
-- decides them, so headless tests cover every message the slice can show.
local M = require("domain.mission")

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
  local key = COMMAND_MESSAGES[result.reason]
  if key then
    if result.reason == "MISSING_POINTS" then return key, { ids = table.concat(result.missing, ", ") } end
    return key, {}
  end
  if not REASONS[result.reason] then return nil end
  return "hud.reason." .. result.reason, { point = result.pointId or "", base = def.base.id }
end

-- The message for a mission event, or nil.
function H.eventMessage(e)
  if e.type == "SETUP_RESET" then return "hud.message.setupReset", {} end
  if e.type == "DWELL_INTERRUPTED" then return "hud.message.dwellInterrupted", { cause = e.cause } end
  if e.type == "DISARM_INTERRUPTED" then return "hud.message.disarmInterrupted", { cause = e.cause } end
  if e.type == "OBSERVATION_ACCEPTED" then return "hud.state.ACCEPTED", { point = e.pointId } end
  if e.type == "CLUE_FOUND" then return "hud.state.CLUE_FOUND", { id = e.clueId } end
  if e.type == "TRAP_DISARMED" then return "hud.state.TRAP_DISARMED", {} end
  if e.type == "CHECKPOINT_RESTORED" then
    return "hud.message.checkpointRestored." .. e.checkpoint, { n = e.lost or 0 }
  end
  return nil
end

-- The cause label inside an interruption message.
function H.causeKey(cause) return "hud.cause." .. cause end

-- The top-left protection state at X: "PROTECTED" or "EXPOSED".
function H.protection(def, X)
  return M.isProtected(def, X) and "PROTECTED" or "EXPOSED"
end

-- The bottom-centre progress bar, only during the base setup, a dwell or a
-- disarm: { kind, key, t, total } with whole seconds shown, or nil.
function H.progress(state, def)
  local b = state.base
  if b.state == "INITIALIZING" then
    return { kind = "setup", key = "hud.state.INITIALIZING", t = b.setupElapsed, total = def.base.setupSeconds }
  end
  if state.dwell then
    return { kind = "dwell", key = "hud.state.OBSERVING", t = state.dwell.elapsed, total = def.rover.dwellSeconds,
             point = state.dwell.pointId }
  end
  if state.disarm then
    return { kind = "disarm", key = "hud.state.DISARMING", t = state.disarm.elapsed,
             total = def.encounter.trap.disarmSeconds }
  end
  return nil
end

-- The whole seconds a timer shows: elapsed time rounded down, so the bar
-- reads 30 / 30 only once it completes.
function H.shownSeconds(t, total)
  return math.min(total, math.floor(t + 1e-6))
end

return H
