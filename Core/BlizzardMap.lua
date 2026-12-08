-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- The game's own click casting (C_ClickBindings). It acts on unit frames only, and a spell, macro or pet action set
-- there runs instead of whatever an addon put on the same click.
local _, ns = ...
local Map = {}
ns.BlizzardMap = Map

local SPELL, MACRO, INTERACTION, PET = 1, 2, 3, 4
local TARGET, MENU = 1, 2
local BUTTONS = { LeftButton = 1, RightButton = 2, MiddleButton = 3 }

local function number(button)
  if type(button) ~= "string" then return nil end
  return BUTTONS[button] or tonumber(button:match("^Button(%d+)$"))
end

-- The game's text for a set of modifiers; its order and punctuation are not documented, so look for the words.
local function keybind(info, modifierText)
  local button = number(info.button)
  if not button then return nil end
  local mods = ""
  if info.modifiers ~= 0 then
    local text = modifierText(info.modifiers)
    if type(text) ~= "string" then return nil end
    text = text:upper()
    for _, name in ipairs({ "CTRL", "SHIFT", "ALT" }) do
      if text:find(name, 1, true) then mods = mods .. name .. "-" end
    end
    -- Modifiers we have no column for would otherwise land in the plain column.
    if mods == "" then return nil end
  end
  return mods .. "BUTTON" .. button
end

-- Whether any of it is more than the game's own target and menu clicks.
function Map.casts(profile)
  for _, info in ipairs(profile) do
    if info.type == SPELL or info.type == MACRO or info.type == PET then return true end
  end
  return false
end

local function plainDefault(key, action)
  return (key == "BUTTON1" and action == TARGET) or (key == "BUTTON2" and action == MENU)
end

-- Returns the entries, and the slots where the game's binding replaces any addon's on unit frames.
function Map.entries(profile, env, modifierText)
  local out, taken = {}, {}
  for index, info in ipairs(profile) do
    local key = keybind(info, modifierText)
    local cast
    if not key then
      cast = nil
    elseif info.type == SPELL or info.type == PET then
      cast = { kind = "SPELL", value = info.actionID, hostility = ns.Records.narrow("ANY", info.actionID, env) }
    elseif info.type == MACRO then
      local name, icon, body = env.macro(info.actionID)
      if body then cast = { kind = "MACRO", value = body, name = name, icon = icon } end
    elseif info.type == INTERACTION and not plainDefault(key, info.actionID) then
      if info.actionID == TARGET then cast = { kind = "UNIT_SELECT" } end
      if info.actionID == MENU then cast = { kind = "UNIT_MENU" } end
    end
    if cast then
      cast.key, cast.side, cast.uid = key, "frame", index
      ns.Records.add(out, ns.Records.make(cast), env)
      if info.type ~= INTERACTION then taken[ns.Keys.slot(ns.Keys.parse(key))] = true end
    end
  end
  return out, taken
end

-- Drops what other sources say a taken click does on unit frames. Their casts away from frames still happen.
function Map.override(entries, taken)
  local out = {}
  for _, entry in ipairs(entries) do
    if entry.line == "global" or not taken[ns.Keys.slot(entry.button, entry.mods)] then out[#out + 1] = entry end
  end
  return out
end
