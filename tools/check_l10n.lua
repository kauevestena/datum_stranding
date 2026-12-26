-- Check the string tables (specs/localization.md, N08).
-- Usage (repository root): luajit tools/check_l10n.lua [dir]
-- Default dir: content/l10n/DS. Exits 1 and lists every problem found.
--
-- Rules:
--   1. Both files parse as the supported YAML subset: comments, blank lines
--      and `key: "double-quoted value"` lines (escapes \" \\ \n).
--   2. Keys are dotted identifiers, and both languages have the same keys.
--   3. Each key has the same placeholders in both languages. A pt-BR
--      string may add `gender`, and only as a select.
--   4. A gender select has masc, fem and other branches.
--   5. One-line HUD messages (hud.reason.*, hud.message.*, story HUD lines) fit 48 characters
--      in English and 60 in pt-BR with sample arguments filled in.
--   6. No apostrophe directly before a brace: ICU would treat it as a quote.
local L = {}

L.BUDGET = { en = 48, pt_BR = 60 }
-- A special mission's story lines (domain/hud.lua) show on the same line.
L.ONE_LINE = { "^hud%.reason%.", "^hud%.message%.", "^story%.%w+%.crew%.", "^story%.%w+%.drive$",
               "^story%.%w+%.sighted$", "^story%.%w+%.noDrive$", "^story%.%w+%.unfinished$", "^story%.%w+%.hud%.", "^story%.%w+%.rage%.",
               "^story%.outsider%.%w+%.call$", "^story%.outsider%.%w+%.again$", "^story%.outsider%.%w+%.warning$",
               "^story%.puzzle%.%w+%.ready$", "^story%.oldline%.thought%.", "^story%.oldline%.done$",
               "^story%.oldline%.flea$", "^story%.oldline%.go$", "^story%.oldline%.answer$" }

-- Sample arguments for the length budget. `cause` uses the longest cause.
L.SAMPLES = { point = "P05", base = "B01", ids = "P01, P02, P03, P04, P05", n = "5", v = "99" }

local function unescape(s)
  return (s:gsub('\\(.)', function(c)
    if c == "n" then return "\n" end
    return c
  end))
end

-- Parse a string table. Returns entries {key -> value}, ordered keys, errors.
function L.parse(text, name)
  local entries, order, errs = {}, {}, {}
  local n = 0
  for line in (text .. "\n"):gmatch("([^\n]*)\n") do
    n = n + 1
    if not (line:match("^%s*$") or line:match("^%s*#")) then
      local key, value = line:match('^([^:%s]+): "(.*)"%s*$')
      if not key or value:gsub('\\.', ''):find('"', 1, true) then
        errs[#errs + 1] = ("%s:%d: not a `key: \"value\"` line"):format(name, n)
      elseif not key:match("^[a-z][%w_]*[%.%w_]*$") then
        errs[#errs + 1] = ("%s:%d: bad key %s"):format(name, n, key)
      elseif entries[key] then
        errs[#errs + 1] = ("%s:%d: duplicate key %s"):format(name, n, key)
      else
        entries[key] = unescape(value)
        order[#order + 1] = key
      end
    end
  end
  return entries, order, errs
end

-- Walk an ICU message. Returns placeholders {name -> kind} and, for each
-- select argument, the set of branch keys. Raises on unbalanced braces.
function L.placeholders(msg)
  local found, selects = {}, {}
  local i, len = 1, #msg
  local parseMessage

  local function skipSpace() while i <= len and msg:sub(i, i):match("%s") do i = i + 1 end end

  -- At an opening brace of an argument: {name} or {name, type[, style]}.
  local function parseArgument()
    i = i + 1
    skipSpace()
    local name = msg:match("^[%w_]+", i)
    if not name then error("argument without a name at " .. i) end
    i = i + #name
    skipSpace()
    local c = msg:sub(i, i)
    if c == "}" then
      found[name] = found[name] or "simple"
      i = i + 1
      return
    end
    if c ~= "," then error("unexpected '" .. c .. "' after " .. name) end
    i = i + 1
    skipSpace()
    local kind = msg:match("^[%w_]+", i)
    if not kind then error("argument " .. name .. " without a type") end
    i = i + #kind
    found[name] = kind
    skipSpace()
    if msg:sub(i, i) == "}" then i = i + 1 return end
    if msg:sub(i, i) ~= "," then error("unexpected text in " .. name) end
    i = i + 1
    if kind == "select" or kind == "plural" then
      local branches = {}
      while true do
        skipSpace()
        if msg:sub(i, i) == "}" then i = i + 1 break end
        local branch = msg:match("^[=%w_]+", i)
        if not branch then error("bad branch in " .. name) end
        i = i + #branch
        skipSpace()
        if msg:sub(i, i) ~= "{" then error("branch " .. branch .. " without a message") end
        i = i + 1
        parseMessage("}")
        i = i + 1
        branches[branch] = true
      end
      if kind == "select" then selects[name] = branches end
    else
      -- Simple style such as a number skeleton: everything up to the brace.
      local close = msg:find("}", i, true)
      if not close then error("unclosed argument " .. name) end
      i = close + 1
    end
  end

  parseMessage = function(stop)
    while i <= len do
      local c = msg:sub(i, i)
      if c == "{" then parseArgument()
      elseif c == stop then return
      elseif c == "}" then error("unbalanced '}' at " .. i)
      else i = i + 1 end
    end
    if stop then error("unclosed branch") end
  end

  parseMessage(nil)
  return found, selects
end

-- Render a message for the length budget: selects take their `other`
-- branch, placeholders take sample values.
function L.sample(msg, samples)
  local out = msg:gsub("{(%w+), select,.-other {(.-)}}", "%2")
  out = out:gsub("{([%w_]+)[^{}]*}", function(name) return samples[name] or ("{" .. name .. "}") end)
  return out
end

local function utf8len(s)
  local _, n = s:gsub("[^\128-\191]", "")
  return n
end

local function isOneLine(key)
  for _, p in ipairs(L.ONE_LINE) do if key:match(p) then return true end end
  return false
end

local function sortedKeys(t)
  local ks = {}
  for k in pairs(t) do ks[#ks + 1] = k end
  table.sort(ks)
  return ks
end

-- Check parsed tables {lang -> entries}. Returns a list of problems.
function L.check(tables)
  local errs = {}
  local en, pt = tables.en, tables.pt_BR
  for _, k in ipairs(sortedKeys(en)) do
    if pt[k] == nil then errs[#errs + 1] = "pt_BR: missing key " .. k end
  end
  for _, k in ipairs(sortedKeys(pt)) do
    if en[k] == nil then errs[#errs + 1] = "pt_BR: extra key " .. k end
  end
  local parsed = {}
  for lang, entries in pairs(tables) do
    parsed[lang] = {}
    for _, k in ipairs(sortedKeys(entries)) do
      local v = entries[k]
      if v:find("'[{}]") then errs[#errs + 1] = lang .. ": " .. k .. ": apostrophe before a brace" end
      local ok, found, selects = pcall(L.placeholders, v)
      if not ok then
        errs[#errs + 1] = lang .. ": " .. k .. ": " .. tostring(found)
      else
        parsed[lang][k] = found
        local g = selects.gender
        if found.gender and not g then errs[#errs + 1] = lang .. ": " .. k .. ": gender must be a select" end
        if g and not (g.masc and g.fem and g.other) then
          errs[#errs + 1] = lang .. ": " .. k .. ": gender select needs masc, fem and other"
        end
      end
    end
  end
  for _, k in ipairs(sortedKeys(en)) do
    local a, b = parsed.en[k], parsed.pt_BR[k]
    if a and b then
      for name in pairs(a) do
        if not b[name] then errs[#errs + 1] = "pt_BR: " .. k .. ": missing placeholder {" .. name .. "}" end
      end
      for name in pairs(b) do
        if not a[name] and name ~= "gender" then
          errs[#errs + 1] = "pt_BR: " .. k .. ": extra placeholder {" .. name .. "}"
        end
      end
    end
  end
  for lang, entries in pairs(tables) do
    local samples = {}
    for k, v in pairs(L.SAMPLES) do samples[k] = v end
    local longest = ""
    for k, v in pairs(entries) do
      if k:match("^hud%.cause%.") and utf8len(v) > utf8len(longest) then longest = v end
    end
    samples.cause = longest
    for _, k in ipairs(sortedKeys(entries)) do
      if isOneLine(k) then
        local text = L.sample(entries[k], samples)
        local n = utf8len(text)
        if n > L.BUDGET[lang] then
          errs[#errs + 1] = ("%s: %s: %d characters, budget %d: %s"):format(lang, k, n, L.BUDGET[lang], text)
        end
      end
    end
  end
  return errs
end

function L.checkDir(dir)
  local tables, errs = {}, {}
  for _, lang in ipairs({ "en", "pt_BR" }) do
    local path = dir .. "/" .. lang .. ".yaml"
    local f = io.open(path, "rb")
    if not f then
      errs[#errs + 1] = path .. ": missing"
      tables[lang] = {}
    else
      local entries, _, perrs = L.parse(f:read("*a"), path)
      f:close()
      tables[lang] = entries
      for _, e in ipairs(perrs) do errs[#errs + 1] = e end
    end
  end
  for _, e in ipairs(L.check(tables)) do errs[#errs + 1] = e end
  return errs, tables
end

if arg and arg[0] and arg[0]:match("check_l10n%.lua$") then
  local dir = arg[1] or "content/l10n/DS"
  local errs, tables = L.checkDir(dir)
  if #errs > 0 then
    for _, e in ipairs(errs) do io.stderr:write(e, "\n") end
    os.exit(1)
  end
  local n = 0
  for _ in pairs(tables.en) do n = n + 1 end
  print(("check_l10n: %s OK, %d keys in en and pt_BR"):format(dir, n))
end

return L
