-- Mission 5, the silent watchpost (C3.1, specs/watchpost.md): its definition,
-- its story stage's data, its place in the campaign and its texts.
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

local function watchpost() return U.deepcopy(require("domain.fixtures.watchpost_05")) end

local function strings(lang)
  local f = assert(io.open("content/l10n/DS/" .. lang .. ".yaml", "rb"))
  local entries = L.parse(f:read("*a"), lang)
  f:close()
  return entries
end

local function entry()
  for _, m in ipairs(C.MISSIONS) do if m.id == "watchpost-05" then return m end end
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

describe("mission 5 definition", function()
  local def
  before_each(function() def = watchpost() end)

  it("generated Lua table equals the JSON source exactly", function()
    local f = assert(io.open("specs/fixtures/watchpost-05.json", "rb"))
    local decoded = json.decode(f:read("*a"))
    f:close()
    local ok, why = H.deepEqual(decoded, require("domain.fixtures.watchpost_05"))
    assert.is_true(ok, why)
  end)

  it("passes content validation", function()
    local ok, errs = V.validate(def)
    assert.is_true(ok, errs and table.concat(errs, "\n"))
  end)

  it("offers one base mark, B51 in the light, and no choice", function()
    assert.is_nil(def.baseCandidates)
    assert.is_false(BC.offersChoice(def))
    assert.are.equal("B51", def.base.id)
    assert.is_true(M.isProtected(def, def.base.markM))
  end)

  it("grades its golden cases from B51", function()
    for i, c in ipairs(def.goldenCases) do
      local label = c.label or ("goldenCases[" .. i .. "]")
      local base = { id = def.base.id, markM = def.base.markM, rangeM = def.base.rangeM, active = c.active }
      local r = S.grade({ base }, c.offsetM, c.coverClass, def.quality)
      assert.are.equal(c.expected, r.status, label)
    end
  end)

  it("reduces W01 from the register's B51", function()
    for _, c in ipairs(def.reductionCases) do
      local g = S.reduce(c.markM, c.registeredM, def.base.markM, c.antennaHeightM)
      for k = 1, 3 do H.near(g[k], c.expectedGroundM[k], H.M_TOL, c.label) end
    end
    H.near(def.reductionCases[1].expectedGroundM[1], 5030, H.M_TOL, "W01 east")
    H.near(def.reductionCases[1].expectedGroundM[2], 2330, H.M_TOL, "W01 north")
  end)

  it("grades W03 in the scrub USABLE and the other marks GOOD, as the spec's table says", function()
    local want = { W01 = { "GOOD", 14.6 }, W02 = { "GOOD", 16.5 }, W03 = { "USABLE", 33.2 },
                   W04 = { "GOOD", 20.8 }, W05 = { "GOOD", 15.4 } }
    local base = { id = def.base.id, markM = def.base.markM, rangeM = def.base.rangeM, active = true }
    for _, p in ipairs(def.points) do
      local cover = S.coverAt(def, p.markM, p.id)
      assert.are.equal(p.id == "W03" and 1 or 0, cover, p.id .. " cover")
      local r = S.grade({ base }, p.markM, cover, def.quality)
      assert.are.equal(want[p.id][1], r.status, p.id)
      H.near(r.H, want[p.id][2], 0.05, p.id .. " H")
    end
  end)

  it("completes with the ridge fence W02-W03-W04 at 166.53 m, worst H 33.2 mm", function()
    local state = complete(def)
    assert.are.equal("REPORT", state.phase)
    local fence = state.report.fenceLine
    H.near(fence.lengthM, def.boundaryLine.expectedLengthM, H.M_TOL, "fence length")
    H.near(fence.lengthM, 166.53, 0.005, "spec fence length")
    H.near(fence.worstHMm, 33.17, 0.05, "fence worst H")
    local v = D.view(state.report, def, "masc", entry().texts)
    assert.are.equal("report.watchpost.title", v.title.key)
    local closing
    for _, l in ipairs(v.right) do
      if l.key == "story.watchpost.closing" then closing = l end
    end
    assert.is_table(closing)
  end)

  it("fields an ant and a winged mutant from Medium, two of each from Hard, and four snares on Survival", function()
    local function species(level)
      local out = {}
      for _, id in ipairs(P.population(def, level)) do out[#out + 1] = P.species(def, id) end
      table.sort(out)
      return table.concat(out, ",")
    end
    assert.are.equal("", species("easy"))
    assert.are.equal("mutant-ant,winged-mutant", species("medium"))
    assert.are.equal("mutant-ant,mutant-ant,winged-mutant,winged-mutant", species("hard"))
    assert.are.same({ "A51", "W51" }, P.population(def, "medium"))
    assert.are.equal(4, def.encounter.difficulties.survival.traps)
    assert.are.equal(0, #def.clues)
  end)
end)

describe("mission 5's story stage (data)", function()
  local def
  before_each(function() def = watchpost() end)

  it("lays the five bodies along the path from the crest to the hut, the last carrying the drive", function()
    local st = def.story
    local ids = {}
    for i, c in ipairs(st.crew) do ids[i] = c.id end
    assert.are.same({ "D1", "D2", "D3", "D4", "D5" }, ids)
    assert.are.equal("D5", st.driveCarrierId)
    assert.are.equal(st.crew[#st.crew].id, st.driveCarrierId)
    -- Each body is found from the one before it: no gap wider than the discovery radius.
    for i = 2, #st.crew do
      assert.is_true(S.distH(st.crew[i - 1].positionM, st.crew[i].positionM) < st.discoverRadiusM, st.crew[i].id)
    end
    -- The last lies at the hut's door, the terminal inside it.
    assert.is_true(S.distH(st.crew[#st.crew].positionM, st.hutM) < 10)
    assert.is_true(S.distH(st.terminalM, st.hutM) < 3)
    -- Over the crest: farther from B51 than the crest's mark W03, and clear of every mark.
    local crest = S.distH(H.point(def, "W03").markM, def.base.markM)
    for _, c in ipairs(st.crew) do
      assert.is_true(S.distH(c.positionM, def.base.markM) > crest - 15, c.id .. " before the crest")
      for _, p in ipairs(def.points) do
        assert.is_true(S.dist3(c.positionM, p.markM) > 4, c.id .. " near " .. p.id)
      end
    end
    assert.is_true(S.distH(st.hutM, def.base.markM) > crest)
    assert.are.same({ "V1", "V2", "V3", "V4" }, st.videoFrames)
    assert.are.equal("FLASH_DRIVE", st.loreId)
  end)

  it("checkpoints the west fence after W01 and W02, then the drive", function()
    local cps = def.story.checkpoints
    assert.are.equal(2, #cps)
    assert.are.same({ "WEST_FENCE", { "W01", "W02" } }, { cps[1].id, cps[1].afterPointIds })
    assert.are.same({ "DRIVE", true }, { cps[2].id, cps[2].afterDrive })
  end)

  it("refuses a definition whose creatures come near the bodies, or whose drive has no carrier", function()
    local near = watchpost()
    near.layout.patrols[2].nodesM[2] = { 150, 125, 7 }
    local ok, errs = V.validate(near)
    assert.is_false(ok)
    assert.is_truthy(table.concat(errs, "\n"):find("patrol W51 passes within story.creatureClearM", 1, true))

    local spawn = watchpost()
    spawn.layout.spawnNodesM[1] = { 175, 150, 6 }
    ok, errs = V.validate(spawn)
    assert.is_false(ok)
    assert.is_truthy(table.concat(errs, "\n"):find("layout.spawnNodesM[1] within story.creatureClearM", 1, true))

    local carrier = watchpost()
    carrier.story.driveCarrierId = "D9"
    ok, errs = V.validate(carrier)
    assert.is_false(ok)
    assert.are.equal("story.driveCarrierId: not one of the crew", errs[1])

    local cp = watchpost()
    cp.story.checkpoints[1].afterPointIds = { "W01", "M02" }
    ok, errs = V.validate(cp)
    assert.is_false(ok)
    assert.are.equal("story.checkpoints[1].afterPointIds[2]: unknown point M02", errs[1])
  end)
end)

describe("mission 5 in the campaign (C3.1)", function()
  it("is listed after the reed flats, not yet built, so the basement does not hand it over", function()
    local m = C.MISSIONS[5]
    assert.are.equal("watchpost-05", m.id)
    assert.are.equal(5, m.number)
    assert.is_false(m.built)
    assert.is_nil(C.next({ missionIndex = 4 }))
    assert.are.same({ "FLASH_DRIVE" }, C.LORE["watchpost-05"])
  end)

  it("names B51 and the crew in its briefing, in both languages (WP01)", function()
    local crew = { en = "crew", pt_BR = "equipe" }
    for _, lang in ipairs({ "en", "pt_BR" }) do
      local body = strings(lang)["story.watchpost.briefing.body"]
      assert.is_truthy(body:find("B51", 1, true), lang)
      assert.is_truthy(body:find(crew[lang], 1, true), lang .. " crew")
    end
  end)
end)

describe("mission 5's texts (WP08)", function()
  local function missionText(key)
    return key:match("%.watchpost%.") or key:match("^lore%.FLASH_DRIVE%.")
  end
  -- Kauê names himself in the video's last frame; only that frame and the
  -- lore entry that retells it may name him.
  local NAMES_KAUE = { ["story.watchpost.video.V4"] = true, ["lore.FLASH_DRIVE.text"] = true }

  local function hasWord(text, word)
    return text:find("%f[%w]" .. word, 1) ~= nil
  end

  it("has every text in both languages, telling nothing beyond the mission's three revelations", function()
    local banned = { "Luan", "pollut", "poison", "polui", "venen", "envenen", "why sunlight", "por que o sol",
                     "the Waking", "o Despertar", "agrotóx", "pesticid" }
    local bannedWords = { en = { "father", "raid", "dad" }, pt_BR = { "pai", "papai", "ataque da manhã", "madrugada" } }
    local def = watchpost()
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
          local kaue = value:find("Kauê", 1, true) or value:find("Kaue", 1, true)
          assert.are.equal(NAMES_KAUE[key] == true, kaue ~= nil, lang .. " " .. key .. " and Kauê")
        end
      end
      -- name, briefing, 5 crew, drive, terminal, 4 frames, close, unfinished,
      -- report title and crew line, closing, lore title and text
      assert.are.equal(20, seen, lang .. " mission 5 keys")
      for _, c in ipairs(def.story.crew) do
        assert.is_truthy(t["story.watchpost.crew." .. c.id], lang .. " " .. c.id)
      end
      for _, id in ipairs(def.story.videoFrames) do
        assert.is_truthy(t["story.watchpost.video." .. id], lang .. " " .. id)
      end
      -- The drive's inscription, in the community's own name.
      local dovers = lang == "en" and "Death to the White Dovers" or "Morte às Pombas Brancas"
      assert.is_truthy(t["story.watchpost.drive"]:find(dovers, 1, true), lang .. " inscription")
    end
  end)
end)
