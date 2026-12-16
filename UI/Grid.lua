-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- Draws the grid with plain, non-secure frames, so text may change during combat.
local _, ns = ...
local Grid = {}
ns.Grid = Grid

local MARGIN = 6
Grid.MARGIN = MARGIN
local SPACING = 2
local MIN_WIDTH = 30
local TARGET_KINDS = { enemy = true, enemyDead = true, friendDead = true }

local GEAR_TEXTURE = "Interface\\AddOns\\ClickGrid\\Media\\Headers\\gear.tga"
local GEAR_SIZE, GEAR_SMALLEST = 16, 8

local frame, measureText, placeholder
local pools = { text = {}, icon = {}, edge = {}, back = {} }
local used = { text = 0, icon = 0, edge = 0, back = 0 }
local casts, targeted = {}, {}
local settings, targetLine, dimPredicate, drag
Grid.handles = {}

local function media(kind, name)
  local lib = LibStub and LibStub("LibSharedMedia-3.0", true)
  return lib and lib:Fetch(kind, name, true)
end


local function styleOf(kind, button, mods)
  local function get(prop) return ns.Style.resolve(settings.styles, prop, kind, button, mods) end
  local outline = get("outline")
  return {
    font = media("font", get("font")) or STANDARD_TEXT_FONT, size = get("size") or 16,
    outline = (outline and outline ~= "NONE") and outline or "", shadow = get("shadow") == "on",
    color = get("color") or { 1, 1, 1, 1 },
  }
end

local function applyFont(fs, style)
  if not fs:SetFont(style.font, style.size, style.outline) then
    fs:SetFont(STANDARD_TEXT_FONT, style.size, style.outline)
  end
  fs:SetShadowOffset(style.shadow and 1 or 0, style.shadow and -1 or 0)
  fs:SetShadowColor(0, 0, 0, style.shadow and 1 or 0)
end

local function textWidth(text, style)
  applyFont(measureText, style)
  measureText:SetText(text)
  local width = measureText.GetUnboundedStringWidth and measureText:GetUnboundedStringWidth()
      or measureText:GetStringWidth()
  -- A little slack, so rounding never truncates text that was given its own width.
  return math.ceil(width) + 1
end

-- A thickness in whole screen pixels, never less than one. A line thinner than a pixel, which one unit is at small
-- interface scales, can round away to nothing at some positions.
local function pixels(units)
  local height
  if GetPhysicalScreenSize then height = select(2, GetPhysicalScreenSize()) end
  local scale = frame and frame:GetEffectiveScale()
  if not height or height <= 0 or not scale or scale <= 0 then return units end
  local pixel = 768 / height / scale
  return math.max(1, math.floor(units / pixel + 0.5)) * pixel
end

local function iconSize(style)
  if settings.iconSize and settings.iconSize > 0 then return settings.iconSize end
  return style.size
end

