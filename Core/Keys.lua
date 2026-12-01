-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local _, ns = ...
local Keys = {}
ns.Keys = Keys

local MODIFIERS = { "CTRL", "SHIFT", "ALT" }
local WHEEL = { MOUSEWHEELUP = "WHEELUP", MOUSEWHEELDOWN = "WHEELDOWN" }

function Keys.parse(keybind)
  if type(keybind) ~= "string" then return nil end
  local parts = {}
  for part in keybind:gmatch("[^-]+") do parts[#parts + 1] = part end
  local key = table.remove(parts)
  if not key then return nil end

  local button = WHEEL[key]
  if not button then
    button = tonumber(key:match("^BUTTON(%d+)$"))
    if not button or button < 1 or button > 31 then return nil end
  end

  local held = {}
  for _, part in ipairs(parts) do held[part] = true end
  local mods = {}
  for _, name in ipairs(MODIFIERS) do
    if held[name] then
      mods[#mods + 1] = name
      held[name] = nil
    end
  end
  if next(held) then return nil end

  return button, table.concat(mods, "-")
end

-- Whether a button and modifiers are ones the grid has rows and columns for.
function Keys.valid(button, mods)
  local known = button == "WHEELUP" or button == "WHEELDOWN"
      or (type(button) == "number" and button >= 1 and button <= 31 and button % 1 == 0)
  if not known then return false end
  if mods == "" then return true end
  local _, canonical = Keys.parse(mods .. "-BUTTON1")
  return canonical == mods
end

function Keys.slot(button, mods)
  return tostring(button) .. "|" .. mods
end

local ROW_RANK = { [1] = 1, [3] = 2, [2] = 3, [5] = 4, [4] = 5, WHEELUP = 100, WHEELDOWN = 101 }

local function rowRank(button)
  return ROW_RANK[button] or button
end

function Keys.rowOrder(buttons)
  local out = {}
  for i, button in ipairs(buttons) do out[i] = button end
  table.sort(out, function(a, b) return rowRank(a) < rowRank(b) end)
  return out
end

local COL_RANK = {
  [""] = 1, CTRL = 2, SHIFT = 3, ALT = 4,
  ["CTRL-SHIFT"] = 5, ["CTRL-ALT"] = 6, ["SHIFT-ALT"] = 7, ["CTRL-SHIFT-ALT"] = 8,
}

function Keys.colOrder(modsList)
  local out = {}
  for i, mods in ipairs(modsList) do out[i] = mods end
  table.sort(out, function(a, b) return COL_RANK[a] < COL_RANK[b] end)
  return out
end

-- The default order, rearranged as saved. A key that was never moved goes after its neighbor in the default order.
function Keys.arrange(keys, saved, axis)
  local rank = axis == "col" and function(key) return COL_RANK[key] end or rowRank
  local defaults = (axis == "col" and Keys.colOrder or Keys.rowOrder)(keys)
  local present, out, placed = {}, {}, {}
  for _, key in ipairs(defaults) do present[key] = true end
  for _, key in ipairs(saved or {}) do
    if present[key] and not placed[key] then
      out[#out + 1] = key
      placed[key] = true
    end
  end
  for _, key in ipairs(defaults) do
    if not placed[key] then
      local at, best = 1, nil
      for index, other in ipairs(out) do
        local r = rank(other)
        if r < rank(key) and (not best or r > best) then at, best = index + 1, r end
      end
      table.insert(out, at, key)
      placed[key] = true
    end
  end
  return out
end

-- Puts a key at a place in `visible`, the order on screen. Returns the order to save: the saved one, keys that are
-- gone staying where they are, with the shown keys filling their places in the new order.
function Keys.moveTo(saved, visible, key, place)
  local full, known = {}, {}
  for _, k in ipairs(saved or {}) do
    if not known[k] then full[#full + 1], known[k] = k, true end
  end
  -- A shown key that was never saved goes in after the one shown before it.
  local at = 0
  for _, k in ipairs(visible) do
    if known[k] then
      for index, other in ipairs(full) do
        if other == k then at = index end
      end
    else
      at = at + 1
      table.insert(full, at, k)
      known[k] = true
    end
  end

  local shown, onGrid, moving = {}, {}, false
  for _, k in ipairs(visible) do
    onGrid[k] = true
    if k == key then moving = true else shown[#shown + 1] = k end
  end
  if moving then table.insert(shown, math.max(1, math.min(place, #shown + 1)), key) end
  local next = 0
  for index, k in ipairs(full) do
    if onGrid[k] then
      next = next + 1
      full[index] = shown[next]
    end
  end
  return full
end

-- Swaps a key with the neighbor above (delta -1) or below (1) it. See moveTo.
function Keys.move(saved, visible, key, delta)
  local place
  for index, k in ipairs(visible) do
    if k == key then place = index end
  end
  return Keys.moveTo(saved, visible, key, place and place + delta or 1)
end

local NAMES = { [1] = "Left", [2] = "Right", [3] = "Middle", WHEELUP = "Wheel Up", WHEELDOWN = "Wheel Down" }
local DEFAULT_BUTTONS = { [4] = "Back", [5] = "Forward" }
local MOD_NAMES = { CTRL = "Ctrl", SHIFT = "Shift", ALT = "Alt" }

function Keys.buttonName(button, names)
  local custom = names and names[button]
  if custom and custom ~= "" then return custom end
  return NAMES[button] or DEFAULT_BUTTONS[button] or ("Button " .. button)
end

function Keys.columnName(mods, names)
  local custom = names and names[mods]
  if custom and custom ~= "" then return custom end
  if mods == "" then return "Normal" end
  local out = {}
  for modifier in mods:gmatch("[^-]+") do out[#out + 1] = MOD_NAMES[modifier] end
  return table.concat(out, "+")
end
