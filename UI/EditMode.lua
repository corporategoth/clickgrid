-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- Reordering by dragging. Grab areas lie over the headers, so nothing is added to the grid and nothing in it moves
-- or resizes until a header is dropped somewhere new. Where a side has no headers, the cells are grabbed instead.
local _, ns = ...
local EditMode = { active = false, zones = {} }
ns.EditMode = EditMode

local MARKER = 3
-- How far the pointer must go, on a grid without headers, before its direction says rows or columns.
local THRESHOLD = 4

local drag

local function say(text) print("ClickGrid: " .. text) end

local function indexOf(list, key)
  for index, other in ipairs(list) do
    if other == key then return index end
  end
  return nil
end

-- Rectangles are { x, y, width, height } in the layout's coordinates, covering headers and cells alike.
local function columnRect(mods)
  local column = ns.Grid.layout.cols[mods]
  return { column.x, 0, column.w, ns.Grid.layout.height }
end

local function rowRect(button)
  local row = ns.Grid.layout.rows[button]
  return { 0, row.y, ns.Grid.layout.width, row.h }
end

local function cornerRects()
  local layout = ns.Grid.layout
  return { { 0, 0, layout.width, layout.colHeaderH }, { 0, 0, layout.rowHeaderW, layout.height } }
end

local function place(object, rect)
  local margin = ns.Grid.MARGIN
  object:ClearAllPoints()
  object:SetSize(rect[3], rect[4])
  object:SetPoint("TOPLEFT", ns.Grid.frame, "TOPLEFT", margin + rect[1], -(margin + rect[2]))
  object:Show()
end

local function light(rects)
  for index, texture in ipairs(EditMode.highlights or {}) do
    if rects[index] then place(texture, rects[index]) else texture:Hide() end
  end
end

local function cancel()
  drag = nil
  if EditMode.highlights then
    light({})
    EditMode.marker:Hide()
  end
end

-- Pointer position in the layout's coordinates.
local function pointer()
  local frame, margin = ns.Grid.frame, ns.Grid.MARGIN
  local cursorX, cursorY = GetCursorPosition()
  local scale = frame:GetEffectiveScale()
  return cursorX / scale - frame:GetLeft() - margin, frame:GetTop() - cursorY / scale - margin
end

