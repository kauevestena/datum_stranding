-- Test only: plays the mission end to end through the real adapters.
local core = require('openmw.core')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local ENU = require('scripts.datum.enu')
local def = require('domain.fixtures.relay_01')
local t, i, at = 0, 1, nil
local steps = {}
local function add(dur, f) steps[#steps + 1] = { dur, f } end
local function go(X) return function() core.sendGlobalEvent('DatumTestMove', { enu = X }) end end
local function act() I.DatumPlayer.surveyAction() end
local function where(id, X)
  return function()
    local v = I.DatumPlayer.getView()
    print(('DATUM_GREY %s want=%.2f,%.2f,%.2f got=%.2f,%.2f,%.2f phase=%s context=%s'):format(
      id, X[1], X[2], X[3], v.X[1], v.X[2], v.X[3], v.phase, tostring(v.context)))
  end
end
local mark
local function pos() return { self.position.x, self.position.y } end
local function speed(name, t0)
  return function()
    local p = pos()
    print(('DATUM_GREY speed %s=%.2f m/s'):format(name, math.sqrt((p[1] - mark[1]) ^ 2 + (p[2] - mark[2]) ^ 2) / (t - mark[3]) / ENU.UNITS_PER_METRE))
  end
end
add(4, function() end)
add(0.1, where('spawn', def.spawnM))
add(1, function() I.Controls.overrideMovementControls(true) self.controls.movement = 1 end)
add(2, function() mark = pos() mark[3] = t end)
add(0.1, speed('walk'))
add(0.5, function() self.controls.movement = 0 I.Controls.overrideMovementControls(false) end)
add(2, go(def.points[1].markM))
add(0.5, act) -- refused: no base yet
add(2, go(def.base.markM))
add(0.1, where('B01', def.base.markM))
add(2.5, act)
add(4, function() print('DATUM_GREY setup running=' .. tostring(I.DatumPlayer.getView().setup)) end)
for _, p in ipairs(def.points) do
  add(3, go(p.markM))
  add(0.1, where(p.id, p.markM))
  add(3, act)
end
add(3, go(def.repeaterM))
add(2, go(def.base.markM))
add(0.1, where('return', def.base.markM))
add(1, act)
add(1, function()
  local r = I.DatumPlayer.getView().report
  print(r and ('DATUM_GREY report good=%d fence=%.3f longest=%.3f pct=%d'):format(r.goodCount, r.fenceLine.lengthM, r.longestBaselineM, r.completionPct) or 'DATUM_GREY no report')
  print('DATUM_GREY_DONE')
end)
return { engineHandlers = { onUpdate = function(dt)
  if dt <= 0 or not I.DatumPlayer.getView() or not steps[i] then return end
  t = t + dt
  if not at then at = t steps[i][2]() end
  -- Keep the test's forward key held: the adapter scales it every frame.
  if t - at >= steps[i][1] then i, at = i + 1, nil end
  if self.controls.movement > 0 then self.controls.movement = 1 end
end } }
