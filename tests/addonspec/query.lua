-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- addonspec api <edition> <text>: which API functions the edition has.
local here = (arg[0]:match("^(.*)/[^/]*$") or ".")
local spec = assert(loadfile(here .. "/init.lua"))()
if not (arg[1] and arg[2] and spec.editions[arg[1]]) then
  io.stderr:write("usage: addonspec api <retail|forever|mists|tbc|era> <text>\n")
  os.exit(2)
end
local found = spec.surface(arg[1]):search(arg[2])
for _, name in ipairs(found) do print(name) end
if #found == 0 then
  io.stderr:write(arg[1] .. " has no API containing " .. arg[2] .. "\n")
  os.exit(1)
end
