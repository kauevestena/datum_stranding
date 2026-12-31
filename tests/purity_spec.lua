-- Implementation constraints: no engine packages, no hidden state, no
-- nondeterministic sources, Lua 5.1 subset.
local MODULES = { "domain.util", "domain.timer", "domain.clip", "domain.survey", "domain.perils", "domain.mission", "domain.validate", "domain.creature", "domain.harmless", "domain.field", "domain.hud", "domain.journal", "domain.plan", "domain.teaching", "domain.campaign", "domain.music" }

local function source(mod)
  local f = assert(io.open(mod:gsub("%.", "/") .. ".lua", "rb"))
  local s = f:read("*a")
  f:close()
  return s
end

describe("domain purity", function()
  it("never requires openmw or uses forbidden facilities", function()
    for _, mod in ipairs(MODULES) do
      local s = source(mod)
      for _, banned in ipairs({ "openmw", "math.random", "os.time", "os.clock", "goto ", "bit." }) do
        assert.is_falsy(s:find(banned, 1, true), mod .. " uses " .. banned)
      end
    end
  end)

  it("creates no globals when loaded", function()
    local before = {}
    for k in pairs(_G) do before[k] = true end
    for _, mod in ipairs(MODULES) do
      package.loaded[mod] = nil
      require(mod)
    end
    for k in pairs(_G) do
      assert.is_true(before[k] ~= nil, "new global: " .. tostring(k))
    end
  end)
end)
