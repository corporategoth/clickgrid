-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- Reads the bindings Clicked currently has loaded. A source offers available(), read() and onChange(fn).
local _, ns = ...
ns.Sources = ns.Sources or {}
ns.sources = ns.sources or {}
-- Spell and item IDs whose data has been asked for.
ns.pending = { spell = {}, item = {} }

local Source = {}
ns.Sources.Clicked = Source
ns.sources[#ns.sources + 1] = Source

local function spellName(value)
  if type(value) == "number" then
    local name = ns.Game.call(C_Spell and C_Spell.GetSpellName, value)
    if not name then
      ns.pending.spell[value] = true
      ns.Game.call(C_Spell and C_Spell.RequestLoadSpellData, value)
    end
    return name
  end
  if type(value) == "string" and value ~= "" then
    return (value:gsub("%s*%(%s*[Rr]ank%s+%d+%s*%)$", ""))
  end
  return nil
end

-- Clicked stores an item as an ID, an equipment slot number or a name.
function ns.Game.itemInput(value)
  local id = tonumber(value)
  if id and id >= 0 and id <= 19 then return ns.Game.call(GetInventoryItemID, "player", id) end
  return id or value
end

local function itemInfo(value)
  local input = ns.Game.itemInput(value)
  if not input or input == "" then return nil end
  local ok, name, _, _, _, _, _, _, _, _, icon = pcall(C_Item.GetItemInfo, input)
  if ok and name then return name, icon end
  if type(input) == "number" then
    ns.pending.item[input] = true
    ns.Game.call(C_Item.RequestLoadItemDataByID, input)
    return nil
  end
  return input
end

local env = {
  name = function(binding)
    if binding.actionType == "ITEM" then return (itemInfo(binding.action.itemValue)) end
    if binding.actionType == "CANCELAURA" then return spellName(binding.action.auraName) end
    return spellName(binding.action.spellValue)
  end,
  knowsBinding = function(binding) return ns.Game.isKnown(binding.action.spellValue) ~= false end,
  knowsSpell = function(name) return ns.Game.isKnown(name) ~= false end,
  icon = function(binding)
    if binding.actionType == "ITEM" then
      local _, icon = itemInfo(binding.action.itemValue)
      return icon
    end
    local value = binding.actionType == "CANCELAURA" and binding.action.auraName or binding.action.spellValue
    local info = ns.Game.spellInfo(value)
    return info and info.iconID
  end,
  isSpell = function(name) return ns.Game.spellInfo(name) ~= nil end,
  spellIcon = function(name)
    local info = ns.Game.spellInfo(name)
    if info then return info.iconID end
    local _, icon = itemInfo(name)
    return icon
  end,
}

function Source.available()
  if type(Clicked) ~= "table" or type(Clicked.IterateActiveBindings) ~= "function" then
    return false, "Clicked is not loaded, or this version of it cannot be read."
  end
  return true
end

-- Returns the entries, or nil and a reason.
function Source.read()
  local ok, reason = Source.available()
  if not ok then return nil, reason end
  local done, result = pcall(function()
    local bindings = {}
    for _, binding in Clicked:IterateActiveBindings() do bindings[#bindings + 1] = binding end
    return ns.ClickedMap.entries(bindings, env)
  end)
  if not done then return nil, "Clicked's bindings could not be read: " .. tostring(result) end
  return result
end

-- Clicked calls ProcessActiveBindings after it reloads bindings.
function Source.onChange(fn)
  if type(Clicked) == "table" and type(Clicked.ProcessActiveBindings) == "function" then
    hooksecurefunc(Clicked, "ProcessActiveBindings", function() fn() end)
  end
end
