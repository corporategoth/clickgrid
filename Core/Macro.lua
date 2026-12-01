-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local _, ns = ...
local Macro = {}
ns.Macro = Macro

local CASTS = { cast = true, use = true }
local UNSUPPORTED = { castsequence = true, castrandom = true, userandom = true }

local function trim(s)
  return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Reads one bracket group; returns the line it places on (or nil) and its combat requirement.
local function readGroup(body)
  local help, harm, dead, combat
  for condition in body:gmatch("[^,]+") do
    condition = trim(condition):lower()
    if condition == "help" then help = true
    elseif condition == "harm" then harm = true
    elseif condition == "dead" then dead = true
    elseif condition == "combat" then combat = true
    elseif condition == "nocombat" then combat = false
    end
  end
  local line
  if help and not harm then line = dead and "friendDead" or "friend"
  elseif harm and not help then line = dead and "enemyDead" or "enemy"
  end
  return line, combat
end

local function readClause(clause)
  local rest = trim(clause)
  local groups = {}
  while rest:sub(1, 1) == "[" do
    local body, after = rest:match("^%[([^%[%]]*)%](.*)$")
    if not body then return nil end
    groups[#groups + 1] = body
    rest = trim(after)
  end
  if rest:find("[%[%]]") then return nil end

  local name = rest:gsub("^!", "")
  name = trim((name:gsub("%s*%(%s*[Rr]ank%s+%d+%s*%)$", "")))
  if name == "" or name:match("^%d[%d%s]*$") or name:lower():match("^item:") then return nil end

  local lines, seen, placed = {}, {}, #groups > 0
  local combat, mixed
  for index, body in ipairs(groups) do
    local line, groupCombat = readGroup(body)
    if not line then
      placed = false
    elseif not seen[line] then
      seen[line] = true
      lines[#lines + 1] = line
    end
    if index == 1 then combat = groupCombat
    elseif combat ~= groupCombat then mixed = true end
  end
  if not placed then lines = {} end
  if mixed then combat = nil end
  return { name = name, lines = lines, combat = combat }
end

function Macro.parse(text)
  if type(text) ~= "string" then return nil end
  local casts = {}
  for row in text:gmatch("[^\r\n]+") do
    local command, argument = trim(row):match("^/(%a+)%s*(.*)$")
    command = command and command:lower()
    if command and UNSUPPORTED[command] then return nil end
    if command and CASTS[command] then
      -- The game ignores a semicolon at the end of the line.
      argument = argument:gsub(";%s*$", "")
      for clause in (argument .. ";"):gmatch("([^;]*);") do
        local cast = readClause(clause)
        if not cast then return nil end
        if command == "use" then cast.item = true end
        casts[#casts + 1] = cast
      end
    end
  end
  if #casts == 0 then return nil end
  return casts
end
