local camera = require('openmw.camera')
local interfaces = require('openmw.interfaces')
local self = require('openmw.self')

local updates = 0

local function onUpdate(dt)
    if dt <= 0 or updates >= 12 then
        return
    end
    updates = updates + 1
    if updates == 3 then
        camera.setMode(camera.MODE.ThirdPerson)
    elseif updates == 12 then
        print(('DATUM_PROBE cell=%s thirdPerson=%s controls=%s combat=%s'):format(
            tostring(self.cell), tostring(camera.getMode() == camera.MODE.ThirdPerson),
            type(interfaces.Controls), type(interfaces.Combat)))
    end
end

return { engineHandlers = { onUpdate = onUpdate } }
