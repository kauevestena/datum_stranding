-- The pack status page and the map (specs/field-mission.md F04,
-- specs/controls-and-hud.md Tab and M, specs/survey-model.md#ledger), as plain
-- data: string keys of content/l10n/DS with their arguments, and map features
-- in ENU metres. The engine adapter (content/scripts/datum/plan.lua) draws
-- them; this module decides them.
local S = require("domain.survey")
local Su = require("domain.suspicion")

local P = {}

-- The base line: where the base is in its life.
local BASE_KEYS = {
  CARRIED = "plan.base.CARRIED", DEPLOYED = "plan.base.INITIALIZING",
  INITIALIZING = "plan.base.INITIALIZING", ACTIVE = "plan.base.ACTIVE",
}

-- Whether corrections reach the player, from a passive coverage sample
-- (domain/mission.lua M.update's second result). An obstructed sky still
-- receives the base's corrections; only the fix is lost.
local REACH = {
  GOOD = "YES", USABLE = "YES", LOW_QUALITY = "YES", OUT_OF_RANGE = "OUT_OF_RANGE", NO_BASE = "NO_BASE",
  JAMMED = "JAMMED",
}

-- The position the pack reports for a player at X: X itself, unless a
-- counterfeit holds the fix (state.fix, domain/spoof.lua Sp.fix).
function P.reported(state, X)
  local o = state.fix and state.fix.offsetM
  if not o then return X end
  return { X[1] + o[1], X[2] + o[2], X[3] or 0 }
end

-- Accepted observations in fixture order, the pending IDs and the worst H and
-- V so far (nil with no observations).
function P.ledger(state, def)
  local rows, pending, worst = {}, {}, nil
  for _, p in ipairs(Su.points(def, state.suspicion)) do
    local o = state.observations[p.id]
    if o then
      rows[#rows + 1] = { id = p.id, class = o.class, H = o.H, V = o.V, d = o.baselineM }
      worst = worst or { H = 0, V = 0 }
      if o.H > worst.H then worst.H = o.H end
      if o.V > worst.V then worst.V = o.V end
    else
      pending[#pending + 1] = p.id
    end
  end
  return rows, pending, worst
end

-- The pack status page (Tab): the active base, the baseline to the player,
-- whether corrections reach the player, and the ledger, for the player at X.
-- coverage may be nil (no sample yet): the page then reads as having no base.
-- The baseline shows while the base is active, beyond its range too, to the
-- position the pack reports; a jammed pack has none to give.
-- Returns { base = {key, args}, baseline = {key, args} or nil,
--   corrections = {status, key, args}, rows, pending, worst = {key, args} }.
function P.pack(state, def, coverage, X)
  local id = def.base.id
  local out = { base = { key = BASE_KEYS[state.base.state] or BASE_KEYS.CARRIED, args = { base = id } } }
  local reach = REACH[coverage and coverage.status or "NO_BASE"] or "NO_BASE"
  out.corrections = { status = reach, key = "plan.corrections." .. reach,
                      args = { base = id, range = def.base.rangeM } }
  if state.base.state == "ACTIVE" and X and reach ~= "JAMMED" then
    out.baseline = { key = "plan.baseline", args = { base = id, d = S.dist3(P.reported(state, X), def.base.markM),
                                                     range = def.base.rangeM } }
  end
  local rows, pending, worst = P.ledger(state, def)
  out.rows, out.pending = rows, pending
  if worst then
    out.worst = { key = "plan.worst", args = { h = worst.H, v = worst.V } }
  else
    out.worst = { key = "hud.status.noObservations", args = {} }
  end
  return out
end

-- The objectives in order, each { key, args, status = DONE | CURRENT | PENDING }:
-- set up the base, record the points, submit at the base; in the final
-- mission, set up, defeat Kauê once he has come, and record the points.
function P.objectives(state, def)
  local total = #def.points
  local n = 0
  for _, p in ipairs(def.points) do if state.observations[p.id] then n = n + 1 end end
  local done = {
    state.base.state == "ACTIVE",
    n >= total,
    state.phase == "REPORT",
  }
  local list = {
    { key = "plan.objective.setup", args = { base = def.base.id } },
    { key = "plan.objective.observe", args = { n = n, total = total } },
    { key = "plan.objective.submit", args = { base = def.base.id } },
  }
  -- Mission 8's old line, once the Surveyor cannot leave it alone
  -- (domain/suspicion.lua): before the report.
  if state.suspicion and state.suspicion.raised then
    local extra, m = def.suspicion.points, 0
    for _, p in ipairs(extra) do if state.observations[p.id] then m = m + 1 end end
    table.insert(done, 3, m >= #extra)
    table.insert(list, 3, { key = "story." .. def.suspicion.kind .. ".objective", args = { n = m, total = #extra } })
  end
  -- The final mission files no report: once Kauê has come, defeating him
  -- comes before the points left (domain/duel.lua, specs/divide.md).
  if state.duel then
    done = { done[1], done[2] }
    list = { list[1], list[2] }
    if state.duel.came then
      table.insert(list, 2, { key = "story." .. def.duel.kind .. ".hud.objective", args = {} })
      table.insert(done, 2, state.duel.down)
    end
  end
  local current = false
  for i, o in ipairs(list) do
    if done[i] then
      o.status = "DONE"
    elseif not current then
      o.status, current = "CURRENT", true
    else
      o.status = "PENDING"
    end
  end
  return list
end

-- The map (M): its ENU bounds, the refuge, the coverage boundary (the base's
-- range, live only while the base is active), the base and each mark with its
-- status, the repeater (nil in a mission without one), the paths, the
-- objectives, and the planted spoofer once the filter has locked (nil
-- before). With X, the player's true position, also where the pack says
-- they are: off it while spoofed; while jammed the pack's IMU carries it,
-- without a fix.
function P.map(state, def, X)
  local lay = def.layout
  local jammed = state.coverage ~= nil and state.coverage.status == "JAMMED"
  local marks = {}
  for _, p in ipairs(Su.points(def, state.suspicion)) do
    local o = state.observations[p.id]
    marks[#marks + 1] = { id = p.id, markM = p.markM, status = o and "ACCEPTED" or "PENDING",
                          class = o and o.class or nil }
  end
  local paths = {}
  -- Relay Valley's road and paths, mission 1's path; a mission has only some.
  for _, k in ipairs({ "roadM", "shelteredPathM", "weedCutPathM", "finalLegM", "repeaterPathM", "pathM" }) do
    if lay[k] then paths[#paths + 1] = lay[k] end
  end
  return {
    bounds = lay.mapBoundsEN,
    refuge = { centerM = def.clearing.centerM, radiusM = def.clearing.radiusM },
    coverage = { centerM = def.base.markM, radiusM = def.base.rangeM, active = state.base.state == "ACTIVE",
                 baseId = def.base.id },
    base = { id = def.base.id, markM = def.base.markM, status = state.base.state },
    marks = marks,
    repeaterM = def.repeaterM,
    paths = paths,
    objectives = P.objectives(state, def),
    spoofer = state.fix and state.fix.spoofer or nil,
    you = X and { markM = P.reported(state, X), jammed = jammed,
                  key = jammed and "plan.map.youJammed" or "plan.map.you" } or nil,
  }
end

-- Map pixel position of an ENU point in a w x h image of the bounds, north up:
-- x, y and whether it lies inside.
function P.project(bounds, w, h, e, n)
  local e0, n0, e1, n1 = bounds[1][1], bounds[1][2], bounds[2][1], bounds[2][2]
  local x = (e - e0) / (e1 - e0) * w
  local y = (n1 - n) / (n1 - n0) * h
  return x, y, e >= e0 and e <= e1 and n >= n0 and n <= n1
end

-- Points every stepM along a circle, kept only where they fall inside the
-- bounds: the coverage boundary and the refuge edge as dots.
function P.circle(bounds, centerM, radiusM, stepM)
  local count = math.max(12, math.floor(2 * math.pi * radiusM / stepM + 0.5))
  local out = {}
  for i = 0, count - 1 do
    local a = 2 * math.pi * i / count
    local e, n = centerM[1] + radiusM * math.cos(a), centerM[2] + radiusM * math.sin(a)
    if e >= bounds[1][1] and e <= bounds[2][1] and n >= bounds[1][2] and n <= bounds[2][2] then
      out[#out + 1] = { e, n }
    end
  end
  return out
end

return P
