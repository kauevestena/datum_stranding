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

  it("shows nothing for a success or an ignored command", function()
    assert.is_nil(HUD.commandMessage(def, { ok = true }))
    assert.is_nil(HUD.commandMessage(def, { ok = false, reason = "STALE_EPOCH", ignored = true }))
    assert.is_nil(HUD.commandMessage(def, { ok = false, reason = "DUPLICATE_COMMAND", ignored = true }))
  end)

  it("names the events the player must see", function()
    local cases = {
      { type = "SETUP_RESET" },
      { type = "DWELL_INTERRUPTED", pointId = "P01", cause = "RUNNING" },
      { type = "DISARM_INTERRUPTED", trapId = "T01", cause = "DAMAGE" },
      { type = "OBSERVATION_ACCEPTED", pointId = "P01" },
      { type = "CLUE_FOUND", clueId = "K01" },
      { type = "TRAP_DISARMED", trapId = "T01", method = "HAND" },
      { type = "CHECKPOINT_RESTORED", checkpoint = "ENTRY", lost = 0 },
      { type = "CHECKPOINT_RESTORED", checkpoint = "ACTIVE_BASE", lost = 2 },
    }
    for _, e in ipairs(cases) do shows(HUD.eventMessage(e)) end
    for _, cause in ipairs({ "DAMAGE", "RUNNING", "WEAPON", "LEFT_TOLERANCE", "LEFT_REACH", "NO_BASE",
      "OUT_OF_RANGE", "LOW_QUALITY", "INCAPACITATED", "LOAD" }) do
      shows(HUD.causeKey(cause), {})
    end
    assert.is_nil(HUD.eventMessage({ type = "BASE_DEPLOYED" }))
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
