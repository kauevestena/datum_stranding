local J = require("domain.journal")
local L = dofile("tools/check_l10n.lua")
local H = require("tests.helpers")

local function strings(lang)
  local f = assert(io.open("content/l10n/DS/" .. lang .. ".yaml", "rb"))
  local entries = L.parse(f:read("*a"), lang)
  f:close()
  return entries
end

describe("journal", function()
  local def, en, pt
  before_each(function()
    def = H.def()
    en, pt = en or strings("en"), pt or strings("pt_BR")
  end)

  it("opens with the briefing and the field note before any clue", function()
    local e = J.entries(def, {})
    assert.are.same({ J.BRIEFING, J.FIELD_NOTE }, { e[1].id, e[2].id, e[3] })
    local key, args = J.footer(def, e)
    assert.are.same({ n = 0, total = 4 }, args)
    assert.are.equal("journal.clues", key)
  end)

  it("lists found clues after the briefing, in fixture order, once each", function()
    local e = J.entries(def, { K04 = true, K01 = true })
    assert.are.same({ J.BRIEFING, J.FIELD_NOTE, "K01", "K04" }, { e[1].id, e[2].id, e[3].id, e[4].id })
    assert.are.same(J.entries(def, { "K04", "K01", "K04" }), e)
    assert.are.equal(2, select(2, J.footer(def, e)).n)
  end)

  it("selects the asked entry, or the briefing", function()
    local e = J.entries(def, { K02 = true })
    assert.are.equal("K02", J.select(e, "K02").id)
    assert.are.equal(J.BRIEFING, J.select(e, "K03").id)
    assert.are.equal(J.BRIEFING, J.select(e, nil).id)
  end)

  it("labels real practice and game fiction apart in the field note (N09)", function()
    local note = J.select(J.entries(def, {}), J.FIELD_NOTE)
    assert.are.equal(J.FIELD_NOTE, note.id)
    local labels = { { en, "Game fiction: ", "Real practice: " }, { pt, "Ficção do jogo: ", "Prática real: " } }
    for _, l in ipairs(labels) do
      local t = l[1]
      assert.are.equal(1, t["story.fieldNote.fiction"]:find(l[2], 1, true))
      assert.are.equal(1, t["story.fieldNote.real"]:find(l[3], 1, true))
      assert.is_truthy(t["story.fieldNote.sources"]:find("Galileo HAS", 1, true))
      assert.is_truthy(t["story.fieldNote.sources"]:find("NOAA NGS", 1, true))
    end
  end)

  it("shows the basement's commission, lore and kept reports first (C1.5)", function()
    local C = require("domain.campaign")
    local relay = C.MISSIONS[2]
    local e = J.entries(def, {}, { lore = C.LORE["tutorial-01"], samples = { "SAMPLE_EAST_WELL" }, theory = { "SATELLITES" },
                                   commission = { nameKey = relay.nameKey, briefingKeys = relay.briefingKeys } })
    assert.are.same({ J.BRIEFING, J.FIELD_NOTE, J.COMMISSION, "lore.WAKING" }, { e[1].id, e[2].id, e[3].id, e[4].id })
    assert.are.same(relay.nameKey, e[3].textKeys[1])
    assert.are.equal("lore", e[4].group)
    local sample = J.select(e, J.sample("SAMPLE_EAST_WELL").id)
    assert.are.equal("theory", sample.group)
    assert.are.equal(J.panel("SATELLITES").id, e[#e].id)
    -- No mission built after: the register says so.
    local none = J.select(J.entries(def, {}, { commission = { reason = "NOT_BUILT" } }), J.COMMISSION)
    assert.are.same({ "basement.commission.none" }, none.textKeys)
    -- Every string of the visit, in both languages.
    for _, t in ipairs({ en, pt }) do
      for _, x in ipairs(e) do
        assert.is_string(t[x.titleKey], "missing string " .. x.titleKey)
        for _, k in ipairs(x.textKeys) do assert.is_string(t[k], "missing string " .. k) end
      end
      for _, k in ipairs({ "basement.commission.none", "basement.shut", "basement.none", "journal.lore",
                           "save.checkpoint.BASEMENT" }) do
        assert.is_string(t[k], "missing string " .. k)
      end
    end
  end)

  it("has every string in both languages", function()
    local all = {}
    for _, c in ipairs(def.clues) do all[c.id] = true end
    local keys = { "journal.title", "journal.close", (J.footer(def, J.entries(def, all))) }
    for _, e in ipairs(J.entries(def, all)) do
      keys[#keys + 1] = e.titleKey
      for _, k in ipairs(e.textKeys) do keys[#keys + 1] = k end
    end
    for _, t in ipairs({ en, pt }) do
      for _, k in ipairs(keys) do assert.is_string(t[k], "missing string " .. k) end
    end
  end)
end)