-- The pieces of one line, left to right, with their natural widths. Used to measure and to draw.
local function compose(text, kind, button, mods, runs)
  local style = styleOf(kind, button, mods)
  local segments, width, height = {}, 0, style.size
  local previous
  for _, run in ipairs(runs or { { text = text } }) do
    local parts = ns.Icons.runParts(run, settings.castDisplay)
    if previous then
      if previous.text and parts.text and not parts.icon then
        local w = textWidth(" / ", style)
        segments[#segments + 1] = { separator = " / ", w = w, run = run }
        width = width + w
      else
        width = width + SPACING * 2
        segments[#segments + 1] = { space = true, w = SPACING * 2 }
      end
    end
    if parts.icon then
      local size = iconSize(style)
      local border = settings.iconBorder and pixels(1) or 0
      segments[#segments + 1] = { icon = parts.icon, w = size + border * 2, size = size, border = border, run = run }
      width = width + size + border * 2
      height = math.max(height, size + border * 2)
      if parts.text then
        segments[#segments + 1] = { space = true, w = SPACING }
        width = width + SPACING
      end
    end
    if parts.text then
      local w = textWidth(parts.text, style)
      segments[#segments + 1] = { text = parts.text, w = w, run = run }
      width = width + w
    end
    previous = parts
  end
  return segments, width, height, style
end

local function headerParts(kind, key)
  local axis = kind == "rowHeader" and "row" or "col"
  if settings.headers[axis] ~= "icons" then return nil end
  return ns.Icons.header(axis, key)
end

local function headerIconSize(style)
  return math.floor(style.size * 1.4)
end

local function measure(text, kind, button, mods, runs)
  if kind == "rowHeader" or kind == "colHeader" then
    local style = styleOf(kind, button, mods)
    local parts = headerParts(kind, kind == "rowHeader" and button or mods)
    if not parts then return textWidth(text, style), style.size end
    local size, width = headerIconSize(style), 0
    for index, part in ipairs(parts) do
      width = width + (part.wide and size * 2 or size) + (index > 1 and SPACING or 0)
    end
    return width, size
  end
  local _, width, height = compose(text, kind, button, mods, runs)
  return width, height
end

local function acquire(pool, create)
  used[pool] = used[pool] + 1
  local object = pools[pool][used[pool]]
  if not object then
    object = create()
    pools[pool][used[pool]] = object
  end
  object:ClearAllPoints()
  object:SetAlpha(1)
  object:Show()
  return object
end

local function newText() return frame:CreateFontString(nil, "OVERLAY") end
local function newIcon() return frame:CreateTexture(nil, "ARTWORK") end
local function newEdge() return frame:CreateTexture(nil, "BORDER") end
local function newBack() return frame:CreateTexture(nil, "BACKGROUND") end

local function releaseAll()
  for name, pool in pairs(pools) do
    for _, object in ipairs(pool) do object:Hide() end
    used[name] = 0
  end
end

local function drawText(text, style, x, y, width, height)
  local fs = acquire("text", newText)
  applyFont(fs, style)
  fs:SetWordWrap(false)
  fs:SetJustifyH("LEFT")
  fs:SetJustifyV("MIDDLE")
  fs:SetTextColor(unpack(style.color))
  fs:SetText(text)
  fs:SetSize(width, height)
  fs:SetPoint("TOPLEFT", frame, "TOPLEFT", MARGIN + x, -(MARGIN + y))
  return fs
end

local function drawTexture(pool, create, x, y, width, height)
  local texture = acquire(pool, create)
  texture:SetSize(width, height)
  texture:SetPoint("TOPLEFT", frame, "TOPLEFT", MARGIN + x, -(MARGIN + y))
  return texture
end

local function drawLine(line, cell, button, mods)
  local segments, width, _, style = compose(line.text, line.kind, button, mods, line.runs)
  local inner = math.max(cell.w - 2 * settings.layout.padding, 1)
  local scale = 1
  if width > inner then
    local textTotal, fixed = 0, 0
    for _, segment in ipairs(segments) do
      if segment.text then textTotal = textTotal + segment.w else fixed = fixed + segment.w end
    end
    if textTotal > 0 then scale = math.max(inner - fixed, 0) / textTotal end
    width = math.min(width, inner)
  end

  -- Each line is aligned by itself. Left aligned, that also puts the pictures in a straight column.
  local padding = settings.layout.padding
  local x = cell.x + math.floor((cell.w - width) / 2)
  if settings.cellAlign == "LEFT" then x = cell.x + padding
  elseif settings.cellAlign == "RIGHT" then x = cell.x + cell.w - padding - width end
  local y = cell.y + line.y
  local drawn = {}
  for _, segment in ipairs(segments) do
    local w = segment.w
    if segment.text then
      -- Truncated by the game with an ellipsis when narrower than the text.
      w = scale < 1 and math.max(math.floor(segment.w * scale), 1) or segment.w
      local fs = drawText(segment.text, style, x, y, w, line.h)
      drawn[#drawn + 1] = fs
      Grid.placed[#Grid.placed + 1] = {
        object = fs, slot = ns.Keys.slot(button, mods), kind = line.kind, text = segment.text,
        offset = x - cell.x, box = w, cell = cell.w,
      }
      casts[#casts + 1] = { object = fs, run = segment.run, kind = line.kind, button = button, mods = mods }
    elseif segment.separator then
      drawn[#drawn + 1] = drawText(segment.separator, style, x, y, w, line.h)
    elseif segment.icon then
      local top = y + math.floor((line.h - segment.size) / 2)
      local edge
      if segment.border > 0 then
        local side = segment.size + 2 * segment.border
        edge = drawTexture("edge", newEdge, x, top - segment.border, side, side)
        edge:SetColorTexture(unpack(style.color))
        drawn[#drawn + 1] = edge
      end
      local icon = drawTexture("icon", newIcon, x + segment.border, top, segment.size, segment.size)
      icon:SetTexture(segment.icon)
      icon:SetVertexColor(1, 1, 1, 1)
      icon:SetDesaturated(false)
      drawn[#drawn + 1] = icon
      casts[#casts + 1] = { object = icon, edge = edge, run = segment.run, kind = line.kind, button = button, mods = mods }
    end
    x = x + w
  end
  if TARGET_KINDS[line.kind] and not line.pinned then
    for _, object in ipairs(drawn) do targeted[#targeted + 1] = { object = object, kind = line.kind } end
  end
end

local function drawHeader(kind, text, key, x, y, width, height, horizontal, vertical)
  local button = kind == "rowHeader" and key or nil
  local mods = kind == "colHeader" and key or nil
  local style = styleOf(kind, button, mods)
  local w, h = measure(text, kind, button, mods)
  local parts = headerParts(kind, key)
  -- A header keeps inside its column, which may be set narrower than it: words are cut short, pictures shrink.
  local size = headerIconSize(style)
  if parts then
    local units = 0
    for _, part in ipairs(parts) do units = units + (part.wide and 2 or 1) end
    local spacing = SPACING * math.max(#parts - 1, 0)
    if units > 0 and w > width then
      size = math.max(math.floor((width - spacing) / units), 1)
      w, h = units * size + spacing, size
    end
  else
    w = math.min(w, width)
  end
  if horizontal == "CENTER" then x = x + math.floor((width - w) / 2)
  elseif horizontal == "RIGHT" then x = x + width - w end
  if vertical == "MIDDLE" then y = y + math.floor((height - h) / 2)
  elseif vertical == "BOTTOM" then y = y + height - h end

  if not parts then
    drawText(text, style, x, y, w, h)
    return
  end
  for _, part in ipairs(parts) do
    local partW = part.wide and size * 2 or size
    local axis = kind == "rowHeader" and "row" or "col"
    for _, layer in ipairs(part.layers) do
      local icon = drawTexture("icon", newIcon, x, y, partW, size)
      icon:SetTexture(layer.texture)
      icon:SetVertexColor(unpack(ns.Style.iconColor(settings.headerIcons, axis, key, layer.part)))
      icon:SetDesaturated(false)
    end
    if part.label then
      local labelStyle = {
        font = style.font, size = math.max(math.floor(size * 0.55), 8), outline = "OUTLINE",
        shadow = false, color = style.color,
      }
      local fs = drawText(part.label, labelStyle, x, y, partW, size)
      fs:SetJustifyH("CENTER")
    end
    x = x + partW + SPACING
  end
end

local function paint(color, x, y, width, height, layer)
  local texture = drawTexture("back", newBack, x, y, width, height)
  texture:SetDrawLayer("BACKGROUND", layer)
  texture:SetColorTexture(unpack(color))
end

-- How bright one way of casting a name is for the cast drawn.
local function fadeOne(run, cast)
  if run.unknown then return settings.unlearnedAlpha end
  if dimPredicate and dimPredicate(run, cast.kind, cast.button, cast.mods) then return settings.dimUnusable.alpha end
  return 1
end

-- The brightest of the ways the name can be cast.
local function fade(run, cast)
  local alpha = fadeOne(run, cast)
  if run.variants then
    for _, variant in ipairs(run.variants) do alpha = math.max(alpha, fadeOne(variant, cast)) end
  end
  return alpha
end

local function applyDim()
  for _, cast in ipairs(casts) do
    local alpha = fade(cast.run, cast)
    -- A typed label dims only when every cast it replaces would, as much as the brightest of them.
    if cast.run.follows then
      alpha = nil
      for _, run in ipairs(cast.run.follows) do alpha = math.max(alpha or 0, fade(run, cast)) end
      alpha = alpha or 1
    end
    cast.object:SetAlpha(alpha)
    if cast.object.SetDesaturated and not cast.object.SetText then cast.object:SetDesaturated(alpha < 1) end
    if cast.edge then cast.edge:SetAlpha(alpha) end
  end
end

local function applyTarget()
  for _, item in ipairs(targeted) do item.object:SetShown(item.kind == targetLine) end
end

-- The position is that of one point of the grid, its anchor. The grid grows away from it: a top left anchor to the
-- right and down, a center one evenly to every side.
---@param point string?
local function savePosition(point)
  point = point or settings.position.point
  local x, y = frame:GetLeft(), frame:GetTop()
  if point:find("RIGHT") then x = x + frame:GetWidth()
  elseif not point:find("LEFT") then x = x + frame:GetWidth() / 2 end
  if point:find("BOTTOM") then y = y - frame:GetHeight()
  elseif not point:find("TOP") then y = y - frame:GetHeight() / 2 end
  settings.position = { point = point, relativePoint = "BOTTOMLEFT", x = x, y = y }
end

local function place()
  local position = settings.position
  frame:ClearAllPoints()
  frame:SetPoint(position.point, UIParent, position.relativePoint or position.point, position.x, position.y)
end

-- Changes the anchor without moving the grid.
function Grid.setAnchor(point)
  savePosition(point)
  place()
end

local function endDrag()
  if not drag then return end
  savePosition(drag.anchor)
  drag = nil
  place()
end

local function dragWidth()
  if not drag then return end
  local cursor = GetCursorPosition() / frame:GetEffectiveScale()
  local width = math.max(MIN_WIDTH, math.floor(drag.width + cursor - drag.start))
  if settings.layout.manualWidths[drag.mods] ~= width then
    settings.layout.manualWidths[drag.mods] = width
    ns.Refresh()
  end
end

local function handle(index)
  local out = Grid.handles[index]
  if out then return out end
  out = CreateFrame("Button", nil, frame)
  local mark = out:CreateTexture(nil, "OVERLAY")
  mark:SetAllPoints(out)
  mark:SetColorTexture(1, 0.82, 0, 0.5)
  ---@param self table
  out:SetScript("OnMouseDown", function(self)
    -- Anchored by its top left corner, the grid grows only to the right of the column being dragged.
    local anchor = settings.position.point
    savePosition("TOPLEFT")
    place()
    drag = { mods = self.mods, width = self.columnWidth, anchor = anchor,
             start = GetCursorPosition() / frame:GetEffectiveScale() }
  end)
  out:SetScript("OnMouseUp", endDrag)
  out:SetScript("OnHide", function() end)
  Grid.handles[index] = out
  return out
end

local function drawHandles(model, layout)
  local wanted = settings.layout.mode == "manual" and not settings.locked and not ns.EditMode.active
  local count = 0
  if wanted then
    for _, mods in ipairs(model.cols) do
      local column = layout.cols[mods]
      if column then
        count = count + 1
        local h = handle(count)
        h.mods, h.columnWidth = mods, column.w
        h:ClearAllPoints()
        h:SetSize(4, layout.height)
        h:SetPoint("TOPLEFT", frame, "TOPLEFT", MARGIN + column.x + column.w - 2, -MARGIN)
        h:EnableMouse(true)
        h:Show()
      end
    end
  end
  for index = count + 1, #Grid.handles do
    Grid.handles[index]:EnableMouse(false)
    Grid.handles[index]:Hide()
  end
end

local function createGear()
  local gear = CreateFrame("Button", nil, frame)
  gear.art = gear:CreateTexture(nil, "OVERLAY")
  gear.art:SetAllPoints(gear)
  gear.art:SetTexture(GEAR_TEXTURE)
  gear.art:SetVertexColor(1, 0.82, 0, 1)
  gear:SetAlpha(0.6)
  gear:SetFrameLevel(frame:GetFrameLevel() + 5)
  gear:SetScript("OnClick", function() ns.Options.open() end)
  gear:SetScript("OnEnter", function(self)
    self:SetAlpha(1)
    ns.EditMode.hoverCorner()
    if GameTooltip then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText("ClickGrid settings")
      GameTooltip:Show()
    end
  end)
  gear:SetScript("OnLeave", function(self)
    self:SetAlpha(0.6)
    ns.EditMode.unhover()
    if GameTooltip then GameTooltip:Hide() end
  end)
  return gear
end

-- In the corner where the headers meet, or just outside the top left when there is no corner.
local function drawGear(layout, empty)
  local gear = Grid.gear
  local wanted = settings.gear and not (empty and settings.locked)
  gear:SetShown(wanted)
  gear:EnableMouse(wanted)
  local size = math.min(GEAR_SIZE, layout.rowHeaderW, layout.colHeaderH)
  local outside = wanted and size < GEAR_SMALLEST
  -- A gear outside the grid is kept on screen along with it.
  if frame.SetClampRectInsets then frame:SetClampRectInsets(outside and -GEAR_SIZE or 0, 0, 0, 0) end
  if not wanted then return end
  gear:ClearAllPoints()
  if not outside then
    gear:SetSize(size, size)
    gear:SetPoint("TOPLEFT", frame, "TOPLEFT", MARGIN + math.floor((layout.rowHeaderW - size) / 2),
                  -(MARGIN + math.floor((layout.colHeaderH - size) / 2)))
  else
    gear:SetSize(GEAR_SIZE, GEAR_SIZE)
    gear:SetPoint("TOPRIGHT", frame, "TOPLEFT", 0, 0)
  end
end

local function rightClickOpens()
  return settings.rightClick == "always" or (settings.rightClick == "unlocked" and not settings.locked)
end

local function create()
  frame = CreateFrame("Frame", "ClickGridFrame", UIParent, "BackdropTemplate")
  Grid.frame = frame
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self)
    if not settings.locked and not ns.EditMode.active then self:StartMoving() end
  end)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    savePosition()
    place()
  end)
  frame:SetScript("OnUpdate", function()
    dragWidth()
    ns.EditMode.update()
  end)
  frame:SetScript("OnMouseUp", function(_, button)
    if button == "RightButton" and rightClickOpens() then ns.Options.open() end
  end)
  Grid.gear = createGear()
  Grid.border = CreateFrame("Frame", nil, frame, "BackdropTemplate")
  -- On the grid's own level, so its edges stay under the icons and text.
  Grid.border:SetFrameLevel(frame:GetFrameLevel())
  measureText = frame:CreateFontString(nil, "OVERLAY")
  measureText.isMeasure = true
  measureText:Hide()
  placeholder = frame:CreateFontString(nil, "OVERLAY")
end

-- Where each cast's text went, with what the game itself reports for it. For /clickgrid debug.
function Grid.describe()
  if not settings then return {} end
  local lines = {}
  for _, item in ipairs(Grid.placed) do
    lines[#lines + 1] = string.format("  %s %s %s: offset %d, box %d, drawn text %s, cell %d, justify %s",
      item.slot, item.kind, item.text, item.offset, item.box, tostring(item.object:GetStringWidth()), item.cell,
      tostring(item.object:GetJustifyH()))
  end
  table.sort(lines)
  table.insert(lines, 1, string.format("  cell alignment = %s, casts shown as = %s, sizing = %s",
    tostring(settings.cellAlign), tostring(settings.castDisplay), tostring(settings.layout.mode)))
  return lines
end

Grid.placed, Grid.rules = {}, {}

function Grid.applyLock(locked)
  if not frame then return end
  -- A locked grid lets clicks through, unless right-clicking it must always work.
  frame:EnableMouse(not locked or settings.rightClick == "always")
  if locked then
    endDrag()
    for _, h in ipairs(Grid.handles) do
      h:EnableMouse(false)
      h:Hide()
    end
  end
end

-- The part of the grid that the lines box: all of it, or only the cells.
local function boxed(model, layout)
  if settings.lines.headers then return 0, 0 end
  return layout.cols[model.cols[1]].x, layout.rows[model.rows[1]].y
end

local function rule(x, y, width, height)
  paint(settings.lines.color, x, y, width, height, 0)
  Grid.rules[#Grid.rules + 1] = { x = x, y = y, w = width, h = height }
end

-- One line through the middle of every gap between neighbors, across the whole of the boxed part.
local function drawRules(model, layout)
  local left, top = boxed(model, layout)
  local thickness, gap = pixels(settings.lines.thickness), settings.layout.gap
  local function before(start) return math.floor(start - (gap + thickness) / 2) end
  for index, mods in ipairs(model.cols) do
    local x = layout.cols[mods].x
    if index > 1 or x > left then rule(before(x), top, thickness, layout.height - top) end
  end
  for index, button in ipairs(model.rows) do
    local y = layout.rows[button].y
    if index > 1 or y > top then rule(left, before(y), layout.width - left, thickness) end
  end
end

-- The border has its own frame, level with the grid so that it stays behind the contents. It surrounds everything,
-- headers included.
local function drawBorder(layout, empty)
  local border = settings.border
  if not Grid.border.SetBackdrop then return end
  if not border.enabled or empty then
    Grid.border:SetBackdrop(nil)
    return
  end
  Grid.border:ClearAllPoints()
  Grid.border:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
  Grid.border:SetSize(layout.width + 2 * MARGIN, layout.height + 2 * MARGIN)
  Grid.border:SetBackdrop({
    edgeFile = media("border", border.texture) or "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = border.size,
  })
  Grid.border:SetBackdropBorderColor(unpack(border.color))
end

function Grid.rebuild(model, newSettings)
  settings = newSettings
  Grid.model = model
  if not frame then create() end
  releaseAll()
  casts, targeted = {}, {}
  Grid.placed, Grid.rules = {}, {}

  local rowNames, colNames = {}, {}
  for _, button in ipairs(model.rows) do rowNames[button] = ns.Keys.buttonName(button, settings.buttonNames) end
  for _, mods in ipairs(model.cols) do colNames[mods] = ns.Keys.columnName(mods, settings.colNames) end
  local layout = ns.Layout.compute(model, {
    mode = settings.layout.mode, fixedW = settings.layout.fixedW, fixedH = settings.layout.fixedH,
    manualWidths = settings.layout.manualWidths, padding = settings.layout.padding, gap = settings.layout.gap,
    headers = settings.headers, rowNames = rowNames, colNames = colNames,
  }, measure)
  Grid.layout = layout

  local empty = layout.width == 0
  placeholder:ClearAllPoints()
  if empty and not settings.locked then
    applyFont(placeholder, styleOf("special", 1, ""))
    placeholder:SetTextColor(1, 1, 1, 1)
    placeholder:SetText("ClickGrid (no bindings)")
    placeholder:SetPoint("CENTER", frame, "CENTER", 0, 0)
    placeholder:Show()
    frame:SetSize(220, 30)
  else
    placeholder:Hide()
    frame:SetSize(math.max(layout.width, 1) + 2 * MARGIN, math.max(layout.height, 1) + 2 * MARGIN)
  end

  if not empty then
    local backgrounds = settings.backgrounds
    if backgrounds.grid then paint(backgrounds.grid, -MARGIN, -MARGIN, layout.width + 2 * MARGIN, layout.height + 2 * MARGIN, -2) end
    for _, button in ipairs(model.rows) do
      for _, mods in ipairs(model.cols) do
        local color = ns.Style.background(backgrounds, button, mods)
        if color then
          local column, row = layout.cols[mods], layout.rows[button]
          paint(color, column.x, row.y, column.w, row.h, -1)
        end
      end
    end

    if layout.colHeaderH > 0 then
      for _, mods in ipairs(model.cols) do
        local column = layout.cols[mods]
        drawHeader("colHeader", colNames[mods], mods, column.x, 0, column.w, layout.colHeaderH,
                   settings.headerAlign.col, "TOP")
      end
    end
    if layout.rowHeaderW > 0 then
      for _, button in ipairs(model.rows) do
        local row = layout.rows[button]
        drawHeader("rowHeader", rowNames[button], button, 0, row.y, layout.rowHeaderW, row.h,
                   "LEFT", settings.headerAlign.row)
      end
    end

    if settings.lines.enabled then drawRules(model, layout) end

    for slot, cell in pairs(layout.cells) do
      local button, mods = slot:match("^([^|]+)|(.*)$")
      button = tonumber(button) or button
      for _, line in ipairs(cell.lines) do drawLine(line, cell, button, mods) end
    end
  end

  drawBorder(layout, empty)

  if not drag then place() end
  drawHandles(model, layout)
  drawGear(layout, empty)
  ns.EditMode.draw()
  Grid.applyLock(settings.locked)
  Grid.applyVisibility()
  applyTarget()
  applyDim()
end

-- Whether the grid is on screen now. The edit mode and the settings window keep it in view.
function Grid.visible()
  local forced = ns.EditMode.active or (ns.Window and ns.Window.isOpen())
  return ns.Config.visible(settings, Grid.inCombat, forced)
end

-- Only shows or hides, so entering or leaving combat costs nothing: no rebuild.
function Grid.applyVisibility()
  if not frame or not settings then return end
  frame:SetShown(Grid.visible())
  ns.Dimmer.apply(settings)
end

-- Only shows and hides: nothing is measured or moved when the target changes.
function Grid.setTargetLine(line)
  targetLine = line
  applyTarget()
end

-- Restyles casts only. predicate(run, kind, button, mods) returns true to dim.
function Grid.setRunDim(predicate)
  dimPredicate = predicate
  applyDim()
end
