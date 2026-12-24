-- Plays the soundtrack (specs/soundtrack.md), for the player script
-- (scripts/omw/music/music.lua) and the menu script (musictitle.lua): the cue's piece
-- after the one before fades out, again after its rest once it ends. The
-- engine's Audio options set the volume; a cue with no file is silent.
local ambient = require('openmw.ambient')
local core = require('openmw.core')
local vfs = require('openmw.vfs')
local Mu = require('domain.music')

local Player = {}
local playing = nil            -- the cue on, 'none' when silent, nil before the first
local heard, endedAt = false, nil   -- the engine has reported it playing; when it stopped

function Player.frame(cue)
  -- Menu scripts have no core.sound.
  if not cue or (core.sound and not core.sound.isEnabled()) then return end
  local path = Mu.path(cue)
  if path and not vfs.fileExists(path) then path = nil end
  local want = path and cue or 'none'
  if want ~= playing then
    if path then ambient.streamMusic(path, { fadeOut = Mu.fade(cue) }) else ambient.stopMusic() end
    print(('DATUM_MUSIC play=%s'):format(path or 'silence'))
    playing, heard, endedAt = want, false, nil
  elseif path then
    if ambient.isMusicPlaying() then
      heard, endedAt = true, nil
    elseif heard then
      -- It has played through: again, after its rest.
      local now = core.getRealTime()
      endedAt = endedAt or now
      if now - endedAt >= (Mu.REST_S[cue] or 0) then playing = nil end
    end
  end
end

return Player