local function hover(zone)
  if drag or not EditMode.active then return end
  if zone.axis == "cols" then light({ columnRect(zone.key) })
  elseif zone.axis == "rows" then light({ rowRect(zone.key) })
  elseif zone.axis == "corner" then light(cornerRects())
  else
    local rects = {}
    if ns.Grid.layout.rowHeaderW == 0 then rects[#rects + 1] = rowRect(zone.row) end
    if ns.Grid.layout.colHeaderH == 0 then rects[#rects + 1] = columnRect(zone.col) end
    light(rects)
  end
end

local function unhover()
  if not drag then light({}) end
end

-- The gear sits in the corner, so it speaks for the corner too.
function EditMode.hoverCorner()
  local layout = ns.Grid.layout
  if layout and layout.rowHeaderW > 0 and layout.colHeaderH > 0 then hover({ axis = "corner" }) end
end

EditMode.unhover = unhover

-- Called while the mouse is held on a grab area. drag.before is how many rows or columns the pointer has passed.
function EditMode.update()
  if not drag then return end
  local x, y = pointer()
  if not drag.axis then
    local across, down = math.abs(x - drag.x), math.abs(y - drag.y)
    if math.max(across, down) < THRESHOLD then return end
    if across > down then drag.axis, drag.key = "cols", drag.col
    else drag.axis, drag.key = "rows", drag.row end
  end

  local axis = drag.axis
  local along = axis == "cols" and x or y
  local keys, before = ns.Grid.model[axis], 0
  local function span(key)
    if axis == "cols" then return ns.Grid.layout.cols[key].x, ns.Grid.layout.cols[key].w end
    return ns.Grid.layout.rows[key].y, ns.Grid.layout.rows[key].h
  end
  for _, key in ipairs(keys) do
    local start, length = span(key)
    if start + length / 2 < along then before = before + 1 end
  end
  drag.before = before

  local gap, boundary = ns.settings().layout.gap, nil
  if before < #keys then
    boundary = span(keys[before + 1]) - math.ceil(gap / 2)
  else
    local start, length = span(keys[#keys])
    boundary = start + length + math.floor(gap / 2)
  end
  light({ axis == "cols" and columnRect(drag.key) or rowRect(drag.key) })
  local at = boundary - math.floor(MARKER / 2)
  if axis == "cols" then place(EditMode.marker, { at, 0, MARKER, ns.Grid.layout.height })
  else place(EditMode.marker, { 0, at, ns.Grid.layout.width, MARKER }) end
end

local function press(zone, button)
  if button ~= "LeftButton" or zone.axis == "corner" then return end
  local x, y = pointer()
  drag = { zone = zone, x = x, y = y }
  if zone.axis == "cell" then
    drag.row, drag.col = zone.row, zone.col
    -- With headers on one side, a cell stands in for the other side's.
    if ns.Grid.layout.rowHeaderW > 0 then drag.axis, drag.key = "cols", zone.col
    elseif ns.Grid.layout.colHeaderH > 0 then drag.axis, drag.key = "rows", zone.row end
  else
    drag.axis, drag.key = zone.axis, zone.key
  end
end

-- The settings screen may be open while the mode changes from outside it. A frame later, so that a control of
-- that screen which caused this is finished with first.
local function redrawSettings()
  C_Timer.After(0, function()
    ns.Window.refresh()
    local registry = LibStub and LibStub("AceConfigRegistry-3.0", true)
    if registry then registry:NotifyChange("ClickGrid") end
  end)
end

local function release(zone)
  if not drag or drag.zone ~= zone then return end
  EditMode.update()
  local axis, key, before = drag.axis, drag.key, drag.before
  cancel()
  if not axis or not before then return end
  local from = indexOf(ns.Grid.model[axis], key)
  -- Taking the key out shifts everything after it back by one.
  local to = before + 1
  if from and to > from then to = before end
  if from and to ~= from then
    ns.Options.moveTo(axis, key, to)
    redrawSettings()
  end
end

local function newZone()
  local zone = CreateFrame("Button", nil, ns.Grid.frame)
  -- A faint tint marks what can be grabbed.
  local tint = zone:CreateTexture(nil, "BACKGROUND")
  tint:SetAllPoints(zone)
  tint:SetColorTexture(1, 0.82, 0, 0.08)
  zone:SetScript("OnMouseDown", press)
  zone:SetScript("OnMouseUp", release)
  zone:SetScript("OnEnter", hover)
  zone:SetScript("OnLeave", unhover)
  return zone
end

local function createHighlights()
  local frame = ns.Grid.frame
  EditMode.highlights = {}
  for index = 1, 2 do
    local texture = frame:CreateTexture(nil, "OVERLAY")
    texture:SetColorTexture(1, 0.82, 0, 0.2)
    texture:Hide()
    EditMode.highlights[index] = texture
  end
  EditMode.marker = frame:CreateTexture(nil, "OVERLAY")
  EditMode.marker:SetColorTexture(1, 1, 1, 1)
  EditMode.marker:Hide()
end

-- What can be grabbed: { axis, key or row and col, rect }.
local function wanted()
  local model, layout, out = ns.Grid.model, ns.Grid.layout, {}
  local rowHeaders, colHeaders = layout.rowHeaderW > 0, layout.colHeaderH > 0
  if colHeaders then
    for _, mods in ipairs(model.cols) do
      local column = layout.cols[mods]
      out[#out + 1] = { axis = "cols", key = mods, rect = { column.x, 0, column.w, layout.colHeaderH } }
    end
  end
  if rowHeaders then
    for _, button in ipairs(model.rows) do
      local row = layout.rows[button]
      out[#out + 1] = { axis = "rows", key = button, rect = { 0, row.y, layout.rowHeaderW, row.h } }
    end
  end
  if rowHeaders and colHeaders then
    out[#out + 1] = { axis = "corner", rect = { 0, 0, layout.rowHeaderW, layout.colHeaderH } }
  else
    for _, button in ipairs(model.rows) do
      for _, mods in ipairs(model.cols) do
        local column, row = layout.cols[mods], layout.rows[button]
        out[#out + 1] = { axis = "cell", row = button, col = mods, rect = { column.x, row.y, column.w, row.h } }
      end
    end
  end
  return out
end

-- Called after every redraw of the grid, and when edit mode ends. A redraw drops a drag in progress.
function EditMode.draw()
  if not ns.Grid.frame then return end
  if EditMode.active and (not ns.settings().shown or ns.Grid.layout.width == 0) then
    EditMode.active = false
    redrawSettings()
  end
  if EditMode.active and not EditMode.highlights then createHighlights() end
  cancel()

  local areas = EditMode.active and wanted() or {}
  for index, area in ipairs(areas) do
    local zone = EditMode.zones[index] or newZone()
    EditMode.zones[index] = zone
    zone.axis, zone.key, zone.row, zone.col = area.axis, area.key, area.row, area.col
    place(zone, area.rect)
    zone:EnableMouse(true)
  end
  for index = #areas + 1, #EditMode.zones do
    EditMode.zones[index]:EnableMouse(false)
    EditMode.zones[index]:Hide()
  end
end

function EditMode.start()
  if EditMode.active then return end
  if InCombatLockdown() then return say("you cannot edit the order in combat.") end
  if not ns.settings().shown then return say("show the grid first.") end
  if not ns.Grid.layout or ns.Grid.layout.width == 0 then return say("there is nothing to reorder yet.") end
  EditMode.active = true
  ns.Refresh()
  redrawSettings()
end

function EditMode.stop()
  if not EditMode.active then return end
  EditMode.active = false
  -- At once, so that nothing stays clickable going into a fight; the grid itself follows on the next frame.
  EditMode.draw()
  ns.Refresh()
  redrawSettings()
end

function EditMode.toggle()
  if EditMode.active then EditMode.stop() else EditMode.start() end
end

local combat = CreateFrame("Frame")
combat:RegisterEvent("PLAYER_REGEN_DISABLED")
combat:SetScript("OnEvent", function() EditMode.stop() end)
