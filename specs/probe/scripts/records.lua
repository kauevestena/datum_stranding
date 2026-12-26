-- C6.6 (MS11, MS12): puts the station's records together in the journal, as
-- a player does, for quarry.lua (in the field, by keys) and
-- campaign_probe.lua (in the basement, by clicks). The journal pauses the
-- game, so it runs on the real clock, from the probe's onFrame.
local core = require('openmw.core')
local self = require('openmw.self')
local interfaces = require('openmw.interfaces')

local R = { done = false, fails = {} }
local steps, at, stepped, since = nil, 1, nil, 0

local function view() return interfaces.DatumJournal.view() end
local function placed(v)
  local out = {}
  for i = 1, 3 do out[i] = v.puzzle and v.puzzle.placed[i] or '-' end
  return table.concat(out, ',')
end
local function has(list, id)
  for _, x in ipairs(list) do if x == id then return true end end
  return false
end
R.has = has

-- Opens the journal at `entry`, gives S71, S73, S72 (the first right), takes
-- a card back, then gives the right order, reads what they mean and closes.
-- `mark` names the captures; `solvedKeys` is the entry's text afterwards.
function R.start(entry, solvedKeys, mark, clicks)
  R.done, R.fails, at, stepped = false, {}, 1, nil
  local function press(n)
    if clicks then
      -- Card n's middle (journal.lua: the window 900 by 580, centred on 1280 by 720).
      print(('DATUM_CLICK %d 220'):format(190 + 20 + (n - 1) * 300 + 140 - 10 * (n - 1)))
    else
      print('DATUM_KEY ' .. n)
    end
  end
  local function shot(name) if mark then print('DATUM_SHOT ' .. mark .. '-' .. name) end end
  steps = {
    { 'opened', function() self:sendEvent('DatumJournalOpen', { entry = entry }) end,
      function(v) return v.open and v.selected == entry and has(v.offered, entry) and not v.puzzle end, 'offer' },
    { 'window', function() print('DATUM_KEY space') end,
      function(v) return v.puzzle and table.concat(v.puzzle.cards, ',') == 'S73,S71,S72' and placed(v) == '-,-,-' end, 'cards' },
    { 'first', function() press(2) end, function(v) return placed(v) == 'S71,-,-' end },
    { 'second', function() press(1) end, function(v) return placed(v) == 'S71,S73,-' end },
    { 'wrong', function() press(3) end, function(v) return placed(v) == 'S71,-,-' and v.puzzle.hint == 'S72' end, 'hint' },
    { 'again', function() press(1) end, function(v) return placed(v) == 'S71,S73,-' and v.puzzle.hint == nil end },
    { 'back', function() print('DATUM_KEY BackSpace') end, function(v) return placed(v) == 'S71,-,-' end },
    { 'third', function() press(3) end, function(v) return placed(v) == 'S71,S72,-' end },
    { 'solved', function() press(1) end, function(v) return v.puzzle and v.puzzle.solved and placed(v) == 'S71,S72,S73' end, 'solved' },
    { 'entry', function() print('DATUM_KEY space') end,
      function(v) return v.open and not v.puzzle and #v.offered == 0 and table.concat(v.textKeys, ',') == solvedKeys end, 'entry' },
    { 'closed', function() print('DATUM_KEY Escape') end, function(v) return not v.open end },
  }
  for _, s in ipairs(steps) do s.shot = s[4] and function() shot(s[4]) end or nil end
end

-- Whether it holds the journal: the probe then leaves the window alone.
function R.frame()
  if not steps or R.done then return false end
  local now = core.getRealTime()
  local s = steps[at]
  if not stepped then
    stepped, since = now, nil
    s[2]()
  elseif since then
    -- Its picture taken (0.5 s after it is asked for), and any key let go.
    if now - since > (s.shot and 1.2 or 0.4) then
      at, stepped = at + 1, nil
      R.done = at > #steps
    end
  elseif s[3](view()) then
    since = now
    if s.shot then s.shot() end
  elseif now - stepped > 8 then
    local v = view()
    R.fails[#R.fails + 1] = ('%s:%s/%s/%s'):format(s[1], placed(v), tostring(v.selected), tostring(v.open))
    print('DATUM_RECORDS failed at ' .. R.fails[#R.fails])
    R.done = true
    if v.open then interfaces.UI.removeMode('Journal') end
  end
  return true
end

return R
