-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- Reads the game's own click casting. It only reads.
local _, ns = ...
local Source = {}
ns.Sources.Blizzard = Source
ns.sources[#ns.sources + 1] = Source

local function profile()
  local list = C_ClickBindings and ns.Game.call(C_ClickBindings.GetProfileInfo)
  return type(list) == "table" and list or nil
end

local function modifierText(modifiers)
  return ns.Game.call(GetStringFromModifiers or C_ClickBindings.GetStringFromModifiers, modifiers)
end

-- Left at the game's target and menu clicks, there is nothing worth drawing.
function Source.available()
  local list = profile()
  local done, casts = pcall(function() return list ~= nil and ns.BlizzardMap.casts(list) end)
  return done and casts
end

function Source.read()
  local done, result, taken = pcall(function()
    return ns.BlizzardMap.entries(profile(), ns.spellEnv, modifierText)
  end)
  if not done then return nil, "The game's click casting could not be read: " .. tostring(result) end
  return result, nil, taken
end

function Source.onChange(fn)
  local api = C_ClickBindings
  if not api then return end
  local function changed() fn() end
  if api.SetProfileByInfo then hooksecurefunc(api, "SetProfileByInfo", changed) end
  if api.ResetCurrentProfile then hooksecurefunc(api, "ResetCurrentProfile", changed) end
end
