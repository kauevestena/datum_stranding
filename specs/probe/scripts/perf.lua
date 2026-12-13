-- M6.7 frame-time probe (tools/omw_probe.sh --perf, N03): a new game on
-- Hard, the road from the spawn walked as the warm-up, then one forest
-- traversal recorded twice, the same way: the sheltered path, the final leg
-- and the repeater path out to the broken repeater and back to the forest
-- edge, running. Every frame's real duration is kept while the world runs
-- (core.getRealFrameDuration), and each traversal reports its median frame
-- rate, its 95th-percentile frame time, its slowest frame and its stalls.
--
-- The ants of Hard patrol, see, pursue and strike as in play, so their cost
-- is in the measurement; the surveyor's health is topped up after each hit,
-- so no incapacitation moves the run off its path and the two traversals
-- stay the same.
local core = require('openmw.core')
local interfaces = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local def = require('domain.fixtures.relay_01')

local LEVEL = 'hard'
local TARGET_FPS = 30      -- N03: median frame rate at least this
local TARGET_P95_MS = 50   -- N03: 95th-percentile frame time at most this
local STALL_MS = 100       -- a frame this long is a stall
local TURN = 8             -- radians per second
local LIMIT_S = 300        -- seconds a traversal may take before the run fails
local REACH_M = 1.5

