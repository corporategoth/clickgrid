-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- Reads Clique's active profile. It only reads: nothing of Clique's is changed.
local _, ns = ...
local Source = {}
ns.Sources.Clique = Source
ns.sources[#ns.sources + 1] = Source

local function addon() return _G.Clique end

local function bindings()
  local Clique = addon()
  if type(Clique) ~= "table" then return nil end
  local profile = type(Clique.db) == "table" and Clique.db.profile
  local list = type(profile) == "table" and profile.bindings or Clique.bindings
  return type(list) == "table" and list or nil
end

function Source.available()
  return bindings() ~= nil
end

function Source.read()
  local done, result = pcall(function()
    local info = C_SpecializationInfo
    local spec = ns.Game.call(info and info.GetActiveSpecGroup or GetActiveSpecGroup)
    return ns.CliqueMap.entries(bindings(), ns.spellEnv, spec)
  end)
  if not done then return nil, "Clique's bindings could not be read: " .. tostring(result) end
  return result
end

function Source.describe(lines)
  if not Source.available() then return end
  lines[#lines + 1] = ""
  lines[#lines + 1] = "Bindings in Clique's profile, in its order:"
  local done, problem = pcall(function()
    for _, binding in ipairs(bindings()) do
      local sets = {}
      for name, on in pairs(binding.sets or {}) do
        if on then sets[#sets + 1] = tostring(name) end
      end
      table.sort(sets)
      local what = binding.spell or binding.item or binding.macro or binding.macrotext or ""
      lines[#lines + 1] = (string.format("  %s %s %s sets: %s", tostring(binding.type), tostring(binding.key),
        tostring(what), table.concat(sets, ",")):gsub("[\r\n]+", " / "):gsub("|", "/"))
    end
  end)
  if not done then lines[#lines + 1] = "  could not be listed: " .. tostring(problem) end
end

function Source.onChange(fn)
  local Clique = addon()
  if type(Clique) == "table" and type(Clique.RegisterMessage) == "function" then
    -- Clique keeps every handler, so this adds ours beside its own.
    pcall(Clique.RegisterMessage, Clique, "BINDINGS_CHANGED", function() fn() end)
  end
end
