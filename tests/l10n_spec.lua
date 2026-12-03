local L = dofile("tools/check_l10n.lua")

local function tables(en, pt)
  return { en = en, pt_BR = pt }
end

local function problems(en, pt)
  return table.concat(L.check(tables(en, pt)), "\n")
end

describe("check_l10n", function()
  it("passes the shipped string tables", function()
    local errs = L.checkDir("content/l10n/DS")
    assert.are.same({}, errs)
  end)

  it("reports missing and extra keys", function()
    local out = problems({ a = "A", b = "B" }, { a = "A", c = "C" })
    assert.is_truthy(out:find("missing key b", 1, true))
    assert.is_truthy(out:find("extra key c", 1, true))
  end)

  it("reports placeholders that differ, allowing a pt-BR gender select", function()
    local out = problems({ k = "Hi {name}" }, { k = "Oi {nome}" })
    assert.is_truthy(out:find("missing placeholder {name}", 1, true))
    assert.is_truthy(out:find("extra placeholder {nome}", 1, true))
    assert.are.equal("", problems({ k = "Surveyor," },
      { k = "{gender, select, masc {Agrimensor,} fem {Agrimensora,} other {Agrimensor,}}" }))
  end)

  it("requires masc, fem and other in a gender select", function()
    local out = problems({ k = "Surveyor," }, { k = "{gender, select, masc {Agrimensor,} other {Agrimensor,}}" })
    assert.is_truthy(out:find("needs masc, fem and other", 1, true))
    out = problems({ k = "Surveyor {gender}" }, { k = "Agrimensor {gender}" })
    assert.is_truthy(out:find("gender must be a select", 1, true))
  end)

  it("reads placeholders inside number skeletons and select branches", function()
    local found, selects = L.placeholders("{gender, select, masc {A {n}} fem {B {n}} other {A {n}}} {x, number, ::.0 group-off} m")
    assert.are.equal("select", found.gender)
    assert.are.equal("simple", found.n)
    assert.are.equal("number", found.x)
    assert.is_true(selects.gender.fem)
    assert.has_error(function() L.placeholders("{unclosed") end)
  end)

  it("enforces the one-line HUD budget with sample arguments", function()
    local long = string.rep("x", 44) .. " {point}"         -- 44 + 1 + 3 = 48
    assert.are.equal("", problems({ ["hud.reason.X"] = long }, { ["hud.reason.X"] = long }))
    local over = string.rep("x", 45) .. " {point}"
    assert.is_truthy(problems({ ["hud.reason.X"] = over }, { ["hud.reason.X"] = "ok {point}" }):find("49 characters, budget 48", 1, true))
    -- pt-BR has 60 characters, counted as characters, not bytes.
    local pt = string.rep("ç", 56) .. " {point}"
    assert.are.equal("", problems({ ["hud.message.Y"] = "ok {point}" }, { ["hud.message.Y"] = pt }))
    -- Other keys have no one-line budget.
    local story = string.rep("x", 300)
    assert.are.equal("", problems({ ["story.k"] = story }, { ["story.k"] = story }))
  end)

  it("flags an apostrophe before a brace", function()
    assert.is_truthy(problems({ k = "it'{x}" }, { k = "{x}" }):find("apostrophe before a brace", 1, true))
  end)

  it("rejects lines outside the supported YAML subset", function()
    local _, _, errs = L.parse('a: "ok"\nb: unquoted\nc: "a"b"\n# note\n\nd.e_f: "esc \\" and \\n"', "t.yaml")
    assert.are.equal(2, #errs)
    local entries = L.parse('d: "esc \\" and \\n"', "t.yaml")
    assert.are.equal('esc " and \n', entries.d)
  end)
end)
