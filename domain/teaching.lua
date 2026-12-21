-- The measurement tutorial's theory panels (specs/measurement-tutorial.md).
-- A mission definition may list panels in `teaching.panels`, each with a
-- trigger. This module decides when each one is due, once per game: the
-- engine shows it and the journal keeps it. State is a plain table that
-- serializes with the save. Functions return panel IDs, never text.
local S = require("domain.survey")

local T = {}

-- Triggers and the event or position that fires them.
--   START                 the first step of the mission
--   NEAR_BASE             within teaching.nearBaseM of the base mark (horizontal)
--   BASE_DEPLOYED         the BASE_DEPLOYED event
--   BASE_ACTIVE           the BASE_ACTIVE event
--   OBSERVATION_ACCEPTED  the OBSERVATION_ACCEPTED event, for pointId if given
--   NEAR_POINT            within rover.targetRadiusM of pointId's mark (3D)
--   REJECTED              an Observe rejected with `reason`, if given
--   REPORT_READY          the REPORT_READY event
--   SPOOF_CHECK           the solution check's first opening (CHECK_OPENED,
--                         first; domain/spoof.lua): the engine shows the
--                         panel before the check
--   KAUE_JAMMED           the KAUE_JAMMED event: the jam's satellites down to
--                         none (domain/duel.lua)
T.TRIGGERS = {
  START = true, NEAR_BASE = true, BASE_DEPLOYED = true, BASE_ACTIVE = true,
  OBSERVATION_ACCEPTED = true, NEAR_POINT = true, REJECTED = true, REPORT_READY = true,
  SPOOF_CHECK = true, KAUE_JAMMED = true,
}

function T.new()
  return { shown = {} }
end

function T.panels(def)
  return (def.teaching and def.teaching.panels) or {}
end

local function hasEvent(events, type_, pointId)
  for _, e in ipairs(events or {}) do
    if e.type == type_ and (pointId == nil or e.pointId == pointId) then return true end
  end
  return false
end

local function fires(def, panel, input)
  local t = panel.trigger
  if t == "START" then return true end
  if t == "NEAR_BASE" then
    return input.X ~= nil and S.distH(input.X, def.base.markM) <= def.teaching.nearBaseM
  end
  if t == "NEAR_POINT" then
    local p = S.findPoint(def, panel.pointId)
    return input.X ~= nil and p ~= nil and S.dist3(input.X, p.markM) <= def.rover.targetRadiusM
  end
  if t == "SPOOF_CHECK" then
    for _, e in ipairs(input.events or {}) do
      if e.type == "CHECK_OPENED" and e.first then return true end
    end
    return false
  end
  if t == "REJECTED" then
    for _, r in ipairs(input.rejections or {}) do
      if panel.reason == nil or r == panel.reason then return true end
    end
    return false
  end
  return hasEvent(input.events, t, panel.pointId)
end

-- One step. input: X (player position), events (mission events of this
-- step), rejections (Observe reasons rejected this step). Returns the IDs of
-- the panels newly due, in definition order, and marks them shown.
function T.step(state, def, input)
  local due = {}
  for _, panel in ipairs(T.panels(def)) do
    if not state.shown[panel.id] and fires(def, panel, input) then
      state.shown[panel.id] = true
      due[#due + 1] = panel.id
    end
  end
  return due
end

-- The panels shown so far, in definition order (the journal's theory pages).
function T.shownIds(state, def)
  local ids = {}
  for _, panel in ipairs(T.panels(def)) do
    if state.shown[panel.id] then ids[#ids + 1] = panel.id end
  end
  return ids
end

return T
