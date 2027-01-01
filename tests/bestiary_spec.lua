-- The bestiary's numbers (specs/bestiary.md; BE02): each built kind's own,
-- the missions that keep theirs, and the shared table's validation.
local P = require("domain.perils")
local C = require("domain.creature")
local V = require("domain.validate")
local U = require("domain.util")
local Bestiary = require("domain.fixtures.bestiary")
local def = require("domain.fixtures.relay_01")

local MISSIONS = { "relay_01", "quarry_03", "flats_04", "watchpost_05", "orchard_06", "station_07", "boundary_08" }
local LEVELS = { "medium", "hard", "survival" }

local function blows(d, level, species, tool)
  return math.ceil(P.stat(d, level, species, "creatureHealth") / d.encounter[tool].damage)
end

describe("the bestiary", function()
  it("gives each kind its bullets and strikes (BE02)", function()
    local want = { ["mutant-ant"] = { medium = { 1, 2 }, hard = { 2, 4 }, survival = { 2, 4 } },
                   ["winged-mutant"] = { medium = { 2, 4 }, hard = { 4, 8 }, survival = { 4, 8 } },
                   ladybug = { medium = { 3, 6 }, hard = { 5, 10 }, survival = { 5, 10 } },
                   bee = { medium = { 1, 2 }, hard = { 2, 4 }, survival = { 2, 4 } },
                   cricket = { medium = { 1, 1 }, hard = { 1, 1 }, survival = { 1, 1 } },
                   fly = { medium = { 1, 1 }, hard = { 1, 1 }, survival = { 1, 1 } },
                   termite = { medium = { 3, 6 }, hard = { 5, 10 }, survival = { 5, 10 } },
                   cockroach = { medium = { 12, 24 }, hard = { 16, 32 }, survival = { 16, 32 } } }
    -- What nothing in the pack harms (C7.7) has none: every other kind does.
    for species in pairs(Bestiary.kinds) do assert.are.equal(C.UNHARMED[species] == nil, want[species] ~= nil, species) end
    for species, levels in pairs(want) do
      for level, n in pairs(levels) do
        assert.are.same(n, { blows(def, level, species, "pistol"), blows(def, level, species, "facao") }, species .. " " .. level)
      end
    end
  end)

  it("makes the ant the fast one, and nothing as fast as the Surveyor's run (BE02)", function()
    for _, level in ipairs(LEVELS) do
      local ant, wasp = P.stat(def, level, "mutant-ant", "pursueMps"), P.stat(def, level, "winged-mutant", "pursueMps")
      assert.is_true(ant > wasp, level)
      for species in pairs(Bestiary.kinds) do
        assert.is_true(P.stat(def, level, species, "pursueMps") <= ant, species .. " " .. level)
        assert.is_true(P.stat(def, level, species, "pursueMps") < def.encounter.player.runMps, species .. " " .. level)
      end
    end
  end)

  it("is the same in every mission from 2 to 8", function()
    for _, name in ipairs(MISSIONS) do
      local d = require("domain.fixtures." .. name)
      for _, level in ipairs(LEVELS) do
        for species, kind in pairs(Bestiary.kinds) do
          for key, x in pairs(kind[level]) do assert.are.equal(x, P.stat(d, level, species, key), name .. " " .. key) end
        end
        for key, x in pairs(Bestiary.common[level]) do assert.are.equal(x, P.stat(d, level, nil, key), name .. " " .. key) end
      end
    end
  end)

  it("lets a mission keep its own: mission 1's slow ant, mission 9's attack", function()
    local home, breach = require("domain.fixtures.tutorial_01"), require("domain.fixtures.breach_09")
    assert.are.equal(2.6, P.stat(home, "medium", "mutant-ant", "pursueMps"))
    assert.are.equal(1, blows(home, "medium", "mutant-ant", "pistol"))
    for level, d in pairs(breach.encounter.difficulties) do
      assert.are.equal(d.kinds["mutant-ant"].creatureHealth, P.stat(breach, level, "mutant-ant", "creatureHealth"), level)
      assert.are.equal(d.kinds["winged-mutant"].pursueMps, P.stat(breach, level, "winged-mutant", "pursueMps"), level)
      -- What it shares there gives way to what a kind has of its own.
      assert.are.equal(1, P.stat(breach, level, "cockroach", "searchSeconds"), level)
      if level ~= "easy" then
        assert.are.equal(Bestiary.kinds.cockroach[level].windupSeconds, P.stat(breach, level, "cockroach", "windupSeconds"), level)
        assert.are.equal(Bestiary.kinds.ladybug[level].creatureHealth, P.stat(breach, level, "ladybug", "creatureHealth"), level)
      end
    end
  end)

  it("has no numbers on a level without creatures", function()
    assert.is_nil(P.stat(def, "easy", "mutant-ant", "creatureHealth"))
    assert.is_false(P.creatureMayEnter(def, "easy", { 100, 100, 0 }))
  end)

  it("sends each creature after the Surveyor at its own kind's pace", function()
    local quarry = require("domain.fixtures.quarry_03")
    local function pace(id)
      local st = C.new(quarry, id)
      local cmd = C.step(quarry, "medium", st, { X = { 120, 120, 0 }, heading = 0, player = { 120, 130, 0 }, clear = true }, 0.05)
      assert.is_true(cmd.sighted, id)
      cmd = C.step(quarry, "medium", st, { X = { 120, 120, 0 }, heading = 0, player = { 120, 130, 0 }, clear = true }, 0.05)
      return cmd.speed
    end
    assert.are.equal(4.6, pace("F1"))
    assert.are.equal(4.0, pace("R1"))
    -- A state saved before the kinds had numbers of their own has no species in it.
    local st = C.new(quarry, "F1")
    assert.is_nil(st.species)
    assert.are.equal("mutant-ant", C.kind(quarry, st))
  end)

  it("gives each creature one look of its kind's three, no two alike in a pack (BE15)", function()
    local seen = {}
    for _, name in ipairs({ "relay_01", "quarry_03", "flats_04", "watchpost_05", "orchard_06", "station_07", "boundary_08" }) do
      local d = require("domain.fixtures." .. name)
      local packs = {}
      for _, p in ipairs(d.layout.patrols) do
        local look, first, order = P.look(d, p.id), P.pack(d, p.id)
        assert.is_true(look == math.floor(look) and look >= 1 and look <= P.LOOKS, p.id)
        assert.are.equal(look, P.look(U.deepcopy(d), p.id))   -- from its ID alone, whatever happened since
        seen[(p.species or "mutant-ant") .. look] = true
        if first and order < P.LOOKS then
          packs[first] = packs[first] or {}
          assert.is_nil(packs[first][look], name .. " " .. p.id)
          packs[first][look] = p.id
        end
      end
    end
    -- Each of the three is met in the campaign.
    for look = 1, P.LOOKS do
      assert.is_true(seen["mutant-ant" .. look], "ant " .. look)
      assert.is_true(seen["winged-mutant" .. look], "wasp " .. look)
    end
  end)

  it("fails before play when a kind lacks a number, or outruns the Surveyor (N07)", function()
    assert.is_true((V.validateBestiary(Bestiary)))
    local b = U.deepcopy(Bestiary)
    b.kinds["mutant-ant"].hard.hitDamage = nil
    b.common.medium.sightM = 0
    local ok, errs = V.validateBestiary(b)
    assert.is_false(ok)
    assert.are.same({ "kinds.bee.medium.sightM: expected a positive number",
      "kinds.cockroach.medium.sightM: expected a positive number",
      "kinds.cricket.medium.sightM: expected a positive number",
      "kinds.fly.medium.sightM: expected a positive number",
      "kinds.ladybug.medium.sightM: expected a positive number",
      "kinds.mutant-ant.hard.hitDamage: expected a positive number",
      "kinds.mutant-ant.medium.sightM: expected a positive number",
      "kinds.termite.medium.sightM: expected a positive number",
      "kinds.winged-mutant.medium.sightM: expected a positive number" }, errs)
    b = U.deepcopy(Bestiary)
    b.kinds.cricket.hard.leapSeconds, b.kinds.fly.medium.smellM = nil, 0
    ok, errs = V.validateBestiary(b)
    assert.is_false(ok)
    assert.are.same({ "kinds.cricket.hard.leapSeconds: expected a positive number",
      "kinds.fly.medium.smellM: expected a positive number" }, errs)
    assert.is_false((V.validateBestiary({})))
    local d = U.deepcopy(def)
    d.encounter.difficulties.hard.kinds = { ["mutant-ant"] = { pursueMps = 5.0 } }
    ok, errs = V.validate(d)
    assert.is_false(ok)
    assert.is_truthy(table.concat(errs, "\n"):find("creature C1 (mutant-ant) on hard: pursueMps: not below the player's run", 1, true))
  end)
end)
