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

function Report.describe(settings, overrides)
  local lines = { "", "Versions and screen:",
    string.format("  ClickGrid %s, Clicked %s", metadata("ClickGrid"), metadata("Clicked")), screen(),
    "", "Settings that change what is shown:",
    string.format("  shown = %s (%s), unlearned = %s, dimming = %s, drop empty = %s, shared settings = %s", yes(settings.shown), tostring(settings.showWhen), tostring(settings.unlearned),
      settings.dimUnusable.enabled and "on" or "off", yes(settings.dropEmpty),
      yes(ns.db.chars[ns.charKey].useShared)),
    "", "Your typed labels:" }
  local keys = {}
  for key in pairs(overrides) do keys[#keys + 1] = tostring(key) end
  table.sort(keys)
  for _, key in ipairs(keys) do
    local override = type(overrides[key]) == "table" and overrides[key] or {}
    lines[#lines + 1] = string.format("  label %s: %s%s%s", key,
      override.hidden and "(hidden)" or tostring(override.text),
      override.always and " (always shown)" or "", override.noDim and " (no dimming)" or "")
  end
  for _, source in ipairs(ns.sources) do
    if source.describe then source.describe(lines) end
  end
  return lines
end
