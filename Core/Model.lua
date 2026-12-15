-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local _, ns = ...
local Model = {}
ns.Model = Model

local LINES = { "friend", "friendDead", "enemy", "enemyDead", "either", "global", "special" }
local TARGET_LINES = { friendDead = true, enemy = true, enemyDead = true }
local BASE_ROWS = { 1, 3, 2, 5, 4 }
local BASE_COLS = { "", "CTRL", "SHIFT", "ALT" }

local function splitSlot(key)
  local button, mods = key:match("^([^|]+)|([^|]*)")
  return tonumber(button) or button, mods
end

local function addRun(runs, entry)
  for _, run in ipairs(runs) do
    if run.text == entry.text then
      -- A name that is learned in any form counts as learned, and keeps the learned entry's data.
      if run.unknown and not entry.unknown then
        run.unknown = false
        run.icon, run.ref, run.when = entry.icon, entry.ref, entry.when
      elseif not entry.unknown and (entry.when ~= run.when or entry.ref ~= run.ref) then
        -- The same name under other conditions: it can be cast if any of them allows it.
        run.variants = run.variants or {}
        run.variants[#run.variants + 1] = { text = entry.text, unknown = false, ref = entry.ref, when = entry.when }
      end
      return
    end
  end
  runs[#runs + 1] = {
    text = entry.text, unknown = entry.unknown == true, icon = entry.icon, ref = entry.ref, when = entry.when,
  }
end

function Model.build(entries, overrides, dropEmpty, unlearned, order)
  local slots = {}
  local function linesFor(slot)
    slots[slot] = slots[slot] or {}
    return slots[slot]
  end

  for _, entry in ipairs(entries) do
    if not (entry.unknown and unlearned ~= "dim") then
      local lines = linesFor(ns.Keys.slot(entry.button, entry.mods))
      lines[entry.line] = lines[entry.line] or {}
      addRun(lines[entry.line], entry)
    end
  end

  local pinned = {}
  for key, override in pairs(overrides or {}) do
    local slot, line
    if type(key) == "string" and type(override) == "table" then slot, line = key:match("^(.*)|([^|]+)$") end
    -- One that names no cell of the grid is left in saved settings, and not drawn.
    if slot and not ns.Keys.valid(splitSlot(slot)) then slot = nil end
    if slot then
      if override.hidden then
        if slots[slot] then slots[slot][line] = nil end
      elseif override.text and override.text ~= "" then
        local lines = linesFor(slot)
        -- The label remembers the casts it replaces, so that it can dim when they would.
        local run = { text = override.text, unknown = false }
        if not override.noDim then run.follows = lines[line] end
        if override.always and TARGET_LINES[line] then
          lines[line] = nil
          pinned[slot] = pinned[slot] or {}
          pinned[slot][line] = run
        else
          lines[line] = { run }
        end
      end
    end
  end

  local cells, usedRows, usedCols = {}, {}, {}
  for slot, lines in pairs(slots) do
    local cell
    -- Labels that always show, in the order of the lines they were typed for.
    for _, line in ipairs(LINES) do
      local run = pinned[slot] and pinned[slot][line]
      if run then
        cell = cell or { runs = {} }
        cell.pinned = cell.pinned or {}
        cell.pinned[#cell.pinned + 1] = { kind = line, text = run.text, runs = { run } }
      end
    end
    for _, line in ipairs(LINES) do
      local runs = lines[line]
      if runs then
        cell = cell or { runs = {} }
        local texts = {}
        for i, run in ipairs(runs) do texts[i] = run.text end
        cell[line] = table.concat(texts, " / ")
        cell.runs[line] = runs
      end
    end
    if cell then
      cells[slot] = cell
      local button, mods = splitSlot(slot)
      usedRows[button], usedCols[mods] = true, true
    end
  end

  if not dropEmpty then
    for _, button in ipairs(BASE_ROWS) do usedRows[button] = true end
    for _, mods in ipairs(BASE_COLS) do usedCols[mods] = true end
  end

  local function keys(set)
    local out = {}
    for key in pairs(set) do out[#out + 1] = key end
    return out
  end

  order = order or {}
  return {
    rows = ns.Keys.arrange(keys(usedRows), order.rows), cols = ns.Keys.arrange(keys(usedCols), order.cols, "col"),
    cells = cells,
  }
end
