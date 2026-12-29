-- Mission 10, the divide (C5.5, specs/divide.md): its definition, its
-- duel's data, its place in the campaign and its texts.
local json = require("dkjson")
local V = require("domain.validate")
local S = require("domain.survey")
local M = require("domain.mission")
local P = require("domain.perils")
local BC = require("domain.basechoice")
local C = require("domain.campaign")
local U = require("domain.util")
local L = dofile("tools/check_l10n.lua")
local H = require("tests.helpers")

local function divide() return U.deepcopy(require("domain.fixtures.divide_10")) end

local function strings(lang)
  local f = assert(io.open("content/l10n/DS/" .. lang .. ".yaml", "rb"))
  local entries = L.parse(f:read("*a"), lang)
  f:close()
  return entries
end

local function entry()
  for _, m in ipairs(C.MISSIONS) do if m.id == "divide-10" then return m end end
end

local function errorsOf(def)
  local ok, errs = V.validate(def)
  assert.is_false(ok)
  return table.concat(errs, "\n")
end

describe("mission 10 definition", function()
  local def
  before_each(function() def = divide() end)

  it("generated Lua table equals the JSON source exactly", function()
    local f = assert(io.open("specs/fixtures/divide-10.json", "rb"))
    local decoded = json.decode(f:read("*a"))
    f:close()
    local ok, why = H.deepEqual(decoded, require("domain.fixtures.divide_10"))
    assert.is_true(ok, why)
  end)

  it("passes content validation", function()
    local ok, errs = V.validate(def)
    assert.is_true(ok, errs and table.concat(errs, "\n"))
  end)

  it("offers one base mark, B101 by the crest's pillar, in the morning sun", function()
    assert.is_nil(def.baseCandidates)
    assert.is_false(BC.offersChoice(def))
    assert.are.equal("B101", def.base.id)
    assert.is_true(M.isProtected(def, def.base.markM))
    assert.are.equal("6", def.defaultSunLevel, "a morning on open grass")
    assert.is_nil(def.story)
    assert.is_nil(def.attack)
  end)

  it("grades its golden cases from B101 and reduces D01 from the register", function()
    for i, c in ipairs(def.goldenCases) do
      local base = { id = def.base.id, markM = def.base.markM, rangeM = def.base.rangeM, active = c.active }
      local r = S.grade({ base }, c.offsetM, c.coverClass, def.quality)
      assert.are.equal(c.expected, r.status, c.label or ("goldenCases[" .. i .. "]"))
    end
    for _, c in ipairs(def.reductionCases) do
      local g = S.reduce(c.markM, c.registeredM, def.base.markM, c.antennaHeightM)
      for k = 1, 3 do H.near(g[k], c.expectedGroundM[k], H.M_TOL, c.label) end
    end
    assert.are.same({ 10045, 3130, 236 }, def.reductionCases[1].expectedGroundM)
  end)

  it("grades D03 in the thorn scrub USABLE and the other marks GOOD, as the spec's table says", function()
    local want = { D01 = { "GOOD", 0.552 }, D02 = { "GOOD", 0.688 }, D03 = { "USABLE", 1.164 } }
    local base = { id = def.base.id, markM = def.base.markM, rangeM = def.base.rangeM, active = true }
    for _, p in ipairs(def.points) do
      local cover = S.coverAt(def, p.markM, p.id)
      assert.are.equal(p.id == "D03" and 1 or 0, cover, p.id .. " cover")
      local r = S.grade({ base }, p.markM, cover, def.quality)
      assert.are.equal(want[p.id][1], r.status, p.id)
      H.near(r.H, want[p.id][2], 0.002, p.id .. " H")
    end
    H.near(S.distH(def.points[2].markM, def.points[3].markM), def.boundaryLine.expectedLengthM, 0.001, "the crest's line")
  end)

  it("fields no patrols and no snares on any level, and six rounds", function()
    for _, level in ipairs(P.LEVELS) do
      assert.are.same({}, P.population(def, level), level)
      assert.are.equal(0, def.encounter.difficulties[level].traps, level .. " snares")
    end
    assert.are.equal(6, def.encounter.pistol.rounds)
    assert.are.equal(0, #def.clues)
  end)
end)

describe("mission 10's duel", function()
  local def, du
  before_each(function() def = divide() du = def.duel end)

  it("brings Kauê after D01 and D02, from beyond his voice's reach", function()
    assert.are.equal("divide", du.kind)
    assert.are.same({ "D01", "D02" }, du.afterPointIds)
    assert.is_nil(du.jamRadiusM, "retired: the jam covers the crest (C5.10)")
    assert.is_true(S.distH(du.entryM, def.base.markM) > du.speakRadiusM)
    assert.is_nil(du.approachM, "retired: he comes from near the Surveyor (C5.12)")
    assert.are.equal(30, du.comesAtM)
    -- D03, the crest's other corner, is left after he comes.
    local after = {}
    for _, id in ipairs(du.afterPointIds) do after[id] = true end
    assert.is_nil(after.D03)
  end)

  it("spoofs, then jams, as the spec gives it on every level (Q31's defaults)", function()
    assert.are.same({ 1.0, 35, 4, 2 }, { du.spoof.driftMps, du.spoof.maxOffsetM, du.spoof.hintSeconds, du.spoof.stillSeconds })
    -- Towards the valley: the way he comes from, east of the crest.
    local b = math.rad(du.spoof.bearingDeg)
    local towards = { du.entryM[1] - def.base.markM[1], du.entryM[2] - def.base.markM[2] }
    assert.is_true(math.sin(b) * towards[1] + math.cos(b) * towards[2] > 0)
    assert.are.same({ 2.5, 1.0 }, { du.filter.sweepSeconds, du.filter.retrySeconds })
    assert.are.same({ 0.20, 0.14, 0.10, 0.08 }, { du.filter.band.easy, du.filter.band.medium, du.filter.band.hard, du.filter.band.survival })
    assert.are.same({ 3, 2 }, { du.jam.lessonSeconds, du.revealSeconds })
    -- Only the JAMMING panel: SPOOFING was taught at the watchpost.
    assert.are.same({ { id = "JAMMING", trigger = "KAUE_JAMMED" } }, def.teaching.panels)
  end)

  it("holds off out of his shield's reach and speaks from further", function()
    assert.is_true(du.holdM > du.bashReachM)
    assert.is_true(du.speakRadiusM > du.holdM)
    assert.are.same({ "wait", "look", "help" }, du.lineIds)
  end)

  it("hardens with the level, and no blow brings the Surveyor down alone", function()
    local prev
    for _, level in ipairs(P.LEVELS) do
      local lv = du.levels[level]
      assert.is_true(lv.bashDamage < def.encounter.player.health, level)
      assert.is_true(lv.chargeDamage < def.encounter.player.health, level)
      assert.is_true(lv.chargeDamage > lv.bashDamage, level)
      if prev then
        assert.is_true(lv.shieldStrikes >= prev.shieldStrikes, level .. " shield")
        assert.is_true(lv.health >= prev.health, level .. " health")
        assert.is_true(lv.bashDamage >= prev.bashDamage, level .. " bash")
        assert.is_true(lv.chargeDamage >= prev.chargeDamage, level .. " charge")
        assert.is_true(lv.windupSeconds <= prev.windupSeconds, level .. " windup")
      end
      prev = lv
    end
    assert.are.same({ 6, 50 }, { du.levels.easy.shieldStrikes, du.levels.easy.health })
    assert.are.same({ 8, 75 }, { du.levels.medium.shieldStrikes, du.levels.medium.health })
  end)

  it("makes KAUE at his coming and SHIELD at its break", function()
    assert.are.same({ "KAUE", "SHIELD" }, { du.checkpoints[1].id, du.checkpoints[2].id })
    assert.are.same(du.afterPointIds, du.checkpoints[1].afterPointIds)
    assert.is_true(du.checkpoints[2].afterShield)
  end)

  it("refuses a broken duel", function()
    local d = divide(); d.duel.kind = "fight"
    assert.is_truthy(errorsOf(d):find("duel.kind: unknown duel fight", 1, true))
    d = divide(); d.attack = require("domain.fixtures.breach_09").attack
    assert.is_truthy(errorsOf(d):find("one of story, attack or duel", 1, true))
    d = divide(); d.duel.afterPointIds = { "D09" }
    assert.is_truthy(errorsOf(d):find("duel.afterPointIds[1]: unknown point D09", 1, true))
    d = divide(); d.duel.entryM = { 10, 0, 0 }
    assert.is_truthy(errorsOf(d):find("duel.entryM: within duel.speakRadiusM", 1, true))
    d = divide(); d.duel.spoof = nil
    assert.is_truthy(errorsOf(d):find("duel.spoof: required", 1, true))
    d = divide(); d.duel.spoof.bearingDeg = 360
    assert.is_truthy(errorsOf(d):find("duel.spoof.bearingDeg", 1, true))
    d = divide(); d.duel.filter.truePeak = 0.05
    assert.is_truthy(errorsOf(d):find("duel.filter.band.easy: the band runs off the sweep", 1, true))
    d = divide(); d.duel.filter.band.hard = nil
    assert.is_truthy(errorsOf(d):find("duel.filter.band.hard", 1, true))
    d = divide(); d.duel.jam.lessonSeconds = 0
    assert.is_truthy(errorsOf(d):find("duel.jam.lessonSeconds", 1, true))
    d = divide(); d.duel.revealSeconds = nil
    assert.is_truthy(errorsOf(d):find("duel.revealSeconds", 1, true))
    d = divide(); d.duel.closeUpSeconds = 0
    assert.is_truthy(errorsOf(d):find("duel.closeUpSeconds", 1, true))
    d = divide(); d.duel.comesAtM = 15
    assert.is_truthy(errorsOf(d):find("duel.comesAtM: must exceed duel.speakRadiusM", 1, true))
    d = divide(); d.duel.holdM = 2
    assert.is_truthy(errorsOf(d):find("duel.holdM: must exceed duel.bashReachM", 1, true))
    d = divide(); d.duel.speakRadiusM = 5
    assert.is_truthy(errorsOf(d):find("duel.speakRadiusM: must exceed duel.holdM", 1, true))
    d = divide(); d.duel.lineIds = { "wait", "wait" }
    assert.is_truthy(errorsOf(d):find("duel.lineIds[2]", 1, true))
    d = divide(); d.duel.levels.hard = nil
    assert.is_truthy(errorsOf(d):find("duel.levels.hard: required", 1, true))
    d = divide(); d.duel.levels.easy.shieldStrikes = 1.5
    assert.is_truthy(errorsOf(d):find("duel.levels.easy.shieldStrikes", 1, true))
    d = divide(); d.duel.levels.survival.bashDamage = 100
    assert.is_truthy(errorsOf(d):find("duel.levels.survival.bashDamage: one bash", 1, true))
    d = divide(); d.duel.levels.survival.chargeDamage = 100
    assert.is_truthy(errorsOf(d):find("duel.levels.survival.chargeDamage: one charge", 1, true))
    d = divide(); d.duel.charge = nil
    assert.is_truthy(errorsOf(d):find("duel.charge: required", 1, true))
    d = divide(); d.duel.charge.minM = 7
    assert.is_truthy(errorsOf(d):find("duel.charge.minM: duel.holdM must lie", 1, true))
    d = divide(); d.duel.charge.mps = 5
    assert.is_truthy(errorsOf(d):find("duel.charge.mps: must exceed", 1, true))
    d = divide(); d.duel.charge.hitM = 2.6
    assert.is_truthy(errorsOf(d):find("duel.charge.hitM: a dodge", 1, true))
    d = divide(); d.duel.burst.seconds = 0
    assert.is_truthy(errorsOf(d):find("duel.burst.seconds", 1, true))
    d = divide(); d.duel.pleaIds = { "wait" }
    assert.is_truthy(errorsOf(d):find("duel.pleaIds[1]", 1, true))
    d = divide(); d.duel.accountPages = 0
    assert.is_truthy(errorsOf(d):find("duel.accountPages", 1, true))
    d = divide(); d.duel.checkpoints[2].afterPointIds = { "D01" }
    assert.is_truthy(errorsOf(d):find("duel.checkpoints[2]: expected afterPointIds or afterShield", 1, true))
    d = divide(); d.duel.checkpoints[1].id = "ENTRY"
    assert.is_truthy(errorsOf(d):find("duel.checkpoints[1].id", 1, true))
    d = divide()
    d.layout.patrols = { { id = "P1", minDifficulty = "hard", nodesM = { { 120, 60, 0 }, { 140, 60, 0 } } } }
    d.encounter.difficulties.hard.creatures = 1
    d.encounter.difficulties.survival.creatures = 1
    assert.is_truthy(errorsOf(d):find("duel.levels.hard: the divide has no patrols", 1, true))
  end)
end)

describe("mission 10 in the campaign (C5.5)", function()
  it("is listed last, built, handed over after the breach, with no basement after it (C5.9)", function()
    local m = C.MISSIONS[10]
    assert.are.equal("divide-10", m.id)
    assert.are.equal(10, m.number)
    assert.are.equal(C.TOTAL_MISSIONS, #C.MISSIONS, "the campaign is all listed")
    assert.is_nil(m.built)
    assert.are.equal("divide-10", C.next({ missionIndex = 9 }).id, "handed over after the breach")
    assert.is_nil(C.next({ missionIndex = 10 }), "nothing after it")
    assert.are.equal("save.checkpoint.divide.ENDED", m.texts.checkpointKeys.ENDED)
    assert.are.same({}, C.LORE["divide-10"])
    assert.are.equal("story.divide.end", m.texts.endKey)
    assert.is_nil(m.texts.reportTitleKey, "it files no report")
  end)

  it("names B101 and D01 to D03 in its briefing, in both languages, and not Kauê", function()
    for _, lang in ipairs({ "en", "pt_BR" }) do
      local body = strings(lang)["story.divide.briefing.body"]
      for _, id in ipairs({ "B101", "D01", "D03" }) do
        assert.is_truthy(body:find(id, 1, true), lang .. " " .. id)
      end
      assert.is_falsy(body:find("Kauê", 1, true), lang .. ": he is not expected")
    end
  end)
end)

describe("mission 10's texts", function()
  local function missionText(key)
    return key:match("^story%.divide%.") or key:match("^save%.checkpoint%.divide%.") or key == "mission.divide.name"
      or key == "hud.message.checkpointRestored.KAUE" or key == "hud.message.checkpointRestored.SHIELD"
  end
  -- Where the Surveyor's name may be said: Kauê saying it, his account and
  -- the last frame. Nowhere else in the game, in either language.
  local NAMES_LUAN = { ["story.divide.hud.name"] = true, ["story.divide.end"] = true }
  local PAGES = divide().duel.accountPages
  for k = 1, PAGES do NAMES_LUAN["story.divide.account." .. k] = true end

  it("has every text in both languages, each of Kauê's lines and each page of his account", function()
    for _, lang in ipairs({ "en", "pt_BR" }) do
      local t, seen = strings(lang), 0
      for key in pairs(t) do if missionText(key) then seen = seen + 1 end end
      -- name, briefing, eleven HUD lines, unfinished, ten pages, the
      -- account's speaker, the end, the credits' skip
      -- hint, five checkpoint labels (the end's own since C5.9) and two
      -- restore lines; the spoof's refusal and its three HUD lines (C5.10);
      -- 2 account pages on the drive (C6.4) and one on Dalva (C6.5); the
      -- charge's and the burst's lines and his two pleas (C6.9)
      assert.are.equal(45, seen, lang .. " mission 10 keys")
      -- DV10: no line before he shows himself speaks of him.
      local who = lang == "en" and { "he", "him", "his", "Kauê" } or { "ele", "dele", "Kauê" }
      for _, key in ipairs({ "story.divide.spoofed", "story.divide.hud.spoofed", "story.divide.hud.check",
                             "story.divide.hud.filter", "story.divide.hud.jammed", "story.divide.unfinished" }) do
        for _, w in ipairs(who) do
          assert.is_falsy(t[key]:lower():find("%f[%w]" .. w:lower() .. "%f[%W]"), lang .. " " .. key .. " says " .. w)
        end
      end
      for _, ids in ipairs({ divide().duel.lineIds, divide().duel.pleaIds }) do
        for _, id in ipairs(ids) do
          assert.is_truthy(t["story.divide.hud.kaue." .. id], lang .. " line " .. id)
        end
      end
      for k = 1, divide().duel.accountPages do
        assert.is_truthy(t["story.divide.account." .. k], lang .. " page " .. k)
      end
      assert.is_nil(t["story.divide.account." .. (divide().duel.accountPages + 1)], lang .. ": no page past the last")
    end
  end)

  it("gives the objective in the canon's own words", function()
    assert.are.equal("Defeat Kauê", strings("en")["story.divide.hud.objective"])
    assert.are.equal("Derrote o Kauê", strings("pt_BR")["story.divide.hud.objective"])
  end)

  it("says the Surveyor's name only when Kauê does, in his account and in the last frame", function()
    for _, lang in ipairs({ "en", "pt_BR" }) do
      local t = strings(lang)
      for key, value in pairs(t) do
        if value:find("Luan", 1, true) then assert.is_true(NAMES_LUAN[key] == true, lang .. " " .. key .. " names Luan") end
      end
      for _, key in ipairs({ "story.divide.hud.name", "story.divide.account.1", "story.divide.account.7",
                             "story.divide.account.10", "story.divide.end" }) do
        assert.is_truthy(t[key]:find("Luan", 1, true), lang .. " " .. key .. " says Luan")
      end
    end
  end)

  it("says Luan for the man and Lua for the woman, never the other, and neither before its time (DV18)", function()
    -- A text as the engine renders it for a gender: its select's branch.
    local function as(gender, value)
      return (value:gsub("{gender, select, (.-})}", function(branches) return branches:match(gender .. " {(.-)}") end))
    end
    for _, lang in ipairs({ "en", "pt_BR" }) do
      for key, value in pairs(strings(lang)) do
        local man, woman = as("masc", value), as("fem", value)
        if NAMES_LUAN[key] then
          assert.is_falsy(man:find("%f[%w]Lua%f[%W]"), lang .. " " .. key .. " says Lua to the man")
          assert.is_falsy(woman:find("%f[%w]Luan%f[%W]"), lang .. " " .. key .. " says Luan to the woman")
          local _, m = man:gsub("%f[%w]Luan%f[%W]", "")
          local _, w = woman:gsub("%f[%w]Lua%f[%W]", "")
          assert.are.equal(m, w, lang .. " " .. key)
          assert.are.equal(man, as("other", value), lang .. " " .. key .. ": the default is the man's")
        else
          assert.is_falsy(value:lower():find("%f[%w]lua%f[%W]"), lang .. " " .. key .. " says Lua")
        end
      end
    end
  end)

  it("tells the friendship before what was done to it, in the spec's order (DV17)", function()
    local about = { en = { "told me that name", "had him by the leg", "sewed it himself", "in my arms", "who would stay inside",
                           "He did not choose it", "my best friend", "two hundred", "opened their fence", "Say mine" },
                    pt_BR = { "me disse esse nome", "tinha pela perna", "quem costurou", "no meu colo", "quem ficaria dentro",
                              "Ele não escolheu isso", "meu melhor amigo", "duzentos", "abri a cerca", "Diga o meu" } }
    for _, lang in ipairs({ "en", "pt_BR" }) do
      local t = strings(lang)
      assert.are.equal(PAGES, #about[lang])
      for k, words in ipairs(about[lang]) do
        assert.is_truthy(t["story.divide.account." .. k]:find(words, 1, true), lang .. " page " .. k)
      end
    end
  end)

  it("tells of the father, the camps and the morning only in the account and the last frame", function()
    local told = { en = { "father", "Dad", "soldier", "camps", "morning", "two hundred" },
                   pt_BR = { "pai", "soldado", "acampamentos", "manhã", "duzentos" } }
    for _, lang in ipairs({ "en", "pt_BR" }) do
      local t = strings(lang)
      for key, value in pairs(t) do
        if missionText(key) and not NAMES_LUAN[key] then
          for _, word in ipairs(told[lang]) do
            assert.is_falsy(value:find("%f[%w]" .. word), lang .. " " .. key .. " tells " .. word)
          end
        end
      end
      local account = {}
      for k = 1, PAGES do account[#account + 1] = t["story.divide.account." .. k] end
      account = table.concat(account, " ")
      for _, word in ipairs(told[lang]) do
        if word ~= "Dad" then assert.is_truthy(account:find(word, 1, true), lang .. " the account tells " .. word) end
      end
    end
  end)
end)

describe("the game's end (C5.8c)", function()
  local function roll(lang)
    return dofile("content/menu/" .. lang .. "/scripts/datum/credits_roll.lua")
  end

  it("rolls the credits in both languages, line for line, headings in the same places", function()
    local en, pt = roll("en"), roll("pt_BR")
    assert.is_true(#en > 10)
    assert.are.equal(#en, #pt)
    for i = 1, #en do
      assert.are.equal(type(en[i].text), "string")
      assert.are.equal(en[i].heading, pt[i].heading, "line " .. i)
      assert.are.equal(en[i].text == "", pt[i].text == "", "line " .. i)
    end
    assert.are.equal("DS: Twilight of Surveying", en[1].text)
    assert.are.equal("DS: Crepúsculo da Agrimensura", pt[1].text)
  end)

  it("gives the last frame the Surveyor's gender form in Portuguese", function()
    local t = strings("pt_BR")["story.divide.end"]
    assert.is_truthy(t:find("{gender, select,", 1, true))
    assert.is_truthy(t:find("masc {abraçado}", 1, true))
    assert.is_truthy(t:find("fem {abraçada}", 1, true))
  end)
end)
