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

function Style.background(backgrounds, button, mods)
  return backgrounds.cells[ns.Keys.slot(button, mods)] or backgrounds.rows[button] or backgrounds.cols[mods] or nil
end
