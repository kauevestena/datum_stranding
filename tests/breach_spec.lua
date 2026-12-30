-- Mission 9, the breach (specs/breach.md): its definition, the attack's data
-- and rules (domain/attack.lua, C6.8), its creatures' way, its place in the
-- campaign and its texts.
local Sky = require("domain.sky")
local json = require("dkjson")
local V = require("domain.validate")
local S = require("domain.survey")
local M = require("domain.mission")
local P = require("domain.perils")
local BC = require("domain.basechoice")
local At = require("domain.attack")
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

-- Play a definition through to its filed report: base, every point (the
-- attack once the fence falls), submit.
local function complete(def)
  local state = M.new(def)
  local B = def.base.markM
  assert(M.command(state, def, H.cmd(state, "INSTALL"), { X = B }).ok)
  H.run(state, def, def.base.setupSeconds, 30, { X = B })
  for _, p in ipairs(def.points) do
    if p.id == def.attack.gapPointIds[1] then H.surviveAttack(state, def) end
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
    H.near(fence.lengthM, def.attack.breachWidthM, H.M_TOL, "the gap is the breach")
    H.near(fence.worstHMm, 0.7356, 0.002, "gap worst H")
    local v = D.view(state.report, def, "masc", entry().texts)
    assert.are.equal("report.breach.title", v.title.key)
    local closing
    for _, l in ipairs(v.right) do
      if l.key == "story.breach.closing" then closing = l end
    end
    assert.is_table(closing)
  end)

  it("fields no patrols and no snares on any level: its creatures are the attack's, and twelve rounds", function()
    local last, health = 0, {}
    for _, level in ipairs(P.LEVELS) do
      assert.are.same({}, P.population(def, level), level)
      local d = def.encounter.difficulties[level]
      local ant = d.kinds["mutant-ant"]
      assert.are.equal(0, d.traps, level .. " snares")
      -- Easy has creatures of its own here, weaker than Medium's.
      assert.is_true(ant.hitDamage > last, level .. " hits harder")
      last = ant.hitDamage
      health[#health + 1] = ant.creatureHealth
      assert.are.same(ant, d.kinds["winged-mutant"], level)
    end
    assert.are.same({ 25, 50, 75, 75 }, health)
    assert.are.equal(12, def.encounter.pistol.rounds)
    assert.are.equal(0, #def.clues)
  end)
end)

describe("mission 9's attack (data)", function()
  local def
  before_each(function() def = breach() end)

  it("brings down 10 m of the east fence where an 8 m bridge crosses the ravine", function()
    local at = def.attack
    assert.are.equal("breach", at.kind)
    local a, b = at.breachEndsEN[1], at.breachEndsEN[2]
    local fenceE = def.layout.fenceEN[1][1]
    assert.are.equal(fenceE, def.layout.fenceEN[2][1], "the fence runs north to south")
    assert.are.same({ fenceE, fenceE }, { a[1], b[1] }, "the gap is in the fence")
    H.near(S.distH(a, b), 10, H.M_TOL, "gap width")
    H.near(S.distH(at.bridgeM[1], at.bridgeM[2]), 8, H.M_TOL, "bridge length")
    -- The bridge lands outside the fence, facing the gap's middle.
    for _, e in ipairs(at.bridgeM) do assert.is_true(e[1] > fenceE) end
    H.near(at.bridgeM[2][2], (a[2] + b[2]) / 2, H.M_TOL, "the bridge meets the gap")
    -- The gap's posts are the survey points R04 and R05, a metre inside each end.
    assert.are.same({ "R04", "R05" }, at.gapPointIds)
    assert.are.same(at.gapPointIds, def.boundaryLine.pointIds)
    for i, id in ipairs(at.gapPointIds) do
      local m = H.point(def, id).markM
      H.near(m[1], fenceE - 1, H.M_TOL, id .. " inside")
      H.near(m[2], at.breachEndsEN[i][2], H.M_TOL, id .. " at its end")
      -- Measuring them always shows the fallen post.
      assert.is_true(S.distH(m, at.fallenPostM) <= at.sightRadiusM, id .. " sees the post")
    end
    assert.are.equal("THE_BREACH", at.loreId)
  end)

  it("puts forty people in ten houses between the hall and the fence, no child in a group sent to the gap", function()
    local at = def.attack
    local adults, children, sent = 0, 0, 0
    for _, g in ipairs(at.groups) do
      adults, children = adults + g.adults, children + g.children
      if g.toGap then
        sent = sent + g.adults
        assert.are.same({ 0, 0 }, { g.children, g.outSeconds }, g.id)
      end
    end
    assert.are.same({ 10, 29, 11, 9 }, { #at.houses, adults, children, sent })
    assert.are.equal(40, #At.people(def))
    for _, h in ipairs(at.houses) do
      assert.is_true(S.distH(h.doorM, def.clearing.centerM) > def.clearing.penumbraRadiusM, h.id .. " out of the light")
      assert.is_true(h.doorM[1] < def.layout.fenceEN[1][1], h.id .. " inside the fence")
    end
  end)

  it("stands an ammunition box within 25 m of anywhere on the lane and 20 m of every door, three with a kit", function()
    local at = def.attack
    local function nearest(X)
      local best = math.huge
      for _, b in ipairs(at.boxes) do best = math.min(best, S.distH(b.positionM, X)) end
      return best
    end
    local lane = def.layout.laneM
    for i = 1, #lane - 1 do
      for k = 0, 20 do
        local X = { lane[i][1] + (lane[i + 1][1] - lane[i][1]) * k / 20, lane[i][2] + (lane[i + 1][2] - lane[i][2]) * k / 20, 0 }
        -- The lane from the hall's yard to the gap; west of it nobody fights.
        assert.is_true(X[1] < 0 or nearest(X) <= 25, ("%.0f,%.0f"):format(X[1], X[2]))
      end
    end
    for _, h in ipairs(at.houses) do assert.is_true(nearest(h.doorM) <= 20, h.id) end
    local kits = 0
    for _, b in ipairs(at.boxes) do if b.kit then kits = kits + 1 end end
    assert.are.same({ 12, 3, 24 }, { #at.boxes, kits, at.packRounds })
  end)

  it("lasts three minutes on every level, with more creatures and a shorter wait on each", function()
    local at = def.attack
    assert.are.equal(180, at.surviveSeconds)
    local got = {}
    for i, level in ipairs(P.LEVELS) do got[i] = { at.levels[level].maxAlive, at.levels[level].everySeconds } end
    assert.are.same({ { 5, 14 }, { 8, 8 }, { 10, 6 }, { 12, 5 } }, got)
    -- Ants alone on Easy; from Medium the first rush is as it was, ants and a
    -- wasp, and then every kind that comes (C7.4).
    local counts = {}
    for n = 1, 20 do
      assert.are.equal("mutant-ant", At.species(def, "easy", n))
      local species = At.species(def, "medium", n)
      if n <= 4 then assert.are.equal(n == 3 and "winged-mutant" or "mutant-ant", species) end
      for _, level in ipairs({ "hard", "survival" }) do assert.are.equal(species, At.species(def, level, n)) end
      counts[species] = (counts[species] or 0) + 1
    end
    assert.are.same({ ["mutant-ant"] = 8, ["winged-mutant"] = 6, ladybug = 2, termite = 2, bee = 2 }, counts)
    assert.are.same({ 84, 3, 0.5 }, at.beacon.positionM)
    assert.are.equal(6, at.soldiers.count)
  end)

  it("falls once R01 to R03 are accepted, with checkpoints then and at the charged beacon", function()
    local at = def.attack
    assert.are.same({ "R01", "R02", "R03" }, at.afterPointIds)
    assert.are.equal(2, #at.checkpoints)
    assert.are.same({ "BREACH", { "R01", "R02", "R03" } }, { at.checkpoints[1].id, at.checkpoints[1].afterPointIds })
    assert.are.same({ "BEACON", true }, { at.checkpoints[2].id, at.checkpoints[2].charged })
  end)

  it("refuses a definition whose parts do not hold", function()
    local cases = {
      { "attack.breachEndsEN: its ends are not 10 m apart", function(at) at.breachEndsEN[2] = { 140, 16 } end },
      { "attack.bridgeM: its ends are not 8 m apart", function(at) at.bridgeM[1] = { 151, 10, 0.5 } end },
      { "attack.houses[5].doorM: inside the bright ring", function(at) at.houses[5].doorM = { 15, 10, 0 } end },
      { "attack.houses[1]: no ammunition box within 20 m", function(at) at.houses[1].doorM = { 118, 60, 0.8 } end },
      { "attack.groups[2].houseId: unknown house H77", function(at) at.groups[2].houseId = "H77" end },
      { "attack.groups[1]: a child sent to the gap", function(at) at.groups[1].children = 1 end },
      { "attack.groups[4]: more people than attack.people.maxOutside", function(at) at.groups[4].adults = 11 end },
      { "attack.boxes[7]: within reach of the beacon too", function(at) at.boxes[7].positionM = { 81, 3, 0.5 } end },
      { "attack.boxes: none with a first-aid kit", function(at) for _, b in ipairs(at.boxes) do b.kit = nil end end },
      { "attack.afterPointIds: R04 is one of the gap's points", function(at) at.afterPointIds = { "R01", "R04" } end },
      { "attack.checkpoints[2]: expected afterPointIds or charged", function(at) at.checkpoints[2].charged = nil end },
      { "attack.levels.hard.maxAlive", function(at) at.levels.hard.maxAlive = 0 end },
      { "attack.rageAt[2]: expected a rising count", function(at) at.rageAt[2] = 1 end },
      { "attack.surviveSeconds", function(at) at.surviveSeconds = 0 end },
    }
    for _, c in ipairs(cases) do
      local d = breach()
      c[2](d.attack)
      assert.is_truthy(errorsOf(d):find(c[1], 1, true), c[1])
    end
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
    local banned = { "Luan", "genocid", "incurs", "morning", "manhã", "amanhecer", "dawn",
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
      -- name, briefing, ten HUD lines, three of rage, three objectives,
      -- unfinished, report title, people and the Surveyor's line, closing,
      -- lore title and text, four checkpoint labels, 2 report lines on the drive
      assert.are.equal(30, seen, lang .. " mission 9 keys")
      for _, id in ipairs({ "BREACH", "BEACON" }) do
        assert.is_truthy(t["hud.message.checkpointRestored." .. id], lang .. " restore " .. id)
      end
      -- The fallen post carries the drive's inscription, in the lore.
      local dovers = lang == "en" and "Death to the White Dovers" or "Morte às Pombas Brancas"
      assert.is_truthy(t["lore.THE_BREACH.text"]:find(dovers, 1, true), lang .. " inscription")
      -- The debrief counts the people who reached the hall.
      local people = t["report.breach.people"]
      assert.is_truthy(people:find("{saved}", 1, true) and people:find("{total}", 1, true), lang)
    end
  end)
end)

describe("mission 9's attack (C6.8, domain/attack.lua)", function()
  local HUD = require("domain.hud")
  local def
  before_each(function() def = breach() end)

  local YARD, BEACON = { 0, 0, 0 }, nil
  before_each(function() BEACON = def.attack.beacon.positionM end)
  -- A mission set up at B91 on a level, with R01 to R03 accepted: the fence down.
  local function fallen(level)
    local state = M.new(def, { difficulty = level or "medium" })
    local B = def.base.markM
    assert(M.command(state, def, H.cmd(state, "INSTALL"), { X = B }).ok)
    H.run(state, def, def.base.setupSeconds, 30, { X = B })
    for _, id in ipairs({ "R01", "R02", "R03" }) do assert(H.observe(state, def, id).ok, id) end
    return state
  end
  local function step(state, seconds, X, attack)
    return H.run(state, def, seconds, 10, { X = X or YARD, attack = attack })
  end
  local function messages(events)
    local out = {}
    for _, e in ipairs(events) do
      local key = HUD.eventMessage(e)
      if key then out[#out + 1] = key end
    end
    return out
  end
  local function count(events, type_)
    local n = 0
    for _, e in ipairs(events) do if e.type == type_ then n = n + 1 end end
    return n
  end
  local function person(id)
    for _, p in ipairs(At.people(def)) do if p.id == id then return p end end
  end

  it("is there only in a mission with an attack", function()
    assert.is_nil(M.new(require("domain.fixtures.watchpost_05")).attack)
    local at = M.new(def).attack
    assert.are.same({ false, false, false, 0 }, { at.started, at.charged, at.ended, at.clock })
  end)

  it("brings the fence and the lamps down the moment R03 is accepted, with the BREACH checkpoint (BR03)", function()
    local state = M.new(def)
    local B = def.base.markM
    assert(M.command(state, def, H.cmd(state, "INSTALL"), { X = B }).ok)
    H.run(state, def, def.base.setupSeconds, 30, { X = B })
    assert(H.observe(state, def, "R01").ok)
    assert(H.observe(state, def, "R02").ok)
    assert.is_false(state.attack.started)
    assert.is_true(M.protects(state, def, B))
    local X = H.point(def, "R03").markM
    assert(M.command(state, def, H.cmd(state, "OBSERVE"), { X = X }).ok)
    local events = H.run(state, def, Sky.dwellAt(def, "R03"), 30, { X = X })
    assert.is_truthy(H.hasEvent(events, "ATTACK_STARTED"))
    assert.is_truthy(H.hasEvent(events, "CHECKPOINT_CREATED", "checkpoint", "BREACH"))
    assert.are.same({ "hud.state.ACCEPTED", "story.breach.hud.started" }, { messages(events)[1], messages(events)[2] })
    -- The first creatures are on the bridge at once.
    events = step(state, 1, X)
    assert.is_truthy(H.hasEvent(events, "CREATURE_RELEASED"))
  end)

  it("leaves no refuge until the quarter is clear: hit in the yard, unprotected, no save (BR06)", function()
    local state = fallen()
    assert.is_true(M.isProtected(def, YARD))
    assert.is_false(M.protects(state, def, YARD))
    assert.is_false(M.canSave(def, YARD, state))
    assert.are.equal("EXPOSED", HUD.protection(def, YARD, At.dark(state.attack)))
    local dark = At.darkDef(def)
    assert.is_false(M.isProtected(dark, YARD))
    H.surviveAttack(state, def)
    assert.is_true(M.protects(state, def, YARD))
    assert.is_true(M.canSave(def, YARD, state))
  end)

  it("keeps creatures and people within the level's caps, and brings the first rush (BR11)", function()
    for _, level in ipairs(P.LEVELS) do
      local state = fallen(level)
      local L, made = def.attack.levels[level], 0
      for s = 1, 1790 do
        made = made + count(M.update(state, def, { dt = 0.1, X = YARD }), "CREATURE_RELEASED")
        assert.is_true(At.alive(state.attack) <= L.maxAlive, level .. " creatures")
        assert.is_true(At.outside(state.attack) <= def.attack.people.maxOutside, level .. " people")
        if s == 100 then assert.is_true(made >= L.first, level .. " first rush " .. made) end
      end
      assert.is_false(state.attack.charged)
      local events = step(state, 1.2)
      assert.is_truthy(H.hasEvent(events, "BEACON_CHARGED"), level)
      assert.is_truthy(H.hasEvent(events, "CHECKPOINT_CREATED", "checkpoint", "BEACON"), level)
    end
  end)

  it("kills at least seven adults in sight on every level even with a Surveyor who runs in and shoots, and never a child (BR05)", function()
    for _, level in ipairs(P.LEVELS) do
      for _, fights in ipairs({ true, false }) do
        local state = fallen(level)
        -- From R03, where the fall finds them, to the middle of the lane.
        local killed, X = {}, H.point(def, "R03").markM
        X = { X[1], X[2], X[3] }
        for s = 1, 1800 do
          local de, dn = 75 - X[1], 2 - X[2]
          local k = math.min(1, 0.5 / math.max(0.5, math.sqrt(de * de + dn * dn)))
          X = { X[1] + de * k, X[2] + dn * k, 0.5 }
          for _, e in ipairs(M.update(state, def, { dt = 0.1, X = X })) do
            if e.type == "PERSON_KILLED" then
              killed[#killed + 1] = e.personId
              assert.is_true(person(e.personId).adult, e.personId)
              assert.is_true(e.inSight)
            end
            if e.type == "PERSON_CAUGHT" then assert.is_true(person(e.personId).adult) end
          end
          -- A steady hand: one brought down every 2.2 s for each 25 of health.
          if fights and s % math.floor(22 * P.stat(def, level, "mutant-ant", "creatureHealth") / 25) == 0 then
            local best, bestD
            for id, c in pairs(state.attack.creatures) do
              local d = S.distH(c.X, X)
              if d < 35 and (not bestD or d < bestD) then best, bestD = id, d end
            end
            if best then assert(M.command(state, def, H.cmd(state, "BREACH_DOWN", best), { X = X }).ok) end
          end
        end
        assert.is_true(#killed >= 7, level .. " " .. tostring(fights) .. " killed " .. #killed)
        local saved, dead, total = At.count(def, state.attack)
        assert.are.equal(#killed, dead)
        assert.are.equal(40, total)
        for _, p in ipairs(At.people(def)) do
          if not p.adult then assert.are_not.equal("KILLED", (state.attack.people[p.id] or {}).s, p.id) end
        end
        assert.is_true(saved >= 11, level .. " saved " .. saved)
      end
    end
  end)

  it("sends a cockroach late from Medium on, once, and two on Hard and Survival (BE10)", function()
    local want = { easy = {}, medium = { 110 }, hard = { 80, 130 }, survival = { 80, 130 } }
    for _, level in ipairs(P.LEVELS) do
      local state, came, n, kinds = fallen(level), {}, 0, {}
      -- One brought down every 4 s, so that there is room for more.
      for s = 1, 1790 do
        for _, e in ipairs(M.update(state, def, { dt = 0.1, X = YARD })) do
          if e.type == "CREATURE_RELEASED" then
            n = n + 1
            kinds[e.species] = true
            if e.species == "cockroach" then came[#came + 1] = state.attack.clock end
          end
        end
        if s % 40 == 0 then
          local id = next(state.attack.creatures)
          if id then assert(M.command(state, def, H.cmd(state, "BREACH_DOWN", id), { X = YARD }).ok) end
        end
      end
      assert.are.equal(#want[level], #came, level)
      for i, at in ipairs(came) do assert.is_true(at >= want[level][i] and at <= want[level][i] + 20, level .. " " .. at) end
      assert.are.equal(#came, state.attack.late, level)
      assert.are.equal(n, state.attack.made, level)
      assert.are.equal(level ~= "easy", kinds.termite == true, level)
    end
  end)

  it("lets a bee kill one person and die of it (BE05)", function()
    local state = fallen()
    local spent, killedBy = {}, {}
    for _ = 1, 1790 do
      for _, e in ipairs(M.update(state, def, { dt = 0.1, X = YARD })) do
        if e.type == "PERSON_KILLED" then killedBy[e.creatureId] = (killedBy[e.creatureId] or 0) + 1 end
        if e.type == "CREATURE_SPENT" then
          spent[#spent + 1] = e.creatureId
          assert.are.equal(1, killedBy[e.creatureId])
          assert.is_nil(state.attack.creatures[e.creatureId])
        end
      end
      for _, c in pairs(state.attack.creatures) do
        -- Bees alone from here on.
        if state.attack.clock < 1 then c.species = "bee" end
      end
    end
    assert.is_true(#spent >= 1)
  end)

  it("lets a person go when the creature on them is brought down in time", function()
    local state = fallen()
    local caught
    for _ = 1, 300 do
      for _, e in ipairs(M.update(state, def, { dt = 0.1, X = YARD })) do
        if e.type == "PERSON_CAUGHT" then caught = e end
      end
      if caught then break end
    end
    assert.is_table(caught)
    assert.is_true(state.attack.people[caught.personId].held)
    local r = M.command(state, def, H.cmd(state, "BREACH_DOWN", caught.creatureId), { X = YARD })
    assert.is_truthy(H.hasEvent(r.events, "PERSON_FREED", "personId", caught.personId))
    assert.is_truthy(H.hasEvent(r.events, "CREATURE_DEFEATED"))
    assert.is_nil(state.attack.people[caught.personId].held)
    assert.are.equal("OUT", state.attack.people[caught.personId].s)
    assert.is_true(M.command(state, def, H.cmd(state, "BREACH_DOWN", caught.creatureId), { X = YARD }).ignored)
  end)

  it("frees whoever a creature held once it turns on the Surveyor", function()
    local state = fallen()
    local caught
    for _ = 1, 300 do
      caught = H.hasEvent(M.update(state, def, { dt = 0.1, X = YARD }), "PERSON_CAUGHT")
      if caught then break end
    end
    local events = M.update(state, def, { dt = 0.1, X = YARD, attack = { drawn = { [caught.creatureId] = true } } })
    assert.is_truthy(H.hasEvent(events, "PERSON_FREED", "personId", caught.personId))
    local c = state.attack.creatures[caught.creatureId]
    assert.is_nil(c.strike)
    assert.are.equal(caught.personId, c.target, "nearer than a Surveyor in the yard: it may turn back")
    M.update(state, def, { dt = 0.1, X = c.X, attack = { drawn = { [caught.creatureId] = true } } })
    assert.is_nil(c.target, "nobody is nearer than a Surveyor beside it")
  end)

  it("takes the engine's word for where the ones it draws are", function()
    local state = fallen()
    step(state, 3)
    local at = { 60, 2, 0.3 }
    M.update(state, def, { dt = 0.1, X = YARD, attack = { creatures = { C001 = at }, people = { ["G01.1"] = at } } })
    assert.are.same(at, state.attack.creatures.C001.X)
    assert.are.same(at, state.attack.people["G01.1"].X)
  end)

  it("runs everyone home along the lane and in at the hall's door", function()
    for _, h in ipairs(def.attack.houses) do
      local X, there = { h.doorM[1], h.doorM[2], h.doorM[3] }, false
      for _ = 1, 4000 do
        local g = At.wayHome(def, X, 0.7)
        local d = S.distH(X, g)
        local k = math.min(1, 0.1 / math.max(d, 1e-9))
        X = { X[1] + (g[1] - X[1]) * k, X[2] + (g[2] - X[2]) * k, 0 }
        if S.distH(X, def.attack.hall.insideM) <= def.attack.hall.reachM then there = true break end
      end
      assert.is_true(there, h.id)
    end
  end)

  it("says the rage once each, at the first, eighth and fifteenth killed in sight (BR13)", function()
    local state = fallen("hard")
    local lines = {}
    -- The Surveyor stands far off in the lane's west and does nothing.
    for _ = 1, 1700 do
      for _, e in ipairs(M.update(state, def, { dt = 0.1, X = { 60, -10, 0.3 } })) do
        if e.type == "RAGE" then
          lines[#lines + 1] = { HUD.eventMessage(e), state.attack.seen }
          lines[#lines][2] = state.attack.seen
        end
      end
    end
    assert.are.same({ { "story.breach.rage.1", 1 }, { "story.breach.rage.2", 8 }, { "story.breach.rage.3", 15 } }, lines)
    -- Not again after a restore.
    M.update(state, def, { dt = 0.1, X = YARD, incapacitated = true })
    assert.is_falsy(H.hasEvent(step(state, 60, { 60, -10, 0.3 }), "RAGE"))
  end)

  it("fills the pack at a box every time, and dresses wounds at a kit again after 45 s (BR11)", function()
    local state = fallen()
    local X = def.attack.boxes[7].positionM
    assert.are.same({ "OPEN_BOX", "X07" }, { M.surveyAction(state, def, X) })
    local r = M.command(state, def, H.cmd(state, "OPEN_BOX", "X07"), { X = X })
    assert.is_true(r.ok)
    assert.are.same({ 24, 30 }, { r.events[1].rounds, r.events[1].health })
    assert.are.equal(24, state.player.ammo)
    assert.are.same({ "hud.message.boxKit" }, messages(r.events))
    step(state, 44, X)
    r = M.command(state, def, H.cmd(state, "OPEN_BOX", "X07"), { X = X })
    assert.is_nil(r.events[1].health)
    assert.are.same({ "hud.message.box" }, messages(r.events))
    step(state, 1.5, X)
    assert.are.equal(30, M.command(state, def, H.cmd(state, "OPEN_BOX", "X07"), { X = X }).events[1].health)
    assert.are.equal("NO_TARGET", M.command(state, def, H.cmd(state, "OPEN_BOX", "X01"), { X = X }).reason)
  end)

  it("shows the beacon charging, then what to do, and waits with the gap and the report (BR12)", function()
    local state = fallen()
    step(state, 60)
    local bar = HUD.progress(state, def)
    assert.are.same({ "charge", 180 }, { bar.kind, bar.total })
    assert.is_true(math.abs(bar.left - 120) <= 1)
    assert.are.equal("story.breach.objective.survive", (HUD.pending(state, def)))
    assert.are.same({ "LIGHT_BEACON", "BEACON" }, { M.surveyAction(state, def, BEACON) })
    local r = M.command(state, def, H.cmd(state, "LIGHT_BEACON"), { X = BEACON })
    assert.are.equal("BEACON_CHARGING", r.reason)
    assert.are.equal("story.breach.hud.charging", (HUD.commandMessage(def, r)))
    r = H.observe(state, def, "R04")
    assert.are.same({ false, "ATTACK_UNFINISHED" }, { r.ok, r.reason })
    assert.are.equal("story.breach.unfinished", (HUD.commandMessage(def, r)))
    step(state, 125)
    assert.are.equal("story.breach.objective.light", (HUD.pending(state, def)))
    -- A hit interrupts it, and so does walking away.
    assert.is_true(M.command(state, def, H.cmd(state, "LIGHT_BEACON"), { X = BEACON }).ok)
    assert.are.equal("beacon", HUD.progress(state, def).kind)
    local events = M.update(state, def, { dt = 0.1, X = BEACON, damaged = true })
    assert.are.equal("DAMAGE", H.hasEvent(events, "BEACON_INTERRUPTED").cause)
    assert.is_true(M.command(state, def, H.cmd(state, "LIGHT_BEACON"), { X = BEACON }).ok)
    assert.are.equal("LEFT_REACH", H.hasEvent(step(state, 0.1), "BEACON_INTERRUPTED").cause)
    assert.is_false(state.attack.lit)
    assert.is_true(M.command(state, def, H.cmd(state, "LIGHT_BEACON"), { X = BEACON }).ok)
    assert.is_truthy(H.hasEvent(step(state, 2.1, BEACON), "BEACON_LIT"))
    assert.are.equal("story.breach.objective.clear", (HUD.pending(state, def)))
  end)

  it("sends the soldiers down the lane, who leave no creature within about 40 s, and nobody new comes (BR12)", function()
    for _, level in ipairs(P.LEVELS) do
      local state = fallen(level)
      step(state, 181, BEACON)
      assert.is_true(At.alive(state.attack) > 0, level)
      assert(M.command(state, def, H.cmd(state, "LIGHT_BEACON"), { X = BEACON }).ok)
      step(state, 2.1, BEACON)
      local events = step(state, 10.2, BEACON)
      assert.is_truthy(H.hasEvent(events, "SOLDIERS_CAME", "count", 6), level)
      assert.is_falsy(H.hasEvent(events, "CREATURE_RELEASED"), level)
      local t = 0
      while At.alive(state.attack) > 0 and t < 60 do
        assert.is_falsy(H.hasEvent(step(state, 0.5, BEACON), "CREATURE_RELEASED"))
        t = t + 0.5
      end
      assert.is_true(t <= 32, level .. " clear after " .. t)
      events = step(state, 80, BEACON)
      local ended = H.hasEvent(events, "ATTACK_ENDED")
      assert.is_true(ended ~= nil or state.attack.ended, level)
      local saved, killed, total = At.count(def, state.attack)
      assert.are.same({ 40, 40 }, { total, saved + killed })
    end
  end)

  it("ends with the gap to mark, the post to read and the count in the report (BR04, BR08, BR09)", function()
    local state = fallen()
    H.surviveAttack(state, def)
    assert.is_nil(HUD.progress(state, def))
    assert.is_falsy(state.attack.sighted, "not read during the attack")
    local events = step(state, 0.1, H.point(def, "R04").markM)
    assert.are.same({ "story.breach.hud.sighted" }, messages(events))
    assert.is_falsy(H.hasEvent(step(state, 0.1, def.attack.fallenPostM), "BREACH_SIGHTED"))
    assert(H.observe(state, def, "R04").ok)
    assert(H.observe(state, def, "R05").ok)
    assert(M.command(state, def, H.cmd(state, "SUBMIT"), { X = def.base.markM }).ok)
    local saved, killed = At.count(def, state.attack)
    assert.are.same({ saved = saved, killed = killed, total = 40, ended = true, loreId = "THE_BREACH" }, state.report.attack)
    local v = D.view(state.report, def, "fem", entry().texts)
    local people, rage
    for _, l in ipairs(v.left) do if l.key == "report.breach.people" then people = l end end
    for _, l in ipairs(v.right) do if l.key == "report.breach.rage" then rage = l end end
    assert.are.same({ saved = saved, total = 40 }, people.args)
    assert.is_table(rage, "the Surveyor's own last line")
  end)

  it("starts again from the fall at BREACH, and from the charged beacon at BEACON (BR07)", function()
    local state = fallen()
    step(state, 90)
    local events = M.update(state, def, { dt = 0.1, X = YARD, incapacitated = true })
    assert.is_truthy(H.hasEvent(events, "CHECKPOINT_RESTORED", "checkpoint", "BREACH"))
    local reset = H.hasEvent(events, "ATTACK_RESET")
    assert.is_true(#reset.creatureIds > 0)
    local at = state.attack
    assert.is_true(at.started)
    assert.is_true(at.clock <= 0.2)
    assert.are.same({ 0, 0, 40 }, { At.count(def, at) })
    assert.is_truthy(state.observations.R03, "the corners kept")
    -- New creatures never take an old one's name.
    local first = H.hasEvent(step(state, 3), "CREATURE_RELEASED")
    for _, id in ipairs(reset.creatureIds) do assert.are_not.equal(id, first.creatureId) end
    step(state, 180)
    assert.are.equal("BEACON", state.checkpointName)
    local saved, killed = At.count(def, at)
    step(state, 20)
    events = M.update(state, def, { dt = 0.1, X = YARD, incapacitated = true })
    assert.is_truthy(H.hasEvent(events, "CHECKPOINT_RESTORED", "checkpoint", "BEACON"))
    assert.is_true(at.charged)
    local s2, k2 = At.count(def, at)
    assert.is_true(s2 >= saved and s2 - saved <= 2 and k2 >= killed and k2 - killed <= 1)
    assert.are.equal("hud.message.checkpointRestored.BEACON", (HUD.eventMessage({ type = "CHECKPOINT_RESTORED", checkpoint = "BEACON" })))
    assert.is_truthy(H.hasEvent(step(state, 5), "CREATURE_RELEASED"))
  end)

  it("keeps its result over a knockout once it is over", function()
    local state = fallen()
    H.surviveAttack(state, def)
    local saved, killed = At.count(def, state.attack)
    M.update(state, def, { dt = 0.1, X = YARD, incapacitated = true })
    assert.is_true(state.attack.ended)
    assert.are.same({ saved, killed, 40 }, { At.count(def, state.attack) })
  end)

  it("goes on after a save and a load in the middle", function()
    local state = fallen()
    step(state, 40)
    local loaded = assert(M.load(def, json.decode(json.encode(M.save(state)))))
    local ok, why = H.deepEqual(json.decode(json.encode(state.attack)), json.decode(json.encode(loaded.attack)))
    assert.is_true(ok, why)
    H.surviveAttack(loaded, def)
    assert.is_true(loaded.attack.ended)
  end)

  it("takes over a save from before the attack: the fall again, or over with the gap marked", function()
    local state = fallen()
    local old = M.save(state)
    old.attack, old.checkpoint.attack = nil, nil
    old.rescue = { started = true, ended = false, households = {}, sighted = true }
    old.checkpointName = "HALF"
    local loaded = assert(M.load(def, old))
    assert.are.same({ true, false }, { loaded.attack.started, loaded.attack.ended })
    assert.are.equal("BREACH", loaded.checkpointName)
    H.surviveAttack(loaded, def)
    old.rescue.ended = true
    loaded = assert(M.load(def, old))
    assert.is_true(loaded.attack.ended)
    assert(H.observe(loaded, def, "R04").ok)
  end)
end)

describe("mission 9's creatures and their way (C5.4a, C6.8)", function()
  local Cr = require("domain.creature")
  local def
  before_each(function() def = breach() end)

  local function door(id)
    for _, h in ipairs(def.attack.houses) do if h.id == id then return h.doorM end end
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
    local a, b = def.attack.breachEndsEN[1][2], def.attack.breachEndsEN[2][2]
    local bad = {}
    for i = 2, #path do
      local p, q = path[i - 1], path[i]
      if (p[1] - fenceE) * (q[1] - fenceE) < 0 then
        local n = p[2] + (q[2] - p[2]) * (fenceE - p[1]) / (q[1] - p[1])
        if n < a or n > b then bad[#bad + 1] = ("fence at n=%.1f"):format(n) end
      end
      if q[1] > 143.5 and q[1] < 148.5 and math.abs(q[2] - def.attack.bridgeM[1][2]) > 1.5 then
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
            assert.is_true(math.abs(q[2] - def.attack.bridgeM[1][2]) <= 0.9, ("%.1f,%.1f from %.1f,%.1f"):format(q[1], q[2], e, n))
          end
        end
      end
    end
  end)

  it("brings a creature over the bridge and through the gap to every door, never over the ravine or the fence", function()
    for _, h in ipairs(def.attack.houses) do
      local path, arrived = walk(def.attack.bridgeM[1], h.doorM)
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
      for _, h in ipairs(def.attack.houses) do
        local path, arrived = walk(h.doorM, node)
        assert.is_true(arrived, h.id)
        assert.are.same({}, crossings(path), h.id)
      end
    end
  end)

  it("runs at the person it is after, and turns on the Surveyor only up close or when hurt", function()
    local st = Cr.newRaider(def, "C001")
    assert.are.equal("raid", st.mode)
    local far, prey = { 20, -60, 0 }, door("H91")
    local cmd = Cr.step(def, "medium", st, { X = def.attack.bridgeM[1], heading = 270, player = far, clear = false,
      target = prey }, 0.1)
    assert.are.same(def.attack.bridgeM[2], cmd.goal, "first along the bridge")
    assert.are.equal(4.6, cmd.speed)
    -- Inside the quarter it goes past a Surveyor in plain sight.
    local X = { 120, 20, 1 }
    cmd = Cr.step(def, "medium", st, { X = X, heading = 0, player = { 120, 30, 1 }, clear = true, target = prey }, 0.1)
    assert.is_nil(cmd.sighted)
    assert.are.equal("raid", st.mode)
    -- On someone, it stands.
    cmd = Cr.step(def, "medium", st, { X = X, heading = 0, player = far, clear = false, busy = true }, 0.1)
    assert.is_nil(cmd.goal)
    -- Within drawM it turns on the Surveyor.
    cmd = Cr.step(def, "medium", st, { X = X, heading = 0, player = { 120, 25, 1 }, clear = true, target = prey }, 0.1)
    assert.is_true(cmd.sighted)
    assert.are.equal("pursue", st.mode)
    -- Out of sight: it runs on, searches for a moment, then raids again.
    for _ = 1, 100 do
      Cr.step(def, "medium", st, { X = { 120, 25, 1 }, heading = 180, player = far, clear = false, target = prey }, 0.1)
    end
    assert.are.equal("raid", st.mode)
    -- A blow draws it from anywhere.
    Cr.step(def, "medium", st, { X = X, heading = 0, player = { 100, 20, 1 }, clear = true, hurt = true, target = prey }, 0.1)
    assert.are.equal("pursue", st.mode)
    -- Hit a moment ago, it stays on them; then it turns back to a person nearer than they are.
    local grudge = def.attack.creatures.grudgeSeconds
    local after = { X = X, heading = 180, player = { 100, 20, 1 }, clear = true, target = prey }
    for _ = 1, grudge * 10 - 2 do Cr.step(def, "medium", st, after, 0.1) end
    assert.are.equal("pursue", st.mode)
    for _ = 1, 4 do Cr.step(def, "medium", st, after, 0.1) end
    assert.are.equal("raid", st.mode)
    -- Not while they stand close, nor with nobody nearer.
    Cr.step(def, "medium", st, { X = X, heading = 0, player = { 120, 25, 1 }, clear = true, target = prey }, 0.1)
    for _ = 1, grudge * 10 + 5 do
      Cr.step(def, "medium", st, { X = X, heading = 0, player = { 120, 25, 1 }, clear = true, target = prey }, 0.1)
      assert.are_not.equal("raid", st.mode)
    end
    for _ = 1, 20 do Cr.step(def, "medium", st, { X = X, heading = 0, player = { 100, 20, 1 }, clear = true }, 0.1) end
    assert.are.equal("pursue", st.mode)
    -- With nobody to go for, it heads for the Surveyor.
    st = Cr.newRaider(def, "C002")
    cmd = Cr.step(def, "medium", st, { X = X, heading = 180, player = far, clear = false }, 0.1)
    assert.are.same(far, { cmd.goal[1], cmd.goal[2], cmd.goal[3] })
    -- Without an attack the way is the goal.
    local relay = require("domain.fixtures.relay_01")
    assert.are.same({ 500, 0, 0 }, Cr.breachWay(relay, { -500, 0, 0 }, { 500, 0, 0 }))
  end)
end)
