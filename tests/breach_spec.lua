-- Mission 9, the breach (C5.1, specs/breach.md): its definition, its
-- rescue's data, its place in the campaign and its texts.
local json = require("dkjson")
local V = require("domain.validate")
local S = require("domain.survey")
local M = require("domain.mission")
local P = require("domain.perils")
local BC = require("domain.basechoice")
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

-- Play a definition through to its filed report: base, every point, submit.
local function complete(def)
  local state = M.new(def)
  local B = def.base.markM
  assert(M.command(state, def, H.cmd(state, "INSTALL"), { X = B }).ok)
  H.run(state, def, def.base.setupSeconds, 30, { X = B })
  for _, p in ipairs(def.points) do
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
    local want = { R01 = { "GOOD", 13.9 }, R02 = { "GOOD", 20.4 }, R03 = { "USABLE", 31.7 },
                   R04 = { "GOOD", 18.3 }, R05 = { "GOOD", 18.4 } }
    local base = { id = def.base.id, markM = def.base.markM, rangeM = def.base.rangeM, active = true }
    for _, p in ipairs(def.points) do
      local cover = S.coverAt(def, p.markM, p.id)
      assert.are.equal(p.id == "R03" and 1 or 0, cover, p.id .. " cover")
      local r = S.grade({ base }, p.markM, cover, def.quality)
      assert.are.equal(want[p.id][1], r.status, p.id)
      H.near(r.H, want[p.id][2], 0.05, p.id .. " H")
    end
  end)

  it("completes with the gap R04-R05 at 10.00 m, its worst H 18.4 mm", function()
    local state = complete(def)
    assert.are.equal("REPORT", state.phase)
    local fence = state.report.fenceLine
    H.near(fence.lengthM, def.boundaryLine.expectedLengthM, H.M_TOL, "gap length")
    H.near(fence.lengthM, def.rescue.breachWidthM, H.M_TOL, "the gap is the breach")
    H.near(fence.worstHMm, 18.39, 0.05, "gap worst H")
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
      for i, c in ipairs(V.breachCreatures(def, level)) do out[i] = c.id end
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
  it("is listed after the old boundary, not yet built, so the basement hands nothing over after it", function()
    local m = C.MISSIONS[9]
    assert.are.equal("breach-09", m.id)
    assert.are.equal(9, m.number)
    assert.is_false(m.built)
    assert.is_nil(C.next({ missionIndex = 8 }), "not handed over until it is built")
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
      -- four checkpoint labels
      assert.are.equal(20, seen, lang .. " mission 9 keys")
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
