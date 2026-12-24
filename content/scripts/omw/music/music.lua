-- The soundtrack in the game (specs/soundtrack.md): plays the cue that
-- scripts/datum/music.lua sends. It stands in place of the engine's own
-- script of this path, which plays Morrowind's explore and battle folders
-- and, finding none, stops all music on every frame.
-- onFrame, so it goes on while a window pauses the game.
local Player = require('scripts.datum.musicplayer')

local cue = nil

return {
  engineHandlers = { onFrame = function() Player.frame(cue) end },
  eventHandlers = { DatumMusic = function(e) cue = e.cue end },
}
