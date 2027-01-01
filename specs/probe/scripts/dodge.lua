-- C7.9 (Q50): the dodge at one frame rate (tools/omw_probe.sh --dodge FPS),
-- which the runner sets with the engine's own limit. On flat ground in the
-- standalone slice, every direction is dodged from standing, out of a walk, a
-- run and a crouched walk, and through a stutter, as the Space key starts it:
-- the move key held, the Jump trigger fired between two frames. Each reports
-- how far it went, and the run passes when all cover the dodge's distance
-- within TOL_M.
local core = require('openmw.core')
local input = require('openmw.input')
local interfaces = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')
local ENU = require('scripts.datum.enu')
local V = require('scripts.datum.valley')
local F = require('domain.field')
local def = require('domain.fixtures.relay_01')
local FPS = require('scripts.dodge_fps')

local d = def.encounter.dodge
-- The engine's movement goes in physics steps of a sixtieth of a second, and
-- where they fall in a frame is its own affair: two of them at the dodge's pace.
local TOL_M = 2 * d.distanceM / d.durationSeconds / 60
local P, A = { -22, 18, 0 }, { -38, 30, 0 }   -- the clearing, as scripts/probe.lua's dodges
local WAYS = { { 'forward', 1, 0 }, { 'back', -1, 0 }, { 'left', 0, -1 }, { 'right', 0, 1 } }

local function log(fmt, ...) print(('DATUM_DODGERATE ' .. fmt):format(...)) end
local function here() local p = self.position return ENU.toEnu(ENU.VALLEY_ORIGIN, { p.x, p.y, p.z }) end
local function distH(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) end

-- A stutter: one frame of the dodge made this long, its first, second or
-- third by round, by holding the script up.
local STUTTER_S = 0.15

local tries = {}
for _, how in ipairs({ { 'standing', 2 }, { 'walking', 1 }, { 'running', 2 }, { 'crouched', 1 }, { 'stutter', 3 } }) do
  for round = 1, how[2] do
    for _, w in ipairs(WAYS) do tries[#tries + 1] = { way = w, how = how[1], round = round } end
  end
end
-- The pace it is going at before the dodge, in m/s.
local function leadMps(try)
  local p = def.encounter.player
  local mps = ({ walking = p.walkMps, running = p.runMps, crouched = F.CROUCH.walkMps })[try.how] or 0
  return mps * F.DIRECTION_FACTOR[try.way[1]]
end

local t, at, stage, since = 0, 0, 'start', 0
local frames, longest, spent = 0, 0, 0
local ended, began = nil, 0
local fails, total, all = 0, 0, {}

local function controls(m, s, run)
  self.controls.movement, self.controls.sideMovement, self.controls.run = m, s, run
  self.controls.sneak = false
end
local function enter(name) stage, since = name, t end

local function onFrame(dt)
  local pick = interfaces.DatumProtagonist and interfaces.DatumProtagonist.view()
  if pick and pick.open then interfaces.DatumProtagonist.choose('fem') end
  local journal = interfaces.DatumJournal and interfaces.DatumJournal.view()
  if journal and journal.open then interfaces.UI.removeMode('Journal') end
  if dt <= 0 or stage == 'done' then return end
  t = t + dt
  if stage == 'start' then
    if t > 3 then
      interfaces.Controls.overrideMovementControls(true)
      types.Player.setControlSwitch(self, types.Player.CONTROL_SWITCH.Looking, false)
      enter('next')
    end
    return
  end
  local try = tries[at]
  if stage == 'next' then
    at = at + 1
    if at > #tries then
      table.sort(all)
      log('done ok=%s limit=%d fps=%.1f dodges=%d fails=%d min=%.2f median=%.2f max=%.2f', tostring(fails == 0), FPS,
        frames / spent, total, fails, all[1], all[math.ceil(#all / 2)], all[#all])
      print('DATUM_VIEWS done')
      enter('done')
      core.quit()
      return
    end
    controls(0, 0, false)
    interfaces.Controls.overrideMovementControls(true)
    local p = V.toEngine(P)
    core.sendGlobalEvent('DatumDodgeStand', { x = p[1], y = p[2], z = p[3] + 100, yaw = V.yawTowards(P, A) })
    enter('stand')
  elseif stage == 'stand' then
    -- With the half second it stood after the last one, the dodge's cooldown is over.
    if t - since > 0.6 then
      if leadMps(try) > 0 then
        controls(try.way[2], try.way[3], try.how == 'running')
        self.controls.sneak = try.how == 'crouched'
      end
      enter('lead')
    end
  elseif stage == 'dodge' then
    try.frames, try.spent, try.longest = try.frames + 1, try.spent + dt, math.max(try.longest, dt)
    if try.how == 'stutter' and try.frames == try.round then
      local from = core.getRealTime()
      while core.getRealTime() - from < STUTTER_S do end
    end
    if ended and t - ended.t > 0.5 then
      -- The dodge tells where it began; the body has come to rest since. The
      -- frame before it was still on its way: what it walked is not the dodge's.
      local a = ENU.toEnu(ENU.VALLEY_ORIGIN, { ended.from.x, ended.from.y, ended.from.z })
      local moved = distH(a, here()) - leadMps(try) * try.before
      local ok = began == 1 and ended.direction == try.way[1] and math.abs(moved - d.distanceM) <= TOL_M
      total, fails = total + 1, fails + (ok and 0 or 1)
      frames, spent, longest = frames + try.frames, spent + try.spent, math.max(longest, try.longest)
      all[#all + 1] = moved
      log('%s %s ok=%s moved=%.2f m seconds=%.2f fps=%.1f longest=%.3f s', try.way[1], try.how,
        tostring(ok), moved, ended.seconds, try.frames / try.spent, try.longest)
      enter('next')
    elseif t - since > 3 then
      total, fails = total + 1, fails + 1
      all[#all + 1] = 0
      log('%s %s ok=false no dodge', try.way[1], try.how)
      enter('next')
    end
  end
end

-- The key is pressed between two frames: after the scripts' update of one and
-- before the movement of the next.
local function onUpdate(dt)
  local try = tries[at]
  if dt <= 0 or stage ~= 'lead' or t - since <= (leadMps(try) > 0 and 0.4 or 0.1) then return end
  if leadMps(try) == 0 then controls(try.way[2], try.way[3], false) end
  try.frames, try.spent, try.longest, try.before, ended, began = 0, 0, 0, dt, nil, 0
  input.activateTrigger('Jump')
  enter('dodge')
end

return {
  engineHandlers = { onFrame = onFrame, onUpdate = onUpdate },
  eventHandlers = {
    DatumDodge = function(e)
      if e.phase == 'start' then began = began + 1 end
      if e.phase == 'end' then ended = e ended.t = t controls(0, 0, false) end
    end,
  },
}
