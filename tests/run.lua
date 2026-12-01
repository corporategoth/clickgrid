-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- Run from the project root: luajit tests/run.lua
package.path = "./?.lua;" .. package.path
local passed, failed = 0, 0
local current

function test(name, fn)
  local ok, err = xpcall(fn, debug.traceback)
  if ok then
    passed = passed + 1
  else
    failed = failed + 1
    print("FAIL " .. current .. ": " .. name .. "\n  " .. tostring(err):match("^(.-)\nstack traceback") )
  end
end

local list = io.popen("ls tests/test_*.lua")
for file in list:lines() do
  current = file
  local ok, err = pcall(dofile, file)
  if not ok then
    failed = failed + 1
    print("FAIL " .. file .. ": " .. tostring(err))
  end
end
list:close()
print(string.format("%d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)
