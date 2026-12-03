-- Test helpers: fixture loading, tolerant comparisons and a small simulator.
local M = require("domain.mission")
local U = require("domain.util")

local H = {}

H.M_TOL = 0.001   -- metres (N02)
H.MM_TOL = 0.01   -- millimetres (N02)

function H.def()
  return U.deepcopy(require("domain.fixtures.relay_01"))
end

function H.near(actual, expected, tol, label)
  assert(math.abs(actual - expected) <= tol,
    string.format("%s: expected %.9f, got %.9f", label or "value", expected, actual))
end

function H.point(def, id)
  for _, p in ipairs(def.points) do if p.id == id then return p end end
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
  if r.ok then H.run(state, def, def.rover.dwellSeconds, hz or 30, { X = X }) end
  return r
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
