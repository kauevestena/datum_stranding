-- The harmless ones (specs/bestiary.md): the mantis, a trickster that comes
-- near, dances and is never where a blow falls, and the butterfly, which limps
-- by and cries. Pure functions over plain data, as domain/creature.lua is for
-- those that hunt; the engine adapter is content/scripts/datum/harmless.lua.
-- They are a list of their own in a mission (layout.harmless), the same on
-- every level, and nothing they do is ever told to the mission.
--
-- The mantis (`spotsEN`): it stands on one of its spots, sways, and goes to
-- one nearer the Surveyor, as near as nearM. Someone within leaveM, a shot
-- aimed its way or a blow sends it in a leap to another.
-- The butterfly (`nodesEN`): from node to node, a rest on each, and its lament
-- every lamentSeconds.
local Bestiary = require("domain.fixtures.bestiary")
local S = require("domain.survey")

local H = {}

H.ARRIVE_M = 1.0
H.STALL_MOVE_M = 0.25      -- a walk that gets no farther than this
H.STALL_SECONDS = 3.0      -- for this long has arrived as near as it can
H.PASS_M = 2.5             -- it does not leap past the Surveyor nearer than this
H.LEAP_LEAST_M = 4.0       -- a leap goes at least this far, if there is a spot for it
H.NEARER_M = 2.0           -- a spot is worth a walk when it is this much nearer
H.AIM_DEG = 12             -- a shot fired this near its direction startles it

-- The mission's harmless ones, in order.
function H.all(def) return def.layout.harmless or {} end

function H.one(def, id)
  for _, one in ipairs(H.all(def)) do if one.id == id then return one end end
  error("unknown harmless one " .. tostring(id))
end

function H.stat(species, key) return Bestiary.harmless[species][key] end

local function places(one) return one.spotsEN or one.nodesEN end

-- Where it starts, and what it looks at.
function H.start(def, id)
  local at = places(H.one(def, id))
  return at[1], at[2]
end

function H.new(def, id)
  local one = H.one(def, id)
  return { id = id, species = one.species, at = 1, mode = one.species == "mantis" and "sway" or "rest", timer = 0 }
end

-- The engine has put it where it is: placed, loaded or come near again.
function H.put(st) st.put, st.moved = nil, nil end

local function enter(st, mode, at)
  st.mode, st.timer, st.stallAt, st.stallT = mode, 0, nil, 0
  if at then st.at = at end
end

-- Whether a walk to `goal` is over: there, or stopped short of it. Until it
-- has moved since it was put there (H.put), a stop is only the engine not
-- letting it walk yet.
local function arrived(st, X, goal, dt)
  if S.distH(X, goal) <= H.ARRIVE_M then return true end
  st.put = st.put or { X[1], X[2] }
  if not st.moved then
    st.moved = S.distH(X, st.put) > H.STALL_MOVE_M
    return false
  end
  if st.stallAt and S.distH(X, st.stallAt) <= H.STALL_MOVE_M then
    st.stallT = st.stallT + dt
    return st.stallT >= H.STALL_SECONDS
  end
  st.stallAt, st.stallT = { X[1], X[2] }, 0
  return false
end

-- How near the straight way from A to B passes P.
local function passes(A, B, P)
  local dx, dy = B[1] - A[1], B[2] - A[2]
  local l2 = dx * dx + dy * dy
  local t = l2 > 0 and math.max(0, math.min(1, ((P[1] - A[1]) * dx + (P[2] - A[2]) * dy) / l2)) or 0
  return S.distH({ A[1] + t * dx, A[2] + t * dy }, P)
end

-- Where a mantis at X leaps to, away from the Surveyor at Pl: the spot within
-- a leap that lies nearest nearM from them and not past them. Failing that one
-- nearer them than X, but no nearer than nearM; failing that, a short hop.
-- nil: none.
function H.leapSpot(def, id, X, Pl)
  local near, reach = H.stat("mantis", "nearM"), H.stat("mantis", "leapM")
  local best, score = nil, nil
  for i, spot in ipairs(places(H.one(def, id))) do
    local off = S.distH(Pl, spot)
    if S.distH(X, spot) > H.ARRIVE_M and S.distH(X, spot) <= reach
      and (off > S.distH(Pl, X) or off >= near) and passes(X, spot, Pl) >= math.min(H.PASS_M, S.distH(X, Pl)) then
      local s = math.abs(off - near) + (off < near and 100 or 0) + (off <= S.distH(Pl, X) and 200 or 0)
        + (S.distH(X, spot) < H.LEAP_LEAST_M and 1000 or 0)
      if not score or s < score then best, score = i, s end
    end
  end
  return best
end

