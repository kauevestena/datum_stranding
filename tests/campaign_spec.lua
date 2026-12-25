-- Campaign progression (specs/world-and-story.md#campaign, domain/campaign.lua):
-- mission order, basement visits, the handover and the campaign save record.
local C = require("domain.campaign")
local M = require("domain.mission")
local V = require("domain.validate")
local U = require("domain.util")
local L = dofile("tools/check_l10n.lua")
local H = require("tests.helpers")

local function strings(lang)
  local f = assert(io.open("content/l10n/DS/" .. lang .. ".yaml", "rb"))
  local entries = L.parse(f:read("*a"), lang)
  f:close()
  return entries
end

-- Play a mission state through to its filed report: base, every point, submit.
local function complete(state, def)
  local B = def.base.markM
  if state.base.state ~= "ACTIVE" then
    assert(M.command(state, def, H.cmd(state, "INSTALL"), { X = B }).ok)
    H.run(state, def, def.base.setupSeconds, 30, { X = B })
  end
  for _, p in ipairs(def.points) do
    -- The breach's rescue (C5.4b): every household brought to the hall once
    -- the fence has fallen, before the gap's marks.
    if def.rescue and p.id == def.rescue.gapPointIds[1] then
      for _, h in ipairs(def.rescue.households) do
        local s = M.command(state, def, H.cmd(state, "SAVE_HOUSEHOLD", h.id), { X = h.doorM, breach = {} })
        assert(s.ok, h.id .. " " .. tostring(s.reason))
      end
    end
    local r = H.observeThrough(state, def, p.id)
    assert(r.ok, p.id .. " " .. tostring(r.reason))
  end
  -- A special mission's story (C3.4): every body, the drive, the video.
  if def.story then
    for _, c in ipairs(def.story.crew) do
      assert(M.command(state, def, H.cmd(state, "FIND_BODY", c.id), { X = c.positionM }).ok, c.id)
    end
    assert(M.command(state, def, H.cmd(state, "PLAY_DRIVE"), { X = def.story.terminalM }).ok)
    assert(M.command(state, def, H.cmd(state, "VIDEO_ENDED"), { X = def.story.terminalM }).ok)
  end
  local s = M.command(state, def, H.cmd(state, "SUBMIT"), { X = B })
  assert(s.ok, s.reason)
  return state
end

describe("campaign", function()
  it("lists built missions in order, each a valid definition with its briefing in both languages", function()
    assert.is_true(#C.MISSIONS <= C.TOTAL_MISSIONS)
    local en, pt = strings("en"), strings("pt_BR")
    for i, m in ipairs(C.MISSIONS) do
      assert.are.equal(i, m.number)
      local def = require("domain.fixtures." .. m.fixture)
      assert.are.equal(m.id, def.missionId)
      local ok, errs = V.validate(def)
      assert.is_true(ok, errs and table.concat(errs, "\n"))
      for _, key in ipairs({ m.nameKey, m.briefingKeys[1], m.briefingKeys[2] }) do
        assert.is_truthy(en[key], "en " .. key)
        assert.is_truthy(pt[key], "pt_BR " .. key)
      end
      assert.is_table(C.LORE[m.id], m.id .. " has a lore list")
      -- Its own checkpoint names, when it has them: one per checkpoint it makes.
      local makes = { ENTRY = true, ACTIVE_BASE = true }
      local own = {}
      for _, cp in ipairs(def.story and def.story.checkpoints or {}) do own[#own + 1] = cp end
      for _, cp in ipairs(def.rescue and def.rescue.checkpoints or {}) do own[#own + 1] = cp end
      for _, cp in ipairs(def.duel and def.duel.checkpoints or {}) do own[#own + 1] = cp end
      for _, cp in ipairs(own) do
        makes[cp.id] = true
        -- A story checkpoint's restore has its own message (domain/hud.lua).
        assert.is_truthy(en["hud.message.checkpointRestored." .. cp.id], "en restore " .. cp.id)
        assert.is_truthy(pt["hud.message.checkpointRestored." .. cp.id], "pt_BR restore " .. cp.id)
      end
      -- C5.9: the final mission's save once the campaign is over.
      if m.texts.endKey then makes.ENDED = true end
      for cp, key in pairs(m.texts.checkpointKeys or {}) do
        assert.is_true(makes[cp] == true, m.id .. " checkpoint " .. cp)
        assert.is_truthy(en[key], "en " .. key)
        assert.is_truthy(pt[key], "pt_BR " .. key)
      end
    end
    assert.is_table(C.MISSIONS[1].texts.checkpointKeys, "mission 1 names its own checkpoints")
    assert.are.equal("tutorial-01", C.MISSIONS[1].id)
    assert.are.equal("relay-01", C.MISSIONS[2].id)
  end)

  it("names each mission by its id, for the map window's title", function()
    for _, m in ipairs(C.MISSIONS) do
      local def = require("domain.fixtures." .. m.fixture)
      assert.are.equal(m.nameKey, C.nameKey(def.missionId))
    end
    assert.are.equal("mission.name", C.nameKey("relay-01"))
    assert.are.equal("mission.divide.name", C.nameKey("divide-10"))
    assert.is_nil(C.nameKey("nowhere-99"))
    local en, pt = strings("en"), strings("pt_BR")
    assert.are.equal("Map · {name}", en["plan.map.title"])
    assert.are.equal("Mapa · {name}", pt["plan.map.title"])
  end)

  it("starts a new game in mission 1 with the chosen surveyor and level", function()
    local camp = C.new({ protagonist = "fem", difficulty = "hard" })
    assert.are.equal("MISSION", camp.stage)
    assert.are.equal("tutorial-01", C.current(camp).id)
    local state, def = C.startMission(camp)
    assert.are.equal("tutorial-01", def.missionId)
    assert.are.equal("tutorial-01", state.missionId)
    assert.are.equal("fem", state.protagonist)
    assert.are.equal("hard", state.difficulty)
    assert.are.same({}, camp.lore)
  end)

  it("goes from mission 1 to the basement, reveals the survivors' knowledge and hands over Relay Valley", function()
    local camp = C.new({ protagonist = "masc", difficulty = "medium" })
    local state, def = C.startMission(camp)

    -- Not yet complete: delivery is refused.
    local early = C.deliver(camp, state)
    assert.is_false(early.ok)
    assert.are.equal("NOT_COMPLETE", early.reason)
    assert.is_nil(C.basement(camp))
    local stay = C.leaveBasement(camp)
    assert.are.equal("WRONG_STAGE", stay.reason)

    complete(state, def)
    assert.are.same({ "SATELLITES" }, C.noteTheory(camp, { "SATELLITES" }))
    assert.are.same({ "BASE_ROVER" }, C.noteTheory(camp, { "SATELLITES", "BASE_ROVER" }))

    local r = C.deliver(camp, state)
    assert.is_true(r.ok, r.reason)
    assert.is_truthy(H.hasEvent(r.events, "BASEMENT_ENTERED", "visit", 1))
    assert.are.equal("BASEMENT", camp.stage)
    assert.are.same(C.LORE["tutorial-01"], r.events[2].ids)
    assert.are.same(C.LORE["tutorial-01"], camp.lore)

    -- A second delivery, from a repeated input or a reload, changes nothing.
    local again = C.deliver(camp, state)
    assert.is_false(again.ok)
    assert.are.equal("ALREADY_DELIVERED", again.reason)
    assert.are.equal(1, #camp.completed)
    assert.are.equal(1, camp.visits)

    local view = C.basement(camp)
    assert.are.equal(1, view.visit)
    assert.are.equal("tutorial-01", view.delivered)
    assert.are.equal(state.report.completionPct, view.report.completionPct)
    H.near(view.report.fenceLine.lengthM, def.boundaryLine.expectedLengthM, H.M_TOL, "delivered fence line")
    assert.are.equal("relay-01", view.nextMission)
    assert.are.equal("mission.name", view.nextNameKey)
    assert.are.same({ "story.briefing.greeting", "story.briefing.body" }, view.nextBriefingKeys)

    -- The journal: lore first, then the panels seen, then the sample report.
    local ids = {}
    for _, e in ipairs(C.journal(camp)) do ids[#ids + 1] = e.id end
    assert.are.same({ "lore.WAKING", "lore.SUNLIGHT", "lore.CARBOLIFE", "lore.WIRE", "lore.NO_NAMES",
                      "lore.SURVEYORS", "lore.TWILIGHT", "theory.SATELLITES", "theory.BASE_ROVER",
                      "report.sample.SAMPLE_EAST_WELL" }, ids)

    local leave = C.leaveBasement(camp)
    assert.is_true(leave.ok, leave.reason)
    assert.is_truthy(H.hasEvent(leave.events, "MISSION_STARTED", "missionId", "relay-01"))
    local relay, rdef = C.startMission(camp)
    assert.are.equal("relay-01", rdef.missionId)
    assert.are.equal("masc", relay.protagonist)
    assert.are.equal("medium", relay.difficulty)
    assert.are.equal("APPROACH", relay.phase)
    assert.is_false(relay.progression)
    -- The tutorial's state is not Relay Valley's.
    assert.are.equal("WRONG_MISSION", C.deliver(camp, state).reason)
  end)

  it("keeps the level the player ended a mission on", function()
    local camp = C.new({ difficulty = "medium" })
    local state, def = C.startMission(camp)
    complete(state, def)
    state.difficulty = "easy"
    assert.is_true(C.deliver(camp, state).ok)
    assert.are.equal("easy", camp.completed[1].difficulty)
    assert.is_true(C.leaveBasement(camp).ok)
    assert.are.equal("easy", (C.startMission(camp)).difficulty)
  end)

  it("hands over the quarry after Relay Valley, then the reed flats, the watchpost, the orchard, the station, the old boundary, the breach and the divide, and nothing after it", function()
    local camp = C.new({ startMissionId = "relay-01", difficulty = "hard" })
    assert.are.same({}, C.journal(camp), "the standalone slice reveals nothing earlier")
    local state, def = C.startMission(camp)
    complete(state, def)
    local r = C.deliver(camp, state)
    assert.is_true(r.ok, r.reason)
    assert.are.same({}, r.events[2].ids)
    assert.are.equal("quarry-03", C.basement(camp).nextMission)
    assert.is_true(C.chooseBase(camp, "B31").ok)
    assert.is_true(C.leaveBasement(camp).ok)
    state, def = C.startMission(camp)
    assert.are.equal("quarry-03", def.missionId)
    complete(state, def)
    assert.is_true(C.deliver(camp, state).ok)
    -- C2.7b: the reed flats, from the causeway mark.
    assert.are.equal("flats-04", C.basement(camp).nextMission)
    assert.is_false(C.leaveBasement(camp).ok, "not before a mark is chosen")
    assert.is_true(C.chooseBase(camp, "B43").ok)
    assert.is_true(C.leaveBasement(camp).ok)
    state, def = C.startMission(camp)
    assert.are.equal("flats-04", def.missionId)
    assert.are.equal("B43", def.base.id)
    assert.are.equal("hard", state.difficulty)
    complete(state, def)
    assert.is_true(C.deliver(camp, state).ok)
    -- C3.4: the watchpost, from its one mark, and its lore once delivered.
    assert.are.equal("watchpost-05", C.basement(camp).nextMission)
    assert.is_true(C.leaveBasement(camp).ok, "one mark: nothing to choose")
    state, def = C.startMission(camp)
    assert.are.equal("watchpost-05", def.missionId)
    assert.are.equal("B51", def.base.id)
    complete(state, def)
    r = C.deliver(camp, state)
    assert.is_true(r.ok, r.reason)
    assert.are.equal("FLASH_DRIVE", camp.lore[#camp.lore])
    assert.are.equal("lore.FLASH_DRIVE", C.journal(camp)[#camp.lore].id)
    -- C4.3b: the far orchard, from the windmill mark, and its lore.
    assert.are.equal("orchard-06", C.basement(camp).nextMission)
    assert.is_false(C.leaveBasement(camp).ok, "not before a mark is chosen")
    assert.is_true(C.chooseBase(camp, "B62").ok)
    assert.is_true(C.leaveBasement(camp).ok)
    state, def = C.startMission(camp)
    assert.are.equal("orchard-06", def.missionId)
    assert.are.equal("B62", def.base.id)
    complete(state, def)
    r = C.deliver(camp, state)
    assert.is_true(r.ok, r.reason)
    assert.are.equal("OUTSIDERS", camp.lore[#camp.lore])
    assert.are.equal("lore.OUTSIDERS", C.journal(camp)[#camp.lore].id)
    -- C4.5b: the monitor station, from its pillar, and its records.
    assert.are.equal("station-07", C.basement(camp).nextMission)
    assert.is_false(C.leaveBasement(camp).ok, "not before a mark is chosen")
    assert.is_true(C.chooseBase(camp, "B72").ok)
    assert.is_true(C.leaveBasement(camp).ok)
    state, def = C.startMission(camp)
    assert.are.equal("station-07", def.missionId)
    assert.are.equal("B72", def.base.id)
    complete(state, def)
    r = C.deliver(camp, state)
    assert.is_true(r.ok, r.reason)
    assert.are.equal("STATION_RECORDS", camp.lore[#camp.lore])
    assert.are.equal("lore.STATION_RECORDS", C.journal(camp)[#camp.lore].id)
    -- C4.7b: the old boundary, from its boundary stone, and its contradictions.
    assert.are.equal("boundary-08", C.basement(camp).nextMission)
    assert.is_false(C.leaveBasement(camp).ok, "not before a mark is chosen")
    assert.is_true(C.chooseBase(camp, "B82").ok)
    assert.is_true(C.leaveBasement(camp).ok)
    state, def = C.startMission(camp)
    assert.are.equal("boundary-08", def.missionId)
    assert.are.equal("B82", def.base.id)
    complete(state, def)
    r = C.deliver(camp, state)
    assert.is_true(r.ok, r.reason)
    assert.are.equal("OLD_LINES", camp.lore[#camp.lore])
    assert.are.equal("lore.OLD_LINES", C.journal(camp)[#camp.lore].id)
    -- C5.4b: the breach, from its one mark, and its rescue.
    assert.are.equal("breach-09", C.basement(camp).nextMission)
    assert.is_true(C.leaveBasement(camp).ok, "one mark: no choice")
    state, def = C.startMission(camp)
    assert.are.equal("breach-09", def.missionId)
    assert.are.equal("B91", def.base.id)
    complete(state, def)
    r = C.deliver(camp, state)
    assert.is_true(r.ok, r.reason)
    assert.are.equal("THE_BREACH", camp.lore[#camp.lore])
    assert.are.equal("lore.THE_BREACH", C.journal(camp)[#camp.lore].id)
    -- C5.9: the divide, from its one mark; nothing after it.
    local view = C.basement(camp)
    assert.are.equal("divide-10", view.nextMission)
    assert.are.equal("mission.divide.name", view.nextNameKey)
    assert.is_true(C.leaveBasement(camp).ok, "one mark: no choice")
    state, def = C.startMission(camp)
    assert.are.equal("divide-10", def.missionId)
    assert.are.equal("B101", def.base.id)
    assert.are.equal("MISSION", camp.stage)
    assert.is_nil(C.next(camp))
  end)

  it("takes the Surveyor home after every mission but the first, in a campaign from mission 1 (C2.3b)", function()
    local camp = C.new()
    assert.is_false(C.returnsHome(camp), "mission 1 goes down by the hatch")
    local state, def = C.startMission(camp)
    complete(state, def)
    assert.is_true(C.deliver(camp, state).ok)
    assert.is_false(C.returnsHome(camp), "already home")
    assert.is_true(C.leaveBasement(camp).ok)
    assert.is_true(C.returnsHome(camp))
    state, def = C.startMission(camp)
    complete(state, def)
    assert.is_true(C.deliver(camp, state).ok)
    assert.is_false(C.returnsHome(camp))
    assert.are.equal(2, camp.visits)
    assert.are.equal("quarry-03", C.basement(camp).nextMission)
    -- The standalone slice, begun at Relay Valley, ends at its report.
    assert.is_false(C.returnsHome(C.new({ startMissionId = "relay-01" })))
  end)

  it("takes the campaign up at a later mission, as if the earlier ones were done", function()
    local camp = C.new({ startMissionId = "watchpost-05", resume = true })
    assert.are.equal("watchpost-05", C.current(camp).id)
    assert.are.equal(4, camp.visits)
    assert.is_true(C.returnsHome(camp))
    assert.are.same(C.LORE["tutorial-01"], camp.lore)
    assert.are.equal(6, #camp.theory)
    assert.is_not_nil(C.load(C.save(camp)))
    local state, def = C.startMission(camp)
    complete(state, def)
    assert.is_true(C.deliver(camp, state).ok)
    assert.are.equal("orchard-06", C.basement(camp).nextMission)
    -- At mission 1 there is nothing earlier: the same as a new campaign.
    assert.are.same(C.new(), C.new({ startMissionId = "tutorial-01", resume = true }))
  end)

  it("saves and loads the campaign record, refusing unknown records untouched", function()
    local camp = C.new({ protagonist = "fem" })
    local state, def = C.startMission(camp)
    complete(state, def)
    C.noteTheory(camp, { "SATELLITES" })
    assert.is_true(C.deliver(camp, state).ok)
    local data = C.save(camp)
    local loaded = assert(C.load(U.deepcopy(data)))
    local ok, why = H.deepEqual(camp, loaded)
    assert.is_true(ok, why)
    assert.are.equal("relay-01", C.basement(loaded).nextMission)

    local function refused(mutate)
      local d = U.deepcopy(data)
      mutate(d)
      local before = U.deepcopy(d)
      local c, reason = C.load(d)
      assert.is_nil(c)
      assert.are.equal("UNSUPPORTED_SAVE", reason)
      assert.are.same(before, d)
    end
    refused(function(d) d.saveVersion = 2 end)
    refused(function(d) d.stage = "HUB" end)
    refused(function(d) d.missionIndex = C.TOTAL_MISSIONS + 1 end)
    refused(function(d) d.completed[1].missionId = "valley-09" end)
    assert.is_nil((C.load("not a table")))
  end)

  it("has every basement lore entry in both languages, without early spoilers", function()
    local banned = { "Luan", "Kauê", "Kaue", "pollut", "poison", "polui", "venen", "envenen", "why sunlight", "por que o sol" }
    for _, lang in ipairs({ "en", "pt_BR" }) do
      local t = strings(lang)
      assert.is_truthy(t["journal.lore"], lang .. " journal.lore")
      for _, ids in pairs(C.LORE) do
        for _, id in ipairs(ids) do
          for _, part in ipairs({ "title", "text" }) do
            local key = "lore." .. id .. "." .. part
            assert.is_truthy(t[key], lang .. " " .. key)
          end
        end
      end
      for _, id in ipairs(C.LORE["tutorial-01"]) do
        local text = (t["lore." .. id .. ".title"] .. " " .. t["lore." .. id .. ".text"]):lower()
        for _, word in ipairs(banned) do
          assert.is_falsy(text:find(word:lower(), 1, true), lang .. " lore." .. id .. " mentions " .. word)
        end
      end
    end
  end)
end)

describe("the choice of base mark in the basement (C2.2)", function()
  local quarry
  before_each(function()
    for _, m in ipairs(C.MISSIONS) do if m.id == "quarry-03" then quarry = m end end
  end)
  after_each(function() quarry.built = nil end)

  local function afterRelay()
    local camp = C.new({ startMissionId = "relay-01", difficulty = "medium" })
    local state, def = C.startMission(camp)
    complete(state, def)
    assert.is_true(C.deliver(camp, state).ok)
    return camp
  end

  it("does not hand over a listed mission whose ground is not built", function()
    quarry.built = false
    local camp = afterRelay()
    assert.are.equal("NOT_BUILT", C.basement(camp).reason)
    assert.are.equal("NOT_BUILT", C.chooseBase(camp, "B32").reason)
  end)

  it("compares the quarry's two marks at the register and will not leave without a choice", function()
    local camp = afterRelay()
    local view = C.basement(camp)
    assert.are.equal("quarry-03", view.nextMission)
    assert.are.equal("mission.quarry.name", view.nextNameKey)
    assert.are.same({ "B31", "B32" }, { view.choice[1].id, view.choice[2].id })
    assert.is_true(view.choice[1].protected)
    assert.is_false(view.choice[2].protected)
    assert.are.same({ 2, 4 }, { view.choice[1].goodCount, view.choice[2].goodCount })
    assert.is_nil(view.chosenBaseId)

    local leave = C.leaveBasement(camp)
    assert.is_false(leave.ok)
    assert.are.equal("CHOOSE_BASE", leave.reason)
    assert.are.equal("BASEMENT", camp.stage)

    assert.are.equal("UNKNOWN_BASE", C.chooseBase(camp, "B99").reason)
    assert.are.equal("UNKNOWN_BASE", C.chooseBase(camp, "Q01").reason)
    local r = C.chooseBase(camp, "B31")
    assert.is_true(r.ok)
    assert.are.same({ type = "BASE_CHOSEN", missionId = "quarry-03", baseId = "B31" }, r.events[1])
    -- The choice can change until the Surveyor leaves.
    assert.is_true(C.chooseBase(camp, "B32").ok)
    assert.are.equal("B32", C.basement(camp).chosenBaseId)

    leave = C.leaveBasement(camp)
    assert.is_true(leave.ok)
    assert.are.equal("B32", leave.events[1].baseId)
    assert.are.equal("WRONG_STAGE", C.chooseBase(camp, "B31").reason)
  end)

  it("runs mission 3 from the chosen mark, the other one in the debrief", function()
    local camp = afterRelay()
    assert.is_true(C.chooseBase(camp, "B32").ok)
    assert.is_true(C.leaveBasement(camp).ok)
    local state, def = C.startMission(camp)
    assert.are.equal("quarry-03", state.missionId)
    assert.are.equal("B32", def.base.id)
    assert.are.same({ 95, 105, 20 }, def.base.markM)
    complete(state, def)
    for _, o in ipairs(state.report.observations) do
      assert.are.equal("B32", o.baseId)
      assert.are.equal("GOOD", o.class, o.pointId)
    end
    local pl = state.report.planning
    assert.are.same({ "unchosen", "B31", "B32", 2 }, { pl.status, pl.baseId, pl.chosenBaseId, pl.goodCount })

    local D = require("domain.debrief")
    local v = D.view(state.report, def, "fem", quarry.texts)
    local line
    for _, l in ipairs(v.right) do
      if l.key == "report.planning.unchosen" then line = l end
      assert.are_not.equal("report.planning", l.key, "no lost-mark wording")
    end
    assert.is_table(line)
    assert.are.same({ "B32", "B31", 2, 4, 4 },
      { line.args.base, line.args.alt, line.args.altGood, line.args.good, line.args.count })
    assert.are.equal("report.quarry.title", v.title.key)
  end)

  it("refuses a choice where the next mission has none", function()
    local camp = C.new()
    local state, def = C.startMission(camp)
    complete(state, def)
    assert.is_true(C.deliver(camp, state).ok)
    assert.is_nil(C.basement(camp).choice)
    assert.are.equal("NO_CHOICE", C.chooseBase(camp, "B01").reason)
    assert.is_true(C.leaveBasement(camp).ok)
  end)

  it("keeps the choice over a save and refuses a record naming an unknown mark", function()
    local camp = afterRelay()
    assert.is_true(C.chooseBase(camp, "B31").ok)
    local data = C.save(camp)
    local loaded = assert(C.load(U.deepcopy(data)))
    assert.are.equal("B31", C.basement(loaded).chosenBaseId)
    local bad = U.deepcopy(data)
    bad.bases["quarry-03"] = "B99"
    assert.are.same({ nil, "UNSUPPORTED_SAVE" }, { C.load(bad) })
    bad = U.deepcopy(data)
    bad.bases["nowhere-99"] = "B31"
    assert.are.same({ nil, "UNSUPPORTED_SAVE" }, { C.load(bad) })
    -- A record from before the choice has none.
    local old = U.deepcopy(data)
    old.bases = nil
    assert.are.same({}, assert(C.load(old)).bases)
  end)
end)
