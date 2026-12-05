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

  it("opens with the briefing alone before any clue", function()
    local e = J.entries(def, {})
    assert.are.equal(1, #e)
    assert.are.equal(J.BRIEFING, e[1].id)
    local key, args = J.footer(def, e)
    assert.are.same({ n = 0, total = 4 }, args)
    assert.are.equal("journal.clues", key)
  end)

  it("lists found clues after the briefing, in fixture order, once each", function()
    local e = J.entries(def, { K04 = true, K01 = true })
    assert.are.same({ J.BRIEFING, "K01", "K04" }, { e[1].id, e[2].id, e[3].id })
    assert.are.same(J.entries(def, { "K04", "K01", "K04" }), e)
    assert.are.equal(2, select(2, J.footer(def, e)).n)
  end)

  it("selects the asked entry, or the briefing", function()
    local e = J.entries(def, { K02 = true })
    assert.are.equal("K02", J.select(e, "K02").id)
    assert.are.equal(J.BRIEFING, J.select(e, "K03").id)
    assert.are.equal(J.BRIEFING, J.select(e, nil).id)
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
