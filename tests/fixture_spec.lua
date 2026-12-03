local json = require("dkjson")
local V = require("domain.validate")
local H = require("tests.helpers")

describe("mission fixture", function()
  it("generated Lua table equals the JSON source exactly", function()
    local f = assert(io.open("specs/fixtures/relay-01.json", "rb"))
    local decoded = json.decode(f:read("*a"))
    f:close()
    local ok, why = H.deepEqual(decoded, require("domain.fixtures.relay_01"))
    assert.is_true(ok, why)
  end)

  it("passes content validation", function()
    local ok, errs = V.validate(H.def())
    assert.is_true(ok, errs and table.concat(errs, "\n"))
  end)

  local function expectError(mutate, fragment)
    local def = H.def()
    mutate(def)
    local ok, errs = V.validate(def)
    assert.is_false(ok)
    local joined = table.concat(errs, "\n")
    assert.is_truthy(joined:find(fragment, 1, true), "missing '" .. fragment .. "' in:\n" .. joined)
  end

  it("rejects invalid content before play, naming the field", function()
    expectError(function(d) d.obstructedPatch.pointId = "P09" end, "obstructedPatch.pointId")
    expectError(function(d) d.points[1].markM = { 0, 0 / 0, 0 } end, "points[1].markM")
    expectError(function(d) d.base.setupRadiusM = -1 end, "base.setupRadiusM")
    expectError(function(d) d.points[2].coverClass = 3 end, "points[2].coverClass")
    expectError(function(d) d.points[2].id = "P01" end, "points[2].id")
    expectError(function(d) d.boundaryLine.pointIds[2] = "P99" end, "boundaryLine.pointIds[2]")
    expectError(function(d) d.encounter.difficulties.extreme = { creatures = 0 } end, "difficulties.extreme")
    expectError(function(d) d.encounter.difficulties.medium.creatures = 3 end, "difficulties.medium.creatures")
    expectError(function(d) d.layout.trapSites[1].centerM = { 31, 41, 0 } end, "trapSites.T01: too close to a survey mark")
    expectError(function(d) d.layout.patrols[1].nodesM[1] = { 10, 0, 0 } end, "inside the bright ring")
    expectError(function(d) d.clues[1].positionM = { 30, 40, 0 } end, "clues.K01")
  end)

  it("N07: a changed correction radius and cover region change only coverage and quality", function()
    local S = require("domain.survey")
    local base = H.def()
    local changed = H.def()
    changed.base.rangeM = 160
    changed.coverRegions[1].coverClass = 2
    assert.is_true((V.validate(changed)))
    local X = { 150, 120, 10 }
    local bases = function(d) return { { id = "B01", markM = d.base.markM, rangeM = d.base.rangeM, active = true } } end
    assert.are.equal("USABLE", S.grade(bases(base), X, S.regionCover(base, X), base.quality).status)
    assert.are.equal("OUT_OF_RANGE", S.grade(bases(changed), X, S.regionCover(changed, X), changed.quality).status)
    local Y = { 90, 120, 0 }
    assert.are.equal(1, S.regionCover(base, Y))
    assert.are.equal(2, S.regionCover(changed, Y))
  end)
end)
