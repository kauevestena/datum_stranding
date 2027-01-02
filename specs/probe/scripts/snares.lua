-- C7.11: the snares of Survival (tools/omw_probe.sh --snares; F14). The
-- Surveyor walks up to one of each kind, as a player would. Each is not there
-- until the hunch has warned, and then lies at its site, its own kind, with the
-- slope of the ground. The wire is shot with the pistol: a round past it does
-- nothing, one at it disarms it. The sapling is disarmed by hand. The cloth
-- catches the Surveyor. The scrap is shot at from afar, first with the ground
-- before it, then clear. Each lies sprung afterwards, and all are gone once
-- the mission leaves Survival. Pictures of each kind on the way. C7.15: each
-- that goes off is heard once, its own sound; by hand nothing is.
local camera = require('openmw.camera')
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local util = require('openmw.util')
local vfs = require('openmw.vfs')
local I = require('openmw.interfaces')
local ENU = require('scripts.datum.enu')
local Sn = require('domain.snares')
local V = require('scripts.datum.valley')

local U = ENU.UNITS_PER_METRE
local Actor = types.Actor
local def = require('domain.fixtures.relay_01')
local t, fails, checks, told, health = 0, 0, 0, nil, nil

local function check(name, ok, detail)
  checks, fails = checks + 1, fails + (ok and 0 or 1)
  print(('DATUM_SNARES check %s ok=%s %s'):format(name, tostring(ok == true), detail or ''))
end
local function till(done, most)
  local from = t
  while not done() and t - from < most do coroutine.yield() end
  return done()
end
local function pause(s) till(function() return false end, s) end
local function ask(id)
  told = nil
  core.sendGlobalEvent('DatumSnaresAsk', { id = id })
  till(function() return told ~= nil end, 3)
  return told or {}
end
local function shot(name) print('DATUM_SHOT ' .. name) pause(1.2) end
local stride, trigger = 0, 0     -- the keys held, set again every frame
local function walk(on) stride = on and 1 or 0 end
local function go(at, towards) walk(false) core.sendGlobalEvent('DatumSnaresGo', { at = at, towards = towards }) pause(1.2) end
local function wield(on)
  if on then
    local inv = Actor.inventory(self)
    Actor.setEquipment(self, { [Actor.EQUIPMENT_SLOT.CarriedRight] = inv:find('ds_pistol'),
      [Actor.EQUIPMENT_SLOT.Ammunition] = inv:find('ds_pistol_round') })
  end
  Actor.setStance(self, on and Actor.STANCE.Weapon or Actor.STANCE.Nothing)
  pause(1.5)
end
-- Turns the Surveyor until the middle of the view is on a place, as the mouse
-- would, and fires once.
local function fireAt(p)
  local off
  till(function()
    local d = p - camera.getPosition()
    local yaw, pitch = math.atan2(d.x, d.y), math.atan2(-d.z, math.sqrt(d.x * d.x + d.y * d.y))
    local along = camera.viewportToWorldVector(util.vector2(0.5, 0.5))
    local dy = util.normalizeAngle(yaw - math.atan2(along.x, along.y))
    local dp = pitch - math.atan2(-along.z, math.sqrt(along.x ^ 2 + along.y ^ 2))
    self.controls.yawChange, self.controls.pitchChange = dy * 0.3, dp * 0.3
    off = math.max(math.abs(dy), math.abs(dp))
    return off < 0.002
  end, 4)
  self.controls.yawChange, self.controls.pitchChange = 0, 0
  pause(0.2)
  trigger = 1
  pause(0.4)
  trigger = 0
  pause(1.2)
  return off
end
-- From its side, a little above, by a camera that stands still.
local function portrait(name, info, kind)
  local big = kind == 'sapling'
  local d = (big and (name:find('sprung') and 3.8 or 2.7) or 1.55) * U
  local yaw = info.rotation:getYaw() + math.rad(200)
  local look = info.position + info.rotation * (util.vector3(big and -0.45 or -0.22, 0, big and (name:find('sprung') and 0.95 or 0.6) or 0.2) * U)
  local cam = look + util.vector3(math.sin(yaw) * d, math.cos(yaw) * d, (big and 0.5 or 0.75) * U)
  local v = look - cam
  camera.setMode(camera.MODE.Static)
  camera.setStaticPosition(cam)
  camera.setYaw(math.atan2(v.x, v.y))
  camera.setPitch(math.atan2(-v.z, math.sqrt(v.x * v.x + v.y * v.y)))
  pause(0.5)
  shot(name)
  camera.setMode(camera.MODE.ThirdPerson)
  pause(0.3)
end

-- The first of a kind's sites (scripts/snares_global.lua arms the same).
local function siteOf(kind)
  for _, site in ipairs(def.layout.trapSites) do
    if Sn.kind(def, site.id) == kind then return site end
  end
end

