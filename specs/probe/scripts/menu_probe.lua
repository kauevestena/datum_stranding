-- M6.2: the title screen probe (tools/omw_probe.sh --menu). Runs in the main
-- menu, before any game: captures the title screen, opens Credits by
-- clicking its button (the wrapper captures the roll 3 s in: no script
-- runs while the engine plays a video) and ends the run once the roll is
-- over and the menu is back.
local core = require('openmw.core')
local menu = require('openmw.menu')

-- Where the engine puts the Credits button at 1280 x 720 with no save
-- (New, Options, Credits, Exit), as the template lays its buttons out.
local CREDITS = { 640, 625 }

local start, step, clicked = nil, 0, nil

return {
  engineHandlers = {
    onFrame = function()
      if menu.getState() ~= menu.STATE.NoGame then return end
      local now = core.getRealTime()
      start = start or now
      if step == 0 and now - start > 4 then
        step = 1
        print('DATUM_MENU title')
        print('DATUM_SHOT menu-title')
      elseif step == 1 and now - start > 6 then
        step = 2
        clicked = now
        print(string.format('DATUM_CLICK %d %d menu-credits', CREDITS[1], CREDITS[2]))
      elseif step == 2 and now - clicked > 8 then
        -- Frames come again only after the roll: it has played through.
        step = 3
        print(string.format('DATUM_MENU credits played=%.0f', now - clicked))
        print('DATUM_SHOT menu-back')
      elseif step == 3 and now - clicked > 10 then
        step = 4
        print('DATUM_VIEWS done')
      end
    end,
  },
}
