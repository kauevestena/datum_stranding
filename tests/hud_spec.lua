local HUD = require("domain.hud")
local M = require("domain.mission")
local L = dofile("tools/check_l10n.lua")
local H = require("tests.helpers")

local function strings(lang)
  local f = assert(io.open("content/l10n/DS/" .. lang .. ".yaml", "rb"))
  local entries = L.parse(f:read("*a"), lang)
  f:close()
  return entries
end

describe("hud", function()
  local def, en, pt
  before_each(function()
    def = H.def()
    en, pt = en or strings("en"), pt or strings("pt_BR")
  end)

  -- The key exists in both languages and every placeholder has an argument.
  local function shows(key, args)
    assert.is_string(key)
    for _, t in ipairs({ en, pt }) do
      assert.is_string(t[key], "missing string " .. key)
      for name in pairs(L.placeholders(t[key])) do
        assert.is_not_nil(args[name], key .. " needs {" .. name .. "}")
      end
    end
  end

  it("names every reason a survey action can meet", function()
    for _, reason in ipairs({ "INCAPACITATED", "WRONG_PHASE", "NO_TARGET", "ALREADY_RECORDED", "HANDS_BUSY",
      "RUNNING", "OUTSIDE_TOLERANCE", "NO_BASE", "OUT_OF_RANGE", "LOW_QUALITY", "INSTALL_WRONG_PLACE",
      "SUBMIT_WRONG_PLACE" }) do
      local key, args = HUD.commandMessage(def, { ok = false, reason = reason, pointId = "P03" })
      shows(key, args)
    end
    local key, args = HUD.commandMessage(def, { ok = false, reason = "MISSING_POINTS", missing = { "P02", "P05" } })
    assert.are.equal("hud.message.submitMissing", key)
    assert.are.equal("P02, P05", args.ids)
    shows(key, args)
  end)

  it("shows nothing for a clue read again", function()
    assert.is_nil(HUD.commandMessage(def, { ok = false, reason = "ALREADY_RECORDED", action = "COLLECT_CLUE" }))
  end)

  it("shows nothing for a success or an ignored command", function()
    assert.is_nil(HUD.commandMessage(def, { ok = true }))
    assert.is_nil(HUD.commandMessage(def, { ok = false, reason = "STALE_EPOCH", ignored = true }))
    assert.is_nil(HUD.commandMessage(def, { ok = false, reason = "DUPLICATE_COMMAND", ignored = true }))
  end)

  it("names the events the player must see", function()
    local cases = {
      { type = "SETUP_RESET" },
      { type = "DWELL_INTERRUPTED", pointId = "P01", cause = "RUNNING" },
      { type = "DWELL_CANCELLED", pointId = "P02" },
      { type = "RETURN_PROMPT", baseId = "B01" },
      { type = "DISARM_INTERRUPTED", trapId = "T01", cause = "DAMAGE" },
      { type = "OBSERVATION_ACCEPTED", pointId = "P01" },
      { type = "CLUE_FOUND", clueId = "K01" },
      { type = "TRAP_DISARMED", trapId = "T01", method = "HAND" },
      { type = "TRAP_TRIGGERED", trapId = "T01" },
      { type = "CHECKPOINT_RESTORED", checkpoint = "ENTRY", lost = 0 },
      { type = "CHECKPOINT_RESTORED", checkpoint = "ACTIVE_BASE", lost = 2 },
    }
    for _, e in ipairs(cases) do shows(HUD.eventMessage(e)) end
    for _, cause in ipairs({ "DAMAGE", "RUNNING", "WEAPON", "LEFT_TOLERANCE", "LEFT_REACH", "NO_BASE",
      "OUT_OF_RANGE", "LOW_QUALITY", "INCAPACITATED", "LOAD" }) do
      shows(HUD.causeKey(cause), {})
    end
    assert.is_nil(HUD.eventMessage({ type = "BASE_DEPLOYED" }))
    assert.is_nil(HUD.eventMessage({ type = "TRAP_SET", trapId = "T01" }))
  end)

  it("shows the setup bar only while the base initializes", function()
    local state = M.new(def)
    local B = def.base.markM
    assert.is_nil(HUD.progress(state, def))
    M.command(state, def, H.cmd(state, "INSTALL"), { X = B })
    assert.is_nil(HUD.progress(state, def))   -- deployed, not yet counting
    H.run(state, def, 10, 30, { X = B })
    local bar = HUD.progress(state, def)
    assert.are.equal("setup", bar.kind)
    H.near(bar.t, 10, 1e-6, "setup t")
    assert.are.equal(30, bar.total)
    shows(bar.key, { t = 1, total = 30 })
    H.run(state, def, 1, 30, { X = { B[1] + 5, B[2], B[3] } })   -- out of the setup radius
    assert.is_nil(HUD.progress(state, def))
    H.run(state, def, 30, 30, { X = B })
    assert.is_nil(HUD.progress(state, def))   -- active
    assert.are.equal("SURVEY", state.phase)
  end)

  it("shows the dwell bar with its point", function()
    local state = H.surveying(def)
    local p = H.point(def, "P01")
    M.command(state, def, H.cmd(state, "OBSERVE"), { X = p.markM })
    H.run(state, def, 1, 30, { X = p.markM })
    local bar = HUD.progress(state, def)
    assert.are.equal("dwell", bar.kind)
    assert.are.equal("P01", bar.point)
    shows(bar.key, { point = bar.point, t = 1, total = bar.total })
  end)

  it("counts whole seconds down, reaching the total only at completion", function()
    assert.are.equal(0, HUD.shownSeconds(0.99, 30))
    assert.are.equal(29, HUD.shownSeconds(29.97, 30))
    assert.are.equal(30, HUD.shownSeconds(30, 30))
    assert.are.equal(30, HUD.shownSeconds(31, 30))
    -- 1/30 s steps add up to a hair under whole seconds.
    local t = 0
    for _ = 1, 300 do t = t + 1 / 30 end
    assert.are.equal(10, HUD.shownSeconds(t, 30))
  end)

  it("reads the protection state from the clearing", function()
    assert.are.equal("PROTECTED", HUD.protection(def, def.clearing.centerM))
    local c = def.clearing.centerM
    assert.are.equal("EXPOSED", HUD.protection(def, { c[1] + def.clearing.radiusM + 1, c[2], c[3] }))
  end)
end)

