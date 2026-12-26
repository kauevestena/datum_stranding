-- The soundtrack's cues (domain/music.lua, specs/soundtrack.md).
local Mu = require("domain.music")

local function cue(facts, ms, dt) return Mu.step(ms or Mu.new(), facts, dt or 0.1) end

describe("the soundtrack's cues", function()
  it("follow the place: the field, the refuge, the basement and the end", function()
    assert.equal("field", cue({}))
    assert.equal("refuge", cue({ refuge = true }))
    assert.equal("basement", cue({ basement = true, refuge = true }))
    assert.equal("credits", cue({ finale = true, duel = { came = true, down = true, kneeled = true } }))
  end)

  it("hold the pursuit a few seconds after the last creature gives up", function()
    local ms = Mu.new()
    assert.equal("pursuit", cue({ hunted = true }, ms))
    assert.equal("pursuit", cue({}, ms, Mu.PURSUIT_HOLD_S - 0.5))
    assert.equal("field", cue({}, ms, 0.6))
  end)

  it("follow the Surveyor over the refuge's edge once they settle", function()
    local ms = Mu.new()
    assert.equal("refuge", cue({ refuge = true }, ms))
    for _ = 1, 20 do   -- along the edge, in and out
      assert.equal("refuge", cue({}, ms, Mu.EDGE_S - 0.5))
      assert.equal("refuge", cue({ refuge = true }, ms, 1))
    end
    assert.equal("refuge", cue({}, ms, Mu.EDGE_S - 0.5))
    assert.equal("field", cue({}, ms, 0.6))
    -- After a pursuit, or a restore, the place's music comes at once.
    cue({ hunted = true }, ms)
    assert.equal("refuge", cue({ refuge = true }, ms, Mu.PURSUIT_HOLD_S + 0.1))
    assert.equal("field", cue({ restored = true }, ms))
  end)

  it("drop the pursuit at once when a checkpoint is restored", function()
    local ms = Mu.new()
    cue({ hunted = true }, ms)
    assert.equal("refuge", cue({ refuge = true, restored = true }, ms))
    assert.equal("refuge", cue({ refuge = true }, ms))
  end)

  it("count only a creature that has seen the Surveyor", function()
    for _, mode in ipairs({ "pursue", "attack" }) do assert.is_true(Mu.hunts(mode)) end
    for _, mode in ipairs({ "patrol", "investigate", "search", "retreat", "leave", "raid" }) do
      assert.is_false(Mu.hunts(mode), mode)
    end
  end)

  it("tell nothing of the spoof, stop at the jam and return with Kauê", function()
    assert.equal("field", cue({ duel = { spoofed = true } }))
    assert.is_nil(cue({ duel = { jamStarted = true } }))
    assert.equal("kaue", cue({ duel = { jamStarted = true, came = true } }))
    assert.equal("kaue", cue({ duel = { jamStarted = true, came = true, broken = true } }))
    assert.is_nil(cue({ duel = { came = true, down = true } }))
    assert.equal("account", cue({ duel = { came = true, down = true, kneeled = true } }))
  end)

  it("keep the breach's music through its pursuits, only while it lasts", function()
    assert.equal("field", cue({ attack = {} }))
    assert.equal("breach", cue({ hunted = true, attack = { started = true } }))
    -- The dead lie by the lane: no music until the report is filed.
    assert.is_nil(cue({ refuge = true, attack = { started = true, ended = true } }))
    assert.equal("refuge", cue({ refuge = true, reported = true, attack = { started = true, ended = true } }))
  end)

  it("have a file for each piece, both versions of three", function()
    local function exists(path)
      local f = io.open("content/" .. path, "rb")
      if not f then return false end
      assert.equal("OggS", f:read(4), path)
      f:close()
      return true
    end
    for id, pieces in pairs(Mu.PIECES) do assert.equal(#pieces, #Mu.versions(id, exists), id) end
    for _, id in ipairs({ "title", "field", "pursuit" }) do assert.equal(2, #Mu.PIECES[id], id) end
  end)

  it("play the main version first, then the versions in turn", function()
    local all = function() return true end
    assert.same({ "music/datum/casca.ogg", "music/datum/casca_first.ogg" }, Mu.versions("pursuit", all))
    assert.same({}, Mu.versions("pursuit", function() return false end))
    assert.same({}, Mu.versions(nil, all))
    -- Cut short, the same again; heard, or over, the next.
    assert.equal(1, Mu.nextTurn(1, 2, Mu.TURN_S - 1, false))
    assert.equal(2, Mu.nextTurn(1, 2, Mu.TURN_S, false))
    assert.equal(1, Mu.nextTurn(2, 2, 3, true))
    assert.equal(1, Mu.nextTurn(1, 1, 200, true))
  end)

  it("give every piece one cue, and every cue a piece", function()
    local seen = {}
    for id, pieces in pairs(Mu.PIECES) do
      assert.is_true(#pieces >= 1, id)
      for _, piece in ipairs(pieces) do
        assert.is_nil(seen[piece])
        seen[piece] = true
      end
      assert.is_true(Mu.fade(id) >= 0)
    end
  end)
end)

-- The player itself (content/scripts/datum/musicplayer.lua), on an engine
-- that only keeps time and what it was asked to play.
describe("the soundtrack's player", function()
  local now, on, log, Player
  local NAMES = { "openmw.ambient", "openmw.core", "openmw.vfs" }

  before_each(function()
    now, on, log = 0, false, {}
    package.loaded["openmw.ambient"] = {
      streamMusic = function(path) on = true log[#log + 1] = path:match("([%w_]+)%.ogg") end,
      stopMusic = function() on = false log[#log + 1] = "-" end,
      isMusicPlaying = function() return on end,
    }
    package.loaded["openmw.core"] = { getRealTime = function() return now end }
    package.loaded["openmw.vfs"] = { fileExists = function(path) return not path:find("refugio") end }
    local chunk = assert(loadfile("content/scripts/datum/musicplayer.lua"))
    setfenv(chunk, setmetatable({ print = function() end }, { __index = _G }))
    Player = chunk()
  end)
  after_each(function() for _, name in ipairs(NAMES) do package.loaded[name] = nil end end)

  local function run(cue, seconds)
    for _ = 1, seconds * 10 do now = now + 0.1 Player.frame(cue) end
  end

  it("gives the next pursuit the other version once one has been heard", function()
    run("pursuit", 8)
    run("refuge", 5)      -- no file: silence
    run("pursuit", 30)    -- the first was cut short: the main one again
    run("refuge", 5)
    run("pursuit", 30)
    run("refuge", 5)
    run("pursuit", 5)
    assert.equal("casca - casca - casca_first - casca", table.concat(log, " "))
  end)

  it("goes on to the other version when a piece ends, after its rest", function()
    run("title", 100)
    on = false
    run("title", 1)
    assert.equal("crepusculo crepusculo_first", table.concat(log, " "))
    run("field", 60)
    on = false
    run("field", Mu.REST_S.field - 1)
    assert.equal("nevoa", log[#log])
    run("field", 2)
    assert.equal("nevoa_first", log[#log])
  end)
end)
