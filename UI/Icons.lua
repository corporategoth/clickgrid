-- What a header or a cast is drawn from. No game calls.
local _, ns = ...
local Icons = {}
ns.Icons = Icons

local MEDIA = "Interface\\AddOns\\ClickGrid\\Media\\Headers\\"
local MOUSE = { [1] = "mouse-left", [2] = "mouse-right", [3] = "mouse-middle",
                WHEELUP = "mouse-wheelup", WHEELDOWN = "mouse-wheeldown" }
local KEYS = { CTRL = "Ctrl", SHIFT = "Shift", ALT = "Alt" }

function Icons.header(axis, key)
  if axis == "row" then
    if MOUSE[key] then return { { texture = MEDIA .. MOUSE[key] .. ".tga", wide = false } } end
    return { { texture = MEDIA .. "mouse-side.tga", label = tostring(key), wide = false } }
  end
  local out = {}
  for modifier in key:gmatch("[^-]+") do
    out[#out + 1] = { texture = MEDIA .. "keycap.tga", label = KEYS[modifier], wide = true }
  end
  return out
end

-- Casts and unsorted macros can be pictures; labels, Select and Menu are always words.
function Icons.runParts(run, display)
  if display == "name" or not run.icon or not (run.ref or run.when) then return { text = run.text } end
  if display == "icon" then return { icon = run.icon } end
  return { icon = run.icon, text = run.text }
end
