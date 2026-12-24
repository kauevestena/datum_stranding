-- The soundtrack at the title screen, before any game is loaded.
local menu = require('openmw.menu')
local Player = require('scripts.datum.musicplayer')

return {
  engineHandlers = {
    onFrame = function()
      if menu.getState() == menu.STATE.NoGame then Player.frame('title') end
    end,
  },
}
