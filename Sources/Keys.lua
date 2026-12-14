-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- Reads mouse buttons from the game's Key Bindings. It only reads. Clicked and Clique bind their clicks over these,
-- so what they put on the same click is shown, and a key binding there is not.
local _, ns = ...
local Source = {}
ns.Sources.Keys = Source
ns.sources[#ns.sources + 1] = Source

-- Shown only where nothing else has a cast away from unit frames.
Source.underneath = true

local function actionOf(key) return ns.Game.call(GetBindingAction, key) end

local env = setmetatable({
  bindingName = function(action)
    local text = GetBindingText and ns.Game.call(GetBindingText, action, "BINDING_NAME_")
    if type(text) == "string" and text ~= "" and text ~= action then return text end
    return nil
  end,
}, { __index = function(_, key) return ns.spellEnv[key] end })

function Source.available()
  for _, key in ipairs(ns.KeyMap.keys()) do
    local action = actionOf(key)
    if type(action) == "string" and action ~= "" then
      local plain = ns.KeyMap.entries(function(k) return k == key and action or nil end, env)
      if #plain > 0 then return true end
    end
  end
  return false
end

function Source.read()
  local done, result = pcall(ns.KeyMap.entries, actionOf, env)
  if not done then return nil, "The game's key bindings could not be read: " .. tostring(result) end
  return result
end

function Source.describe(lines)
  local done, problem = pcall(function()
    local found = false
    for _, key in ipairs(ns.KeyMap.keys()) do
      local action = actionOf(key)
      if type(action) == "string" and action ~= "" then
        if not found then
          found = true
          lines[#lines + 1] = ""
          lines[#lines + 1] = "Mouse buttons in the game's Key Bindings:"
        end
        lines[#lines + 1] = "  " .. key .. " = " .. (action:gsub("[\r\n]+", " / "))
      end
    end
  end)
  if not done then lines[#lines + 1] = "  could not be listed: " .. tostring(problem) end
end

-- The main frame redraws on UPDATE_BINDINGS.
function Source.onChange() end
