-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- Pixel layout of the grid. Everything is reserved from what is bound, never from the current target.
local _, ns = ...
local Layout = {}
ns.Layout = Layout

local TARGETS = { "enemy", "enemyDead", "friendDead" }
local MIDDLE = { "either", "global", "special" }

local function largest(map)
  local out = 0
  for _, v in pairs(map) do out = math.max(out, v) end
  return out
end

local function shapeOf(cell)
  local target = (cell.enemy or cell.enemyDead or cell.friendDead) and true or false
  local middle = 0
  for _, kind in ipairs(MIDDLE) do
    if cell[kind] then middle = middle + 1 end
  end
  return cell.friend ~= nil, target, middle + #(cell.pinned or {})
end

function Layout.compute(model, cfg, measure)
  local L = { width = 0, height = 0, rowHeaderW = 0, colHeaderH = 0, cols = {}, rows = {}, cells = {} }
  if #model.rows == 0 or #model.cols == 0 then return L end

  local padding, gap = cfg.padding, cfg.gap
  local showRowHeader = not (cfg.headers and cfg.headers.row == "none")
  local showColHeader = not (cfg.headers and cfg.headers.col == "none")

  local textW, rowH, lineH, measured = {}, {}, {}, {}

  local headerW, headerH = {}, 0
  local widestColHeader = 0
  for _, mods in ipairs(model.cols) do
    headerW[mods] = 0
    if showColHeader then
      local w, hh = measure(cfg.colNames[mods] or mods, "colHeader", nil, mods)
      headerW[mods], headerH = w, math.max(headerH, hh)
      widestColHeader = math.max(widestColHeader, w)
    end
    textW[mods] = headerW[mods]
  end
  if widestColHeader == 0 then headerH = 0 end

  local rowHeaderH = {}
  for _, button in ipairs(model.rows) do
    if showRowHeader then
      local w, hh = measure(cfg.rowNames[button] or tostring(button), "rowHeader", button, nil)
      L.rowHeaderW, rowHeaderH[button] = math.max(L.rowHeaderW, w), hh
    end
  end

  for _, button in ipairs(model.rows) do
    local tallest, count, anyTop, anyBottom = 0, 1, false, false
    for _, mods in ipairs(model.cols) do
      local slot = ns.Keys.slot(button, mods)
      local cell = model.cells[slot]
      if cell then
        measured[slot] = {}
        for _, kind in ipairs({ "friend", "either", "global", "special", "enemy", "enemyDead", "friendDead" }) do
          if cell[kind] then
            local w, hh = measure(cell[kind], kind, button, mods, cell.runs[kind])
            textW[mods] = math.max(textW[mods], w)
            tallest = math.max(tallest, hh)
            measured[slot][kind] = true
          end
        end
        for _, label in ipairs(cell.pinned or {}) do
          local w, hh = measure(label.text, label.kind, button, mods, label.runs)
          textW[mods] = math.max(textW[mods], w)
          tallest = math.max(tallest, hh)
        end
        local top, bottom, middle = shapeOf(cell)
        anyTop, anyBottom = anyTop or top, anyBottom or bottom
        count = math.max(count, (top and 1 or 0) + (bottom and 1 or 0) + middle)
      end
    end
    -- A row with nothing in it is still a line high.
    if tallest == 0 then
      local _, hh = measure("", "friend", button, model.cols[1])
      tallest = hh
    end
    if anyTop and anyBottom then count = math.max(count, 2) end
    lineH[button] = tallest
    rowH[button] = math.max(count * tallest + 2 * padding, rowHeaderH[button] or 0)
  end

  local colW = {}
  for _, mods in ipairs(model.cols) do colW[mods] = textW[mods] + 2 * padding end

  local mode = cfg.mode
  if mode == "fixed" or mode == "rows" then
    local w = (mode == "fixed" and cfg.fixedW and cfg.fixedW > 0 and cfg.fixedW) or largest(colW)
    for _, mods in ipairs(model.cols) do colW[mods] = w end
  end
  if mode == "fixed" or mode == "columns" then
    local hh = (mode == "fixed" and cfg.fixedH and cfg.fixedH > 0 and cfg.fixedH) or largest(rowH)
    for _, button in ipairs(model.rows) do rowH[button] = hh end
  end
  if mode == "manual" then
    for _, mods in ipairs(model.cols) do colW[mods] = cfg.manualWidths[mods] or colW[mods] end
  end

  L.colHeaderH = headerH
  local x = L.rowHeaderW > 0 and (L.rowHeaderW + gap) or 0
  for index, mods in ipairs(model.cols) do
    if index > 1 then x = x + gap end
    L.cols[mods] = { x = x, w = colW[mods] }
    x = x + colW[mods]
  end
  local y = headerH > 0 and (headerH + gap) or 0
  for index, button in ipairs(model.rows) do
    if index > 1 then y = y + gap end
    L.rows[button] = { y = y, h = rowH[button] }
    y = y + rowH[button]
  end
  L.width, L.height = x, y

  for _, button in ipairs(model.rows) do
    for _, mods in ipairs(model.cols) do
      local slot = ns.Keys.slot(button, mods)
      local cell = model.cells[slot]
      if cell then
        local height, step = rowH[button], lineH[button]
        local top, bottom, middle = shapeOf(cell)
        local lines = {}
        local function put(kind, at)
          lines[#lines + 1] = { kind = kind, text = cell[kind], runs = cell.runs[kind], y = at, h = step }
        end
        if top then put("friend", padding) end
        local start = padding + (top and step or 0)
        local space = height - 2 * padding - (top and step or 0) - (bottom and step or 0)
        local at = start + math.floor((space - middle * step) / 2)
        for _, kind in ipairs(MIDDLE) do
          if cell[kind] then
            put(kind, at)
            at = at + step
          end
        end
        for _, label in ipairs(cell.pinned or {}) do
          lines[#lines + 1] = {
            kind = label.kind, text = label.text, runs = label.runs, y = at, h = step, pinned = true,
          }
          at = at + step
        end
        for _, kind in ipairs(TARGETS) do
          if cell[kind] then put(kind, height - padding - step) end
        end
        L.cells[slot] = { x = L.cols[mods].x, y = L.rows[button].y, w = colW[mods], h = height, lines = lines }
      end
    end
  end
  return L
end
