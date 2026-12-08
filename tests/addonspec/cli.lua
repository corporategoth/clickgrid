-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- The test runner: addonspec [options] [files or folders]. Test files are *_spec.lua and test_*.lua.
--   --filter TEXT   only tests whose name contains TEXT
--   --json          a machine-readable report on stdout, nothing else
--   --verbose       name every test as it passes
local here = (arg[0]:match("^(.*)/[^/]*$") or ".")
local spec = assert(loadfile(here .. "/init.lua"))()
local E = assert(loadfile(here .. "/expect.lua"))()
package.loaded.addonspec = spec

local options, paths = { json = false }, {}
local i = 1
while arg[i] do
  local a = arg[i]
  if a == "--json" then options.json = true
  elseif a == "--verbose" then options.verbose = true
  elseif a == "--filter" then i = i + 1 options.filter = arg[i]
  elseif a:sub(1, 2) == "--" then io.stderr:write("unknown option " .. a .. "\n") os.exit(2)
  else paths[#paths + 1] = a end
  i = i + 1
end
if #paths == 0 then paths = { "tests" } end

local function isTest(path)
  local name = path:match("([^/]+)$")
  return name:match("_spec%.lua$") or name:match("^test_.*%.lua$")
end

local files = {}
for _, path in ipairs(paths) do
  if path:match("%.lua$") then
    files[#files + 1] = path
  else
    local list = io.popen("find '" .. path:gsub("'", "'\\''") .. "' -type f -name '*.lua' 2>/dev/null | LC_ALL=C sort")
    for file in list:lines() do
      if isTest(file) then files[#files + 1] = file end
    end
    list:close()
  end
end
if #files == 0 then io.stderr:write("addonspec: no test files in " .. table.concat(paths, " ") .. "\n") os.exit(2) end

local tests, groups = {}, {}
local file

function describe(name, body)
  groups[#groups + 1] = { name = name, before = {}, after = {} }
  body()
  groups[#groups] = nil
end
local top = { before = {}, after = {} }
function before_each(fn) local g = groups[#groups] or top g.before[#g.before + 1] = fn end
function after_each(fn) local g = groups[#groups] or top g.after[#g.after + 1] = fn end
function it(name, body)
  local names, before, after = {}, {}, {}
  local chain = { top }
  for _, g in ipairs(groups) do chain[#chain + 1] = g names[#names + 1] = g.name end
  for _, g in ipairs(chain) do
    for _, fn in ipairs(g.before) do before[#before + 1] = fn end
    for _, fn in ipairs(g.after) do after[#after + 1] = fn end
  end
  names[#names + 1] = name
  tests[#tests + 1] = { name = table.concat(names, " "), body = body, before = before, after = after, file = file }
end
test = it
expect = E.expect

local failures, passed = {}, 0
local out = options.json and function() end or function(line) io.write(line, "\n") end

for _, path in ipairs(files) do
  file, tests, groups, top = path, {}, {}, { before = {}, after = {} }
  local chunk, problem = loadfile(path)
  local ok = chunk ~= nil
  if ok then ok, problem = xpcall(chunk, debug.traceback) end
  if not ok then
    failures[#failures + 1] = { file = path, name = "(loading the file)", message = tostring(problem) }
  end
  for _, case in ipairs(tests) do
    if not options.filter or case.name:find(options.filter, 1, true) then
      spec.clients = {}
      local good, message = xpcall(function()
        for _, fn in ipairs(case.before) do fn() end
        case.body()
        for _, fn in ipairs(case.after) do fn() end
        -- A Lua error the game would have shown fails the test, unless the test said it expects some.
        for _, client in ipairs(spec.clients) do
          if not client.expectErrors and #client.errors > 0 then
            error("the add-on raised: " .. client.errors[1], 0)
          end
        end
      end, debug.traceback)
      if good then
        passed = passed + 1
        if options.verbose then out("ok   " .. case.name) end
      else
        failures[#failures + 1] = { file = path, name = case.name, message = tostring(message) }
      end
    end
  end
end

local function trimmed(message)
  local first = message:match("^(.-)\nstack traceback:") or message
  local at = message:match("\n%s+([^\n]-_spec%.lua:%d+)") or message:match("\n%s+([^\n]-test_[^\n/]-%.lua:%d+)")
  return first, at
end

if options.json then
  local function str(s)
    return '"' .. s:gsub('[%c"\\]', function(c)
      if c == '"' then return '\\"' elseif c == "\\" then return "\\\\" elseif c == "\n" then return "\\n" end
      return string.format("\\u%04x", c:byte())
    end) .. '"'
  end
  local items = {}
  for _, f in ipairs(failures) do
    local message, at = trimmed(f.message)
    items[#items + 1] = string.format('{"file":%s,"name":%s,"message":%s,"at":%s}', str(f.file), str(f.name),
      str(message), at and str(at) or "null")
  end
  io.write(string.format('{"passed":%d,"failed":%d,"failures":[%s]}\n', passed, #failures, table.concat(items, ",")))
else
  for _, f in ipairs(failures) do
    local message, at = trimmed(f.message)
    out("FAIL " .. f.file .. ": " .. f.name)
    out("  " .. message:gsub("\n", "\n  ") .. (at and ("\n  at " .. at) or ""))
  end
  out(passed .. " passed, " .. #failures .. " failed")
end
os.exit(#failures == 0 and 0 or 1)
