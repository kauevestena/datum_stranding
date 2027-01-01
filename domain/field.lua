-- Field tools and noise (specs/encounter-tuning.md, field mission F06).
-- Pure rules the player and encounter adapters share. Positions are ENU
-- metres, headings degrees clockwise from north.
local S = require("domain.survey")
local P = require("domain.perils")
local Bestiary = require("domain.fixtures.bestiary")

local F = {}

-- How far beyond a brush patch's edge a facão cut reaches, and how far off
-- the player's heading the patch may lie.
F.FACAO_REACH_M = 1.5
F.FACAO_ARC_DEG = 60

-- The brush patch a facão cut from X, facing heading, clears (nil: none).
function F.brushInReach(def, X, heading)
  for _, p in ipairs(def.layout.brushPatches) do
    local dx, dy = p.centerM[1] - X[1], p.centerM[2] - X[2]
    local d = math.sqrt(dx * dx + dy * dy)
    if d - p.radiusM <= F.FACAO_REACH_M then
      if d <= p.radiusM then return p.id end
      local off = math.abs((math.deg(math.atan2(dx, dy)) - heading + 540) % 360 - 180)
      if off <= F.FACAO_ARC_DEG then return p.id end
    end
  end
  return nil
end

-- What crouching changes, the same in every mission and on every level
-- (specs/encounter-tuning.md#crouching-and-hiding-places): walkMps, noiseM
-- (how far a step is heard), sightFactor (domain/creature.lua C.sees) and eyeM
-- (how high the Surveyor's eyes are, what a creature looks for).
F.CROUCH = Bestiary.crouch

-- Footstep noise for a horizontal speed: nil standing, "walk" or "run",
-- split halfway between the player's walk and run speeds, and "crouch" for
-- any pace while crouched.
function F.stepNoise(def, mps, crouched)
  local p = def.encounter.player
  if mps < 0.2 then return nil end
  if crouched then return "crouch" end
  if mps > (p.walkMps + p.runMps) / 2 then return "run" end
  return "walk"
end

-- What a blind kind feels through the ground instead of hearing, by the
-- number that says from how far (specs/bestiary.md#the-termite); what is not
-- here it takes from as far as the others do.
-- hearsShotM: a kind that hears a shot from farther than the others do.
F.FELT = { run = "feelRunM", walk = "feelWalkM", crouch = "feelCrouchM", dodge = "feelNearM", facaoCut = "feelNearM", shot = "hearsShotM" }

-- From how far a kind notices a noise.
function F.noiseReach(def, kind, level, species)
  local r = kind == "crouch" and F.CROUCH.noiseM or def.encounter.noiseRadiusM[kind]
  if not r then error("unknown noise " .. tostring(kind)) end
  return species and level and F.FELT[kind] and P.stat(def, level, species, F.FELT[kind]) or r
end

-- Whether a creature at C hears a noise of `kind` made at X. A noise made
-- inside the refuge is never heard. level, species: the creature's.
function F.hears(def, C, kind, X, level, species)
  local r = F.noiseReach(def, kind, level, species)
  if S.distH(X, def.clearing.centerM) <= def.clearing.radiusM then return false end
  return S.distH(C, X) <= r
end

-- The dodge (encounter tuning): 2.5 m over 0.35 s in the movement
-- direction, backward when standing, invulnerable for the first 0.25 s.
-- The engine moves the player, so walls and slopes stop a dodge as they stop
-- a run. The generated addon makes walk speed grow
-- with Speed from walkMps at Speed 0 to MAX_WALK_FACTOR x walkMps at 100,
-- the player's Speed stays 0, and a dodge runs at the Speed that gives the
-- dodge's pace in that direction. Strafing runs at 0.75 of the pace forward
-- (M0a.2d), and backward is measured by the probe.
F.MAX_WALK_FACTOR = 2
F.DIRECTION_FACTOR = { forward = 1.0, back = 1.0, left = 0.75, right = 0.75 }

-- Dodge direction from the movement input (forward +1, right +1).
function F.dodgeDirection(movement, side)
  movement, side = movement or 0, side or 0
  if math.abs(movement) < 0.1 and math.abs(side) < 0.1 then return "back" end
  if math.abs(movement) >= math.abs(side) then return movement > 0 and "forward" or "back" end
  return side > 0 and "right" or "left"
end

-- What a dodge at `mps` in `direction` asks of the engine: the Speed
-- attribute, and how far the move key is held (1 all the way). Speed has no
-- effect below 0, so a pace under the run's comes from the key. The engine
-- runs only who ran in the frame before, so the first frame of a dodge from
-- standing, a walk or a crouch is walked (`walked`), and the Speed makes up
-- for it.
function F.dodgeDrive(def, direction, mps, walked)
  local p = def.encounter.player
  local walk = mps / F.DIRECTION_FACTOR[direction] / (walked and 1 or p.runMps / p.walkMps)
  local speed = (walk - p.walkMps) / (p.walkMps * (F.MAX_WALK_FACTOR - 1)) * 100
  if speed >= 0 then return speed, 1 end
  return 0, walk / p.walkMps
end

-- Pace (m/s) for a frame lasting dt seconds of a dodge that has been
-- commanded `planned` metres so far: the nominal
-- pace, except that the frame that reaches the distance is slowed to land on
-- it. 0 once the distance is planned (the dodge is over). The plan counts
-- what the script asked for, not where the player is: the engine reports
-- positions a frame or two late, and a wall may stop the player short. dt is
-- the frame this pace moves the player in (C7.9), so a long frame is planned
-- as long as it is.
function F.dodgePace(def, planned, dt)
  local d = def.encounter.dodge
  local nominal = d.distanceM / d.durationSeconds
  local left = d.distanceM - planned
  if left <= 1e-6 then return 0 end
  if left < nominal * dt * 1.5 then return left / dt end
  return nominal
end

-- Whether the player is still invulnerable t seconds into a dodge.
function F.dodgeInvulnerable(def, t)
  return t < def.encounter.dodge.invulnerableSeconds
end

return F
