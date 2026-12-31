-- The harmless ones (specs/bestiary.md): the mantis that is never where a
-- blow falls (BE08) and the butterfly that turns to nobody (BE09).
local H = require("domain.harmless")
local P = require("domain.perils")
local S = require("domain.survey")
local V = require("domain.validate")
local U = require("domain.util")

local DT = 0.05
local MISSIONS = {}
for _, name in ipairs({ "tutorial_01", "relay_01", "quarry_03", "flats_04", "watchpost_05", "orchard_06", "station_07",
  "boundary_08", "breach_09", "divide_10" }) do MISSIONS[name] = require("domain.fixtures." .. name) end

local function segment(P0, A, B)
  local dx, dy = B[1] - A[1], B[2] - A[2]
  local t = math.max(0, math.min(1, ((P0[1] - A[1]) * dx + (P0[2] - A[2]) * dy) / (dx * dx + dy * dy)))
  return S.distH(P0, { A[1] + t * dx, A[2] + t * dy })
end

-- Runs one of them for `seconds`; playerAt(t, X) says where the Surveyor is,
-- startled(t) whether a shot or a blow came. Whoever is told to go gets there.
-- still: for so many seconds nothing it is told moves it.
local function play(def, id, playerAt, seconds, startled, still)
  local st, X, log = H.new(def, id), U.deepcopy((H.start(def, id))), {}
  for i = 0, math.floor(seconds / DT) do
    local t = i * DT
    local Pl = playerAt and playerAt(t, X)
    local cmd = H.step(def, st, { X = X, player = Pl, startled = startled and startled(t) or false }, DT)
    log[#log + 1] = { t = t, X = { X[1], X[2] }, cmd = cmd, mode = st.mode, player = Pl, at = st.at }
    local to, speed = cmd.goal, cmd.speed
    if cmd.leap then to, speed = cmd.leap.to, cmd.leap.speed end
    if to and t >= (still or 0) then
      local d = S.distH(X, to)
      local k = d > 1e-9 and math.min(1, speed * DT / d) or 0
      X[1], X[2] = X[1] + (to[1] - X[1]) * k, X[2] + (to[2] - X[2]) * k
    end
  end
  return log
end

-- Everything a Surveyor may stand at or walk along in a mission.
local function spotsToKeep(def)
  local at, lines = {}, {}
  for _, p in ipairs(def.points) do at[#at + 1] = p.markM end
  for _, c in ipairs(def.clues or {}) do at[#at + 1] = c.positionM end
  for _, b in ipairs(def.supplies or {}) do at[#at + 1] = b.positionM end
  local way = { def.clearing.centerM }
  for _, p in ipairs(def.points) do way[#way + 1] = p.markM end
  way[#way + 1] = def.clearing.centerM
  for _, line in ipairs({ way, def.layout.pathM, def.layout.causewayM or {}, def.layout.laneM or {}, def.layout.trackM or {}, def.layout.rampM or {} }) do
    for i = 1, #line - 1 do lines[#lines + 1] = { line[i], line[i + 1] } end
  end
  return at, lines
end

describe("the harmless ones of each mission", function()
  it("are where the bestiary puts them, and not among those that hunt", function()
    local want = { quarry_03 = "butterfly", flats_04 = "mantis", orchard_06 = "butterfly", station_07 = "mantis", boundary_08 = "butterfly" }
    for name, def in pairs(MISSIONS) do
      local all = H.all(def)
      assert.are.equal(want[name] and 1 or 0, #all, name)
      if want[name] then assert.are.equal(want[name], all[1].species, name) end
      for _, one in ipairs(all) do
        for _, level in ipairs(P.LEVELS) do
          for _, id in ipairs(P.population(def, level)) do assert.are_not.equal(one.id, id) end
        end
      end
    end
  end)

  it("keep off the marks, the clues, the bags, the refuge and the ways", function()
    for name, def in pairs(MISSIONS) do
      local at, lines = spotsToKeep(def)
      for _, one in ipairs(H.all(def)) do
        for i, n in ipairs(one.spotsEN or one.nodesEN) do
          local where = ("%s %s place %d"):format(name, one.id, i)
          for _, m in ipairs(at) do assert.is_true(S.distH(n, m) >= 10, where .. " by a mark, a clue or a bag") end
          assert.is_true(S.distH(n, def.clearing.centerM) >= def.clearing.penumbraRadiusM + 10, where .. " by the refuge")
          for _, l in ipairs(lines) do
            assert.is_true(segment(n, l[1], l[2]) >= 6, ("%s on a way (%.1f m)"):format(where, segment(n, l[1], l[2])))
          end
        end
      end
    end
  end)

  it("are checked before play", function()
    local def = U.deepcopy(MISSIONS.flats_04)
    assert.is_true((V.validate(def)))
    def.layout.harmless[1].spotsEN[1] = { def.points[1].markM[1] + 3, def.points[1].markM[2] }
    def.layout.harmless[2] = { id = "A1", species = "dragon", nodesEN = { { 0, 0 } } }
    local ok, errs = V.validate(def)
    assert.is_false(ok)
    local all = table.concat(errs, "\n")
    for _, part in ipairs({ "too near the mark M01", "A1: ID missing or taken", "unknown species dragon", "two or more places", "inside the bright ring" }) do
      assert.is_truthy(all:find(part, 1, true), part)
    end
  end)
end)

describe("the mantis", function()
  local both = { { MISSIONS.flats_04, "M41" }, { MISSIONS.station_07, "M71" } }

  it("stays where it is until the Surveyor is near, then comes nearer and dances, facing them", function()
    for _, m in ipairs(both) do
      local def, id = m[1], m[2]
      local spots = H.one(def, id).spotsEN
      local far = play(def, id, function() return { spots[1][1] - 60, spots[1][2] } end, 20)
      for _, s in ipairs(far) do assert.is_nil(s.cmd.goal or s.cmd.leap or s.cmd.dance) end
      -- By one of the marks it can be seen from.
      local at = id == "M41" and def.points[2].markM or def.points[3].markM
      local log = play(def, id, function() return at end, 60)
      local last = log[#log]
      assert.is_true(last.cmd.dance and last.cmd.face, id)
      assert.is_true(S.distH(last.X, at) < S.distH(spots[1], at) - 5, id .. " came no nearer")
      for _, s in ipairs(log) do assert.is_true(S.distH(s.X, at) >= H.stat("mantis", "nearM") - 1.1) end
    end
  end)

  it("is never within a blow of a Surveyor who runs at it, for two minutes", function()
    for _, m in ipairs(both) do
      local def, id = m[1], m[2]
      local first = H.one(def, id).spotsEN[1]
      local Pl = { first[1] - 20, first[2] - 6 }
      local least, leaps = math.huge, 0
      for _, s in ipairs(play(def, id, function(_, X)
        local d = S.distH(Pl, X)
        local k = d > 0 and math.min(1, def.encounter.player.runMps * DT / d) or 0
        Pl = { Pl[1] + (X[1] - Pl[1]) * k, Pl[2] + (X[2] - Pl[2]) * k }
        return Pl
      end, 120)) do
        least = math.min(least, S.distH(s.X, s.player))
        if s.cmd.leap and s.cmd.leap.start then leaps = leaps + 1 end
      end
      assert.is_true(least > 2.5, ("%s let them within %.1f m"):format(id, least))
      assert.is_true(leaps >= 10, id .. " leapt " .. leaps)
    end
  end)

  it("leaps from a shot that goes its way or a blow, and dances again on another of its spots", function()
    for _, m in ipairs(both) do
      local def, id = m[1], m[2]
      local spots = H.one(def, id).spotsEN
      local at = { spots[1][1] - 14, spots[1][2] - 8 }
      local shots = 0
      local log = play(def, id, function() return at end, 90, function(t)
        local now = math.abs(t % 6 - 3) < DT / 2
        if now then shots = shots + 1 end
        return now
      end)
      local leaps = 0
      for i, s in ipairs(log) do
        if s.cmd.leap and s.cmd.leap.start then leaps = leaps + 1 end
        if s.mode == "leap" and log[i + 1] and log[i + 1].mode ~= "leap" then
          assert.is_true(S.distH(log[i + 1].X, spots[log[i + 1].at]) <= H.ARRIVE_M, id .. " came down off its spots")
        end
      end
      assert.are.equal(shots, leaps, id)
    end
  end)

  it("leaps well away, also when it has just left a spot", function()
    local reach, near = H.stat("mantis", "leapM"), H.stat("mantis", "nearM")
    for _, m in ipairs(both) do
      local def, id = m[1], m[2]
      local spots = H.one(def, id).spotsEN
      local tried, short, beside = 0, 0, 0
      for _, a in ipairs(spots) do
        for _, b in ipairs(spots) do
          for k = 0, a ~= b and S.distH(a, b) <= reach and 9 or -1 do
            local X = { a[1] + (b[1] - a[1]) * k / 10, a[2] + (b[2] - a[2]) * k / 10 }
            for deg = 0, 345, 15 do
              for _, r in ipairs({ 1.5, 3, 6, 9, 14, 20 }) do
                local Pl = { X[1] + r * math.cos(math.rad(deg)), X[2] + r * math.sin(math.rad(deg)) }
                local to = H.leapSpot(def, id, X, Pl)
                if to then
                  tried = tried + 1
                  if S.distH(Pl, spots[to]) < 3 then beside = beside + 1 end
                  if S.distH(X, spots[to]) < H.LEAP_LEAST_M then
                    short = short + 1
                    for _, s in ipairs(spots) do
                      local far, off = S.distH(X, s), S.distH(Pl, s)
                      assert.is_false(far >= H.LEAP_LEAST_M and far <= reach and (off > r + 1e-6 or off >= near)
                        and segment(Pl, X, s) >= math.min(H.PASS_M, r), id .. " hops with a spot to leap to")
                    end
                  end
                end
              end
            end
          end
        end
      end
      assert.is_true(short / tried < 0.02, ("%s: %d of %d leaps shorter than %g m"):format(id, short, tried, H.LEAP_LEAST_M))
      assert.is_true(beside / tried < 0.005, ("%s: %d of %d leaps end beside the Surveyor"):format(id, beside, tried))
    end
  end)

  it("knows a shot fired its way from one fired elsewhere", function()
    assert.is_true(H.shotNear({ 10, 10 }, { 0, 0 }, 45))
    assert.is_true(H.shotNear({ 10, 10 }, { 0, 0 }, 35))
    assert.is_false(H.shotNear({ 10, 10 }, { 0, 0 }, 90))
    assert.is_false(H.shotNear({ 60, 60 }, { 0, 0 }, 45))
  end)

  it("never says that it strikes, and has no health to lose", function()
    assert.is_nil(H.stat("mantis", "creatureHealth"))
    assert.is_nil(H.stat("mantis", "hitDamage"))
    for _, m in ipairs(both) do
      for _, s in ipairs(play(m[1], m[2], function(t) return { 20 + t, 50 - t } end, 40)) do assert.is_nil(s.cmd.strike) end
    end
  end)
end)

describe("the butterfly", function()
  local all = { { MISSIONS.quarry_03, "Y31" }, { MISSIONS.orchard_06, "Y61" }, { MISSIONS.boundary_08, "Y81" } }

  it("does the same whether the Surveyor stands beside it, shoots or is not there", function()
    for _, b in ipairs(all) do
      local alone = play(b[1], b[2], nil, 300)
      local with = play(b[1], b[2], function(_, X) return { X[1] + 1, X[2] } end, 300, function(t) return t % 2 < DT end)
      for i, s in ipairs(alone) do
        assert.are.same(s.X, with[i].X)
        assert.are.same(s.cmd, with[i].cmd)
        assert.is_nil(with[i].cmd.face)
      end
    end
  end)

  it("limps round its loop, rests at each corner and cries every nine seconds", function()
    for _, b in ipairs(all) do
      local nodes = H.one(b[1], b[2]).nodesEN
      local round = 0
      for i, n in ipairs(nodes) do round = round + S.distH(n, nodes[i % #nodes + 1]) end
      local log = play(b[1], b[2], nil, round / H.stat("butterfly", "limpMps") + #nodes * H.stat("butterfly", "restSeconds") + 10)
      local seen, cries, last = {}, 0, nil
      for _, s in ipairs(log) do
        for i, n in ipairs(nodes) do if S.distH(s.X, n) <= H.ARRIVE_M then seen[i] = true end end
        if s.cmd.goal then assert.are.equal(0.5, s.cmd.speed) end
        if s.cmd.lament then
          if last then assert.is_true(math.abs(s.t - last - 9) < 0.11) end
          cries, last = cries + 1, s.t
        end
      end
      assert.are.equal(#nodes, #seen, b[2])
      assert.is_true(cries >= 10, b[2])
    end
  end)

  it("keeps to its round when the engine lets it walk only after a while", function()
    for _, b in ipairs(all) do
      local nodes = H.one(b[1], b[2]).nodesEN
      for still = 0, 60, 7 do
        for _, s in ipairs(play(b[1], b[2], nil, 200, nil, still)) do
          local off = math.huge
          for i, n in ipairs(nodes) do off = math.min(off, (segment(s.X, n, nodes[i % #nodes + 1]))) end
          assert.is_true(off <= H.ARRIVE_M, ("%s, still for %d s: %.2f m off its round at %.0f s"):format(b[2], still, off, s.t))
        end
      end
    end
  end)

  it("goes on from a corner it cannot quite reach", function()
    local def, id = MISSIONS.quarry_03, "Y31"
    local st, X, nodes = H.new(def, id), { 98, 42 }, H.one(def, id).nodesEN
    local goals = {}
    for _ = 1, math.floor(120 / DT) do
      local cmd = H.step(def, st, { X = X }, DT)
      local d = cmd.goal and S.distH(X, cmd.goal)
      if d and d > 1.5 then
        local k = cmd.speed * DT / d
        X[1], X[2] = X[1] + (cmd.goal[1] - X[1]) * k, X[2] + (cmd.goal[2] - X[2]) * k
      end
      if cmd.goal and goals[#goals] ~= cmd.goal then goals[#goals + 1] = cmd.goal end
    end
    assert.are.same({ nodes[2], nodes[3], nodes[4] }, { goals[1], goals[2], goals[3] })
  end)

  it("falls to one bullet or one strike", function()
    local tools = MISSIONS.quarry_03.encounter
    assert.is_true(H.stat("butterfly", "creatureHealth") <= tools.pistol.damage)
    assert.is_true(H.stat("butterfly", "creatureHealth") <= tools.facao.damage)
  end)
end)
