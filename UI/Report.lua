-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- The parts of /clickgrid debug that say why a cell is, or is not, what the player expected.
local _, ns = ...
local Report = {}
ns.Report = Report

local function yes(flag) return flag and "yes" or "no" end

local function metadata(addon)
  local get = C_AddOns and C_AddOns.GetAddOnMetadata
  return tostring(get and ns.Game.call(get, addon, "Version") or "unknown")
end

local function screen()
  local width, height = ns.Game.call(GetPhysicalScreenSize)
  local frame = ns.Grid.frame
  return string.format("  screen %s wide, screen height %s, grid scale %s", tostring(width), tostring(height),
    tostring(frame and frame:GetEffectiveScale()))
end

-- Other things that can put a cast on a mouse button, read only, so that support for them can be built from a
-- player's real data without anything being reconfigured.
local CLICK_CASTERS = { "Clique", "HealBot", "VuhDo", "Cell", "Grid2", "ElvUI" }

local function plain(value)
  if issecretvalue and issecretvalue(value) then return "(secret)" end
  return (tostring(value):gsub("|", "/"))
end

local function otherCasting(lines)
  lines[#lines + 1] = ""
  lines[#lines + 1] = "Other click casting:"
  local loaded = C_AddOns and C_AddOns.IsAddOnLoaded
  local found = {}
  for _, name in ipairs(CLICK_CASTERS) do
    if ns.Game.call(loaded, name) then found[#found + 1] = name .. " " .. metadata(name) end
  end
  lines[#lines + 1] = "  addons loaded: " .. (found[1] and table.concat(found, ", ") or "none known")
  local api = C_ClickBindings
  local profile = api and ns.Game.call(api.GetProfileInfo)
  if type(profile) ~= "table" then
    lines[#lines + 1] = "  built-in click casting: " .. (api and "nothing readable" or "not on this client")
  else
    lines[#lines + 1] = "  built-in click casting: " .. #profile .. " bindings"
    for _, info in ipairs(profile) do
      lines[#lines + 1] = string.format("    type=%s action=%s button=%s modifiers=%s", plain(info.type),
        plain(info.actionID), plain(info.button), plain(info.modifiers))
    end
  end
  lines[#lines + 1] = "  mouse buttons in Key Bindings:"
  for _, mods in ipairs({ "", "SHIFT-", "CTRL-", "ALT-" }) do
    for button = 3, 8 do
      local key = mods .. "BUTTON" .. button
      local action = ns.Game.call(GetBindingAction, key)
      if action and action ~= "" then lines[#lines + 1] = "    " .. key .. " = " .. plain(action) end
    end
  end
end

local function labels(lines, overrides, note)
  local keys = {}
  for key in pairs(overrides) do keys[#keys + 1] = tostring(key) end
  table.sort(keys)
  for _, key in ipairs(keys) do
    local override = type(overrides[key]) == "table" and overrides[key] or {}
    lines[#lines + 1] = string.format("  label %s%s: %s%s%s", key, note,
      override.hidden and "(hidden)" or tostring(override.text),
      override.always and " (always shown)" or "", override.noDim and " (no dimming)" or "")
  end
end

function Report.describe(settings, overrides, shared)
  local lines = { "", "Versions and screen:",
    string.format("  ClickGrid %s, Clicked %s", metadata("ClickGrid"), metadata("Clicked")), screen(),
    "", "Settings that change what is shown:",
    string.format("  shown = %s (%s), unlearned = %s, dimming = %s, drop empty = %s, shared settings = %s", yes(settings.shown), tostring(settings.showWhen), tostring(settings.unlearned),
      settings.dimUnusable.enabled and "on" or "off", yes(settings.dropEmpty),
      yes(ns.db.chars[ns.charKey].useShared)),
    "", "Your typed labels:" }
  labels(lines, overrides, "")
  labels(lines, shared or {}, " [all characters]")
  for _, source in ipairs(ns.sources) do
    if source.describe then source.describe(lines) end
  end
  otherCasting(lines)
  return lines
end
