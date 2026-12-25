-- Mission 9, the breach (C5.1, specs/breach.md): its definition, its
-- rescue's data, its place in the campaign and its texts.
local json = require("dkjson")
local V = require("domain.validate")
local S = require("domain.survey")
local M = require("domain.mission")
local P = require("domain.perils")
local BC = require("domain.basechoice")
local Rs = require("domain.rescue")
local C = require("domain.campaign")
local D = require("domain.debrief")
local U = require("domain.util")
local L = dofile("tools/check_l10n.lua")
local H = require("tests.helpers")

local function breach() return U.deepcopy(require("domain.fixtures.breach_09")) end

local function strings(lang)
  local f = assert(io.open("content/l10n/DS/" .. lang .. ".yaml", "rb"))
  local entries = L.parse(f:read("*a"), lang)
  f:close()
  return entries
end

local function entry()
  for _, m in ipairs(C.MISSIONS) do if m.id == "breach-09" then return m end end
end

local function errorsOf(def)
  local ok, errs = V.validate(def)
  assert.is_false(ok)
  return table.concat(errs, "\n")
end

-- The rescue played through (domain/rescue.lua): every household saved
-- before any creature comes over the bridge.
local function rescueAll(state, def)
  for _, h in ipairs(def.rescue.households) do
    local r = M.command(state, def, H.cmd(state, "SAVE_HOUSEHOLD", h.id), { X = h.doorM, breach = {} })
    assert(r.ok, h.id .. " " .. tostring(r.reason))
  end
end

-- Play a definition through to its filed report: base, every point (the
-- rescue once the fence falls), submit.
local function complete(def)
  local state = M.new(def)
  local B = def.base.markM
  assert(M.command(state, def, H.cmd(state, "INSTALL"), { X = B }).ok)
  H.run(state, def, def.base.setupSeconds, 30, { X = B })
  for _, p in ipairs(def.points) do
    if p.id == def.rescue.gapPointIds[1] then rescueAll(state, def) end
    local r = H.observe(state, def, p.id)
    assert(r.ok, p.id .. " " .. tostring(r.reason))
  end
  local s = M.command(state, def, H.cmd(state, "SUBMIT"), { X = B })
  assert(s.ok, s.reason)
  return state
end

