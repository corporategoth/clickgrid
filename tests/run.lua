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

-- A test file must not end the run early: that would hide an earlier failure behind a successful exit.
local exit = os.exit
os.exit = function() error("a test called os.exit") end

local files = 0
local list = io.popen("ls tests/test_*.lua")
for file in list:lines() do
  files = files + 1
  current = file
  local ok, err = pcall(dofile, file)
  if not ok then
    failed = failed + 1
    print("FAIL " .. file .. ": " .. tostring(err))
  end
end
list:close()
print(string.format("%d passed, %d failed", passed, failed))
if files == 0 or passed == 0 then print("no tests ran") end
exit((failed == 0 and files > 0 and passed > 0) and 0 or 1)
