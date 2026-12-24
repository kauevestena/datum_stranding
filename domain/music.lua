-- Which piece of the soundtrack a moment calls for (specs/soundtrack.md):
-- pure rules, read by the engine's music scripts. Music follows what the
-- Surveyor already knows: it never announces a creature that has not seen
-- them, a false fix or Kauê's coming.
local Mu = {}

-- The cue of a moment -> its piece in content/music/datum. A piece not
-- written or not approved has no file yet: its moments are silent.
Mu.PIECES = {
  title = "crepusculo", field = "nevoa", pursuit = "casca", refuge = "refugio", basement = "porao",
  breach = "brecha", kaue = "kaue", account = "relato", credits = "creditos",
}
-- Seconds the pursuit's music outlasts the last creature after the
-- Surveyor, so one that loses them for a moment does not cut it.
Mu.PURSUIT_HOLD_S = 6.0
-- Seconds of quiet between a piece's end and its next play. The others
-- start again at once.
Mu.REST_S = { field = 45, refuge = 45, basement = 20 }
-- Fade of the piece before (seconds): short into danger.
Mu.FADE_S = { pursuit = 0.5, kaue = 0.5 }
Mu.FADE_DEFAULT_S = 2.0

function Mu.path(cue)
  local piece = cue and Mu.PIECES[cue]
  return piece and ("music/datum/" .. piece .. ".ogg") or nil
end

function Mu.fade(cue) return Mu.FADE_S[cue] or Mu.FADE_DEFAULT_S end

-- Whether a creature in this mode is after the Surveyor.
function Mu.hunts(mode) return mode == "pursue" or mode == "attack" end

function Mu.new() return { hold = 0 } end

-- The cue now, or nil for silence. facts:
--   finale    the game's end; basement: between missions
--   duel      mission 10's record (domain/duel.lua), or nil
--   rescue    mission 9's record (domain/rescue.lua), or nil
--   hunted    a creature is after the Surveyor
--   restored  a checkpoint was restored since the last step
--   refuge    they stand in the refuge
function Mu.step(ms, facts, dt)
  if facts.hunted then ms.hold = Mu.PURSUIT_HOLD_S
  elseif facts.restored or facts.basement then ms.hold = 0
  else ms.hold = math.max(0, ms.hold - dt) end

  if facts.finale then return "credits" end
  if facts.basement then return "basement" end
  local du = facts.duel
  if du then
    if du.kneeled then return "account" end
    if du.down then return nil end          -- he has fallen: quiet until they kneel
    if du.came then return "kaue" end
    if du.jamStarted then return nil end    -- the jam takes the music with the satellites
  end
  local rs = facts.rescue
  if rs and rs.started and not rs.ended then return "breach" end
  if ms.hold > 0 then return "pursuit" end
  return facts.refuge and "refuge" or "field"
end

return Mu
