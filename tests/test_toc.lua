-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local h = require("tests.helpers")

local function exists(path)
  local f = io.open(path)
  if f then f:close() return true end
  return false
end

local listed = {}

test("every file in the TOC and embeds exists", function()
  for line in io.lines("ClickGrid.toc") do
    line = line:gsub("\r", ""):gsub("\\", "/")
    if line ~= "" and not line:match("^#") then
      listed[line] = true
      if not exists(line) then error("missing " .. line) end
    end
  end
  local function check(xml, dir)
    for file in (io.open(xml):read("*a"):gsub("<!%-%-.-%-%->", "")):gmatch([[file="([^"]+)"]]) do
      local path = dir .. file:gsub("\\", "/")
      if not exists(path) then error(xml .. " names missing " .. path) end
      if path:match("%.xml$") then check(path, path:match("^(.*/)")) end
    end
  end
  check("embeds.xml", "")
end)

test("every source file is in the TOC", function()
  local list = io.popen("ls Core/*.lua Sources/*.lua UI/*.lua Options/*.lua ClickGrid.lua")
  for file in list:lines() do
    if not listed[file] then error("not in TOC: " .. file) end
  end
  list:close()
end)

test("the license the copyright notices name is included", function() h.eq(exists("LICENSE"), true) end)
