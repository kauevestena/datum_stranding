-- Plays the soundtrack (specs/soundtrack.md), for the player script
-- (scripts/omw/music/music.lua) and the menu script (musictitle.lua): the
-- cue's piece after the one before fades out, again after its rest once it
-- ends, its versions taking turns. The engine's Audio options set the
-- volume; a cue with no file is silent.
local ambient = require('openmw.ambient')
local core = require('openmw.core')
local vfs = require('openmw.vfs')
local Mu = require('domain.music')

local Player = {}
local playing = nil                 -- the cue on, 'none' when silent, nil before the first
local since, endedAt = nil, nil     -- when the engine first reported it playing; when it stopped
local turns, versions = {}, {}      -- cue -> whose turn it is; cue -> its files. Not saved.

local function files(cue)
  versions[cue] = versions[cue] or Mu.versions(cue, vfs.fileExists)
  return versions[cue]
end

-- The version on gives up its turn if it has been heard enough.
local function heard(now, ended)
  if since then turns[playing] = Mu.nextTurn(turns[playing], #files(playing), now - since, ended) end
  since, endedAt = nil, nil
end

function Player.frame(cue)
  -- Menu scripts have no core.sound.
  if not cue or (core.sound and not core.sound.isEnabled()) then return end
  local now = core.getRealTime()
  local want = files(cue)[1] and cue or 'none'
  if want == playing and since and not ambient.isMusicPlaying() then
    -- It has played through: the next version, after its rest.
    endedAt = endedAt or now
    if now - endedAt < (Mu.REST_S[cue] or 0) then return end
    heard(endedAt, true)
    playing = nil
  end
  if want ~= playing then
    heard(now, false)
    if want == 'none' then
      ambient.stopMusic()
      print('DATUM_MUSIC play=silence')
    else
      turns[cue] = turns[cue] or 1
      local path = files(cue)[turns[cue]]
      ambient.streamMusic(path, { fadeOut = Mu.fade(cue) })
      print(('DATUM_MUSIC play=%s'):format(path))
    end
    playing = want
  elseif want ~= 'none' and ambient.isMusicPlaying() then
    since, endedAt = since or now, nil
  end
end

return Player
