-- A special mission's video as an animated clip (specs/watchpost.md#the-video):
-- which frame of which sheet shows at a moment. The engine plays no video
-- file for a script, so tools/gen_clip.py packs the frames in sheets, row by
-- row, one scene after another, and the window (scripts/datum/video.lua)
-- shows them in turn. Pure data and rules.
local C = {}

C.FPS = 10
C.WIDTH, C.HEIGHT = 480, 270       -- a frame in its sheet (px)
C.COLUMNS, C.ROWS = 4, 7
C.NOISE = { path = "textures/datum/clip_noise.png", width = 1024, height = 512 }
-- Mission kind -> its scenes, in the order of the definition's videoFrames,
-- each with its frame count: long enough to read its subtitle in both
-- languages (tests/clip_spec.lua).
C.CLIPS = {
  watchpost = { { id = "V1", frames = 65 }, { id = "V2", frames = 80 }, { id = "V3", frames = 55 }, { id = "V4", frames = 105 } },
}

function C.sheet(kind, k) return ("textures/datum/clip_%s_%02d.jpg"):format(kind, k) end

local function scene(kind, id)
  local before = 0
  for _, s in ipairs(C.CLIPS[kind] or {}) do
    if s.id == id then return s, before end
    before = before + s.frames
  end
  error(("no scene %s in the %s clip"):format(tostring(id), tostring(kind)))
end

function C.seconds(kind, id) return scene(kind, id).frames / C.FPS end

-- The frame of a scene `elapsed` seconds into it (its last one after its
-- end): { number (from 1, in the whole clip), path, x, y (px in the sheet) }.
function C.frame(kind, id, elapsed)
  local s, before = scene(kind, id)
  local i = before + math.max(0, math.min(s.frames - 1, math.floor(elapsed * C.FPS + 1e-6)))
  local cell = i % (C.COLUMNS * C.ROWS)
  return { number = i + 1, path = C.sheet(kind, math.floor(i / (C.COLUMNS * C.ROWS)) + 1),
           x = cell % C.COLUMNS * C.WIDTH, y = math.floor(cell / C.COLUMNS) * C.HEIGHT }
end

return C
