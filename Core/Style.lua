-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local _, ns = ...
local Style = {}
ns.Style = Style

local EMPTY = {}

-- A property stored as false (or missing) is unset and inherits from the next level.
local function first(prop, ...)
  for i = 1, select("#", ...) do
    local level = select(i, ...)
    local value = level[prop]
    if value ~= nil and value ~= false then return value end
  end
  return nil
end

function Style.resolve(styles, prop, kind, button, mods)
  local default = styles.default or EMPTY
  if kind == "rowHeader" then
    return first(prop, styles.headers.row or EMPTY, styles.rows[button] or EMPTY, default)
  elseif kind == "colHeader" then
    return first(prop, styles.headers.col or EMPTY, styles.cols[mods] or EMPTY, default)
  end
  return first(prop, styles.cells[ns.Keys.slot(button, mods)] or EMPTY, styles.kinds[kind] or EMPTY,
               styles.rows[button] or EMPTY, styles.cols[mods] or EMPTY, default)
end

-- The colors the header pictures have until others are chosen.
Style.ICON_COLORS = {
  line = { 0.92, 0.92, 0.92, 1 }, fill = { 0.16, 0.16, 0.16, 0.9 }, hot = { 1, 0.78, 0.16, 1 },
}

-- axis is "row" or "col". A single row or column wins over the setting for all of them.
function Style.iconColor(headerIcons, axis, key, part)
  local single = headerIcons[axis == "row" and "rows" or "cols"][key] or EMPTY
  return first(part, single, headerIcons[axis] or EMPTY, Style.ICON_COLORS)
end

function Style.background(backgrounds, button, mods)
  return backgrounds.cells[ns.Keys.slot(button, mods)] or backgrounds.rows[button] or backgrounds.cols[mods] or nil
end
