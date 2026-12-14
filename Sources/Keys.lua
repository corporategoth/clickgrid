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

-- The spell a ShamanPower button casts on a click: what its secure attributes say (a spell, or the first /cast of a
-- macro), which is where its right-click "use this one next" choice lands.
local function buttonSpell(button, mouse)
  if not (button and button.GetAttribute) then return nil end
  local n = mouse == "RightButton" and "2" or "1"
  local kind = button:GetAttribute("type" .. n)
  local text
  if kind == "spell" then
    text = button:GetAttribute("spell" .. n)
  elseif kind == "macro" then
    local body = button:GetAttribute("macrotext" .. n)
    text = type(body) == "string" and body:match("/cast%s+%[[^%]]*%]%s*([^\r\n]+)") or
      type(body) == "string" and body:match("/cast%s+([^\r\n]+)") or nil
  end
  if type(text) == "string" then
    text = text:gsub("%s*;.*$", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if text ~= "" then return text end
  end
  return nil
end

-- The spell a ShamanPower key casts right now (its shield, its imbue, the totem assigned to an element), asked of
-- ShamanPower itself. nil when it is not loaded or does not say.
local function shamanSpell(action)
  local sp = _G.ShamanPower
  if type(sp) ~= "table" then return nil end
  local cooldown = sp.CooldownBarKeybinds and sp.CooldownBarKeybinds[action]
  local kind = cooldown and sp.CooldownTypeToButtonType and sp.CooldownTypeToButtonType[cooldown]
  local element = sp.TotemBarElementMap and sp.TotemBarElementMap[action]
  local done, name = pcall(function()
    if cooldown and sp.GetCooldownButtonByCooldownType then
      local button = sp:GetCooldownButtonByCooldownType(cooldown)
      local name = button and button.GetName and button:GetName()
      local mouse = name and sp.KeyMouseButton and sp:KeyMouseButton(name) or "LeftButton"
      local cast = buttonSpell(button, mouse)
      if cast then return cast end
    end
    if type(sp.GetSpellNameForButton) ~= "function" then return nil end
    if kind then return sp:GetSpellNameForButton(kind) end
    if element then return sp:GetSpellNameForButton("totem", element) end
  end)
  if done and type(name) == "string" and name ~= "" then return name end
  return nil
end

local env = setmetatable({
  actionSpell = shamanSpell,
  bindingName = function(action)
    local text = _G["BINDING_NAME_" .. action]
    if type(text) ~= "string" or text == "" then
      text = GetBindingText and ns.Game.call(GetBindingText, action, "BINDING_NAME_")
    end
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

-- The spell each ShamanPower action resolved to at the last read, to notice when one changes.
local resolved = {}

function Source.read()
  local seen = {}
  local counting = setmetatable({}, { __index = env })
  counting.actionSpell = function(action)
    local spell = shamanSpell(action)
    seen[action] = spell or false
    return spell
  end
  local done, result = pcall(ns.KeyMap.entries, actionOf, counting)
  if not done then return nil, "The game's key bindings could not be read: " .. tostring(result) end
  resolved = seen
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

-- The main frame redraws on UPDATE_BINDINGS. What a ShamanPower key casts also changes with the imbue on the weapon
-- and the shield up, so those events draw again when one of the spells ShamanPower gives now differs.
function Source.onChange(refresh)
  -- Right-clicking an imbue or shield to make it the next one sets the button's cast here.
  local sp = _G.ShamanPower
  if type(sp) == "table" then
    for _, method in ipairs({ "SetShieldButtonSpell", "SetImbueButtonMacros" }) do
      if type(sp[method]) == "function" then hooksecurefunc(sp, method, function() refresh() end) end
    end
  end
  local frame = CreateFrame("Frame")
  frame:RegisterUnitEvent("UNIT_INVENTORY_CHANGED", "player")
  frame:RegisterUnitEvent("UNIT_AURA", "player")
  frame:SetScript("OnEvent", function()
    for action, spell in pairs(resolved) do
      if (shamanSpell(action) or false) ~= spell then return refresh() end
    end
  end)
end