describe("mission 9 definition", function()
  local def
  before_each(function() def = breach() end)

  it("generated Lua table equals the JSON source exactly", function()
    local f = assert(io.open("specs/fixtures/breach-09.json", "rb"))
    local decoded = json.decode(f:read("*a"))
    f:close()
    local ok, why = H.deepEqual(decoded, require("domain.fixtures.breach_09"))
    assert.is_true(ok, why)
  end)

  it("passes content validation", function()
    local ok, errs = V.validate(def)
    assert.is_true(ok, errs and table.concat(errs, "\n"))
  end)

  it("offers one base mark, B91 under the hall's lamps, and no choice", function()
    assert.is_nil(def.baseCandidates)
    assert.is_false(BC.offersChoice(def))
    assert.are.equal("B91", def.base.id)
    assert.is_true(M.isProtected(def, def.base.markM))
    assert.are.equal("0", def.defaultSunLevel, "a night mission")
  end)

  it("grades its golden cases from B91 and reduces R01 from the register", function()
    for i, c in ipairs(def.goldenCases) do
      local base = { id = def.base.id, markM = def.base.markM, rangeM = def.base.rangeM, active = c.active }
      local r = S.grade({ base }, c.offsetM, c.coverClass, def.quality)
      assert.are.equal(c.expected, r.status, c.label or ("goldenCases[" .. i .. "]"))
    end
    for _, c in ipairs(def.reductionCases) do
      local g = S.reduce(c.markM, c.registeredM, def.base.markM, c.antennaHeightM)
      for k = 1, 3 do H.near(g[k], c.expectedGroundM[k], H.M_TOL, c.label) end
    end
    assert.are.same({ 9040, 2925, 20 }, def.reductionCases[1].expectedGroundM)
  end)

  it("grades R03 under the pear row USABLE and the other marks GOOD, as the spec's table says", function()
    local want = { R01 = { "GOOD", 0.556 }, R02 = { "GOOD", 0.816 }, R03 = { "USABLE", 1.268 },
                   R04 = { "GOOD", 0.732 }, R05 = { "GOOD", 0.736 } }
    local base = { id = def.base.id, markM = def.base.markM, rangeM = def.base.rangeM, active = true }
    for _, p in ipairs(def.points) do
      local cover = S.coverAt(def, p.markM, p.id)
      assert.are.equal(p.id == "R03" and 1 or 0, cover, p.id .. " cover")
      local r = S.grade({ base }, p.markM, cover, def.quality)
      assert.are.equal(want[p.id][1], r.status, p.id)
      H.near(r.H, want[p.id][2], 0.002, p.id .. " H")
    end
  end)

  it("completes with the gap R04-R05 at 10.00 m, its worst H 0.74 mm", function()
    local state = complete(def)
    assert.are.equal("REPORT", state.phase)
    local fence = state.report.fenceLine
    H.near(fence.lengthM, def.boundaryLine.expectedLengthM, H.M_TOL, "gap length")
    H.near(fence.lengthM, def.rescue.breachWidthM, H.M_TOL, "the gap is the breach")
    H.near(fence.worstHMm, 0.7356, 0.002, "gap worst H")
    local v = D.view(state.report, def, "masc", entry().texts)
    assert.are.equal("report.breach.title", v.title.key)
    local closing
    for _, l in ipairs(v.right) do
      if l.key == "story.breach.closing" then closing = l end
    end
    assert.is_table(closing)
  end)

  it("fields no patrols and no snares on any level: its creatures are the breach's, and twelve rounds", function()
    for _, level in ipairs(P.LEVELS) do
      assert.are.same({}, P.population(def, level), level)
      assert.are.equal(0, def.encounter.difficulties[level].traps, level .. " snares")
      -- Every level, Easy included, gives the breach's creatures their strength.
      assert.is_number(def.encounter.difficulties[level].creatureHealth, level .. " creature health")
    end
    -- Easy has creatures of its own here, weaker and slower than Medium's.
    local easy, medium = def.encounter.difficulties.easy, def.encounter.difficulties.medium
    assert.is_true(easy.pursueMps < medium.pursueMps and easy.hitDamage < medium.hitDamage)
    assert.are.equal(medium.creatureHealth, easy.creatureHealth)
    assert.are.equal(12, def.encounter.pistol.rounds)
    assert.are.equal(0, #def.clues)
  end)
end)

describe("mission 9's rescue (data)", function()
  local def
  before_each(function() def = breach() end)

  it("brings down 10 m of the east fence where an 8 m bridge crosses the ravine", function()
    local rs = def.rescue
    assert.are.equal("breach", rs.kind)
    local a, b = rs.breachEndsEN[1], rs.breachEndsEN[2]
    local fenceE = def.layout.fenceEN[1][1]
    assert.are.equal(fenceE, def.layout.fenceEN[2][1], "the fence runs north to south")
    assert.are.same({ fenceE, fenceE }, { a[1], b[1] }, "the gap is in the fence")
    H.near(S.distH(a, b), 10, H.M_TOL, "gap width")
    H.near(S.distH(rs.bridgeM[1], rs.bridgeM[2]), 8, H.M_TOL, "bridge length")
    -- The bridge lands outside the fence, facing the gap's middle.
    for _, e in ipairs(rs.bridgeM) do assert.is_true(e[1] > fenceE) end
    H.near(rs.bridgeM[2][2], (a[2] + b[2]) / 2, H.M_TOL, "the bridge meets the gap")
    -- The gap's posts are the survey points R04 and R05, a metre inside each end.
    assert.are.same({ "R04", "R05" }, rs.gapPointIds)
    assert.are.same(rs.gapPointIds, def.boundaryLine.pointIds)
    for i, id in ipairs(rs.gapPointIds) do
      local m = H.point(def, id).markM
      H.near(m[1], fenceE - 1, H.M_TOL, id .. " inside")
      H.near(m[2], rs.breachEndsEN[i][2], H.M_TOL, id .. " at its end")
      -- Measuring them always shows the fallen post.
      assert.is_true(S.distH(m, rs.fallenPostM) <= rs.sightRadiusM, id .. " sees the post")
    end
    assert.are.equal("THE_BREACH", rs.loreId)
  end)

  it("puts six households between the hall and the fence, twenty people, and asks for four", function()
    local rs = def.rescue
    local ids, people = {}, 0
    local fenceE = def.layout.fenceEN[1][1]
    for i, h in ipairs(rs.households) do
      ids[i] = h.id
      people = people + h.people
      assert.is_true(S.distH(h.doorM, def.clearing.centerM) > def.clearing.penumbraRadiusM, h.id .. " out of the light")
      assert.is_true(h.doorM[1] < fenceE, h.id .. " inside the fence")
    end
    assert.are.same({ "H91", "H92", "H93", "H94", "H95", "H96" }, ids)
    assert.are.equal(20, people)
    assert.are.equal(4, rs.saveAtLeast, "most of the households")
    assert.is_true(rs.saveAtLeast > #rs.households / 2)
  end)

  it("sends three ants through on Easy, five on Medium and seven on Hard and Survival", function()
    local function ids(level)
      local out = {}
      for i, c in ipairs(Rs.creatures(def, level)) do out[i] = c.id end
      return table.concat(out, ",")
    end
    assert.are.equal("A91,A92,A93", ids("easy"))
    assert.are.equal("A91,A92,A93,A94,A95", ids("medium"))
    assert.are.equal("A91,A92,A93,A94,A95,A96,A97", ids("hard"))
    assert.are.equal(ids("hard"), ids("survival"))
    assert.are.equal("mutant-ant", def.rescue.species, "groundbound: they cross the bridge")
    local per = {}
    for _, c in ipairs(def.rescue.creatures) do per[c.houseId] = (per[c.houseId] or 0) + 1 end
    for _, h in ipairs(def.rescue.households) do
      assert.is_true((per[h.id] or 0) <= 2, h.id .. " hunted by at most two")
    end
  end)

  it("falls once R01 to R03 are accepted, keeps them at BREACH and the families at HALF", function()
    local rs = def.rescue
    assert.are.same({ "R01", "R02", "R03" }, rs.afterPointIds)
    local cps = rs.checkpoints
    assert.are.equal(2, #cps)
    assert.are.same({ "BREACH", { "R01", "R02", "R03" } }, { cps[1].id, cps[1].afterPointIds })
    assert.are.same({ "HALF", 3 }, { cps[2].id, cps[2].afterRescued })
  end)

  it("refuses a definition whose gap, bridge, households, creatures or checkpoints do not hold", function()
    local d = breach()
    d.rescue.breachEndsEN[2] = { 140, 16 }
    assert.is_truthy(errorsOf(d):find("rescue.breachEndsEN: its ends are not 10 m apart", 1, true))

    d = breach()
    d.rescue.bridgeM[1] = { 151, 10, 0.5 }
    assert.is_truthy(errorsOf(d):find("rescue.bridgeM: its ends are not 8 m apart", 1, true))

    d = breach()
    d.rescue.households[5].doorM = { 15, 10, 0 }
    assert.is_truthy(errorsOf(d):find("rescue.households[5].doorM: inside the bright ring", 1, true))

    d = breach()
    d.rescue.creatures[2].houseId = "H99"
    assert.is_truthy(errorsOf(d):find("rescue.creatures[2].houseId: unknown household H99", 1, true))

    d = breach()
    d.rescue.saveAtLeast = 7
    assert.is_truthy(errorsOf(d):find("rescue.saveAtLeast", 1, true))

    d = breach()
    d.rescue.afterPointIds = { "R01", "R04" }
    assert.is_truthy(errorsOf(d):find("rescue.afterPointIds: R04 is one of the gap's points", 1, true))

    d = breach()
    d.rescue.checkpoints[2] = { id = "HALF", afterRescued = 3, afterPointIds = { "R01" } }
    assert.is_truthy(errorsOf(d):find("rescue.checkpoints[2]: expected afterPointIds or afterRescued", 1, true))

    d = breach()
    for _, c in ipairs(d.rescue.creatures) do c.minDifficulty = "medium" end
    assert.is_truthy(errorsOf(d):find("rescue.creatures: none on easy", 1, true))
  end)
end)

describe("mission 9 in the campaign (C5.1)", function()
  it("is listed after the old boundary, built, and handed over after it (C5.4b)", function()
    local m = C.MISSIONS[9]
    assert.are.equal("breach-09", m.id)
    assert.are.equal(9, m.number)
    assert.is_nil(m.built)
    assert.are.equal("breach-09", C.next({ missionIndex = 8 }).id, "handed over after the old boundary")
    assert.are.equal("divide-10", C.next({ missionIndex = 9 }).id, "mission 10 after it (C5.9)")
    assert.are.same({ "THE_BREACH" }, C.LORE["breach-09"])
    assert.are.equal("report.breach.rage", m.texts.storyKey)
  end)

  it("names B91 and R01 to R03 in its briefing, and how tired the Surveyor is, in both languages", function()
    local tired = { en = "tired", pt_BR = "cansad" }
    for _, lang in ipairs({ "en", "pt_BR" }) do
      local body = strings(lang)["story.breach.briefing.body"]
      for _, id in ipairs({ "B91", "R01", "R03" }) do
        assert.is_truthy(body:find(id, 1, true), lang .. " " .. id)
      end
      assert.is_falsy(body:find("R04", 1, true), lang .. ": the gap is not yet there")
      assert.is_truthy(body:find(tired[lang], 1, true), lang .. " tired")
    end
  end)
end)

describe("mission 9's texts", function()
  local function missionText(key)
    return key:match("%.breach%.") or key:match("^lore%.THE_BREACH%.")
  end
  local NAMES_KAUE = { ["story.breach.hud.sighted"] = true, ["report.breach.rage"] = true,
                       ["lore.THE_BREACH.text"] = true }

  local function hasWord(text, word)
    return text:find("%f[%w]" .. word, 1) ~= nil
  end

  it("has every text in both languages, without the Surveyor's name, the father or the raid", function()
    local banned = { "Luan", "genocid", "soldier", "soldado", "incurs", "morning", "manhã", "amanhecer", "dawn",
                     "madrugada", "why sunlight", "por que o sol", "pollut", "polui" }
    local bannedWords = { en = { "father", "raid", "dad" }, pt_BR = { "pai", "papai" } }
    for _, lang in ipairs({ "en", "pt_BR" }) do
      local t, seen = strings(lang), 0
      for key, value in pairs(t) do
        if missionText(key) then
          seen = seen + 1
          local low = value:lower()
          for _, word in ipairs(banned) do
            assert.is_falsy(low:find(word:lower(), 1, true), lang .. " " .. key .. " mentions " .. word)
          end
          for _, word in ipairs(bannedWords[lang]) do
            assert.is_false(hasWord(low, word), lang .. " " .. key .. " mentions " .. word)
          end
          local kaue = value:find("Kauê", 1, true) ~= nil
          assert.are.equal(NAMES_KAUE[key] == true, kaue, lang .. " " .. key .. " and Kauê")
        end
      end
      -- name, briefing, seven HUD lines, unfinished, report title,
      -- households and the Surveyor's line, closing, lore title and text,
      -- four checkpoint labels, 2 report lines on the drive
      assert.are.equal(22, seen, lang .. " mission 9 keys")
      for _, id in ipairs({ "BREACH", "HALF" }) do
        assert.is_truthy(t["hud.message.checkpointRestored." .. id], lang .. " restore " .. id)
      end
      -- The fallen post carries the drive's inscription, in the lore.
      local dovers = lang == "en" and "Death to the White Dovers" or "Morte às Pombas Brancas"
      assert.is_truthy(t["lore.THE_BREACH.text"]:find(dovers, 1, true), lang .. " inscription")
      -- The debrief counts the households saved.
      local households = t["report.breach.households"]
      assert.is_truthy(households:find("{saved}", 1, true) and households:find("{total}", 1, true), lang)
    end
  end)
end)

describe("mission 9's rescue (C5.2, domain/rescue.lua)", function()
  local HUD = require("domain.hud")
  local def
  before_each(function() def = breach() end)

  local function door(id)
    for _, h in ipairs(def.rescue.households) do if h.id == id then return h.doorM end end
  end
  local function at(p, dx) return { p[1] + (dx or 0), p[2], p[3] } end
  -- A mission set up at B91 on a level, with R01 to R03 accepted: the fence down.
  local function fallen(level)
    local state = M.new(def, { difficulty = level or "medium" })
    local B = def.base.markM
    assert(M.command(state, def, H.cmd(state, "INSTALL"), { X = B }).ok)
    H.run(state, def, def.base.setupSeconds, 30, { X = B })
    for _, id in ipairs({ "R01", "R02", "R03" }) do assert(H.observe(state, def, id).ok, id) end
    return state
  end
  local function save(state, id, breachAt, X)
    return M.command(state, def, H.cmd(state, "SAVE_HOUSEHOLD", id), { X = X or door(id), breach = breachAt or {} })
  end
  local function down(state, id)
    return M.command(state, def, H.cmd(state, "BREACH_DOWN", id), { X = def.base.markM })
  end
  local function step(state, seconds, breachAt, X)
    return H.run(state, def, seconds, 10, { X = X or def.base.markM, breach = breachAt or {} })
  end
  local function messages(events)
    local out = {}
    for _, e in ipairs(events) do
      local key = HUD.eventMessage(e)
      if key then out[#out + 1] = key end
    end
    return out
  end

  it("is there only in a mission with a rescue", function()
    assert.is_nil(M.new(require("domain.fixtures.watchpost_05")).rescue)
    assert.are.same({ started = false, ended = false, clock = 0, households = {}, saved = 0, lost = 0, people = 0,
                      released = {}, defeated = {}, sighted = false, checkpoints = {} }, M.new(def).rescue)
  end)

  it("brings the fence down the moment R03 is accepted, with the BREACH checkpoint (BR03)", function()
    local state = M.new(def)
    local B = def.base.markM
    assert(M.command(state, def, H.cmd(state, "INSTALL"), { X = B }).ok)
    H.run(state, def, def.base.setupSeconds, 30, { X = B })
    assert(H.observe(state, def, "R01").ok)
    assert(H.observe(state, def, "R02").ok)
    assert.is_false(state.rescue.started)
    local X = H.point(def, "R03").markM
    assert(M.command(state, def, H.cmd(state, "OBSERVE"), { X = X }).ok)
    local events = H.run(state, def, def.rover.dwellSeconds, 30, { X = X })
    assert.is_true(state.rescue.started)
    assert.is_truthy(H.hasEvent(events, "BREACH_STARTED"))
    assert.is_truthy(H.hasEvent(events, "CHECKPOINT_CREATED", "checkpoint", "BREACH"))
    assert.are.equal("BREACH", state.checkpointName)
    assert.are.same({ "hud.state.ACCEPTED", "story.breach.hud.started" }, messages(events))
  end)

  it("keeps the gap's marks and the report waiting for the rescue's end", function()
    local state = fallen()
    local r = H.observe(state, def, "R04")
    assert.are.same({ false, "RESCUE_UNFINISHED" }, { r.ok, r.reason })
    assert.are.equal("story.breach.unfinished", (HUD.commandMessage(def, r)))
    -- Before the fall too: the gap is not there yet.
    local early = M.new(def)
    early.base.state, early.phase = "ACTIVE", "SURVEY"
    assert.are.equal("RESCUE_UNFINISHED", (M.observeReason(early, def, { X = H.point(def, "R05").markM })))
  end)

  it("releases each level's creatures on their times, from the bridge, each for its household", function()
    local state = fallen("medium")
    local events = step(state, 10.05)
    local released = {}
    for _, e in ipairs(events) do
      if e.type == "CREATURE_RELEASED" then released[#released + 1] = e end
    end
    assert.are.equal(1, #released)
    assert.are.same({ "A91", "H91", def.rescue.bridgeM[1], "mutant-ant" },
                    { released[1].creatureId, released[1].householdId, released[1].fromM, released[1].species })
    step(state, 50)
    local ids = {}
    for id in pairs(state.rescue.released) do ids[#ids + 1] = id end
    table.sort(ids)
    assert.are.same({ "A91", "A92", "A93", "A94", "A95" }, ids)
    local easy = fallen("easy")
    step(easy, 61)
    assert.is_nil(easy.rescue.released.A94, "not on Easy")
    assert.is_true(easy.rescue.released.A93)
  end)

  it("saves a household from its door, unless a creature of the breach is within 8 m of it (BR05)", function()
    local state = fallen()
    step(state, 11)
    local H91 = door("H91")
    local r = save(state, "H91", { A91 = at(H91, 7.9) }, at(H91, 20))
    assert.are.equal("NO_TARGET", r.reason, "too far from the door")
    r = save(state, "H91", { A91 = at(H91, 7.9) })
    assert.are.same({ false, "CREATURE_AT_DOOR" }, { r.ok, r.reason })
    assert.are.equal("story.breach.hud.door", (HUD.commandMessage(def, r)))
    -- A creature not yet released, or defeated, is not at the door.
    assert.is_true(save(state, "H95", { A93 = at(door("H95"), 1) }).ok)
    assert(down(state, "A91").ok)
    r = save(state, "H91", { A91 = at(H91, 7.9) })
    assert.is_true(r.ok)
    assert.are.same({ "story.breach.hud.rescued" }, messages(r.events))
    assert.are.equal("ALREADY_RECORDED", save(state, "H91").reason)
    assert.are.same({ 2, 7 }, { state.rescue.saved, state.rescue.people })
    assert.is_true(down(state, "A91").ignored, "defeated once")
    assert.is_true(down(state, "A97").ignored, "never released")
  end)

  it("loses a household when a live creature reaches its door, once", function()
    local state = fallen()
    step(state, 11)
    local events = step(state, 1, { A91 = at(door("H91"), 2.4) })
    local lost = 0
    for _, e in ipairs(events) do if e.type == "HOUSEHOLD_LOST" then lost = lost + 1 end end
    assert.are.equal(1, lost)
    assert.are.equal("LOST", state.rescue.households.H91)
    assert.are.same({ "story.breach.hud.lost" }, messages(events))
    assert.are.equal("NO_TARGET", save(state, "H95", {}, at(door("H95"), 10)).reason)
    assert.are.equal("ALREADY_RECORDED", save(state, "H91").reason)
  end)

  it("sends a creature to its own household, then the nearest still inside, then at the Surveyor", function()
    local state = fallen()
    step(state, 11)
    local rs = state.rescue
    assert.are.same(door("H91"), Rs.target(def, rs, "A91", door("H91")))
    assert(save(state, "H91").ok)
    assert.are.same(door("H93"), Rs.target(def, rs, "A91", door("H91")), "H93 is the nearest door left")
    for _, id in ipairs({ "H92", "H93", "H94", "H95", "H96" }) do assert(save(state, id).ok, id) end
    assert.is_nil(Rs.target(def, rs, "A91", door("H91")))
  end)

  it("checkpoints the families at HALF, three households saved, and restores what it kept (BR07)", function()
    local state = fallen()
    step(state, 11)
    assert(down(state, "A91").ok)
    assert(save(state, "H96").ok)
    assert(save(state, "H95").ok)
    local r = save(state, "H93")
    assert.is_truthy(H.hasEvent(r.events, "CHECKPOINT_CREATED", "checkpoint", "HALF"))
    assert(save(state, "H92").ok)
    step(state, 30)
    local events = M.update(state, def, { dt = 0.1, X = def.base.markM, incapacitated = true })
    assert.is_truthy(H.hasEvent(events, "CHECKPOINT_RESTORED", "checkpoint", "HALF"))
    local rs = state.rescue
    assert.are.same({ H96 = "SAVED", H95 = "SAVED", H93 = "SAVED" }, rs.households, "H92 saved after HALF is inside again")
    assert.are.same({ 3, 8 }, { rs.saved, rs.people })
    assert.is_true(rs.defeated.A91, "defeated before HALF")
    assert.are.same({}, rs.released, "the rest go back over the bridge")
    assert.are.equal(0, rs.clock)
    assert.is_truthy(H.hasEvent(events, "CREATURES_WITHDRAWN"))
    -- They come again on their times, counted from the restore; A91 does not.
    step(state, 25)
    assert.is_nil(rs.released.A91)
    assert.is_true(rs.released.A94)
    assert.is_truthy(state.observations.R03, "the corners kept")
    assert.are.equal("hud.message.checkpointRestored.HALF", (HUD.eventMessage({ type = "CHECKPOINT_RESTORED", checkpoint = "HALF" })))
  end)

  it("fails when a third household is lost, and starts again from the latest checkpoint (BR06)", function()
    local state = fallen()
    step(state, 61)
    local events = step(state, 0.1, { A91 = door("H91"), A92 = door("H94"), A93 = door("H95") })
    assert.is_truthy(H.hasEvent(events, "RESCUE_FAILED"))
    assert.is_truthy(H.hasEvent(events, "CHECKPOINT_RESTORED", "checkpoint", "BREACH"))
    local keys = messages(events)
    assert.is_truthy(table.concat(keys, " "):find("story.breach.hud.failed", 1, true))
    assert.are.same({ {}, 0, 0 }, { state.rescue.households, state.rescue.lost, state.rescue.saved })
    assert.is_true(state.rescue.started, "the fence is still down")
    assert.are.equal(1, state.retries)
  end)

  it("ends when every household is saved or lost, withdraws the rest, and lets the gap be marked (BR08, BR09)", function()
    local state = fallen()
    step(state, 61)
    step(state, 0.1, { A91 = door("H91"), A92 = door("H94") })
    assert.are.equal(2, state.rescue.lost)
    assert(down(state, "A93").ok)
    for _, id in ipairs({ "H92", "H93", "H95" }) do assert(save(state, id).ok, id) end
    local r = save(state, "H96")
    assert.is_true(r.ok)
    local ended
    for _, e in ipairs(r.events) do if e.type == "RESCUE_ENDED" then ended = e end end
    assert.are.same({ 4, 2, 11, 6, { "A91", "A92", "A94", "A95" } },
                    { ended.saved, ended.lost, ended.people, ended.total, ended.creatureIds })
    assert.is_truthy(table.concat(messages(r.events), " "):find("story.breach.hud.guards", 1, true))
    -- A creature at a door after the end loses nothing.
    step(state, 1, { A94 = door("H92") })
    assert.are.equal("SAVED", state.rescue.households.H92)
    -- A knockout now keeps the rescue's end.
    M.update(state, def, { dt = 0.1, X = def.base.markM, incapacitated = true })
    assert.is_true(state.rescue.ended)
    assert(H.observe(state, def, "R04").ok)
    assert(H.observe(state, def, "R05").ok)
    local s = M.command(state, def, H.cmd(state, "SUBMIT"), { X = def.base.markM })
    assert.is_true(s.ok, s.reason)
    assert.are.same({ saved = 4, lost = 2, total = 6, people = 11, totalPeople = 20, ended = true, loreId = "THE_BREACH" },
                    state.report.rescue)
    local v = D.view(state.report, def, "fem", entry().texts)
    local households, rage
    for _, l in ipairs(v.left) do if l.key == "report.breach.households" then households = l end end
    for _, l in ipairs(v.right) do if l.key == "report.breach.rage" then rage = l end end
    assert.are.same({ saved = 4, total = 6 }, households.args)
    assert.is_table(rage, "the Surveyor's own last line")
  end)

  it("reads the fallen post once, only after the fall, from either of the gap's marks (BR04)", function()
    local post = def.rescue.fallenPostM
    local before = M.new(def)
    assert.is_falsy(H.hasEvent(M.update(before, def, { dt = 0.1, X = post }), "BREACH_SIGHTED"))
    local state = fallen()
    local events = step(state, 0.1, {}, H.point(def, "R04").markM)
    assert.is_truthy(H.hasEvent(events, "BREACH_SIGHTED"))
    assert.are.same({ "story.breach.hud.sighted" }, messages(events))
    assert.is_falsy(H.hasEvent(step(state, 0.1, {}, post), "BREACH_SIGHTED"))
    -- Indoors nothing is sighted (C4.7b).
    local inside = fallen()
    assert.is_falsy(H.hasEvent(M.update(inside, def, { dt = 0.1, X = post, indoors = true }), "BREACH_SIGHTED"))
  end)

  it("keeps the rescue across a save and a load", function()
    local state = fallen()
    step(state, 11)
    assert(save(state, "H96").ok)
    local loaded = assert(M.load(def, json.decode(json.encode(M.save(state)))))
    assert.are.same(state.rescue.households, loaded.rescue.households)
    assert.is_true(loaded.rescue.released.A91)
    assert.are.equal("BREACH", loaded.checkpointName)
  end)
end)

describe("mission 9's creatures and doors (C5.4a)", function()
  local Cr = require("domain.creature")
  local def
  before_each(function() def = breach() end)

  local function fallen()
    local state = M.new(def, { difficulty = "medium" })
    local B = def.base.markM
    assert(M.command(state, def, H.cmd(state, "INSTALL"), { X = B }).ok)
    H.run(state, def, def.base.setupSeconds, 30, { X = B })
    for _, id in ipairs({ "R01", "R02", "R03" }) do assert(H.observe(state, def, id).ok, id) end
    return state
  end
  local function door(id)
    for _, h in ipairs(def.rescue.households) do if h.id == id then return h.doorM end end
  end

  -- A creature walking straight at 0.5 m a step to each goal C.breachWay
  -- gives: its path, until it is within 1 m of goal (or 2000 steps).
  local function walk(from, goal)
    local X, path = { from[1], from[2], from[3] or 0 }, {}
    for _ = 1, 2000 do
      path[#path + 1] = X
      if S.distH(X, goal) <= 1.0 then return path, true end
      local g = Cr.breachWay(def, X, goal)
      local dx, dy = g[1] - X[1], g[2] - X[2]
      local d = math.sqrt(dx * dx + dy * dy)
      local k = math.min(0.5, d) / math.max(d, 1e-9)
      X = { X[1] + dx * k, X[2] + dy * k, X[3] }
    end
    return path, false
  end
  -- Whether a walk crosses the fence outside the gap or the ravine off the bridge.
  local function crossings(path)
    local fenceE = def.layout.fenceEN[1][1]
    local a, b = def.rescue.breachEndsEN[1][2], def.rescue.breachEndsEN[2][2]
    local bad = {}
    for i = 2, #path do
      local p, q = path[i - 1], path[i]
      if (p[1] - fenceE) * (q[1] - fenceE) < 0 then
        local n = p[2] + (q[2] - p[2]) * (fenceE - p[1]) / (q[1] - p[1])
        if n < a or n > b then bad[#bad + 1] = ("fence at n=%.1f"):format(n) end
      end
      if q[1] > 143.5 and q[1] < 148.5 and math.abs(q[2] - def.rescue.bridgeM[1][2]) > 1.5 then
        bad[#bad + 1] = ("ravine at %.1f,%.1f"):format(q[1], q[2])
      end
    end
    return bad
  end

  it("lines a creature up with the bridge before it crosses, from wherever in the gap it starts", function()
    -- Knocked off the bridge's line by the post in the gap, one walked off the
    -- deck's edge into the ravine (C6.1): the deck is 2.2 m wide.
    local out = def.layout.retreatNodesM[1]
    for n = 6, 14, 0.4 do
      for _, e in ipairs({ 139, 141.2, 141.9 }) do
        local path, arrived = walk({ e, n, 1 }, out)
        assert.is_true(arrived, ("from %.1f,%.1f"):format(e, n))
        for _, q in ipairs(path) do
          if q[1] > 143.5 and q[1] < 148.5 then
            assert.is_true(math.abs(q[2] - def.rescue.bridgeM[1][2]) <= 0.9, ("%.1f,%.1f from %.1f,%.1f"):format(q[1], q[2], e, n))
          end
        end
      end
    end
  end)

  it("offers E at a household's door during the rescue, and only then", function()
    local before = M.new(def, { difficulty = "medium" })
    assert.are_not.equal("SAVE_HOUSEHOLD", (M.surveyAction(before, def, door("H91"))))
    local state = fallen()
    assert.are.same({ "SAVE_HOUSEHOLD", "H91" }, { M.surveyAction(state, def, door("H91")) })
    assert.are_not.equal("SAVE_HOUSEHOLD", (M.surveyAction(state, def, { 0, 30, 0 })))
    local action, id = M.surveyAction(state, def, door("H91"))
    assert(M.command(state, def, H.cmd(state, action, id), { X = door("H91"), breach = {} }).ok)
    assert.are_not.equal("SAVE_HOUSEHOLD", (M.surveyAction(state, def, door("H91"))))
  end)

  it("brings a creature over the bridge and through the gap to every door, never over the ravine or the fence", function()
    for _, h in ipairs(def.rescue.households) do
      local path, arrived = walk(def.rescue.bridgeM[1], h.doorM)
      assert.is_true(arrived, h.id)
      assert.are.same({}, crossings(path), h.id)
    end
    -- From a spawn node past the ravine too.
    local path, arrived = walk(def.layout.spawnNodesM[2], door("H94"))
    assert.is_true(arrived)
    assert.are.same({}, crossings(path))
  end)

  it("takes a leaving creature back the same way, to the spawn and retreat nodes past the ravine", function()
    for _, node in ipairs({ def.layout.spawnNodesM[1], def.layout.spawnNodesM[2], def.layout.spawnNodesM[3],
                            def.layout.retreatNodesM[1], def.layout.retreatNodesM[2] }) do
      for _, h in ipairs(def.rescue.households) do
        local path, arrived = walk(h.doorM, node)
        assert.is_true(arrived, h.id)
        assert.are.same({}, crossings(path), h.id)
      end
    end
  end)

  it("raids its door, fights a Surveyor it sees, then raids again; a mission without a rescue walks straight", function()
    local st = Cr.newRaider(def, "A91")
    assert.are.equal("raid", st.mode)
    local far = { 20, -60, 0 }
    local cmd = Cr.step(def, "medium", st, { X = def.rescue.bridgeM[1], heading = 270, player = far, clear = false,
      target = door("H91") }, 0.1)
    assert.are.same(def.rescue.bridgeM[2], cmd.goal, "first along the bridge")
    assert.are.equal(def.encounter.creatureCommon.patrolMps, cmd.speed)
    -- Inside the quarter, a Surveyor in sight is chased.
    local X = { 120, 20, 1 }
    cmd = Cr.step(def, "medium", st, { X = X, heading = 0, player = { 120, 30, 1 }, clear = true,
      target = door("H91") }, 0.1)
    assert.is_true(cmd.sighted)
    assert.are.equal("pursue", st.mode)
    -- Out of sight: it runs on, searches, then raids again.
    for _ = 1, 400 do
      Cr.step(def, "medium", st, { X = { 120, 30, 1 }, heading = 180, player = far, clear = false,
        target = door("H91") }, 0.1)
    end
    assert.are.equal("raid", st.mode)
    -- No door left: it heads for the Surveyor.
    cmd = Cr.step(def, "medium", st, { X = X, heading = 180, player = far, clear = false }, 0.1)
    assert.are.same(far, { cmd.goal[1], cmd.goal[2], cmd.goal[3] })
    -- Without a rescue the way is the goal.
    local relay = require("domain.fixtures.relay_01")
    assert.are.same({ 500, 0, 0 }, Cr.breachWay(relay, { -500, 0, 0 }, { 500, 0, 0 }))
  end)
end)
