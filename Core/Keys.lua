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

local NAMES = { [1] = "Left", [2] = "Right", [3] = "Middle", WHEELUP = "Wheel Up", WHEELDOWN = "Wheel Down" }
local RENAMABLE = { [4] = "Back", [5] = "Forward" }

function Keys.buttonName(button, names)
  if NAMES[button] then return NAMES[button] end
  local custom = names and names[button]
  if custom and custom ~= "" then return custom end
  return RENAMABLE[button] or ("Button " .. button)
end
