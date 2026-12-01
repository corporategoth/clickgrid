-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- What a header or a cast is drawn from. No game calls.
local _, ns = ...
local Icons = {}
ns.Icons = Icons

local MEDIA = "Interface\\AddOns\\ClickGrid\\Media\\Headers\\"
local MOUSE = { [1] = "mouse-left", [2] = "mouse-right", [3] = "mouse-middle",
                WHEELUP = "mouse-wheelup", WHEELDOWN = "mouse-wheeldown" }
local KEYS = { CTRL = "Ctrl", SHIFT = "Shift", ALT = "Alt" }

-- A picture is drawn as separate layers, one per part, so each part can have its own color.
local function picture(name, parts, label, wide)
  local layers = {}
  for i, part in ipairs(parts) do layers[i] = { part = part, texture = MEDIA .. name .. "-" .. part .. ".tga" } end
  return { name = name, layers = layers, label = label, wide = wide }
end

local MOUSE_PARTS, KEY_PARTS = { "fill", "line", "hot" }, { "fill", "line" }

function Icons.header(axis, key)
  if axis == "row" then
    if MOUSE[key] then return { picture(MOUSE[key], MOUSE_PARTS, nil, false) } end
    return { picture("mouse-side", MOUSE_PARTS, tostring(key), false) }
  end
  local out = {}
  for modifier in key:gmatch("[^-]+") do
    out[#out + 1] = picture("keycap", KEY_PARTS, KEYS[modifier], true)
  end
  return out
end

-- Casts and unsorted macros can be pictures; labels, Select and Menu are always words.
function Icons.runParts(run, display)
  if display == "name" or not run.icon or not (run.ref or run.when) then return { text = run.text } end
  if display == "icon" then return { icon = run.icon } end
  return { icon = run.icon, text = run.text }
end