local function run()
  pause(3)
  I.Controls.overrideCombatControls(true)
  I.Controls.overrideMovementControls(true)
  core.sendGlobalEvent('DatumSnaresBegin')
  I.DatumSettings.setLevel('survival')
  pause(1.5)
  core.sendGlobalEvent('DatumSnaresBegin')   -- the level's own selection replaced
  health = Actor.stats.dynamic.health(self)
  for _, kind in ipairs(Sn.KINDS) do
    local site = siteOf(kind)
    local c = site.centerM
    local far = math.sqrt(c[1] ^ 2 + c[2] ^ 2)
    local function back(d) return { c[1] - c[1] / far * d, c[2] - c[2] / far * d, c[3] } end
    health.current = health.base
    go(back(5), c)
    local was = ask(site.id)
    check('unseen-' .. kind, was.armed and not was.spotted and was.record == nil, 'record=' .. tostring(was.record))
    -- Up to it until the hunch warns, then still.
    walk(true)
    local warned = till(function() return I.DatumHud.view().hunchId == site.id end, 6)
    walk(false)
    pause(0.8)
    local now = ask(site.id)
    local p = V.toEngine(c)
    local off = now.position and math.sqrt((now.position.x - p[1]) ^ 2 + (now.position.y - p[2]) ^ 2) / U or 99
    check('shows-' .. kind, warned and now.spotted and now.record == 'ds_snare_' .. kind and off < 0.05 and now.leanDeg < 25,
      ('record=%s off=%.2f m lean=%.1f deg'):format(tostring(now.record), off, now.leanDeg or -1))
    if now.position then
      shot('snare-' .. kind .. '-seen')
      portrait('snare-' .. kind, now, kind)
      local middle = now.position + util.vector3(0, 0, 0.1 * U)
      local rounds = Actor.inventory(self):countOf('ds_pistol_round')
      if kind == 'wire' then
        wield(true)
        local aimed = fireAt(middle + util.vector3(now.position.y - self.position.y, self.position.x - now.position.x, 0):normalize() * 1.6 * U)
        local after = ask(site.id)
        check('missed', after.armed and after.shot == 0 and after.record == now.record
          and Actor.inventory(self):countOf('ds_pistol_round') == rounds - 1, ('aimed=%.3f shot=%d'):format(aimed, after.shot))
        aimed = fireAt(middle)
        after = ask(site.id)
        check('shot', not after.armed and after.shot == 1, ('aimed=%.3f shot=%d'):format(aimed, after.shot))
        wield(false)
      elseif kind == 'sapling' then
        -- Nearer, within a hand's reach of it and short of the snare itself.
        go(back(1.7), c)
        core.sendGlobalEvent('DatumSurveyAction')
        pause(def.encounter.trap.disarmSeconds + 0.8)
        local after = ask(site.id)
        check('by-hand', not after.armed and after.hand == 1, 'hand=' .. after.hand)
      elseif kind == 'cloth' then
        walk(true)
        till(function() return Actor.getCurrentSpeed(self) == 0 end, 0.3)
        till(function() local s = ask(site.id) return s.triggered == 1 end, 4)
        walk(false)
        check('caught', told.triggered == 1 and not told.armed, 'triggered=' .. told.triggered)
        pause(def.encounter.trap.immobiliseSeconds + 0.5)
      else
        go(back(12), c)
        wield(true)
        fireAt(now.position - (now.position - self.position):normalize() * 6 * U - util.vector3(0, 0, 0.3 * U))
        local after = ask(site.id)
        check('ground-before-it', after.armed and after.shot == 1, 'shot=' .. after.shot)
        fireAt(middle)
        after = ask(site.id)
        check('shot-from-afar', not after.armed and after.shot == 2, 'shot=' .. after.shot)
        wield(false)
      end
      local after = ask(site.id)
      check('sprung-' .. kind, after.record == 'ds_snare_' .. kind .. '_sprung', 'record=' .. tostring(after.record))
      check('heard-' .. kind, after.heard == (kind == 'sapling' and 'nothing' or kind), 'heard=' .. tostring(after.heard))
      if after.position then portrait('snare-' .. kind .. '-sprung', after, kind) end
    end
  end
  -- The sapling's too, which the hand kept silent.
  for _, kind in ipairs(Sn.KINDS) do
    local record = core.sound.records['ds_snare_' .. kind .. '_off']
    check('sound-' .. kind, record ~= nil and vfs.fileExists(record.fileName), 'file=' .. tostring(record and record.fileName))
  end
  I.DatumSettings.setLevel('hard')
  pause(1.0)
  local left = {}
  for _, kind in ipairs(Sn.KINDS) do
    local id = siteOf(kind).id
    if ask(id).record then left[#left + 1] = id end
  end
  check('gone', #left == 0, 'left=' .. table.concat(left, ','))
  print(('DATUM_SNARES done ok=%s checks=%d fails=%d'):format(tostring(fails == 0), checks, fails))
  print('DATUM_VIEWS done')
  core.quit()
end

local co = coroutine.create(run)
return {
  engineHandlers = { onFrame = function(dt)
    local pick = I.DatumProtagonist and I.DatumProtagonist.view()
    if pick and pick.open then I.DatumProtagonist.choose('fem') end
    local journal = I.DatumJournal and I.DatumJournal.view()
    if journal and journal.open then I.UI.removeMode('Journal') end
    t = t + dt
    self.controls.movement, self.controls.run, self.controls.use = stride, false, trigger
    if coroutine.status(co) == 'dead' then return end
    local ok, err = coroutine.resume(co)
    if not ok then
      print('DATUM_SNARES done ok=false error=' .. tostring(err))
      core.quit()
    end
  end },
  eventHandlers = { DatumSnaresTold = function(e) told = e end },
}