-- The spot it walks to next to come nearer: of those one walk from where it
-- stands, the one nearest the Surveyor that is still nearM from them.
local function nearerSpot(def, st, Pl)
  local spots = places(H.one(def, st.id))
  local here = spots[st.at]
  local best, least = nil, S.distH(here, Pl) - H.NEARER_M
  for i, spot in ipairs(spots) do
    local off = S.distH(spot, Pl)
    if i ~= st.at and S.distH(spot, here) <= H.stat("mantis", "leapM") and off >= H.stat("mantis", "nearM") and off < least
      and passes(here, spot, Pl) > H.stat("mantis", "leaveM") then
      best, least = i, off
    end
  end
  return best
end

-- Whether a shot fired from A along `yaw` (degrees) goes the way of a mantis
-- at X that is watching.
function H.shotNear(X, A, yaw)
  if S.distH(A, X) > H.stat("mantis", "seesM") then return false end
  local to = math.deg(math.atan2(X[1] - A[1], X[2] - A[2]))
  return math.abs((to - yaw + 540) % 360 - 180) <= H.AIM_DEG
end

local function mantis(def, st, sense, dt)
  local X, Pl = sense.X, sense.player
  local spots = places(H.one(def, st.id))
  local get = function(key) return H.stat("mantis", key) end
  local d = Pl and S.distH(X, Pl) or math.huge
  local cmd = {}
  if st.mode == "leap" then
    local leap = st.leap
    if st.timer < get("leapSeconds") - 1e-6 then
      cmd.leap = { to = leap.to, speed = math.min(leap.speed, (leap.length - leap.done) / dt) }
      leap.done = leap.done + cmd.leap.speed * dt
      return cmd
    end
    st.leap = nil
    -- Whatever stopped it short, it walks the rest.
    enter(st, S.distH(X, spots[st.at]) > H.ARRIVE_M and "come" or "sway")
  end
  if d <= get("leaveM") or (sense.startled and Pl) then
    local to = H.leapSpot(def, st.id, X, Pl)
    if to then
      local length = S.distH(X, spots[to])
      enter(st, "leap", to)
      st.leap = { to = spots[to], length = length, speed = length / get("leapSeconds"), done = length / get("leapSeconds") * dt }
      cmd.leap = { to = spots[to], speed = st.leap.speed, start = true }
      return cmd
    end
    -- Nowhere to leap to: off to the spot farthest from them.
    local far = 1
    for i, spot in ipairs(spots) do if S.distH(spot, Pl) > S.distH(spots[far], Pl) then far = i end end
    if S.distH(X, spots[far]) > H.ARRIVE_M then
      if st.mode ~= "away" or st.at ~= far then enter(st, "away", far) end
    end
  end
  if st.mode == "come" or st.mode == "away" then
    if arrived(st, X, spots[st.at], dt) then
      enter(st, "sway")
    else
      cmd.goal, cmd.speed = spots[st.at], get(st.mode == "away" and "awayMps" or "comeMps")
      return cmd
    end
  end
  if d > get("seesM") then
    st.timer = 0
    return cmd
  end
  if st.timer >= get("swaySeconds") then
    local to = nearerSpot(def, st, Pl)
    if to then
      enter(st, "come", to)
      cmd.goal, cmd.speed = spots[to], get("comeMps")
      return cmd
    end
  end
  cmd.face, cmd.dance = true, d <= get("danceM")
  return cmd
end

local function butterfly(def, st, dt)
  local nodes = places(H.one(def, st.id))
  local cmd = {}
  st.lament = (st.lament or H.stat("butterfly", "lamentSeconds") / 2) - dt
  if st.lament <= 0 then
    st.lament = H.stat("butterfly", "lamentSeconds")
    cmd.lament = true
  end
  if st.mode == "rest" then
    if st.timer < H.stat("butterfly", "restSeconds") then return cmd, nil end
    enter(st, "walk", st.at % #nodes + 1)
  end
  return cmd, nodes[st.at]
end

-- One step. sense: X, player (nil: nobody), startled (a shot aimed its way or
-- a blow since the last step). Returns the command:
--   goal, speed   walk there                 leap   { to, speed, start }
--   face          turn to the Surveyor       dance  it dances
--   lament        a butterfly cries now
function H.step(def, st, sense, dt)
  st.timer = st.timer + dt
  if st.species == "mantis" then return mantis(def, st, sense, dt) end
  local cmd, goal = butterfly(def, st, dt)
  if goal then
    if arrived(st, sense.X, goal, dt) then
      enter(st, "rest")
    else
      cmd.goal, cmd.speed = goal, H.stat("butterfly", "limpMps")
    end
  end
  return cmd
end

return H
