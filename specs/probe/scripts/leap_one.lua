-- Test-only (tools/omw_probe.sh --leap): a cricket or a mantis that leaps
-- where scripts/leap_global.lua says, by the game's own rule (domain/leap.lua)
-- and the game's own way of moving (scripts/datum/walker.lua), out of the
-- pose each leaps from in the game. Never ships.
local anim = require('openmw.animation')
local core = require('openmw.core')
local self = require('openmw.self')
local I = require('openmw.interfaces')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local L = require('domain.leap')
local Bestiary = require('domain.fixtures.bestiary')

local function enu(p) return ENU.toEnu(ENU.VALLEY_ORIGIN, { p.x, p.y, p.z }) end
local W = require('scripts.datum.walker')(enu, V.toEngine)
local STUTTER_S = 0.15     -- as scripts/dodge.lua's
local SETTLED_S = 0.5

local kind, seconds, run
local function dist(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) end

local function pose()
  if kind == 'cricket' then
    I.AnimationController.playBlendedAnimation('attack1', { startKey = 'start', stopKey = 'stop',
      priority = anim.PRIORITY.Scripted, speed = 1, autoDisable = true })
  else
    I.AnimationController.playBlendedAnimation('dance', { startKey = 'start', stopKey = 'stop',
      priority = anim.PRIORITY.Weapon, loops = 1000, autoDisable = true })
  end
end

local function report(X)
  local a, to = run.from, run.to
  local n = dist(a, to)
  local ux, uy = (to[1] - a[1]) / n, (to[2] - a[2]) / n
  local dx, dy = X[1] - to[1], X[2] - to[2]
  core.sendGlobalEvent('DatumLeapEnded', { kind = kind, round = run.round, length = n, pace = n / seconds, over = dx * ux + dy * uy,
    side = dx * uy - dy * ux, seconds = run.moving, behind = run.behind, fps = run.frames / run.spent, longest = run.longest })
end

local function onUpdate(dt)
  if dt <= 0 or not kind then return end
  if not run then W.standStill() return end
  local X = enu(self.position)
  if run.stage == 'ready' then
    W.faceTo(run.face, dt)
    run.wait = run.wait + dt
    if run.wait >= 0.6 then
      local cmd
      run.stage, run.timer, run.from, run.last, run.moving = 'air', 0, X, X, 0
      run.frames, run.spent, run.longest = 0, 0, 0
      run.leap, cmd = L.start(run.to, dist(X, run.to), seconds, dt)
      W.leapOn(cmd, seconds, kind == 'cricket' and 'attack1' or 'dance')
    end
    return
  end
  run.timer = run.timer + dt
  if run.stage == 'air' then
    local cmd = L.step(run.leap, seconds, run.timer, dt)
    if cmd then W.leapOn(cmd, seconds) else W.standStill() run.stage, run.behind = 'down', dist(X, run.to) end
    run.frames, run.spent, run.longest = run.frames + 1, run.spent + dt, math.max(run.longest, dt)
  end
  if dist(X, run.last) > 0.02 then run.moving = run.timer end
  run.last = X
  if run.stutter and run.timer >= run.stutter then
    run.stutter = nil
    local from = core.getRealTime()
    while core.getRealTime() - from < STUTTER_S do end
  end
  if run.stage == 'down' and run.timer - run.moving > SETTLED_S then
    report(X)
    run = nil
  end
end

return {
  engineHandlers = {
    onInit = function(data)
      kind = data.kind
      seconds = kind == 'cricket' and Bestiary.kinds.cricket.medium.leapSeconds or Bestiary.harmless.mantis.leapSeconds
    end,
    onUpdate = onUpdate,
  },
  eventHandlers = {
    DatumLeapGo = function(e)
      run = { round = e.round, to = e.to, face = e.face, stutter = e.stutter, stage = 'ready', wait = 0 }
      pose()
    end,
  },
}