describe("hud panels", function()
  local def, en, pt
  before_each(function()
    def = H.def()
    local function strings(lang)
      local f = assert(io.open("content/l10n/DS/" .. lang .. ".yaml", "rb"))
      local entries = L.parse(f:read("*a"), lang)
      f:close()
      return entries
    end
    en, pt = en or strings("en"), pt or strings("pt_BR")
  end)

  local function shows(key, args)
    for _, t in ipairs({ en, pt }) do
      assert.is_string(t[key], "missing string " .. key)
      for name in pairs(L.placeholders(t[key])) do assert.is_not_nil(args[name], key .. " needs {" .. name .. "}") end
    end
  end

  local function panelAt(state, X, jammed)
    local _, coverage = M.update(state, def, { dt = 1 / 30, X = X })
    local panel = HUD.rtkPanel(state, def, coverage, jammed)
    if panel then
      shows(panel.key, panel.args)
      if panel.base then shows(panel.base.key, panel.base.args) end
    end
    return panel
  end

  it("shows the RTK panel in every solution state, with H/V only for a valid one", function()
    local state = M.new(def)
    local B = def.base.markM
    local p = panelAt(state, B)
    assert.are.equal("NO_BASE", p.status)
    assert.are.equal("hud.rtk.noBase", p.base.key)
    state = H.surveying(def)
    p = panelAt(state, B)
    assert.are.equal("GOOD", p.status)
    assert.are.equal("corrected", p.icon)
    assert.are.equal("B01", p.base.args.base)
    assert.is_number(p.args.h)
    -- In hundredths of a millimetre (L06, P1): at P01, 50 m out, H 0.52 and V 0.92.
    p = panelAt(state, H.point(def, "P01").markM)
    assert.are.equal("GOOD", p.status)
    H.near(p.args.h, 0.52, 1e-9, "P01 h")
    H.near(p.args.v, 0.92, 1e-9, "P01 v")
    local P05 = H.point(def, "P05").markM
    p = panelAt(state, P05)
    assert.is_true(p.status == "GOOD" or p.status == "USABLE")
    H.near(p.base.args.d, require("domain.survey").dist3(P05, B), 1e-9, "baseline")
    p = panelAt(state, { B[1] + def.base.rangeM + 5, B[2], B[3] })
    assert.are.equal("OUT_OF_RANGE", p.status)
    assert.is_nil(p.args.h)
    assert.are.equal("hud.rtk.outOfRange", p.base.key)
    p = panelAt(state, B, true)
    assert.are.equal("JAMMED", p.status)
    assert.is_nil(p.args.h)
    assert.is_nil(p.base)
    state.phase = "REPORT"
    assert.is_nil(panelAt(state, B))
  end)

  it("names a low-quality solution without H/V", function()
    local p = HUD.rtkPanel(M.new(def), def, { status = "LOW_QUALITY", baseId = "B01", d = 120, H = 60, V = 90 })
    assert.are.equal("obstructed", p.icon)
    assert.is_nil(p.args.h)
    shows(p.key, p.args)
    shows(p.base.key, p.base.args)
  end)

  it("gives every panel state its own icon", function()
    local seen = {}
    for status, r in pairs(HUD.RTK) do
      assert.is_nil(seen[r.icon], status .. " shares an icon")
      seen[r.icon] = true
      local f = io.open("content/textures/datum/hud_" .. r.icon .. ".png", "rb")
      assert.is_not_nil(f, "no icon for " .. status)
      f:close()
    end
  end)

  it("lists the pending points until all are recorded", function()
    local state = H.surveying(def)
    local key, args, ids = HUD.pending(state, def)
    assert.are.equal("hud.pending.ids", key)
    assert.are.equal("P01 P02 P03 P04 P05", args.ids)
    shows(key, args)
    H.observe(state, def, "P02")
    assert.are.equal("P01 P03 P04 P05", select(2, HUD.pending(state, def)).ids)
    for _, id in ipairs({ "P01", "P03", "P04", "P05" }) do state.observations[id] = { id = id } end
    key, args, ids = HUD.pending(state, def)
    assert.are.equal("hud.pending.none", key)
    assert.are.equal(0, #ids)
    shows(key, args)
  end)

  it("names the drawn tool and the rounds left", function()
    for _, drawn in ipairs({ "facao", "pistol", false }) do
      local key, args, roundsKey, roundsArgs = HUD.weapon(drawn or nil, 6)
      shows(key, args)
      shows(roundsKey, roundsArgs)
    end
    assert.are.equal("hud.weapon.stowed", (HUD.weapon(nil, 0)))
  end)
  -- M4b.3: the hunch arc and chevrons.
  describe("hunch", function()
    it("counts chevrons from the trigger edge: 1 beyond 2 m, 2 from 1 to 2 m, 3 within 1 m", function()
      assert.are.equal(1, HUD.hunchChevrons(5.0))
      assert.are.equal(1, HUD.hunchChevrons(2.01))
      assert.are.equal(2, HUD.hunchChevrons(2.0))
      assert.are.equal(2, HUD.hunchChevrons(1.6))
      assert.are.equal(2, HUD.hunchChevrons(1.0))
      assert.are.equal(3, HUD.hunchChevrons(0.99))
      assert.are.equal(3, HUD.hunchChevrons(0))
    end)

    it("points relative to the camera: ahead, right, behind and left", function()
      local X, north = { 10, 10 }, { 10, 20 }
      assert.is_true(math.abs(HUD.hunchBearing(X, north, 0)) < 1e-9)
      assert.are.equal(0, HUD.hunchCell(HUD.hunchBearing(X, north, 0)))
      -- Facing west, a trap to the north is on the right.
      assert.is_true(math.abs(HUD.hunchBearing(X, north, -math.pi / 2) - math.pi / 2) < 1e-9)
      assert.are.equal(6, HUD.hunchCell(HUD.hunchBearing(X, north, -math.pi / 2)))
      -- Facing south, it is behind; facing east, on the left.
      assert.are.equal(12, HUD.hunchCell(HUD.hunchBearing(X, north, math.pi)))
      assert.are.equal(18, HUD.hunchCell(HUD.hunchBearing(X, north, math.pi / 2)))
      -- 20 degrees right of ahead rounds to the 15-degree cell.
      assert.are.equal(1, HUD.hunchCell(math.rad(20)))
      assert.are.equal(23, HUD.hunchCell(math.rad(-10)))
    end)

    it("picks the hiss panned toward the trap", function()
      assert.are.equal("sound/datum/hunch_0.wav", (HUD.hunchSound(math.rad(10))))
      assert.are.equal(2, select(2, HUD.hunchSound(math.pi / 2)))
      assert.are.equal(4, select(2, HUD.hunchSound(math.pi)))
      assert.are.equal(6, select(2, HUD.hunchSound(-math.pi / 2)))
      assert.are.equal(7, select(2, HUD.hunchSound(math.rad(-40))))
      for k = 0, HUD.HUNCH_SOUNDS - 1 do
        local f = io.open(("content/sound/datum/hunch_%d.wav"):format(k), "rb")
        assert.is_not_nil(f, "missing hunch_" .. k)
        f:close()
      end
    end)

    it("shows nothing without a lit trap", function()
      assert.is_nil(HUD.hunch({ 0, 0 }, nil, nil, 0))
      local v = HUD.hunch({ 0, 0 }, { 3, 0 }, 1.5, 0)
      assert.are.same({ 6, 2 }, { v.cell, v.chevrons })
    end)

    -- The arc never covers the other HUD regions (specs/controls-and-hud.md).
    it("keeps the arc and its chevrons clear of every other region at 1280 x 720", function()
      local function box(c, size) return { c[1] - size / 2, c[2] - size / 2, c[1] + size / 2, c[2] + size / 2 } end
      local function overlaps(a, r) return a[1] < r[4] and a[3] > r[2] and a[2] < r[5] and a[4] > r[3] end
      for cell = 0, HUD.HUNCH_CELLS - 1 do
        local l = HUD.hunchLayout(cell, 3, 1280, 720)
        local boxes = { box(l.arc, HUD.HUNCH_ARC_PX) }
        for _, c in ipairs(l.chevrons) do boxes[#boxes + 1] = box(c, HUD.HUNCH_CHEVRON_PX) end
        for _, b in ipairs(boxes) do
          assert.is_true(b[1] >= 0 and b[2] >= 0 and b[3] <= 1280 and b[4] <= 720, "off screen at cell " .. cell)
          for _, r in ipairs(HUD.HUNCH_REGIONS) do
            assert.is_false(overlaps(b, r), ("cell %d covers %s"):format(cell, r[1]))
          end
        end
        -- The chevrons lead inward, toward the screen centre.
        local c = l.chevrons
        local function d(p) return math.sqrt((p[1] - 640) ^ 2 + (p[2] - 360) ^ 2) end
        assert.is_true(d(c[1]) < d(l.arc) and d(c[2]) < d(c[1]) and d(c[3]) < d(c[2]))
      end
      -- Ahead is top centre, right is the right edge.
      local ahead, right = HUD.hunchLayout(0, 1, 1280, 720), HUD.hunchLayout(6, 1, 1280, 720)
      assert.are.same({ 640, 112 }, ahead.arc)
      assert.is_true(math.abs(right.arc[1] - 1220) < 1e-9 and math.abs(right.arc[2] - 360) < 1e-9)
    end)
  end)
end)
