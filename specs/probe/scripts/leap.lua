-- C7.10 (Q50): the leaps at one frame rate (tools/omw_probe.sh --leap FPS),
-- which the runner sets with the engine's own limit. A cricket and a mantis
-- (scripts/leap_one.lua, scripts/leap_global.lua) leap in the clearing; each
-- leap reports how far past or short of its landing place the body came to
-- rest, and how far behind it still was when the leap's time was up. The run
-- passes when each lies within two of the engine's physics steps of its place,
-- and the frame that outlasted the others carries it on by no more than that;
-- and when no cricket was so far behind that the game would think it stopped
-- (C.LEAP_LAG_M) and miss whom it came down on.
local core = require('openmw.core')
local interfaces = require('openmw.interfaces')
local C = require('domain.creature')
local FPS = require('scripts.dodge_fps')

local t, begun, fails, all, lastAt = 0, false, 0, {}, 0
local function log(fmt, ...) print(('DATUM_LEAPRATE ' .. fmt):format(...)) end

return {
  engineHandlers = { onFrame = function(dt)
    local pick = interfaces.DatumProtagonist and interfaces.DatumProtagonist.view()
    if pick and pick.open then interfaces.DatumProtagonist.choose('fem') end
    local journal = interfaces.DatumJournal and interfaces.DatumJournal.view()
    if journal and journal.open then interfaces.UI.removeMode('Journal') end
    t = t + dt
    if t > 3 and not begun then
      begun = true
      core.sendGlobalEvent('DatumLeapsBegin')
    end
  end },
  eventHandlers = {
    DatumLeapEnded = function(e)
      local off = math.sqrt(e.over ^ 2 + e.side ^ 2)
      local ok = off <= e.pace * (2 / 60 + math.max(0, e.longest - 1 / FPS)) 
        and (e.kind ~= 'cricket' or e.behind < C.LEAP_LAG_M)
      fails = fails + (ok and 0 or 1)
      all[#all + 1] = off
      log('%s %.1f m turned=%d stutter=%s ok=%s over=%.2f m side=%.2f m seconds=%.2f behind=%.2f m fps=%.1f longest=%.3f s', e.kind, e.length,
        e.turned, e.stutter and ('%.2f'):format(e.stutter) or '-', tostring(ok), e.over, e.side, e.seconds, e.behind, e.fps, e.longest)
    end,
    DatumLeapsDone = function()
      table.sort(all)
      log('done ok=%s limit=%d leaps=%d fails=%d median=%.2f max=%.2f', tostring(fails == 0), FPS, #all, fails,
        all[math.ceil(#all / 2)], all[#all])
      print('DATUM_VIEWS done')
      core.quit()
    end,
  },
}
