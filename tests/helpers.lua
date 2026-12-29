-- Test helpers: fixture loading, tolerant comparisons and a small simulator.
local Sky = require("domain.sky")
local M = require("domain.mission")
local U = require("domain.util")

local H = {}

H.M_TOL = 0.001   -- metres (N02)
H.MM_TOL = 0.001  -- millimetres (N02)

function H.def()
  return U.deepcopy(require("domain.fixtures.relay_01"))
end

function H.near(actual, expected, tol, label)
  assert(math.abs(actual - expected) <= tol,
    string.format("%s: expected %.9f, got %.9f", label or "value", expected, actual))
end

function H.point(def, id)
  return require("domain.survey").findPoint(def, id)
end

function H.copy(t) return U.deepcopy(t) end

-- Command builder with unique IDs and the state's current epoch.
local nextId = 0
function H.cmd(state, action, targetId)
  nextId = nextId + 1
  return { missionId = state.missionId, epoch = state.epoch, id = "c" .. nextId, action = action, targetId = targetId }
end

-- Run updates for `seconds` at `hz` with a fixed input; returns all events.
function H.run(state, def, seconds, hz, input)
  local all = {}
  local n = math.floor(seconds * hz + 0.5)
  for _ = 1, n do
    local u = H.copy(input)
    u.dt = 1 / hz
    local events = M.update(state, def, u)
    for _, e in ipairs(events) do all[#all + 1] = e end
  end
  return all
end

function H.hasEvent(events, type_, field, value)
  for _, e in ipairs(events) do
    if e.type == type_ and (field == nil or e[field] == value) then return e end
  end
  return nil
end

-- A mission advanced to Survey with B01 active, standing on B01.
function H.surveying(def, opts)
  local state = M.new(def, opts)
  local B = def.base.markM
  local r = M.command(state, def, H.cmd(state, "INSTALL"), { X = B })
  assert(r.ok, r.reason)
  H.run(state, def, def.base.setupSeconds, 30, { X = B })
  assert(state.phase == "SURVEY", "expected Survey phase, got " .. state.phase)
  return state
end

-- Observe a point from its mark for the full dwell. Returns the command result.
function H.observe(state, def, id, hz)
  local X = H.point(def, id).markM
  local r = M.command(state, def, H.cmd(state, "OBSERVE"), { X = X })
  if r.ok then H.run(state, def, Sky.dwellAt(def, id), hz or 30, { X = X }) end
  return r
end

-- Beat a spoof that holds the fix (domain/spoof.lua): stand still at X
-- until the solution check opens, then press Space on the true peak.
-- Returns the events of the press.
function H.beatSpoof(state, def, X)
  assert(M.spoofed(state), "no spoof holds the fix")
  local cfg = (def.story and def.story.spoof) and def.story or def.duel
  local wait = cfg.spoof.hintSeconds + cfg.spoof.stillSeconds + 0.5
  H.run(state, def, wait, 30, { X = X, velocityEN = { 0, 0 } })
  assert(state.spoof.checkOpen, "the solution check did not open")
  local c = H.cmd(state, "FILTER_PRESS")
  c.at, c.t = cfg.filter.truePeak, 0
  local r = M.command(state, def, c, { X = X })
  assert(r.ok, tostring(r.reason))
  return r.events
end

-- Observe a point; if a spoof took the fix there, beat it and observe again.
function H.observeThrough(state, def, id, hz)
  local r = H.observe(state, def, id, hz)
  if r.ok and M.spoofed(state) then
    H.beatSpoof(state, def, H.point(def, id).markM)
    if not state.observations[id] then r = H.observe(state, def, id, hz) end
  end
  return r
end

-- The breach's attack played through (domain/attack.lua) from the fall: hold
-- on in the lane until the beacon is charged, light it, and wait for the end.
function H.surviveAttack(state, def)
  local B = def.attack.beacon.positionM
  H.run(state, def, math.max(0, def.attack.surviveSeconds - state.attack.clock) + 0.5, 10, { X = B })
  assert(state.attack.charged, "the beacon did not charge")
  local r = M.command(state, def, H.cmd(state, "LIGHT_BEACON"), { X = B })
  assert(r.ok, tostring(r.reason))
  for _ = 1, 100 do
    H.run(state, def, 1, 10, { X = B })
    if state.attack.ended then return end
  end
  error("the attack did not end")
end

-- Deep equality that ignores metatables (dkjson tags arrays and objects).
function H.deepEqual(a, b, path)
  path = path or "root"
  if type(a) ~= type(b) then return false, path .. ": type " .. type(a) .. " vs " .. type(b) end
  if type(a) ~= "table" then
    if a == b then return true end
    return false, path .. ": " .. tostring(a) .. " vs " .. tostring(b)
  end
  for k, v in pairs(a) do
    local ok, why = H.deepEqual(v, b[k], path .. "." .. tostring(k))
    if not ok then return false, why end
  end
  for k in pairs(b) do
    if a[k] == nil then return false, path .. "." .. tostring(k) .. ": missing on the left" end
  end
  return true
end

return H
