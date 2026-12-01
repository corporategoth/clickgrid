-- Reordering by dragging: a tab beside every row and column, whatever the headers show. Nothing in the grid moves
-- or resizes until a tab is dropped somewhere new.
local _, ns = ...
local EditMode = { active = false, tabs = {} }
ns.EditMode = EditMode

local TAB_HEIGHT, ROW_TAB_WIDTH, SMALLEST = 18, 80, 14
local DONE_WIDTH, DONE_HEIGHT, MARKER = 60, 22, 3

local drag

local function say(text) print("ClickGrid: " .. text) end

local function cancel()
  drag = nil
  if EditMode.highlight then
    EditMode.highlight:Hide()
    EditMode.marker:Hide()
  end
end

local function keyName(axis, key)
  local settings = ns.settings()
  if axis == "rows" then return ns.Keys.buttonName(key, settings.buttonNames) end
  return ns.Keys.columnName(key, settings.colNames)
end

local function indexOf(list, key)
  for index, other in ipairs(list) do
    if other == key then return index end
  end
  return nil
end

-- Where a column or row starts and how long it is, along the way it moves.
local function span(axis, key)
  if axis == "cols" then
    local column = ns.Grid.layout.cols[key]
    return column.x, column.w
  end
  local row = ns.Grid.layout.rows[key]
  return row.y, row.h
end

-- Lays a texture over one stretch of the grid, across its whole width or height.
local function cover(texture, axis, start, length)
  local frame, layout, margin = ns.Grid.frame, ns.Grid.layout, ns.Grid.MARGIN
  texture:ClearAllPoints()
  if axis == "cols" then
    texture:SetSize(length, layout.height)
    texture:SetPoint("TOPLEFT", frame, "TOPLEFT", margin + start, -margin)
  else
    texture:SetSize(layout.width, length)
    texture:SetPoint("TOPLEFT", frame, "TOPLEFT", margin, -(margin + start))
  end
  texture:Show()
end

