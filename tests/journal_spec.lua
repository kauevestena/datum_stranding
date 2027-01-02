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

  -- The list that folds (Q54, specs/controls-and-hud.md#the-journals-list).
  describe("list", function()
    local ROWS = 15
    -- Entries as the journal has them: `counts` per group, in order, among
    -- two entries of no group at the start and `clues` of them at the end.
    local function made(counts, clues)
      local e = { { id = "briefing" }, { id = "note" } }
      for _, g in ipairs(counts) do
        for i = 1, g[2] do e[#e + 1] = { id = g[1] .. i, group = g[1] } end
      end
      for i = 1, clues or 0 do e[#e + 1] = { id = "K" .. i } end
      return e
    end
    -- The rows as one line: entry IDs, and headings with their sign and number.
    local function line(rows)
      local out = {}
      for i, r in ipairs(rows) do
        out[i] = r.entry and r.entry.id or (r.open and "-" or "+") .. r.group .. r.n .. (r.holds and "*" or "")
      end
      return table.concat(out, " ")
    end

    it("shows the headings folded, and one open group's entries under its own", function()
      local e = made({ { "lore", 3 }, { "theory", 2 } }, 1)
      assert.are.equal("briefing note +lore3 +theory2 K1", line((J.rows(e, ROWS, "briefing"))))
      assert.are.equal("briefing note -lore3 lore1 lore2 lore3 +theory2 K1", line((J.rows(e, ROWS, "briefing", "lore"))))
      assert.are.equal("briefing note +lore3 -theory2 theory1 theory2 K1", line((J.rows(e, ROWS, "briefing", "theory"))))
      -- The heading of a folded group says that it holds the selected page.
      assert.are.equal("briefing note +lore3* -theory2 theory1 theory2 K1", line((J.rows(e, ROWS, "lore2", "theory"))))
      assert.are.equal("briefing note -lore3 lore1 lore2 lore3 +theory2 K1", line((J.rows(e, ROWS, "lore2", "lore"))))
    end)

    it("opens a group on a click and folds the one that was open", function()
      local e = made({ { "lore", 3 }, { "theory", 2 } })
      local wanted = J.toggle(e, nil, "lore")
      assert.are.equal("lore", J.openGroup(e, wanted))
      wanted = J.toggle(e, wanted, "theory")
      assert.are.equal("theory", J.openGroup(e, wanted))
      wanted = J.toggle(e, wanted, "theory")
      assert.is_nil(J.openGroup(e, wanted))
      assert.are.equal("lore", J.openGroup(e, J.toggle(e, wanted, "lore")))
    end)

    it("starts a lone group open, until the player folds it", function()
      local e = made({ { "theory", 1 } })
      assert.are.equal("theory", J.openGroup(e, nil))
      assert.is_nil(J.openGroup(e, J.toggle(e, nil, "theory")))
      assert.is_nil(J.openGroup(made({ { "lore", 1 }, { "theory", 1 } }), nil))
      assert.is_nil(J.openGroup(made({}), nil))
      -- A group that this journal does not have is as good as none.
      assert.is_nil(J.openGroup(made({ { "lore", 1 }, { "theory", 1 } }), "truth"))
    end)

    it("scrolls a group too long for the window, and only it", function()
      local e = made({ { "lore", 20 }, { "theory", 2 } }, 1)
      local rows, view = J.rows(e, ROWS, "briefing", "lore", 1)
      assert.are.equal(ROWS, #rows)
      assert.are.same({ group = "lore", first = 1, shown = 10, total = 20, row = 4 }, view)
      rows, view = J.rows(e, ROWS, "briefing", "lore", 4)
      assert.are.equal("briefing note -lore20 lore4 lore5 lore6 lore7 lore8 lore9 lore10 lore11 lore12 lore13 +theory2 K1",
        line(rows))
      -- Held at both ends.
      assert.are.equal(11, select(2, J.rows(e, ROWS, "briefing", "lore", 99)).first)
      assert.are.equal(1, select(2, J.rows(e, ROWS, "briefing", "lore", -5)).first)
      -- A group that fits does not scroll, and a folded list has nothing to.
      assert.are.equal(1, select(2, J.rows(e, ROWS, "briefing", "theory", 2)).first)
      assert.is_nil(select(2, J.rows(e, ROWS, "briefing", false)))
    end)

    it("shows the page it is opened at, moving the list no more than it must", function()
      local e = made({ { "lore", 20 }, { "theory", 2 } }, 1)
      assert.are.same({ "lore", 1 }, { J.reveal(e, ROWS, "lore3", nil, 1) })
      assert.are.same({ "lore", 6 }, { J.reveal(e, ROWS, "lore15", nil, 1) })
      assert.are.same({ "lore", 6 }, { J.reveal(e, ROWS, "lore9", "lore", 6) })
      assert.are.same({ "lore", 2 }, { J.reveal(e, ROWS, "lore2", "lore", 6) })
      assert.are.same({ "lore", 11 }, { J.reveal(e, ROWS, "lore20", "theory", 1) })
      -- An entry outside the groups leaves the list as it was.
      assert.are.same({ "lore", 6 }, { J.reveal(e, ROWS, "K1", "lore", 6) })
      assert.are.same({ false, 1 }, { J.reveal(e, ROWS, "briefing", false, 1) })
    end)

    it("fits the window with every page within reach, in every mission and in the basement after it", function()
      local C = require("domain.campaign")
      local most = 0
      for _, m in ipairs(C.MISSIONS) do
        local mdef = require("domain.fixtures." .. m.fixture)
        local all, sites = {}, {}
        for _, c in ipairs(mdef.clues) do all[c.id] = true end
        for _, s in ipairs(mdef.truths and mdef.truths.sites or {}) do sites[s.id] = true end
        -- More than any campaign holds: every page of lore, every panel.
        local lore, theory, samples = {}, {}, {}
        for _, x in ipairs(C.MISSIONS) do
          for _, id in ipairs(C.LORE[x.id] or {}) do lore[#lore + 1] = id end
          local t = require("domain.fixtures." .. x.fixture).teaching
          for _, p in ipairs(t and t.panels or {}) do theory[#theory + 1] = p.id end
          samples[#samples + 1] = t and t.sampleReport
        end
        for _, commission in ipairs({ false, { nameKey = m.nameKey, briefingKeys = m.briefingKeys } }) do
          local e = J.entries(mdef, all, { lore = lore, theory = theory, samples = samples, truths = { seen = sites },
            suspicion = mdef.suspicion ~= nil, commission = commission or nil })
          most = math.max(most, #e)
          local seen = {}
          for _, g in ipairs({ false, "lore", "theory", "truth" }) do
            local first = 1
            repeat
              local rows, view = J.rows(e, ROWS, J.BRIEFING, g, first)
              assert.is_true(#rows <= ROWS, m.id .. ": " .. #rows .. " rows")
              if view then assert.is_true(view.shown >= math.min(view.total, 5), m.id .. ": only " .. view.shown) end
              for _, r in ipairs(rows) do if r.entry then seen[r.entry.id] = true end end
              first = view and view.first + view.shown or 1
            until not view or first > view.total
          end
          for _, x in ipairs(e) do assert.is_true(seen[x.id], m.id .. ": out of reach " .. x.id) end
        end
      end
      assert.is_true(most > 25, "a late campaign, " .. most .. " entries")
    end)
  end)

  it("has every string in both languages", function()
    local all = {}
    for _, c in ipairs(def.clues) do all[c.id] = true end
    local keys = { "journal.title", "journal.close", "journal.lore", "journal.theory", "journal.truths", (J.footer(def, J.entries(def, all))) }
    for _, e in ipairs(J.entries(def, all)) do
      keys[#keys + 1] = e.titleKey
      for _, k in ipairs(e.textKeys) do keys[#keys + 1] = k end
    end
    for _, t in ipairs({ en, pt }) do
      for _, k in ipairs(keys) do assert.is_string(t[k], "missing string " .. k) end
    end
  end)
end)
