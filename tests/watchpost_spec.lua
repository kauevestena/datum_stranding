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

-- The story stage played through (domain/story.lua): every body, then the video.
local function playStory(state, def)
  if not def.story then return end
  for _, c in ipairs(def.story.crew) do
    local r = M.command(state, def, H.cmd(state, "FIND_BODY", c.id), { X = c.positionM })
    assert(r.ok, c.id .. " " .. tostring(r.reason))
  end
  assert(M.command(state, def, H.cmd(state, "PLAY_DRIVE"), { X = def.story.terminalM }).ok)
  assert(M.command(state, def, H.cmd(state, "VIDEO_ENDED"), { X = def.story.terminalM }).ok)
end

-- Play a definition through to its filed report: base, every point, the
-- story, submit.
local function complete(def)
  local state = M.new(def)
  local B = def.base.markM
  assert(M.command(state, def, H.cmd(state, "INSTALL"), { X = B }).ok)
  H.run(state, def, def.base.setupSeconds, 30, { X = B })
  for _, p in ipairs(def.points) do
    local r = H.observeThrough(state, def, p.id)
    assert(r.ok, p.id .. " " .. tostring(r.reason))
  end
  playStory(state, def)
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
    local want = { W01 = { "GOOD", 0.584 }, W02 = { "GOOD", 0.66 }, W03 = { "USABLE", 1.328 },
                   W04 = { "GOOD", 0.832 }, W05 = { "GOOD", 0.616 } }
    local base = { id = def.base.id, markM = def.base.markM, rangeM = def.base.rangeM, active = true }
    for _, p in ipairs(def.points) do
      local cover = S.coverAt(def, p.markM, p.id)
      assert.are.equal(p.id == "W03" and 1 or 0, cover, p.id .. " cover")
      local r = S.grade({ base }, p.markM, cover, def.quality)
      assert.are.equal(want[p.id][1], r.status, p.id)
      H.near(r.H, want[p.id][2], 0.002, p.id .. " H")
    end
  end)

  it("completes with the ridge fence W02-W03-W04 at 166.53 m, worst H 1.33 mm", function()
    local state = complete(def)
    assert.are.equal("REPORT", state.phase)
    local fence = state.report.fenceLine
    H.near(fence.lengthM, def.boundaryLine.expectedLengthM, H.M_TOL, "fence length")
    H.near(fence.lengthM, 166.53, 0.005, "spec fence length")
    H.near(fence.worstHMm, 1.3268, 0.002, "fence worst H")
    local v = D.view(state.report, def, "masc", entry().texts)
    assert.are.equal("report.watchpost.title", v.title.key)
    local closing
    for _, l in ipairs(v.right) do
      if l.key == "story.watchpost.closing" then closing = l end
    end
    assert.is_table(closing)
  end)

  it("fields a pack of ants, a winged mutant, a fly and a cockroach from Medium, an ant and a winged mutant more from Hard, and four snares on Survival", function()
    local function species(level)
      local out = {}
      for _, id in ipairs(P.population(def, level)) do out[#out + 1] = P.species(def, id) end
      table.sort(out)
      return table.concat(out, ",")
    end
    assert.are.equal("", species("easy"))
    assert.are.equal("cockroach,fly,mutant-ant,mutant-ant,mutant-ant,winged-mutant", species("medium"))
    assert.are.equal("cockroach,fly,mutant-ant,mutant-ant,mutant-ant,mutant-ant,winged-mutant,winged-mutant", species("hard"))
    assert.are.same({ "A51", "A51b", "A51c", "W51", "F51", "G51" }, P.population(def, "medium"))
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

  it("sends no creature past the bodies as it walks away (WP06)", function()
    local C, S = require("domain.creature"), require("domain.survey")
    local def = watchpost()
    -- From wherever a chase left it, whichever places the Surveyor sees.
    for e = -100, 240, 10 do
      for n = -120, 200, 10 do
        local near, hit = math.huge, {}
        for _, c in ipairs(def.story.crew) do near = math.min(near, S.distH(c.positionM, { e, n })) end
        if near >= def.story.creatureClearM + 5 then
          for mask = 0, 7 do
            local hidden = { mask % 2 == 1, math.floor(mask / 2) % 2 == 1, mask >= 4 }
            local node = def.layout.retreatNodesM[C.retreatNode(def, { e, n }, hidden)]
            for _, c in ipairs(def.story.crew) do
              local d = S.distToSegment(c.positionM, { e, n }, node)
              if d < def.story.creatureClearM then hit[#hit + 1] = ("%s %.1f m"):format(c.id, d) end
            end
          end
          assert.are.equal("", table.concat(hit, ", "), ("from %d, %d"):format(e, n))
        end
      end
    end
  end)

  it("refuses a definition whose creatures come near the bodies, or whose drive has no carrier", function()
    local near = watchpost()
    for _, p in ipairs(near.layout.patrols) do if p.id == "W51" then p.nodesM[2] = { 150, 125, 7 } end end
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

describe("mission 5 in the campaign (C3.1, C3.4)", function()
  it("is listed after the reed flats and built, so the basement hands it over after them", function()
    local m = C.MISSIONS[5]
    assert.are.equal("watchpost-05", m.id)
    assert.are.equal(5, m.number)
    assert.is_nil(m.built)
    assert.are.equal("watchpost-05", C.next({ missionIndex = 4 }).id)
    assert.are.equal("orchard-06", C.next({ missionIndex = 5 }).id, "C4.3b: the orchard follows it")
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
    return key:match("%.watchpost%.") or key:match("^lore%.FLASH_DRIVE%.") or key:match("^lore%.PLANTED_SPOOFER%.")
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
      -- name, briefing, 5 crew, drive, terminal, sighted, no drive, 4 frames,
      -- close, unfinished, report title and crew line, closing, 4 checkpoint
      -- labels, lore title and text; the spoof's refusal, its four HUD lines,
      -- its three report remarks and the spoofer's lore title and text (C5.10)
      assert.are.equal(36, seen, lang .. " mission 5 keys")
      -- WP08: the spoofer's texts name no one; who planted it is never told.
      for _, key in ipairs({ "story.watchpost.hud.spoofer", "report.watchpost.spoofer", "report.watchpost.spooferLeft",
                             "lore.PLANTED_SPOOFER.text", "theory.SPOOFING.real", "theory.SPOOFING.fiction" }) do
        local v = t[key]
        assert.is_truthy(v, lang .. " " .. key)
        for _, who in ipairs({ "Kauê", "Kaue", "White Dovers", "Pombas Brancas", "outsider", "forasteir" }) do
          assert.is_falsy(v:find(who, 1, true), lang .. " " .. key .. " names " .. who)
        end
      end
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

describe("mission 5's story stages (C3.2, domain/story.lua)", function()
  local J = require("domain.journal")
  local HUD = require("domain.hud")
  local def
  before_each(function() def = watchpost() end)

  local function body(id)
    for _, c in ipairs(def.story.crew) do if c.id == id then return c.positionM end end
  end
  local function find(state, id, X)
    return M.command(state, def, H.cmd(state, "FIND_BODY", id), { X = X or body(id) })
  end
  local function play(state, X)
    return M.command(state, def, H.cmd(state, "PLAY_DRIVE"), { X = X or def.story.terminalM })
  end
  local function ended(state)
    return M.command(state, def, H.cmd(state, "VIDEO_ENDED"), { X = def.story.terminalM })
  end
  local function knockout(state)
    return M.update(state, def, { dt = 0.1, X = def.checkpointSpawnM, incapacitated = true })
  end

  it("is there only in a mission with a story", function()
    local st = M.new(def).story
    assert.are.same({ sighted = false, found = {}, foundCount = 0, otherFound = 0, drive = false, playing = false,
                      watched = false, checkpoints = {} }, st)
    assert.is_nil(M.new(require("domain.fixtures.flats_04")).story)
    local flats = require("domain.fixtures.flats_04")
    local s = M.new(flats)
    assert.are.equal("NO_TARGET", M.command(s, flats, H.cmd(s, "FIND_BODY", "D1"), { X = { 0, 0, 0 } }).reason)
    assert.is_true(M.command(s, flats, H.cmd(s, "VIDEO_ENDED"), { X = { 0, 0, 0 } }).ignored)
  end)

  it("sights the crew once, within the discovery radius of a body", function()
    local state = H.surveying(def)
    local D1 = body("D1")
    local far = { D1[1] - def.story.discoverRadiusM - 1, D1[2], D1[3] }
    assert.is_nil(H.hasEvent(H.run(state, def, 0.5, 10, { X = far }), "CREW_SIGHTED"))
    local near = { D1[1] - def.story.discoverRadiusM + 1, D1[2], D1[3] }
    local e = H.hasEvent(H.run(state, def, 0.5, 10, { X = near }), "CREW_SIGHTED")
    assert.are.same({ "watchpost", "D1" }, { e.story, e.bodyId })
    assert.is_nil(H.hasEvent(H.run(state, def, 0.5, 10, { X = near }), "CREW_SIGHTED"))
    assert.are.same({ "story.watchpost.sighted", {} }, { HUD.eventMessage(e) })
  end)

  it("finds each body by E, its line by the order found, the carrier's its own and the drive with it", function()
    local state = H.surveying(def)
    local D3 = body("D3")
    assert.are.equal("NO_TARGET", find(state, "D3", { D3[1] + 4, D3[2], D3[3] }).reason)
    assert.are.equal("NO_TARGET", find(state, "D9", D3).reason)
    local r = find(state, "D3")
    assert.is_true(r.ok)
    local e = H.hasEvent(r.events, "BODY_FOUND")
    assert.are.same({ "D3", "D1", 1, 5 }, { e.bodyId, e.lineId, e.n, e.total })
    assert.are.same({ "story.watchpost.crew.D1", {} }, { HUD.eventMessage(e) })
    assert.are.equal("ALREADY_RECORDED", find(state, "D3").reason)
    -- The carrier, found second, says its own line and gives the drive.
    r = find(state, "D5")
    e = H.hasEvent(r.events, "BODY_FOUND")
    assert.are.same({ "D5", "D5", 2 }, { e.bodyId, e.lineId, e.n })
    assert.is_truthy(H.hasEvent(r.events, "DRIVE_TAKEN", "bodyId", "D5"))
    assert.are.same({ "story.watchpost.drive", {} }, { HUD.eventMessage(H.hasEvent(r.events, "DRIVE_TAKEN")) })
    assert.is_truthy(H.hasEvent(r.events, "CHECKPOINT_CREATED", "checkpoint", "DRIVE"))
    assert.are.equal("DRIVE", state.checkpointName)
    assert.are.equal("D2", H.hasEvent(find(state, "D1").events, "BODY_FOUND").lineId)
    assert.are.equal("D3", H.hasEvent(find(state, "D4").events, "BODY_FOUND").lineId)
    assert.are.equal("D4", H.hasEvent(find(state, "D2").events, "BODY_FOUND").lineId)
    assert.are.equal(5, state.story.foundCount)
    assert.are.equal("INCAPACITATED", M.command(state, def, H.cmd(state, "FIND_BODY", "D1"),
      { X = body("D1"), incapacitated = true }).reason)
  end)

  it("plays the drive at the terminal once it is taken, and counts it watched only when it ends", function()
    local state = H.surveying(def)
    local r = play(state)
    assert.are.equal("NO_DRIVE", r.reason)
    assert.are.same({ "story.watchpost.noDrive", {} }, { HUD.commandMessage(def, r) })
    assert.is_true(find(state, "D5").ok)
    local T = def.story.terminalM
    assert.are.equal("NO_TARGET", play(state, { T[1] + 4, T[2], T[3] }).reason)
    assert.is_true(ended(state).ignored)
    r = play(state)
    local e = H.hasEvent(r.events, "VIDEO_STARTED")
    assert.are.same({ { "V1", "V2", "V3", "V4" }, false }, { e.frames, e.replay })
    assert.are.equal("ALREADY_PLAYING", play(state).reason)
    assert.is_false(state.story.watched)
    e = H.hasEvent(ended(state).events, "VIDEO_ENDED")
    assert.are.same({ true, "FLASH_DRIVE" }, { e.first, e.loreId })
    assert.is_true(state.story.watched)
    -- It can be watched again.
    assert.is_true(H.hasEvent(play(state).events, "VIDEO_STARTED").replay)
    assert.is_false(H.hasEvent(ended(state).events, "VIDEO_ENDED").first)
  end)

  it("refuses the report until the video is watched, after the missing points", function()
    local state = H.surveying(def)
    local B = def.base.markM
    assert.are.equal("MISSING_POINTS", M.command(state, def, H.cmd(state, "SUBMIT"), { X = B }).reason)
    for _, p in ipairs(def.points) do assert.is_true(H.observeThrough(state, def, p.id).ok) end
    local r = M.command(state, def, H.cmd(state, "SUBMIT"), { X = B })
    assert.are.equal("STORY_UNFINISHED", r.reason)
    assert.are.same({ "story.watchpost.unfinished", {} }, { HUD.commandMessage(def, r) })
    assert.is_true(find(state, "D5").ok)
    assert.is_true(play(state).ok)
    assert.are.equal("STORY_UNFINISHED", M.command(state, def, H.cmd(state, "SUBMIT"), { X = B }).reason)
    assert.is_true(ended(state).ok)
    r = M.command(state, def, H.cmd(state, "SUBMIT"), { X = B })
    assert.is_true(r.ok, r.reason)
    assert.are.same({ found = 1, total = 5, drive = true, watched = true }, state.report.story)
  end)

  it("checkpoints the west fence once W01 and W02 are in, and a knockout keeps them (WP05)", function()
    local state = H.surveying(def)
    local r = H.observe(state, def, "W02")
    assert.is_true(r.ok)
    assert.are.equal("ACTIVE_BASE", state.checkpointName)
    local all = {}
    local X = H.point(def, "W01").markM
    assert.is_true(M.command(state, def, H.cmd(state, "OBSERVE"), { X = X }).ok)
    all = H.run(state, def, def.rover.dwellSeconds, 30, { X = X })
    assert.is_truthy(H.hasEvent(all, "CHECKPOINT_CREATED", "checkpoint", "WEST_FENCE"))
    assert.are.equal("WEST_FENCE", state.checkpointName)
    assert.is_true(H.observe(state, def, "W05").ok)
    assert.is_nil(H.hasEvent(H.run(state, def, 0.5, 10, { X = def.base.markM }), "CHECKPOINT_CREATED"))
    find(state, "D2")
    local events = knockout(state)
    local e = H.hasEvent(events, "CHECKPOINT_RESTORED")
    assert.are.same({ "WEST_FENCE", 1 }, { e.checkpoint, e.lost })
    assert.are.same(def.checkpointSpawnM, e.spawnM)
    assert.are.same({ "hud.message.checkpointRestored.WEST_FENCE", { n = 1 } }, { HUD.eventMessage(e) })
    assert.is_truthy(state.observations.W01 and state.observations.W02)
    assert.is_nil(state.observations.W05)
    assert.are.equal("ACTIVE", state.base.state)
    -- What the story has shown is kept, like a clue.
    assert.are.equal("D1", state.story.found.D2)
    -- The checkpoint is made once.
    assert.is_true(H.observe(state, def, "W05").ok)
    assert.are.equal("WEST_FENCE", state.checkpointName)
  end)

  it("checkpoints the drive with the points so far; a knockout or a load cuts the video short", function()
    local state = H.surveying(def)
    assert.is_true(H.observe(state, def, "W03").ok)
    assert.is_true(find(state, "D5").ok)
    assert.is_true(H.observeThrough(state, def, "W04").ok)
    assert.is_true(play(state).ok)
    local events = knockout(state)
    assert.is_truthy(H.hasEvent(events, "VIDEO_INTERRUPTED", "cause", "INCAPACITATED"))
    local e = H.hasEvent(events, "CHECKPOINT_RESTORED")
    assert.are.same({ "DRIVE", 1 }, { e.checkpoint, e.lost })
    assert.is_truthy(state.observations.W03)
    assert.is_nil(state.observations.W04)
    assert.is_true(state.story.drive)
    assert.is_false(state.story.playing or state.story.watched)
    -- A save made while it plays loads with the video stopped, the drive kept.
    assert.is_true(play(state).ok)
    local loaded, loadEvents = M.load(def, M.save(state))
    assert.is_truthy(H.hasEvent(loadEvents, "VIDEO_INTERRUPTED", "cause", "LOAD"))
    assert.is_false(loaded.story.playing)
    assert.is_true(loaded.story.drive)
    assert.is_true(M.command(loaded, def, H.cmd(loaded, "PLAY_DRIVE"), { X = def.story.terminalM }).ok)
  end)

  it("adds the flash drive to the journal once watched, and only once", function()
    local state = H.surveying(def)
    local function ids(opts)
      local out = {}
      for _, en in ipairs(J.entries(def, state.clues, opts)) do
        if en.group == "lore" then out[#out + 1] = en.id end
      end
      return out
    end
    assert.are.same({}, ids({ story = state.story }))
    find(state, "D5")
    play(state)
    assert.are.same({}, ids({ story = state.story }))
    ended(state)
    assert.are.same({ "lore.FLASH_DRIVE" }, ids({ story = state.story }))
    assert.are.same({ "lore.WAKING", "lore.FLASH_DRIVE" }, ids({ story = state.story, lore = { "WAKING", "FLASH_DRIVE" } }))
  end)

  it("closes the debrief with the Surveyor's own line about the crew", function()
    local state = complete(def)
    local v = D.view(state.report, def, "fem", entry().texts)
    local last = v.right[#v.right]
    assert.are.equal("report.watchpost.crew", last.key)
    assert.are.equal("story.watchpost.closing", v.right[#v.right - 1].key)
    -- A mission without a story has no such line.
    local flats = require("domain.fixtures.flats_04")
    local fs = complete(BC.apply(flats, "B41"))
    local fv = D.view(fs.report, flats, "fem", entry().texts)
    assert.are.equal("story.watchpost.closing", fv.right[#fv.right].key)
  end)
end)
