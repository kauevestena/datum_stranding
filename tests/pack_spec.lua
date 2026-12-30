-- The ants' packs (specs/bestiary.md#the-ant; BE01, BE14): who walks with
-- whom in missions 2 to 8, and how a pack keeps together, calls and strikes.
local P = require("domain.perils")
local C = require("domain.creature")
local S = require("domain.survey")
local V = require("domain.validate")
local U = require("domain.util")
local def = require("domain.fixtures.relay_01")
local MISSIONS = { "relay_01", "quarry_03", "flats_04", "watchpost_05", "orchard_06", "station_07", "boundary_08" }

-- Two ants touch at this distance and slide along one another, as the engine's
-- bodies do.
local BODY_M = 1.15
-- And the engine's walk ends this short of its goal.
local SHORT_M = 0.6

-- Moves the creatures of `ids` as scripts/datum/encounter.lua and
-- creature.lua do, at 20 Hz or in steps of dt. A creature sent to a goal a
-- metre from its last one, or to any other once its walk has ended, stands
-- for the frame it gets the order in, as in the engine. The first one stands
-- for `still` seconds before it sets off for the last node of its round.
-- Whether the first of a pack patrols, a sighting and a turn to strike arrive
-- on the next step. player(t) is the Surveyor's position or nil; begin(ants)
-- may change how they start. Returns, per
-- id, its log of { t, X, mode }, and every blow begun, in order.
local function walk(level, ids, player, seconds, at, dt, mission, still, begin)
  local def = mission or def
  dt = dt or 0.05
  local t = 0
  local ants, logs, blows, turns = {}, {}, {}, C.newTurns()
  for _, id in ipairs(ids) do
    local nodes
    for _, p in ipairs(def.layout.patrols) do if p.id == id then nodes = p.nodesM end end
    local X = at and at[id] or nodes[1]
    -- Put somewhere (at), it faces the Surveyor.
    local Pl = at and player(0)
    ants[id] = { X = { X[1], X[2], 0 }, heading = Pl and math.deg(math.atan2(Pl[1] - X[1], Pl[2] - X[2])) or 0,
      st = C.new(def, id, 2), told = {} }
    logs[id] = {}
  end
  if begin then begin(ants) end
  while t < seconds do
    t = t + dt
    local Pl = player and player(t) or nil
    local tell = {}
    for _, id in ipairs(ids) do
      local a, first = ants[id], P.pack(def, id)
      local lead = first and first ~= id and ants[first]
      local before = first and {} or nil
      for _, other in ipairs(ids) do
        if first and P.pack(def, other) == first and select(2, P.pack(def, other)) < select(2, P.pack(def, id)) then
          before[#before + 1] = ants[other].X
        end
      end
      local cmd = C.step(def, level, a.st, {
        X = a.X, heading = a.heading, player = Pl, clear = true,
        protected = Pl ~= nil and S.distH(Pl, def.clearing.centerM) <= def.clearing.radiusM,
        lead = lead and lead.st.mode == "patrol" and { at = lead.X, heading = lead.heading } or nil,
        called = a.told.called, turn = first and a.told.turn == true, before = before,
      }, dt)
      a.told = {}
      if first then C.packReady(turns, id, cmd.ready) end
      local moved = cmd.goal and a.goal and math.abs(a.goal[1] - cmd.goal[1]) + math.abs(a.goal[2] - cmd.goal[2])
      local ordered = cmd.goal and (not moved or moved >= (a.done and 0.1 or 1))
      if ordered or not cmd.goal then a.goal, a.done = cmd.goal, false end
      local held = still and id == ids[1] and t < still
      if held then a.st.node, a.heading = 4, 82 end
      if cmd.goal and not ordered and not held then
        local dx, dy = a.goal[1] - a.X[1], a.goal[2] - a.X[2]
        local d = math.sqrt(dx * dx + dy * dy)
        if d <= SHORT_M then a.done = true end
        if a.done then d = 0 end
        local m = math.min(d, cmd.speed * dt)
        if d > 1e-9 then
          local mx, my = dx / d * m, dy / d * m
          for other, o in pairs(ants) do
            local bx, by = o.X[1] - a.X[1], o.X[2] - a.X[2]
            local b = math.sqrt(bx * bx + by * by)
            local towards = b > 1e-9 and (mx * bx + my * by) / b or 0
            if other ~= id and b - towards < BODY_M and towards > 0 then
              mx, my = mx - bx / b * towards, my - by / b * towards
            end
          end
          a.X = { a.X[1] + mx, a.X[2] + my, 0 }
          a.heading = math.deg(math.atan2(dx, dy))
        end
      end
      if cmd.face then
        local want = math.deg(math.atan2(Pl[1] - a.X[1], Pl[2] - a.X[2]))
        local off = (want - a.heading + 540) % 360 - 180
        a.heading = a.heading + math.max(-340 * dt, math.min(340 * dt, off))
      end
      if cmd.windup then
        local want = math.deg(math.atan2(Pl[1] - a.X[1], Pl[2] - a.X[2]))
        blows[#blows + 1] = { id = id, t = t, aside = math.abs((want - a.heading + 540) % 360 - 180) }
      end
      for _, other in ipairs(ids) do
        if other ~= id and first and P.pack(def, other) == first then
          tell[other] = tell[other] or {}
          if cmd.call and S.distH(a.X, ants[other].X) <= C.PACK_CALL_M then tell[other].called = true end
        end
      end
      table.insert(logs[id], { t = t, X = a.X, mode = a.st.mode })
    end
    local due = C.packTurn(turns, P.stat(def, level, "mutant-ant", "packGapSeconds"), dt)
    if due then tell[due] = tell[due] or {} tell[due].turn = true end
    for id, what in pairs(tell) do ants[id].told = what end
  end
  return logs, blows
end

-- The packs and the lone creatures of a level, as "2 ants, 3 ants, bee, bee, wasp".
local function groups(d, level)
  local size, order = {}, {}
  for _, id in ipairs(P.population(d, level)) do
    local first = P.pack(d, id) or id
    if not size[first] then size[first] = 0 order[#order + 1] = first end
    size[first] = size[first] + 1
  end
  local out = {}
  for _, id in ipairs(order) do
    local names = { ["mutant-ant"] = "ant", ["winged-mutant"] = "wasp" }
    local kind = P.species(d, id)
    kind = names[kind] or kind
    out[#out + 1] = size[id] == 1 and kind or size[id] .. " " .. kind .. "s"
  end
  table.sort(out)
  return table.concat(out, ", ")
end

describe("the ants' packs", function()
  it("are as specs/bestiary.md lists them (BE01)", function()
    local want = {
      relay_01 = { "2 ants, 3 ants", "2 ants, 2 ants, 3 ants, ant" },
      quarry_03 = { "3 ants, cricket, wasp, wasp", "3 ants, 3 ants, cricket, wasp, wasp" },
      flats_04 = { "3 ants, fly, ladybug, ladybug, wasp", "3 ants, ant, fly, ladybug, ladybug, ladybug, wasp, wasp" },
      watchpost_05 = { "3 ants, cockroach, fly, wasp", "3 ants, ant, cockroach, fly, wasp, wasp" },
      orchard_06 = { "2 ants, bee, bee, bee, cricket, ladybug, ladybug", "2 ants, ant, bee, bee, bee, bee, bee, cricket, ladybug, ladybug, ladybug" },
      station_07 = { "3 ants, cockroach, termite, termite, termite",
                     "3 ants, ant, cockroach, termite, termite, termite, termite, termite" },
      boundary_08 = { "2 ants, cockroach, fly, termite, termite, wasp, wasp",
                      "2 ants, 2 ants, cockroach, fly, termite, termite, termite, wasp, wasp" },
    }
    for name, w in pairs(want) do
      local d = require("domain.fixtures." .. name)
      assert.are.equal("", groups(d, "easy"), name)
      assert.are.equal(w[1], groups(d, "medium"), name)
      assert.are.equal(w[2], groups(d, "hard"), name)
      assert.are.equal(w[2], groups(d, "survival"), name)
    end
  end)

  it("name their first one, their order and their place by it", function()
    local first, order, off = P.pack(def, "C1c")
    assert.are.equal("C1", first)
    assert.are.equal(2, order)
    local d = math.sqrt(off[1] ^ 2 + off[2] ^ 2)
    assert.is_true(d >= 2 and d <= 5)
    assert.are.equal(0, (select(2, P.pack(def, "C1"))))
    assert.is_nil(P.pack(def, "C3"))
    assert.is_nil(P.pack(def, "nobody"))
  end)

  it("are refused when a follower's loop, kind or level is not its first one's", function()
    local function refused(change)
      local d = U.deepcopy(def)
      for _, p in ipairs(d.layout.patrols) do if p.id == "C1b" then change(p, d) end end
      local ok, errs = V.validate(d)
      assert.is_false(ok)
      assert.is_truthy(table.concat(errs, "\n"):find("layout.patrols.C1b.pack", 1, true), table.concat(errs, "\n"))
    end
    assert.is_true((V.validate(U.deepcopy(def))))
    refused(function(p) p.pack = "C9" end)
    refused(function(p) p.pack = "C1c" end)
    refused(function(p) p.nodesM[2][1] = p.nodesM[2][1] + 1 end)
    refused(function(p) for _, n in ipairs(p.nodesM) do n[1] = n[1] - 6 end end)
    refused(function(p) p.species = "winged-mutant" end)
    refused(function(p, d) p.minDifficulty = "hard" d.encounter.difficulties.medium.creatures = 4 end)
  end)

  it("walk together, each at its place by the first (BE14)", function()
    local logs = walk("medium", { "C1", "C1b", "C1c" }, nil, 90)
    for _, id in ipairs({ "C1b", "C1c" }) do
      for i, e in ipairs(logs[id]) do
        local d = S.distH(e.X, logs.C1[i].X)
        assert.are.equal("patrol", e.mode)
        if e.t > 5 then assert.is_true(d > 1 and d < 6, ("%s %.1f m from the first at %.1f s"):format(id, d, e.t)) end
      end
    end
    -- And the two never on one another.
    for i, e in ipairs(logs.C1b) do assert.is_true(S.distH(e.X, logs.C1c[i].X) > 1.5) end
  end)

  it("keep together at five frames a second, each order a frame of standing (BE14)", function()
    for _, name in ipairs(MISSIONS) do
      local d = require("domain.fixtures." .. name)
      for _, p in ipairs(d.layout.patrols) do
        if P.pack(d, p.id) == p.id then
          local ids = { p.id }
          for _, q in ipairs(d.layout.patrols) do if q.pack == p.id then ids[#ids + 1] = q.id end end
          local logs, far = walk("hard", ids, nil, 180, nil, 0.2, d), 0
          for k = 2, #ids do
            for i, e in ipairs(logs[ids[k]]) do
              local apart = S.distH(e.X, logs[ids[1]][i].X)
              if e.t > 5 and apart > far then far = apart end
            end
          end
          assert.is_true(far < 6, ("%s %s: %.1f m apart"):format(name, p.id, far))
        end
      end
    end
  end)

  it("wait at their places by a first one that stands, and turn back with it (BE14)", function()
    local d = require("domain.fixtures.quarry_03")
    -- It looks along its first leg (82 degrees), stands ten seconds and then
    -- goes the other way, to its last node.
    for _, dt in ipairs({ 0.05, 0.2 }) do
      local ids = { "F1", "F1b", "F1c" }
      local logs = walk("hard", ids, nil, 40, nil, dt, d, 10)
      for k = 2, 3 do
        local log = logs[ids[k]]
        for i, e in ipairs(log) do
          local apart, crept = S.distH(e.X, logs.F1[i].X), S.distH(e.X, log[1].X)
          assert.is_true(apart < 6, ("%s %.1f m from the first at %.1f s"):format(ids[k], apart, e.t))
          if e.t < 10 then assert.is_true(crept < 1.2, ("%s crept %.1f m on by %.1f s"):format(ids[k], crept, e.t)) end
        end
      end
    end
  end)

  it("go on without their first one, along their own loop", function()
    local logs = walk("medium", { "C1b", "C1c" }, nil, 90)
    for _, id in ipairs({ "C1b", "C1c" }) do
      local far = 0
      for _, e in ipairs(logs[id]) do far = math.max(far, S.distH(e.X, logs[id][1].X)) end
      assert.is_true(far > 40, id .. " stayed")
    end
  end)

  it("bring the others when one sees the Surveyor, and gather again after the chase (BE14)", function()
    -- C1 comes along its loop, the Surveyor ahead of it; then out of sight
    -- far away, so all three search and go back.
    local seen
    local logs = walk("medium", { "C1", "C1b", "C1c" }, function(t)
      if t > 12 then return { 100, 400, 0 } end
      return { 95, 140, 0 }
    end, 75)
    for _, id in ipairs({ "C1", "C1b", "C1c" }) do
      for _, e in ipairs(logs[id]) do if e.mode == "pursue" then seen = seen or e.t assert.is_true(e.t - seen < 0.2 or e.t > seen) break end end
    end
    assert.is_not_nil(seen)
    for i, e in ipairs(logs.C1) do
      if math.abs(e.t - (seen + 0.2)) < 0.03 then
        for _, id in ipairs({ "C1", "C1b", "C1c" }) do assert.are.equal("pursue", logs[id][i].mode, id) end
      end
    end
    local n = #logs.C1
    for _, id in ipairs({ "C1b", "C1c" }) do
      assert.are.equal("patrol", logs[id][n].mode, id)
      assert.is_true(S.distH(logs[id][n].X, logs.C1[n].X) < 6, id .. " did not gather")
    end
  end)

  it("come to one that strikes, though they had lost the Surveyor themselves (BE14)", function()
    -- C1b searches 7 m off with its back to them, for longer than this lasts.
    local at = { C1 = { 100, 109, 0 }, C1b = { 100, 99, 0 } }
    for level, most in pairs({ medium = 5, survival = 5 }) do
      local logs, blows = walk(level, { "C1", "C1b" }, function() return { 100, 106, 0 } end, most, at, nil, nil, nil, function(ants)
        ants.C1b.heading = 180
        ants.C1b.st.mode, ants.C1b.st.timer = "search", 0
        ants.C1.st.mode, ants.C1.st.lastSeen = "pursue", { 100, 106, 0 }
      end)
      assert.are.equal("search", logs.C1b[1].mode, level)
      local who = {}
      for _, blow in ipairs(blows) do who[blow.id] = true end
      assert.is_true(who.C1 and who.C1b, level)
    end
  end)

  it("answer no call from inside the refuge", function()
    local st = C.new(def, "C1b", 2)
    local cmd = C.step(def, "medium", st, { X = { 30, 0, 0 }, heading = 0, player = { 0, 0, 0 }, protected = true, called = true }, 0.05)
    assert.is_nil(cmd.sighted)
    assert.are.equal("patrol", st.mode)
  end)

  it("strike one after another, never together (BE14)", function()
    for level, gap in pairs({ medium = 1.0, hard = 0.6, survival = 0.6 }) do
      assert.are.equal(gap, P.stat(def, level, "mutant-ant", "packGapSeconds"))
      -- The Surveyor stands still; the three stand around them at the same distance.
      local at = { C1 = { 100, 112, 0 }, C1b = { 94, 104, 0 }, C1c = { 106, 104, 0 } }
      local _, blows = walk(level, { "C1", "C1b", "C1c" }, function() return { 100, 106, 0 } end, 12, at)
      assert.is_true(#blows >= 5, level .. " " .. #blows)
      local who = {}
      for i, b in ipairs(blows) do
        who[b.id] = true
        if i > 1 then assert.is_true(b.t - blows[i - 1].t >= gap - 1e-6, ("%s: %.2f s after"):format(level, b.t - blows[i - 1].t)) end
      end
      assert.is_true(who.C1 and who.C1b and who.C1c, level .. ": one never struck")
    end
  end)

  it("stand round the Surveyor, never in one another, each blow facing them (BE14)", function()
    -- They come close together from every direction, one behind the other or side by side.
    for deg = 0, 330, 30 do
      for _, line in ipairs({ false, true }) do
        local Pl, h = { 100, 106, 0 }, math.rad(deg)
        local at = {}
        for i, id in ipairs({ "C1", "C1b", "C1c" }) do
          local out, across = 8 + (line and i * 0.8 or 0), line and 0 or (i - 2) * 0.8
          at[id] = { Pl[1] + math.sin(h) * out + math.cos(h) * across, Pl[2] + math.cos(h) * out - math.sin(h) * across, 0 }
        end
        local what = ("from %d, %s"):format(deg, line and "in line" or "abreast")
        local logs, blows = walk("medium", { "C1", "C1b", "C1c" }, function() return Pl end, 14, at)
        local n = #logs.C1
        for i = math.floor(n / 2), n do
          for _, pair in ipairs({ { "C1", "C1b" }, { "C1", "C1c" }, { "C1b", "C1c" } }) do
            local d = S.distH(logs[pair[1]][i].X, logs[pair[2]][i].X)
            assert.is_true(d > 1.6, ("%s: %s and %s %.2f m apart at %.1f s"):format(what, pair[1], pair[2], d, logs.C1[i].t))
          end
        end
        local who = {}
        for _, b in ipairs(blows) do who[b.id] = true assert.is_true(b.aside <= C.PACK_FACE_DEG + 1e-6, what) end
        assert.is_true(who.C1 and who.C1b and who.C1c, what .. ": one never struck")
      end
    end
  end)

  it("strike from where they are when kept from their side", function()
    local st = C.new(def, "C1b", 2)
    local Pl, X = { 100, 106, 0 }, { 100, 107.7, 0 }
    local ready
    for i = 1, 80 do
      local cmd = C.step(def, "medium", st, { X = X, heading = 180, player = Pl, clear = true, turn = false,
        before = { { 100.1, 107.7, 0 } } }, 0.05)
      if cmd.ready then ready = ready or i * 0.05 end
    end
    assert.is_true(ready ~= nil and ready > 2 and ready < 3.5, tostring(ready))
  end)
end)
