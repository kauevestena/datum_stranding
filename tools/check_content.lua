-- Validate mission content before play (N07): every mission definition under
-- domain/fixtures, or the definition files named, through domain/validate.lua,
-- and with them the creatures' shared numbers (domain/fixtures/bestiary.lua).
-- Prints each error, the field first, and exits 1 if any definition fails.
-- Usage (repository root): luajit tools/check_content.lua [definition.lua ...]
package.path = "./?.lua;" .. package.path
local V = require("domain.validate")

local paths = { ... }
if #paths == 0 then
  local ls = assert(io.popen("ls domain/fixtures/*.lua"))
  for p in ls:lines() do paths[#paths + 1] = p end
  ls:close()
end

local failed = 0
for _, path in ipairs(paths) do
  local chunk, err = loadfile(path)
  local ok, def = false, nil
  if chunk then ok, def = pcall(chunk) end
  if not chunk or not ok or type(def) ~= "table" then
    print(("%s: does not load as a definition: %s"):format(path, tostring(err or def)))
    failed = failed + 1
  else
    local shared = def.kinds ~= nil
    local valid, errs = (shared and V.validateBestiary or V.validate)(def)
    if valid then
      print(("%s: %s OK"):format(path, shared and "the creatures' numbers" or tostring(def.missionId)))
    else
      failed = failed + 1
      for _, e in ipairs(errs) do print(("%s: %s"):format(path, e)) end
    end
  end
end
if failed > 0 then
  print(("check_content: %d of %d definitions failed"):format(failed, #paths))
  os.exit(1)
end
print(("check_content: %d definitions OK"):format(#paths))
