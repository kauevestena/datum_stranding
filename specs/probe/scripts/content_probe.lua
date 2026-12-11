-- Test-only player probe (M6.6, N07): a new game on a mission definition that
-- fails its check (tools/omw_probe.sh --broken-content). After a few seconds
-- it reports what the HUD shows: the reason, in the language of the moment,
-- and whether any mission reached the HUD (pending points), then captures it.
local core = require('openmw.core')
local I = require('openmw.interfaces')

local start = nil
local step = 0

return {
  engineHandlers = {
    onFrame = function()
      start = start or core.getRealTime()
      local wait = core.getRealTime() - start
      if step == 0 and wait > 5 then
        step = 1
        local v = I.DatumHud.view()
        print(('DATUM_CONTENT_HUD shown=%s text=%s mission=%s'):format(tostring(v.contentInvalid ~= nil),
          tostring(v.contentInvalid), v.pending ~= '' and 'started' or 'none'))
        print('DATUM_SHOT content-invalid')
      elseif step == 1 and wait > 9 then
        step = 2
        print('DATUM_VIEWS done')
      end
    end,
  },
}