local L = def.layout
local function rev(t) local r = {} for i = #t, 1, -1 do r[#r + 1] = t[i] end return r end
local function join(...)
  local out = {}
  for _, line in ipairs({ ... }) do
    for _, p in ipairs(line) do
      local last = out[#out]
      if not last or last[1] ~= p[1] or last[2] ~= p[2] then out[#out + 1] = p end
    end
  end
  return out
end
-- The warm-up: the road from the spawn to the forest edge.
local WARMUP = {}
for i = 2, #L.roadM do WARMUP[#WARMUP + 1] = L.roadM[i] end
-- The traversal: out to the repeater and back to the forest edge.
local OUT = join(L.shelteredPathM, L.finalLegM, L.repeaterPathM)
local TRAVERSAL = join(OUT, rev(OUT))

local function here() local p = self.position return ENU.toEnu(ENU.VALLEY_ORIGIN, { p.x, p.y, p.z }) end
local function distH(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) end
local function log(fmt, ...) print(('DATUM_PERF ' .. fmt):format(...)) end

local state = 'start'   -- start, warmup, traversal, done
local t, stateStart = 0, 0
local line, index = WARMUP, 1
local run = 0           -- the traversal being recorded, 1 or 2
local samples, distance, last = {}, 0, nil
local results = {}
local stuck = { at = nil, best = math.huge, since = 0, side = 0 }

local function stop() self.controls.movement, self.controls.sideMovement, self.controls.run = 0, 0, false end

local function head(goal, dt)
  local want = V.yawTowards(here(), goal)
  local d = want - self.rotation:getYaw()
  d = (d + math.pi) % (2 * math.pi) - math.pi
  local step = TURN * dt
  self.controls.yawChange = math.max(-step, math.min(step, d))
  self.controls.movement = math.abs(d) < 1.0 and 1 or 0
  self.controls.run = true
end

local function quantile(sorted, f) return sorted[math.max(1, math.ceil(#sorted * f))] end

local function summarise(n, seconds)
  local sorted = {}
  local stalls, total = 0, 0
  for i, d in ipairs(samples) do
    sorted[i] = d
    total = total + d
    if d * 1000 > STALL_MS then stalls = stalls + 1 end
  end
  table.sort(sorted)
  local median = quantile(sorted, 0.5)
  local r = {
    samples = #sorted, seconds = seconds, wall = total,
    medianFps = 1 / median, p95Ms = quantile(sorted, 0.95) * 1000, maxMs = sorted[#sorted] * 1000,
    meanFps = #sorted / total, stalls = stalls, distance = distance,
  }
  r.ok = r.medianFps >= TARGET_FPS and r.p95Ms <= TARGET_P95_MS
  log('traversal=%d ok=%s samples=%d seconds=%.1f median_fps=%.1f p95_ms=%.1f max_ms=%.1f mean_fps=%.1f stalls=%d distance=%.0f',
    n, tostring(r.ok), r.samples, r.wall, r.medianFps, r.p95Ms, r.maxMs, r.meanFps, r.stalls, r.distance)
  return r
end

local function begin(n)
  run, samples, distance, last = n, {}, 0, here()
  line, index = TRAVERSAL, 1
  state, stateStart = 'traversal', t
  stuck.best, stuck.since, stuck.side = math.huge, t, 0
  log('traversal=%d start at=%.0f,%.0f points=%d t=%.1f', n, last[1], last[2], #TRAVERSAL, t)
end

local function finish()
  stop()
  state = 'done'
  local a, b = results[1], results[2]
  local worse = b.stalls > a.stalls
  log('done ok=%s target=median>=%dfps,p95<=%dms worse_stalls=%s stalls=%d,%d',
    tostring(a.ok and b.ok), TARGET_FPS, TARGET_P95_MS, tostring(worse), a.stalls, b.stalls)
  print('DATUM_VIEWS done')
  core.quit()
end

-- Toward the current point of the line; true at its end.
local function follow(dt)
  local X = here()
  local goal = line[index]
  if distH(X, goal) < REACH_M then
    index = index + 1
    stuck.best, stuck.since = math.huge, t
    if index > #line then stop() return true end
    goal = line[index]
  end
  -- No closer by half a metre in 3 s (an ant in the way, a tree): a second's
  -- sidestep, as a player would.
  local d = distH(X, goal)
  if d < stuck.best - 0.5 then stuck.best, stuck.since = d, t end
  if t - stuck.since > 3 then
    stuck.side, stuck.since, stuck.best = 1.0, t, d
    log('sidestep at=%.0f,%.0f toward=%.0f,%.0f t=%.1f', X[1], X[2], goal[1], goal[2], t)
  end
  head(goal, dt)
  if stuck.side > 0 then
    stuck.side = stuck.side - dt
    self.controls.sideMovement = 1
  else
    self.controls.sideMovement = 0
  end
  return false
end

local function onUpdate(dt)
  if dt <= 0 or state == 'done' then return end
  t = t + dt
  -- Hits land as in play; health is topped up so none incapacitates.
  local health = types.Actor.stats.dynamic.health(self)
  if health.current < health.base then health.current = health.base end
  interfaces.Controls.overrideMovementControls(true)
  if state == 'start' then
    if stateStart == 0 then
      interfaces.DatumSettings.setLevel(LEVEL)
      log('start level=%s warmup=%d traversal=%d t=%.1f', LEVEL, #WARMUP, #TRAVERSAL, t)
      stateStart = t
    end
    -- The level applies on the next unpaused update.
    if t > 3 then state, stateStart, line, index = 'warmup', t, WARMUP, 1 end
    return
  end
  if state == 'warmup' then
    if follow(dt) then
      log('warmup done seconds=%.1f', t - stateStart)
      begin(1)
    elseif t - stateStart > LIMIT_S then
      log('done ok=false why=warmup-timeout t=%.1f', t) state = 'done' core.quit()
    end
    return
  end
  -- A traversal.
  local X = here()
  distance = distance + distH(X, last)
  last = X
  if follow(dt) then
    results[run] = summarise(run, t - stateStart)
    if run == 1 then begin(2) else finish() end
  elseif t - stateStart > LIMIT_S then
    log('done ok=false why=traversal-timeout traversal=%d t=%.1f', run, t)
    state = 'done'
    core.quit()
  end
end

-- The briefing opens on the pack at the spawn and pauses the game: the
-- protagonist is picked and play goes on. Frames are kept only while the
-- world runs during a traversal.
local journalOpen = nil
local function onFrame()
  local P = interfaces.DatumProtagonist
  local v = P and P.view()
  if v and v.open then P.choose('fem') end
  local J = interfaces.DatumJournal
  local j = J and J.view()
  if j and j.open then
    journalOpen = journalOpen or core.getRealTime()
    if core.getRealTime() - journalOpen > 1.0 then interfaces.UI.removeMode('Journal') end
  else
    journalOpen = nil
  end
  if state == 'traversal' and not core.isWorldPaused() then
    local d = core.getRealFrameDuration()
    if d and d > 0 then samples[#samples + 1] = d end
  end
end

return { engineHandlers = { onUpdate = onUpdate, onFrame = onFrame } }
