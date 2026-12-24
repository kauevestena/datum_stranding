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
    assert.equal("field", cue({ rescue = {} }))
    assert.equal("breach", cue({ hunted = true, rescue = { started = true } }))
    assert.equal("refuge", cue({ refuge = true, rescue = { started = true, ended = true } }))
  end)

  it("have a file for each piece the owner has approved", function()
    for _, id in ipairs({ "title", "field", "pursuit" }) do
      local f = io.open("content/" .. Mu.path(id), "rb")
      assert.is_truthy(f, id)
      assert.equal("OggS", f:read(4))
      f:close()
    end
  end)

  it("give every cue one piece in the game's music folder", function()
    local seen = {}
    for id, piece in pairs(Mu.PIECES) do
      assert.is_nil(seen[piece])
      seen[piece] = true
      assert.equal("music/datum/" .. piece .. ".ogg", Mu.path(id))
      assert.is_true(Mu.fade(id) >= 0)
    end
    assert.is_nil(Mu.path(nil))
  end)
end)
