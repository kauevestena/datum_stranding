-- ENU <-> engine transform, with the axes and scale measured in M0a.
package.path = "./content/?.lua;" .. package.path
local E = require("scripts.datum.enu")

describe("ENU transform", function()
  local origin = { 1000, -2000, 50 }

  it("maps east, north and up to +X, +Y and +Z at OpenMW's metre", function()
    local p = E.toEngine(origin, { 20, 0, 0 })
    assert.is_true(math.abs(p[1] - origin[1] - 20 * 69.99125109) < 1e-9)
    assert.are.same({ origin[2], origin[3] }, { p[2], p[3] })
    p = E.toEngine(origin, { 0, 20, 0 })
    assert.is_true(p[2] > origin[2])
    p = E.toEngine(origin, { 0, 0, 20 })
    assert.is_true(p[3] > origin[3])
  end)

  it("round-trips within 1e-9 m", function()
    local enu = { 150, 120, 10 }
    local back = E.toEnu(origin, E.toEngine(origin, enu))
    for k = 1, 3 do assert.is_true(math.abs(back[k] - enu[k]) < 1e-9) end
  end)

  it("gives bearings clockwise from north", function()
    assert.are.equal(0, E.bearing(0, 1))
    assert.are.equal(90, E.bearing(1, 0))
    assert.are.equal(180, E.bearing(0, -1))
    assert.are.equal(270, E.bearing(-1, 0))
  end)

  it("needs no engine package", function()
    local f = assert(io.open("content/scripts/datum/enu.lua"))
    local src = f:read("*a")
    f:close()
    assert.is_falsy(src:find("require%s*%(?%s*['\"]openmw"))
  end)
end)
