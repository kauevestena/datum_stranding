-- The satellites' twilight (C6.10, specs/twilight.md, TW01 to TW03, TW05 to TW07).
local H = require("tests.helpers")
local C = require("domain.campaign")
local HUD = require("domain.hud")
local M = require("domain.mission")
local S = require("domain.survey")
local Sky = require("domain.sky")
local U = require("domain.util")
local V = require("domain.validate")

local TABLE = { 16, 15, 14, 13, 12, 12, 12, 12, 12, 12 }
local CANOPY = { 2.0, 2.5, 3.0, 3.5, 4.0, 4.0, 4.0, 4.0, 4.0, 4.0 }
local SEASON = { nil, "spring", "autumn", "spring", "autumn" }

local function fixture(i) return U.deepcopy(require("domain.fixtures." .. C.MISSIONS[i].fixture)) end

describe("the satellites' twilight (C6.10)", function()
  it("gives each mission its satellites, reading times and season (TW01)", function()
    for i = 1, 10 do
      local def = fixture(i)
      assert.are.equal(TABLE[i], Sky.tracked(def), def.missionId)
      assert.are.equal(2, Sky.dwellSeconds(def, 0))
      assert.are.equal(CANOPY[i], Sky.dwellSeconds(def, 1), def.missionId)
      assert.are.equal(SEASON[i], def.sky.season, def.missionId)
      local card = Sky.card(def)
      if SEASON[i] then assert.are.same({ seasonKey = "sky.season." .. SEASON[i], satellites = TABLE[i] }, card)
      else assert.is_nil(card) end
    end
  end)

  it("refuses a sky that is missing, too full, too empty or of no season (TW01)", function()
    for _, sky in ipairs({ false, { satellites = 17 }, { satellites = 4 }, { satellites = 12.5 }, { satellites = 12, season = "monsoon" } }) do
      local def = fixture(5)
      def.sky = sky or nil
      local ok, errs = V.validate(def)
      assert.is_falsy(ok)
      assert.is_truthy(table.concat(errs, "\n"):find("sky.", 1, true))
    end
  end)

  it("takes longer only under canopy, and not a tenth less (TW02)", function()
    local open, canopy = 0, 0
    for i = 1, 10 do
      -- The first mark of each kind; the later ones wait for a story.
      local seen = {}
      for _, p in ipairs(fixture(i).points) do
        local def = fixture(i)
        local need = p.coverClass == 1 and CANOPY[i] or 2
        local state = H.surveying(def)
        local X = p.markM
        if not seen[p.coverClass] and not S.inPatch(def, X) and M.command(state, def, H.cmd(state, "OBSERVE"), { X = X }).ok then
          seen[p.coverClass] = true
          if p.coverClass == 1 then canopy = canopy + 1 else open = open + 1 end
          assert.are.equal(need, HUD.progress(state, def).total)
          H.run(state, def, need - 0.1, 30, { X = X })
          assert.is_nil(state.observations[p.id], def.missionId .. " " .. p.id .. " early")
          H.run(state, def, 0.1, 30, { X = X })
          assert.is_truthy(state.observations[p.id], def.missionId .. " " .. p.id)
        end
      end
    end
    assert.are.equal(10, open)
    assert.is_true(canopy >= 8, "canopy marks read: " .. canopy)
  end)

  it("lights the mission's count of the panel's sixteen bars, base or no base (TW05)", function()
    for i = 1, 10 do
      local def = fixture(i)
      local state = M.new(def)
      local _, coverage = M.update(state, def, { dt = 0.01, X = def.spawnM })
      local panel = HUD.rtkPanel(state, def, coverage, false, nil)
      assert.are.same({ n = TABLE[i], total = 16 }, panel.satellites)
    end
  end)

  it("adds one entry on each of the first four visits, last of the visit's (TW07)", function()
    for i, id in ipairs({ "SKY_15", "SKY_14", "SKY_13", "SKY_12" }) do
      local ids = C.LORE[C.MISSIONS[i].id]
      assert.are.equal(id, ids[#ids])
    end
    for i = 5, 10 do
      for _, id in ipairs(C.LORE[C.MISSIONS[i].id] or {}) do assert.is_falsy(id:find("SKY", 1, true)) end
    end
  end)
end)