-- Called while the mouse is held on a tab. drag.before is how many rows or columns the pointer has passed.
function EditMode.update()
  if not drag then return end
  local frame, axis, margin = ns.Grid.frame, drag.axis, ns.Grid.MARGIN
  local cursorX, cursorY = GetCursorPosition()
  local scale = frame:GetEffectiveScale()
  local pointer
  if axis == "cols" then pointer = cursorX / scale - frame:GetLeft() - margin
  else pointer = frame:GetTop() - cursorY / scale - margin end

  local keys, before = ns.Grid.model[axis], 0
  for _, key in ipairs(keys) do
    local start, length = span(axis, key)
    if start + length / 2 < pointer then before = before + 1 end
  end
  drag.before = before

  local gap, boundary = ns.settings().layout.gap, nil
  if before < #keys then
    boundary = span(axis, keys[before + 1]) - math.ceil(gap / 2)
  else
    local start, length = span(axis, keys[#keys])
    boundary = start + length + math.floor(gap / 2)
  end
  local start, length = span(axis, drag.key)
  cover(EditMode.highlight, axis, start, length)
  cover(EditMode.marker, axis, boundary - math.floor(MARKER / 2), MARKER)
end

local function release(tab)
  if not drag or drag.axis ~= tab.axis or drag.key ~= tab.key then return end
  EditMode.update()
  local axis, key, before = drag.axis, drag.key, drag.before
  cancel()
  local from = indexOf(ns.Grid.model[axis], key)
  -- Taking the key out shifts everything after it back by one.
  local to = before + 1
  if from and to > from then to = before end
  if from and to ~= from then ns.Options.moveTo(axis, key, to) end
end

local function newTab()
  local tab = CreateFrame("Button", nil, ns.Grid.frame)
  local back = tab:CreateTexture(nil, "BACKGROUND")
  back:SetAllPoints(tab)
  back:SetColorTexture(0.25, 0.2, 0, 0.95)
  tab.label = tab:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  tab.label:SetAllPoints(tab)
  tab.label:SetWordWrap(false)
  tab:SetScript("OnMouseDown", function(self, button)
    if button == "LeftButton" then drag = { axis = self.axis, key = self.key } end
  end)
  tab:SetScript("OnMouseUp", release)
  -- A narrow column cuts its name short, so the whole name shows on hover.
  tab:SetScript("OnEnter", function(self)
    if GameTooltip then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText("Drag to move " .. keyName(self.axis, self.key))
      GameTooltip:Show()
    end
  end)
  tab:SetScript("OnLeave", function()
    if GameTooltip then GameTooltip:Hide() end
  end)
  return tab
end

local function createParts()
  local frame = ns.Grid.frame
  local done = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  done:SetSize(DONE_WIDTH, DONE_HEIGHT)
  done:SetPoint("TOPLEFT", frame, "TOPRIGHT", 4, 0)
  done:SetText("Done")
  done:SetScript("OnClick", function() EditMode.stop() end)
  EditMode.done = done
  EditMode.highlight = frame:CreateTexture(nil, "OVERLAY")
  EditMode.highlight:SetColorTexture(1, 0.82, 0, 0.2)
  EditMode.marker = frame:CreateTexture(nil, "OVERLAY")
  EditMode.marker:SetColorTexture(1, 1, 1, 1)
end

-- Called after every redraw of the grid, and when edit mode ends. A redraw drops a drag in progress.
function EditMode.draw()
  local frame, model, layout = ns.Grid.frame, ns.Grid.model, ns.Grid.layout
  if not frame then return end
  if EditMode.active and (not ns.settings().shown or layout.width == 0) then EditMode.active = false end
  if EditMode.active and not EditMode.done then createParts() end
  cancel()

  local count = 0
  if EditMode.active then
    local margin = ns.Grid.MARGIN
    for _, axis in ipairs({ "cols", "rows" }) do
      for _, key in ipairs(model[axis]) do
        count = count + 1
        local tab = EditMode.tabs[count] or newTab()
        EditMode.tabs[count] = tab
        tab.axis, tab.key = axis, key
        tab.label:SetText(keyName(axis, key))
        tab:ClearAllPoints()
        local start, length = span(axis, key)
        if axis == "cols" then
          tab:SetSize(length, TAB_HEIGHT)
          tab:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", margin + start, 2)
        else
          tab:SetSize(ROW_TAB_WIDTH, math.max(length, SMALLEST))
          tab:SetPoint("TOPRIGHT", frame, "TOPLEFT", -2, -(margin + start))
        end
        tab:EnableMouse(true)
        tab:Show()
      end
    end
  end
  for index = count + 1, #EditMode.tabs do
    EditMode.tabs[index]:EnableMouse(false)
    EditMode.tabs[index]:Hide()
  end
  if EditMode.done then EditMode.done:SetShown(EditMode.active) end
  -- Keeps the tabs and the button on screen when the grid is against an edge.
  if frame.SetClampRectInsets then
    if EditMode.active then frame:SetClampRectInsets(-(ROW_TAB_WIDTH + 2), DONE_WIDTH + 4, TAB_HEIGHT + 2, 0)
    else frame:SetClampRectInsets(0, 0, 0, 0) end
  end
end

function EditMode.start()
  if EditMode.active then return end
  if InCombatLockdown() then return say("you cannot edit the order in combat.") end
  if not ns.settings().shown then return say("show the grid first.") end
  if not ns.Grid.layout or ns.Grid.layout.width == 0 then return say("there is nothing to reorder yet.") end
  ns.Window.close()
  EditMode.active = true
  ns.Refresh()
end

function EditMode.stop()
  if not EditMode.active then return end
  EditMode.active = false
  -- At once, so that nothing stays clickable going into a fight; the grid itself follows on the next frame.
  EditMode.draw()
  ns.Refresh()
end

function EditMode.toggle()
  if EditMode.active then EditMode.stop() else EditMode.start() end
end

local combat = CreateFrame("Frame")
combat:RegisterEvent("PLAYER_REGEN_DISABLED")
combat:SetScript("OnEvent", function() EditMode.stop() end)
