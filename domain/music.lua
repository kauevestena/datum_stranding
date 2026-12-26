-- Which piece of the soundtrack a moment calls for (specs/soundtrack.md):
-- pure rules, read by the engine's music scripts. Music follows what the
-- Surveyor already knows: it never announces a creature that has not seen
-- them, a false fix or Kauê's coming.
local Mu = {}

-- The cue of a moment -> its pieces in content/music/datum: the main
-- version, then the others, which take turns with it. A cue whose file is
-- missing is silent.
Mu.PIECES = {
  title = { "crepusculo", "crepusculo_first" }, field = { "nevoa", "nevoa_first" },
  pursuit = { "casca", "casca_first" }, refuge = { "refugio" }, basement = { "porao" }, breach = { "brecha" },
  kaue = { "kaue" }, account = { "relato" }, credits = { "creditos" },
}
-- A version has had its turn once it has been heard this long, or to its
-- end: a pursuit seldom lasts a whole piece.
Mu.TURN_S = 20
-- Seconds the pursuit's music outlasts the last creature after the
-- Surveyor, so one that loses them for a moment does not cut it.
Mu.PURSUIT_HOLD_S = 6.0
-- Seconds on the other side of the refuge's edge before the music follows,
-- so walking along it does not keep changing the piece.
Mu.EDGE_S = 3.0
-- Seconds of quiet between a piece's end and its next play. The others
-- start again at once.
Mu.REST_S = { field = 45, refuge = 45, basement = 20 }
-- Fade of the piece before (seconds): short into danger.
Mu.FADE_S = { pursuit = 0.5, kaue = 0.5 }
Mu.FADE_DEFAULT_S = 2.0

function Mu.path(piece) return "music/datum/" .. piece .. ".ogg" end

-- The files of a cue that `exists` finds, the main version first.
function Mu.versions(cue, exists)
  local out = {}
  for _, piece in ipairs(cue and Mu.PIECES[cue] or {}) do
    if exists(Mu.path(piece)) then out[#out + 1] = Mu.path(piece) end
  end
  return out
end

-- Whose turn is next, of `count` versions, after version `turn` was heard
-- for `seconds` or to its end.
function Mu.nextTurn(turn, count, seconds, ended)
  if not ended and seconds < Mu.TURN_S then return turn end
  return turn % count + 1
end

function Mu.fade(cue) return Mu.FADE_S[cue] or Mu.FADE_DEFAULT_S end

-- Whether a creature in this mode is after the Surveyor.
function Mu.hunts(mode) return mode == "pursue" or mode == "attack" end

function Mu.new() return { hold = 0, edge = 0 } end

-- The cue now, or nil for silence. facts:
--   finale    the game's end; basement: between missions
--   duel      mission 10's record (domain/duel.lua), or nil
--   attack    mission 9's record (domain/attack.lua), or nil; reported: its report is filed
--   hunted    a creature is after the Surveyor
--   restored  a checkpoint was restored since the last step
--   refuge    they stand in the refuge
local function moment(ms, facts, dt)
  if facts.hunted then ms.hold = Mu.PURSUIT_HOLD_S
  elseif facts.restored or facts.basement then ms.hold = 0
  else ms.hold = math.max(0, ms.hold - dt) end
  local edge = ms.edge
  ms.edge = 0

  if facts.finale then return "credits" end
  if facts.basement then return "basement" end
  local du = facts.duel
  if du then
    if du.kneeled then return "account" end
    if du.down then return nil end          -- he has fallen: quiet until they kneel
    if du.came then return "kaue" end
    if du.jamStarted then return nil end    -- the jam takes the music with the satellites
  end
  local at = facts.attack
  if at and at.started then
    if not at.ended then return "breach" end
    if not facts.reported then return nil end   -- the dead lie by the lane: quiet until the report
  end
  if ms.hold > 0 then return "pursuit" end
  local place = facts.refuge and "refuge" or "field"
  local other = place == "refuge" and "field" or "refuge"
  if ms.cue ~= other or facts.restored then return place end
  edge = edge + dt
  if edge >= Mu.EDGE_S then return place end
  ms.edge = edge
  return other
end

function Mu.step(ms, facts, dt)
  ms.cue = moment(ms, facts, dt)
  return ms.cue
end

return Mu
