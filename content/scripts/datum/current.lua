-- The mission definition the engine runs (C1.3b, specs/measurement-tutorial.md).
-- Pure Lua: no openmw.* requires.
--
-- Every script keeps a module-level `def` and replaces it when the mission
-- changes. The mission coordinator (scripts/datum/mission.lua) starts a
-- mission and sends DatumMissionSet { missionId } to the global scripts and
-- the player; the encounter director gives each ant its mission. Each script
-- keeps the mission id in its own save, so a load restores it before the
-- first frame. A script's top-level code runs again on every load
-- (specs/openmw.md#c13b-mission-loading-15-december-2026), so it starts on
-- the default mission and onLoad moves it to the saved one. A save without a
-- mission id is Relay Valley's, from before the campaign (C.SAVE_DEFAULT).
local Campaign = require('domain.campaign')

local C = {}

-- The mission a new game starts in: mission 1 in the game, Relay Valley in
-- the standalone slice's probes (scripts/datum/start.lua, specs/basement.md).
C.DEFAULT = require('scripts.datum.start')

-- The definition of a built mission, or nil for an unknown id.
function C.load(id)
  for _, m in ipairs(Campaign.MISSIONS) do
    if m.id == id then return require('domain.fixtures.' .. m.fixture) end
  end
  return nil
end

function C.default() return C.load(C.DEFAULT) end

C.SAVE_DEFAULT = 'relay-01'

-- The definition named by saved data ({ missionId = ... }); a save without
-- one predates mission loading and is Relay Valley's; a new game's (nil
-- data) is the default.
function C.fromSave(data)
  if type(data) ~= 'table' then return C.default() end
  return (data.missionId and C.load(data.missionId)) or C.load(C.SAVE_DEFAULT)
end

-- The campaign entry of a mission id (its name and briefing keys), or nil.
function C.entry(id)
  for _, m in ipairs(Campaign.MISSIONS) do
    if m.id == id then return m end
  end
  return nil
end

return C
