-- The bags with bullets (specs/bestiary.md#the-bags; BE13, and the bullets of BE01).
local H = require("tests.helpers")
local M = require("domain.mission")
local HUD = require("domain.hud")
local V = require("domain.validate")
local U = require("domain.util")

local function fixture(name) return U.deepcopy(require("domain.fixtures." .. name)) end

-- What the table of specs/bestiary.md#how-many says: in the pack, to find.
local BULLETS = { tutorial_01 = { 4, 0 }, relay_01 = { 4, 2 }, quarry_03 = { 4, 2 }, flats_04 = { 4, 4 }, watchpost_05 = { 4, 4 },
                  orchard_06 = { 4, 4 }, station_07 = { 4, 6 }, boundary_08 = { 4, 6 }, divide_10 = { 6, 0 } }

local function search(state, def, id, X)
  return M.command(state, def, H.cmd(state, "SEARCH_BAG", id), { X = X })
end

describe("the bags", function()
  it("hold what each mission's table gives (BE01)", function()
    for name, want in pairs(BULLETS) do
      local def, found = fixture(name), 0
      for _, b in ipairs(def.supplies or {}) do
        assert.are.equal(2, b.rounds, name)
        found = found + b.rounds
      end
      assert.are.same(want, { def.encounter.pistol.rounds, found }, name)
    end
  end)

  it("lie clear of every mark, clue, site and snare, and out of every refuge", function()
    for name in pairs(BULLETS) do
      local ok, errs = V.validate(fixture(name))
      assert.is_true(ok, name .. ": " .. table.concat(errs or {}, "; "))
    end
    local def = fixture("relay_01")
    local function refused(at, what)
      def.supplies[1].positionM = at
      local ok, errs = V.validate(def)
      assert.is_false(ok)
      assert.is_truthy(table.concat(errs, "; "):find(what, 1, true), table.concat(errs, "; "))
    end
    refused({ 34, 40, 0 }, "supplies.X21.positionM: within reach of P01")
    refused({ 15, 0, 0 }, "supplies.X21.positionM: inside the refuge of B01")
    def.supplies[1].rounds = 0
    refused({ 198, 172, 11.7 }, "supplies.X21.rounds")
  end)

  it("give their bullets once, to E beside them (BE13)", function()
    local def = fixture("relay_01")
    local state = H.surveying(def)
    local bag = def.supplies[1]
    local at = { bag.positionM[1] + 2, bag.positionM[2], bag.positionM[3] }
    local far = { bag.positionM[1] + 4, bag.positionM[2], bag.positionM[3] }
    assert.is_nil(M.surveyAction(state, def, far))
    assert.are.equal("NO_TARGET", search(state, def, bag.id, far).reason)
    assert.are.same({ "SEARCH_BAG", "X21" }, { M.surveyAction(state, def, at) })
    -- Two spent before: what is found is added to what is left.
    M.syncKit(state, 2, {})
    local r = search(state, def, bag.id, at)
    assert.is_true(r.ok)
    assert.are.same({ type = "SUPPLY_TAKEN", supplyId = "X21", found = 2, rounds = 4 }, r.events[1])
    assert.are.equal(4, state.player.ammo)
    assert.are.same({ "hud.message.box", { n = 4 } }, { HUD.eventMessage(r.events[1]) })
    -- Empty now: E there is nothing, and a second search is refused.
    assert.is_nil(M.surveyAction(state, def, at))
    assert.are.equal("NO_TARGET", search(state, def, bag.id, at).reason)
    assert.are.equal(4, state.player.ammo)
  end)

  it("are refused to a Surveyor who is down, and where there are none", function()
    local def = fixture("relay_01")
    local state, bag = H.surveying(def), def.supplies[1]
    local r = M.command(state, def, H.cmd(state, "SEARCH_BAG", bag.id), { X = bag.positionM, incapacitated = true })
    assert.are.same({ false, "INCAPACITATED" }, { r.ok, r.reason })
    local home = fixture("tutorial_01")
    local first = M.new(home)
    assert.is_nil(first.supplies)
    assert.are.equal("NO_TARGET", search(first, home, "X21", home.spawnM).reason)
  end)

  it("go back with the bullets to what the checkpoint had (BE13)", function()
    local def = fixture("station_07")
    local state = M.new(def)
    local one, two = def.supplies[1], def.supplies[2]
    -- Found before the base stands: its checkpoint keeps the bag empty and the bullets.
    assert.is_true(search(state, def, one.id, one.positionM).ok)
    local B = def.base.markM
    assert(M.command(state, def, H.cmd(state, "INSTALL"), { X = B }).ok)
    H.run(state, def, def.base.setupSeconds + 0.1, 30, { X = B })
    assert.are.equal("ACTIVE_BASE", state.checkpointName)
    local kept = state.checkpoint
    assert.is_true(kept.supplies.taken[one.id])
    assert.are.equal(6, kept.ammo)
    assert.is_true(search(state, def, two.id, two.positionM).ok)
    assert.are.equal(8, state.player.ammo)
    local back = H.hasEvent(M.update(state, def, { dt = 1 / 30, X = two.positionM, incapacitated = true }), "CHECKPOINT_RESTORED")
    assert.are.equal(6, back.ammo)
    assert.are.equal(6, state.player.ammo)
    assert.are.same({ [one.id] = true }, state.supplies.taken)
    assert.are.same({ "SEARCH_BAG", two.id }, { M.surveyAction(state, def, two.positionM) })
    -- The checkpoint is not changed by what comes after it.
    assert.is_true(search(state, def, two.id, two.positionM).ok)
    assert.is_nil(state.checkpoint.supplies.taken[two.id])
  end)

  it("are kept by a save, and full in a save from before them (BE13)", function()
    local def = fixture("relay_01")
    local state, bag = H.surveying(def), def.supplies[1]
    assert.is_true(search(state, def, bag.id, bag.positionM).ok)
    local back = assert(M.load(def, M.save(state)))
    assert.are.same({ X21 = true }, back.supplies.taken)
    local old = M.save(state)
    old.supplies, old.checkpoint.supplies = nil, nil
    back = assert(M.load(def, old))
    assert.are.same({ taken = {} }, back.supplies)
    M.update(back, def, { dt = 1 / 30, X = def.spawnM, incapacitated = true })
    assert.are.same({ taken = {} }, back.supplies)
  end)
end)
