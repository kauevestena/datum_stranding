-- The flash drive's clip (domain/clip.lua, specs/watchpost.md#the-video).
local Clip = require("domain.clip")
local json = require("dkjson")

local function read(path)
  local f = assert(io.open(path, "rb"), path)
  local s = f:read("*a")
  f:close()
  return s
end

describe("the flash drive's clip", function()
  local def = json.decode(read("specs/fixtures/watchpost-05.json"))

  it("has the definition's scenes in their order", function()
    local ids = {}
    for _, s in ipairs(Clip.CLIPS.watchpost) do ids[#ids + 1] = s.id end
    assert.same(def.story.videoFrames, ids)
  end)

  it("walks the sheets row by row, one scene after another, and holds the last frame", function()
    local n, seen = 0, {}
    for _, s in ipairs(Clip.CLIPS.watchpost) do
      for k = 0, s.frames - 1 do
        local f = Clip.frame("watchpost", s.id, k / Clip.FPS)
        n = n + 1
        assert.equal(n, f.number)
        local key = f.path .. f.x .. "," .. f.y
        assert.is_nil(seen[key])
        seen[key] = true
        assert.is_true(f.x + Clip.WIDTH <= Clip.COLUMNS * Clip.WIDTH and f.y + Clip.HEIGHT <= Clip.ROWS * Clip.HEIGHT)
      end
    end
    assert.equal(n, Clip.frame("watchpost", "V4", 1000).number)
    assert.same({ number = 66, path = "textures/datum/clip_watchpost_03.jpg", x = 480, y = 540 }, Clip.frame("watchpost", "V2", 0))
    assert.has_error(function() Clip.frame("watchpost", "V9", 0) end)
    assert.has_error(function() Clip.seconds("quarry", "V1") end)
  end)

  it("has every sheet, none left over, and the grain", function()
    local total = 0
    for _, s in ipairs(Clip.CLIPS.watchpost) do total = total + s.frames end
    local sheets = math.ceil(total / (Clip.COLUMNS * Clip.ROWS))
    for k = 1, sheets do assert.equal("\255\216\255", read("content/" .. Clip.sheet("watchpost", k)):sub(1, 3)) end
    assert.is_nil(io.open("content/" .. Clip.sheet("watchpost", sheets + 1), "rb"))
    local png = read("content/" .. Clip.NOISE.path)
    local function u32(at) local a, b, c, d = png:byte(at, at + 3) return ((a * 256 + b) * 256 + c) * 256 + d end
    assert.same({ Clip.NOISE.width, Clip.NOISE.height }, { u32(17), u32(21) })
  end)

  it("leaves time to read each subtitle in both languages", function()
    for _, lang in ipairs({ "en", "pt_BR" }) do
      local yaml = read("content/l10n/DS/" .. lang .. ".yaml")
      for _, s in ipairs(Clip.CLIPS.watchpost) do
        local text = assert(yaml:match("\nstory%.watchpost%.video%." .. s.id .. ': "([^\n]*)"'), lang .. s.id)
        local _, letters = text:gsub("[^\128-\191]", "")
        assert.is_true(Clip.seconds("watchpost", s.id) >= math.max(4, 2.5 + 0.055 * letters), lang .. " " .. s.id)
      end
    end
  end)

  it("is the clip that tools/gen_clip.py draws", function()
    local src = read("tools/gen_clip.py")
    local w, h, fps = src:match("\nW, H, FPS = (%d+), (%d+), (%d+)")
    local cols, rows = src:match("\nCOLS, ROWS = (%d+), (%d+)")
    assert.same({ Clip.WIDTH, Clip.HEIGHT, Clip.FPS, Clip.COLUMNS, Clip.ROWS },
                { tonumber(w), tonumber(h), tonumber(fps), tonumber(cols), tonumber(rows) })
    local scenes = {}
    for id, n in src:match("\nSCENES = (%b())"):gmatch('%("(%w+)", (%d+)%)') do scenes[#scenes + 1] = { id = id, frames = tonumber(n) } end
    assert.same(Clip.CLIPS.watchpost, scenes)
  end)
end)
