-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- The settings screen. Every change writes the settings in use (or the labels) and redraws.
local _, ns = ...
local Options = {}
ns.Options = Options

local LINES = {
  friend = "Friendly", enemy = "Enemy", friendDead = "Friendly dead", enemyDead = "Enemy dead",
  either = "Friend or enemy", global = "Global", special = "Select and menu",
}
local LINE_ORDER = { "friend", "enemy", "friendDead", "enemyDead", "either", "global", "special" }
local SCOPES = { char = "This character", all = "All characters" }
local SCOPE_ORDER = { "char", "all" }
local MODES = { show = "Show", always = "Always show", hide = "Always hide" }
local MODE_ORDER = { "show", "always", "hide" }
local MOD_ORDER = { "", "CTRL", "SHIFT", "ALT", "CTRL-SHIFT", "CTRL-ALT", "SHIFT-ALT", "CTRL-SHIFT-ALT" }
local INHERIT = "inherit"
local FONT_ITEM, FONT_BOX = "ClickGridFontItem", "ClickGridFontDropdown"
local LIVE_BOX = "ClickGridLiveEditBox"

local function S() return ns.settings() end

-- After a change made in the settings screen only the grid needs redrawing: AceConfig redraws the screen itself, at
-- the moments that are safe. A notice from here would rebuild the page in the middle of a color or slider drag.
local function changed()
  ns.Refresh()
end

-- An open color picker still points at the control that opened it, which a redraw gives to another setting.
function Options.closeColorPicker()
  if ColorPickerFrame and ColorPickerFrame.IsShown and ColorPickerFrame:IsShown() then ColorPickerFrame:Hide() end
end

-- For changes made outside the settings screen (commands, edit mode), which it cannot know about.
function Options.externalChange()
  Options.closeColorPicker()
  if ns.Window then ns.Window.refresh() end
  local registry = LibStub and LibStub("AceConfigRegistry-3.0", true)
  if registry then registry:NotifyChange("ClickGrid") end
end

-- Button choices: the fixed ones, plus enough numbered ones for large mice.
local function buttonValues()
  local out = {}
  for button = 1, 31 do out[button] = button .. ": " .. ns.Keys.buttonName(button, S().buttonNames) end
  out[32], out[33] = "Wheel Up", "Wheel Down"
  return out
end

local function columnName(mods) return ns.Keys.columnName(mods, S().colNames) end

local function columnValues()
  local out = {}
  for _, mods in ipairs(MOD_ORDER) do out[mods] = columnName(mods) end
  return out
end

local function toChoice(button) return button == "WHEELUP" and 32 or button == "WHEELDOWN" and 33 or button end
local function fromChoice(value) return value == 32 and "WHEELUP" or value == 33 and "WHEELDOWN" or value end

-- flags = { always = true?, noDim = true?, global = true? }. A global label is for all characters.
function Options.setOverride(button, mods, line, text, hidden, flags)
  local key = ns.Keys.slot(button, mods) .. "|" .. line
  local labels = ns.overrides(flags and flags.global)
  if hidden then
    labels[key] = { hidden = true }
  elseif text and text ~= "" then
    labels[key] = {
      text = text, always = (flags and flags.always) and true or nil,
      noDim = (flags and flags.noDim) and true or nil,
    }
  else
    labels[key] = nil
  end
  changed()
end

function Options.removeOverride(key, global)
  ns.overrides(global)[key] = nil
  changed()
end

function Options.setButtonName(button, name)
  S().buttonNames[button] = (name and name ~= "") and name or nil
  changed()
end

-- target = { type = "rows"|"cols"|"row"|"col", button?, mods? }; the plural types mean all of them.
local function iconTable(target, create)
  local colors = S().headerIcons
  if target.type == "rows" then return colors.row end
  if target.type == "cols" then return colors.col end
  local group, key = colors.rows, target.button
  if target.type == "col" then group, key = colors.cols, target.mods end
  if not group[key] and create then group[key] = {} end
  return group[key] or {}
end

function Options.setIconColor(target, part, value)
  iconTable(target, true)[part] = value
  changed()
end

function Options.resetIconColors(target)
  local colors = iconTable(target, false)
  for part in pairs(ns.Style.ICON_COLORS) do colors[part] = nil end
  changed()
end

function Options.setColumnName(mods, name)
  S().colNames[mods] = (name and name ~= "") and name or nil
  changed()
end

-- axis is "rows" or "cols". reorder(saved, visible) returns the order to save.
local function reordered(axis, reorder)
  local visible = ns.Grid.model and ns.Grid.model[axis] or {}
  S().order[axis] = reorder(S().order[axis], visible)
  -- The page is redrawn before the grid is, so the model is brought up to date here.
  local onGrid, shown = {}, {}
  for _, k in ipairs(visible) do onGrid[k] = true end
  for _, k in ipairs(S().order[axis]) do
    if onGrid[k] then shown[#shown + 1] = k end
  end
  if ns.Grid.model then ns.Grid.model[axis] = shown end
  changed()
end

-- delta -1 moves up (or left), 1 down (or right).
function Options.move(axis, key, delta)
  reordered(axis, function(saved, visible) return ns.Keys.move(saved, visible, key, delta) end)
end

function Options.moveTo(axis, key, place)
  reordered(axis, function(saved, visible) return ns.Keys.moveTo(saved, visible, key, place) end)
end

function Options.resetOrder()
  S().order = { rows = {}, cols = {} }
  if ns.Grid.model then
    ns.Grid.model.rows = ns.Keys.arrange(ns.Grid.model.rows)
    ns.Grid.model.cols = ns.Keys.arrange(ns.Grid.model.cols, nil, "col")
  end
  changed()
end

-- target = { type = "default"|"rowHeader"|"colHeader"|"kind"|"row"|"col"|"cell", kind?, button?, mods? }
local function styleTable(target, create)
  local styles = S().styles
  if target.type == "default" then return styles.default end
  if target.type == "rowHeader" then return styles.headers.row end
  if target.type == "colHeader" then return styles.headers.col end
  local group, key
  if target.type == "kind" then group, key = styles.kinds, target.kind
  elseif target.type == "row" then group, key = styles.rows, target.button
  elseif target.type == "col" then group, key = styles.cols, target.mods
  else group, key = styles.cells, ns.Keys.slot(target.button, target.mods) end
  if not group[key] and create then group[key] = {} end
  return group[key] or {}
end

-- A nil value means inherit; it is stored as false so defaults are not filled back in.
function Options.setStyle(target, prop, value)
  if value == nil then value = false end
  styleTable(target, true)[prop] = value
  changed()
end

local selected = {
  style = "default", styleButton = 1, styleMods = "",
  back = "grid", backButton = 1, backMods = "",
  labelButton = 1, labelMods = "", labelLine = "friend", labelText = "", labelMode = "show", labelNoDim = false,
  labelScope = "char", editingGlobal = false,
  icon = "rows", iconButton = 1, iconMods = "CTRL",
}

local STYLE_TARGETS = {
  default = "Everything (default)", rowHeader = "Row headers", colHeader = "Column headers",
  row = "A row", col = "A column", cell = "A row and column",
}
for kind, name in pairs(LINES) do STYLE_TARGETS["kind:" .. kind] = "Casts: " .. name end

local function styleTarget()
  local kind = selected.style:match("^kind:(.+)$")
  if kind then return { type = "kind", kind = kind } end
  return { type = selected.style, button = selected.styleButton, mods = selected.styleMods }
end

local function mediaList(kind)
  local out = {}
  local lib = LibStub and LibStub("LibSharedMedia-3.0", true)
  if lib then
    for _, name in ipairs(lib:List(kind)) do out[name] = name end
  end
  return out
end

-- Makes a widget's SetText draw each font name in that font. Anything else keeps the widget's own font.
local function previewing(widget)
  local setText = widget.SetText
  local path, size, flags = widget.text:GetFont()
  widget.SetText = function(self, text)
    local lib = LibStub("LibSharedMedia-3.0", true)
    local preview = text and lib and lib:IsValid("font", text) and lib:Fetch("font", text)
    if preview then
      self.text:SetFont(preview, size or 12, flags or "")
    elseif path then
      self.text:SetFont(path, size or 12, flags or "")
    end
    setText(self, text)
  end
  return widget
end

-- Ace3's edit box saves only on Enter or its own button, so a click elsewhere on the page would lose what was typed
-- for a label. This one passes every keystroke on, without saving or redrawing anything.
local function registerLiveBox(gui)
  local construct = gui.WidgetRegistry["EditBox"]
  if not construct or gui:GetWidgetVersion(LIVE_BOX) then return end
  gui:RegisterWidgetType(LIVE_BOX, function()
    local widget = construct()
    widget.type = LIVE_BOX
    local fire = widget.Fire
    widget.Fire = function(self, event, ...)
      if event == "OnTextChanged" then Options.typed(...) end
      return fire(self, event, ...)
    end
    return widget
  end, 1)
end

-- Two Ace3 widget types for the font setting: the entries in the open list, and the closed box.
function Options.registerWidgets()
  local gui = LibStub and LibStub("AceGUI-3.0", true)
  if not gui then return end
  registerLiveBox(gui)
  if gui:GetWidgetVersion(FONT_ITEM) then return end
  for kind, base in pairs({ [FONT_ITEM] = "Dropdown-Item-Toggle", [FONT_BOX] = "Dropdown" }) do
    local construct = gui.WidgetRegistry[base]
    if construct then
      gui:RegisterWidgetType(kind, function()
        local widget = construct()
        widget.type = kind -- so released widgets return to their own pool
        return previewing(widget)
      end, 1)
    end
  end
end

-- Builders. `get` and `set` are per control.
local order = 0
local function option(kind, name, extra)
  order = order + 1
  local out = { type = kind, name = name, order = order }
  for k, v in pairs(extra or {}) do out[k] = v end
  return out
end

local function toggle(name, read, write, extra)
  extra = extra or {}
  extra.get = function() return read() end
  extra.set = function(_, v) write(v and true or false); changed() end
  return option("toggle", name, extra)
end

local function choice(name, values, read, write, extra)
  extra = extra or {}
  extra.values = values
  extra.get = function() return read() end
  extra.set = function(_, v) if v ~= nil then write(v); changed() end end
  return option("select", name, extra)
end

local function slider(name, low, high, step, read, write, extra)
  extra = extra or {}
  extra.min, extra.max, extra.step = low, high, step
  extra.get = function() return read() end
  extra.set = function(_, v) write(v); changed() end
  return option("range", name, extra)
end

local function color(name, read, write, extra)
  extra = extra or {}
  extra.hasAlpha = true
  extra.get = function()
    local value = read()
    if value then return unpack(value) end
    return 1, 1, 1, 1
  end
  extra.set = function(_, r, g, b, a) write({ r, g, b, a }); changed() end
  return option("color", name, extra)
end

-- Marks a control disabled while it would have no effect.
local function onlyWhen(applies, control)
  control.disabled = function() return not applies() end
  return control
end

local function group(name, args)
  return option("group", name, { args = args })
end

-- A titled box inside a tab.
local function box(name, args)
  return option("group", name, { args = args, inline = true })
end

local function generalPage()
  local args = {
    shown = toggle("Enable the grid", function() return S().shown end, function(v) S().shown = v end),
    showWhen = choice("Show the grid",
      { always = "Always", combat = "Only in combat", nocombat = "Only out of combat" },
      function() return S().showWhen end, function(v) S().showWhen = v end,
      { desc = "While this window is open, or in edit mode, the grid stays in view so that you can place it." }),
    toggleKey = option("keybinding", "Show / hide key", {
      desc = "A key that switches the grid on and off. It is also in the game's Key Bindings, under ClickGrid.",
      get = function() return ns.Hotkey.get() end,
      set = function(_, key) ns.Hotkey.set(key); changed() end,
    }),
    locked = toggle("Lock position", function() return S().locked end, function(v) S().locked = v end),
    gear = toggle("Show settings gear", function() return S().gear end,
      function(v) S().gear = v end, { desc = "A gear at the grid's top left that opens these settings." }),
    rightClick = choice("Open on right-click",
      { off = "Never", unlocked = "While unlocked", always = "Always" },
      function() return S().rightClick end, function(v) S().rightClick = v end,
      { sorting = { "off", "unlocked", "always" },
        desc = "Whether right-clicking the grid opens these settings. With Always, a locked grid no longer lets "
          .. "mouse clicks through." }),
    dropEmpty = toggle("Drop empty rows/cols", function() return S().dropEmpty end,
      function(v) S().dropEmpty = v end, { desc = "Rows and columns with nothing on them are left out." }),
    hideUnlearned = toggle("Hide unlearned spells", function() return S().unlearned == "hide" end,
      function(v) S().unlearned = v and "hide" or "dim" end, { desc = "Off: they are shown dimmed." }),
    unlearnedAlpha = onlyWhen(function() return S().unlearned == "dim" end,
      slider("Unlearned opacity", 0.1, 0.9, 0.05,
      function() return S().unlearnedAlpha end, function(v) S().unlearnedAlpha = v end)),
    dimHeader = option("header", "Dim casts you cannot use right now"),
    dimEnabled = toggle("Enable", function() return S().dimUnusable.enabled end,
      function(v) S().dimUnusable.enabled = v end),
    dimAlpha = onlyWhen(function() return S().dimUnusable.enabled end,
      slider("Dimmed cast opacity", 0.1, 0.9, 0.05, function() return S().dimUnusable.alpha end,
      function(v) S().dimUnusable.alpha = v end)),
  }
  for _, reason in ipairs({ { "cooldown", "On cooldown" },
                            { "resource", "Not enough resource", "Not enough mana or other resource." },
                            { "range", "Out of range" },
                            { "conditions", "Other requirements", "Form, combat, pet and the like." } }) do
    local key = reason[1]
    args["dim_" .. key] = toggle(reason[2], function() return S().dimUnusable[key] end,
      function(v) S().dimUnusable[key] = v end, { desc = reason[3] })
    onlyWhen(function() return S().dimUnusable.enabled end, args["dim_" .. key])
  end
  args.sharingHeader = option("header", "Sharing")
  args.useShared = toggle("Use shared settings", function() return ns.db.chars[ns.charKey].useShared end,
    function(v) ns.Config.setUseShared(ns.db, ns.charKey, v) end)
  args.copyFrom = choice("Copy from character", function()
    local out = {}
    for _, key in ipairs(ns.Config.otherCharacters(ns.db, ns.charKey)) do out[key] = key end
    return out
  end, function() return nil end, function(v) ns.Config.copyFrom(ns.db, ns.charKey, v) end, {
    confirm = function() return "Replace this character's settings with a copy? Typed labels are not changed." end,
  })
  return group("General", args)
end

local function layoutPage()
  local function L() return S().layout end
  local args = {
    mode = choice("Cell sizing", {
      fixed = "All cells the same", rows = "Height per row", columns = "Width per column",
      full = "Fully automatic", manual = "Manual widths",
    }, function() return L().mode end, function(v) L().mode = v end),
    fixedW = slider("Fixed width (0 = fit)", 0, 600, 1, function() return L().fixedW end,
      function(v) L().fixedW = v end, { hidden = function() return L().mode ~= "fixed" end }),
    fixedH = slider("Fixed height (0 = fit)", 0, 300, 1, function() return L().fixedH end,
      function(v) L().fixedH = v end, { hidden = function() return L().mode ~= "fixed" end }),
    padding = slider("Space inside cells", 0, 40, 1, function() return L().padding end, function(v) L().padding = v end),
    gap = slider("Space between cells", 0, 60, 1, function() return L().gap end, function(v) L().gap = v end),
    rowHeaders = choice("Row headers", { words = "Words", icons = "Icons", none = "None" },
      function() return S().headers.row end, function(v) S().headers.row = v end),
    colHeaders = choice("Column headers", { words = "Words", icons = "Icons", none = "None" },
      function() return S().headers.col end, function(v) S().headers.col = v end),
    cellAlign = choice("Cell alignment", { LEFT = "Left", CENTER = "Center", RIGHT = "Right" },
      function() return S().cellAlign end, function(v) S().cellAlign = v end),
    colAlign = onlyWhen(function() return S().headers.col ~= "none" end,
      choice("Column header alignment", { LEFT = "Left", CENTER = "Center", RIGHT = "Right" },
      function() return S().headerAlign.col end, function(v) S().headerAlign.col = v end)),
    rowAlign = onlyWhen(function() return S().headers.row ~= "none" end,
      choice("Row header alignment", { TOP = "Top", MIDDLE = "Center", BOTTOM = "Bottom" },
      function() return S().headerAlign.row end, function(v) S().headerAlign.row = v end)),
    display = choice("Show casts as", { name = "Name", icon = "Icon", both = "Icon and name" },
      function() return S().castDisplay end, function(v) S().castDisplay = v end),
    iconSize = onlyWhen(function() return S().castDisplay ~= "name" end,
      slider("Icon size", 0, 64, 1, function() return S().iconSize end,
      function(v) S().iconSize = v end, { desc = "0 matches the font size." })),
    iconBorder = onlyWhen(function() return S().castDisplay ~= "name" end,
      toggle("Color icon borders", function() return S().iconBorder end,
      function(v) S().iconBorder = v end, { desc = "Border each cast's icon in its line's color." })),
    widthsHeader = option("header", "Manual column widths (0 = fit); you can also drag column edges while unlocked",
      { hidden = function() return L().mode ~= "manual" end }),
  }
  for index, mods in ipairs(MOD_ORDER) do
    args["width" .. index] = slider(columnName(mods), 0, 600, 1, function() return L().manualWidths[mods] or 0 end,
      function(v) L().manualWidths[mods] = v >= 30 and v or nil end,
      { hidden = function() return L().mode ~= "manual" end })
  end
  return box("Cells and headers", args)
end

-- Rebuilt each time the screen is drawn, so it lists what is on the grid now.
local function orderPage()
  local args = {
    about = option("description", "The rows and columns on the grid now. One that is dropped keeps its place."),
  }
  args.edit = toggle("Edit order on the grid", function() return ns.EditMode.active end,
    function(v)
      if v then ns.EditMode.start() else ns.EditMode.stop() end
    end, { width = "double", desc = "While checked, drag a header on the grid to move its row or column." })
  local function section(axis, title, back, forward, label)
    args[axis .. "Header"] = option("header", title)
    local keys = ns.Grid.model and ns.Grid.model[axis] or {}
    for index, key in ipairs(keys) do
      -- Shares of the line that leave no room for the next entry, so each one starts a line of its own.
      args[axis .. index] = option("description", label(key),
        { width = "relative", relWidth = 0.5, fontSize = "medium" })
      args[axis .. index .. "up"] = option("execute", back, {
        width = "relative", relWidth = 0.24, disabled = index == 1,
        func = function() Options.move(axis, key, -1) end,
      })
      args[axis .. index .. "down"] = option("execute", forward, {
        width = "relative", relWidth = 0.24, disabled = index == #keys,
        func = function() Options.move(axis, key, 1) end,
      })
    end
  end
  section("rows", "Rows", "Up", "Down", function(key) return ns.Keys.buttonName(key, S().buttonNames) end)
  section("cols", "Columns", "Left", "Right", columnName)
  args.reset = option("execute", "Reset order", { func = Options.resetOrder })
  return box("Order", args)
end

-- A name box for every row and column that is common, renamed or on the grid.
local function namesPage()
  local args = { about = option("description", "Names for word headers. Leave one blank for the usual name.") }
  local function nameBox(id, key, usual, read, write, wanted)
    args[id] = option("input", usual, {
      get = function() return read(key) end,
      set = function(_, v)
        if v == usual then v = "" end
        write(key, v)
      end,
      hidden = function() return not wanted(key) end,
    })
  end
  local function onGrid(axis, key)
    for _, other in ipairs(ns.Grid.model and ns.Grid.model[axis] or {}) do
      if other == key then return true end
    end
    return false
  end
  args.rowNamesHeader = option("header", "Row names")
  local buttons = { 1, 2, 3, 4, 5 }
  for button = 6, 31 do buttons[#buttons + 1] = button end
  buttons[#buttons + 1], buttons[#buttons + 2] = "WHEELUP", "WHEELDOWN"
  for _, button in ipairs(buttons) do
    nameBox("row" .. button, button, ns.Keys.buttonName(button),
      function(key) return ns.Keys.buttonName(key, S().buttonNames) end, Options.setButtonName,
      function(key)
        return (type(key) == "number" and key <= 5) or S().buttonNames[key] ~= nil or onGrid("rows", key)
      end)
  end
  args.colNamesHeader = option("header", "Column names")
  for index, mods in ipairs(MOD_ORDER) do
    nameBox("col" .. index, mods, ns.Keys.columnName(mods), columnName, Options.setColumnName,
      function(key) return index <= 4 or S().colNames[key] ~= nil or onGrid("cols", key) end)
  end
  return box("Names", args)
end

local function isPositional(which, wanted)
  return which ~= wanted and which ~= "cell"
end

local function textPage()
  local function get(prop) return styleTable(styleTarget())[prop] or nil end
  local function set(prop, value) Options.setStyle(styleTarget(), prop, value) end
  local function selectProp(name, prop, values, extra)
    return choice(name, function()
      local out = type(values) == "function" and values() or {}
      if type(values) == "table" then for k, v in pairs(values) do out[k] = v end end
      out[INHERIT] = "Inherit"
      return out
    end, function() return get(prop) or INHERIT end,
    function(v) set(prop, v ~= INHERIT and v or nil) end, extra)
  end
  return box("Text", {
    target = choice("Change the text of", STYLE_TARGETS, function() return selected.style end,
      function(v) selected.style = v end),
    button = choice("Row", buttonValues, function() return toChoice(selected.styleButton) end,
      function(v) selected.styleButton = fromChoice(v) end,
      { hidden = function() return isPositional(selected.style, "row") end }),
    mods = choice("Column", columnValues, function() return selected.styleMods end, function(v) selected.styleMods = v end,
      { hidden = function() return isPositional(selected.style, "col") end }),
    note = option("description",
      "The most specific setting wins: a row and column, then the kind of cast, then the row, then the column."),
    font = selectProp("Font", "font", function() return mediaList("font") end,
      { itemControl = FONT_ITEM, dialogControl = FONT_BOX }),
    size = slider("Size (0 = inherit)", 0, 64, 1, function() return get("size") or 0 end,
      function(v) set("size", v > 0 and v or nil) end),
    outline = selectProp("Outline", "outline", { NONE = "None", OUTLINE = "Thin", THICKOUTLINE = "Thick" }),
    shadow = selectProp("Shadow", "shadow", { on = "On", off = "Off" }),
    color = color("Color", function() return get("color") end, function(v) set("color", v) end),
    inheritColor = option("execute", "Inherit color", { func = function() set("color", nil) end }),
  })
end

local function iconPage()
  local function target() return { type = selected.icon, button = selected.iconButton, mods = selected.iconMods } end
  -- Shows what is in effect: this header's own color, else the one for all of them, else the picture's own.
  local function effective(part)
    local t = target()
    local own = iconTable(t, false)[part]
    if own then return own end
    if t.type == "row" then return S().headerIcons.row[part] or ns.Style.ICON_COLORS[part] end
    if t.type == "col" then return S().headerIcons.col[part] or ns.Style.ICON_COLORS[part] end
    return ns.Style.ICON_COLORS[part]
  end
  local function part(name, key, extra)
    return color(name, function() return effective(key) end, function(v) Options.setIconColor(target(), key, v) end,
                 extra)
  end
  return box("Header icons", {
    about = option("description", "Colors and opacity of the header pictures, used when headers are shown as icons. "
      .. "Text on a picture uses the header text color, on the Text page."),
    target = choice("Change the pictures of",
      { rows = "All row headers", cols = "All column headers", row = "One row", col = "One column" },
      function() return selected.icon end, function(v) selected.icon = v end,
      { sorting = { "rows", "cols", "row", "col" } }),
    button = choice("Row", buttonValues, function() return toChoice(selected.iconButton) end,
      function(v) selected.iconButton = fromChoice(v) end,
      { hidden = function() return selected.icon ~= "row" end }),
    mods = choice("Column", columnValues, function() return selected.iconMods end, function(v) selected.iconMods = v end,
      { hidden = function() return selected.icon ~= "col" end }),
    line = part("Outline", "line"),
    fill = part("Fill", "fill"),
    -- Only the mouse pictures have a highlight; key caps do not.
    hot = part("Highlighted button", "hot",
      { hidden = function() return selected.icon == "cols" or selected.icon == "col" end }),
    reset = option("execute", "Reset these colors", { func = function() Options.resetIconColors(target()) end }),
  })
end

local function backgroundPage()
  local function B() return S().backgrounds end
  local function slot()
    if selected.back == "grid" then return B(), "grid" end
    if selected.back == "row" then return B().rows, selected.backButton end
    if selected.back == "col" then return B().cols, selected.backMods end
    return B().cells, ns.Keys.slot(selected.backButton, selected.backMods)
  end
  return box("Backgrounds", {
    target = choice("Background of", { grid = "The whole grid", row = "A row", col = "A column", cell = "One cell" },
      function() return selected.back end, function(v) selected.back = v end),
    button = choice("Row", buttonValues, function() return toChoice(selected.backButton) end,
      function(v) selected.backButton = fromChoice(v) end,
      { hidden = function() return isPositional(selected.back, "row") end }),
    mods = choice("Column", columnValues, function() return selected.backMods end, function(v) selected.backMods = v end,
      { hidden = function() return isPositional(selected.back, "col") end }),
    color = color("Color", function() local t, k = slot(); return t[k] end, function(v) local t, k = slot(); t[k] = v end),
    clear = option("execute", "No background", { func = function() local t, k = slot(); t[k] = nil; changed() end }),
  })
end

local function linesPage()
  local function border() return S().border end
  return box("Lines and border", {
    linesOn = toggle("Show cell lines", function() return S().lines.enabled end,
      function(v) S().lines.enabled = v end),
    linesColor = onlyWhen(function() return S().lines.enabled end,
      color("Line color", function() return S().lines.color end, function(v) S().lines.color = v end)),
    linesThickness = onlyWhen(function() return S().lines.enabled end,
      slider("Line thickness", 1, 8, 1, function() return S().lines.thickness end,
      function(v) S().lines.thickness = v end)),
    linesHeaders = onlyWhen(function() return S().lines.enabled or S().border.enabled end,
      toggle("Box the headers too", function() return S().lines.headers end,
      function(v) S().lines.headers = v end, { desc = "Off: the lines and the border surround only the cells." })),
    borderHeader = option("header", "Border"),
    enabled = toggle("Show a border", function() return border().enabled end, function(v) border().enabled = v end),
    texture = choice("Border style", function()
      local out = mediaList("border")
      out[border().texture] = border().texture
      return out
    end, function() return border().texture end, function(v) border().texture = v end),
    size = slider("Border size", 4, 32, 1, function() return border().size end, function(v) border().size = v end),
    borderColor = color("Border color", function() return border().color end, function(v) border().color = v end),
  })
end

function Options.typed(text) selected.labelText = text or "" end

-- Empties the form, ending any edit.
local function clearLabelForm()
  selected.editing, selected.labelText, selected.labelMode, selected.labelNoDim = nil, "", "show", false
  selected.editingGlobal, selected.labelScope = false, "char"
end

local function editLabel(key, global)
  local button, mods, line = key:match("^([^|]+)|([^|]*)|(.+)$")
  local override = ns.overrides(global)[key]
  if not override then return end
  selected.editing, selected.editingGlobal = key, global
  selected.labelScope = global and "all" or "char"
  selected.labelButton, selected.labelMods, selected.labelLine = tonumber(button) or button, mods, line
  selected.labelText = override.text or ""
  selected.labelMode = override.hidden and "hide" or override.always and "always" or "show"
  selected.labelNoDim = override.noDim == true
end

local function deleteLabel(key, global)
  if selected.editing == key and selected.editingGlobal == global then clearLabelForm() end
  Options.removeOverride(key, global)
end

-- Saves what the form says: a label, or a hidden line. A label being edited is moved if its place was changed.
local function saveLabel()
  local hidden = selected.labelMode == "hide"
  if not hidden and selected.labelText == "" then return end
  local key = ns.Keys.slot(selected.labelButton, selected.labelMods) .. "|" .. selected.labelLine
  local global = selected.labelScope == "all"
  if selected.editing and (selected.editing ~= key or selected.editingGlobal ~= global) then
    ns.overrides(selected.editingGlobal)[selected.editing] = nil
  end
  local button, mods, line = selected.labelButton, selected.labelMods, selected.labelLine
  local text, flags = selected.labelText, { always = selected.labelMode == "always", noDim = selected.labelNoDim, global = global }
  clearLabelForm()
  Options.setOverride(button, mods, line, text, hidden, flags)
end

-- A hidden line has no text to type and nothing to dim.
local function labelled() return selected.labelMode ~= "hide" end

local function labelPage()
  local args = {
    about = option("description",
      "Your own text for one line of one cell, kept until you delete it. It can be saved for this character or for "
      .. "all characters; where both label the same line, this character's is shown."),
    button = choice("Row", buttonValues, function() return toChoice(selected.labelButton) end,
      function(v) selected.labelButton = fromChoice(v) end),
    mods = choice("Column", columnValues, function() return selected.labelMods end,
      function(v) selected.labelMods = v end),
    line = choice("Line", LINES, function() return selected.labelLine end, function(v) selected.labelLine = v end,
      { sorting = LINE_ORDER }),
    scope = choice("Saved for", SCOPES, function() return selected.labelScope end,
      function(v) selected.labelScope = v end, { sorting = SCOPE_ORDER }),
    mode = choice("Display", MODES, function() return selected.labelMode end,
      function(v) selected.labelMode = v end, { sorting = MODE_ORDER,
        desc = "Show: the label takes the line's place. Always show: it stays whatever you have targeted, and lines "
          .. "that follow the target get a line of their own. Always hide: the line is left empty." }),
    text = onlyWhen(labelled, option("input", "Text", {
      dialogControl = LIVE_BOX,
      get = function() return selected.labelText end,
      set = function(_, v) selected.labelText = v or "" end,
    })),
    noDim = onlyWhen(labelled, toggle("Ignore dimming", function() return selected.labelNoDim end,
      function(v) selected.labelNoDim = v end,
      { desc = "Off: a label that replaces a cast dims when that cast would." })),
    save = option("execute", "Save", { func = saveLabel }),
    cancel = option("execute", "Cancel", { func = clearLabelForm }),
    listHeader = option("header", "Your labels"),
  }
  -- Rebuilt each time the screen is drawn, so the list is current.
  local rows = {}
  for _, global in ipairs({ false, true }) do
    for key in pairs(ns.overrides(global)) do rows[#rows + 1] = { key = key, global = global } end
  end
  table.sort(rows, function(a, b)
    if a.key ~= b.key then return a.key < b.key end
    return b.global and not a.global
  end)
  for index, row in ipairs(rows) do
    local key, global = row.key, row.global
    local button, mods, line = key:match("^([^|]+)|([^|]*)|(.+)$")
    local override = ns.overrides(global)[key]
    local notes = {}
    if global then
      notes[#notes + 1] = "all characters"
      if ns.overrides()[key] then notes[#notes + 1] = "overridden here" end
    end
    if override.always then notes[#notes + 1] = "always shown" end
    if override.noDim then notes[#notes + 1] = "no dimming" end
    local note = #notes > 0 and (" (" .. table.concat(notes, ", ") .. ")") or ""
    args["label" .. index] = option("description", string.format("%s %s, %s: %s%s",
      columnName(mods), ns.Keys.buttonName(tonumber(button) or button, S().buttonNames), LINES[line] or line,
      override.hidden and "(hidden)" or override.text, note), { width = "relative", relWidth = 0.5 })
    args["label" .. index .. "edit"] = option("execute", "Edit",
      { width = "relative", relWidth = 0.24, func = function() editLabel(key, global) end })
    args["label" .. index .. "delete"] = option("execute", "Delete",
      { width = "relative", relWidth = 0.24, func = function() deleteLabel(key, global) end })
  end
  return box("My labels", args)
end

-- The library's own widths are fixed, which leaves a gap at the end of a line wider than three of them. Every
-- control without a width of its own takes a third of its line instead, and a double one two thirds.
local function thirds(args)
  for _, control in pairs(args) do
    if control.type == "group" then
      thirds(control.args)
    elseif control.type ~= "description" and control.type ~= "header" and control.width ~= "relative" then
      control.relWidth = control.width == "double" and 0.666 or 0.333
      control.width = "relative"
    end
  end
end

-- Boxes get their order from when they are built, so each tab builds its own from the top down.
function Options.table()
  order = 0
  local general = generalPage()
  local layout = group("Layout", { cells = layoutPage(), order = orderPage() })
  local appearance = group("Appearance", {
    text = textPage(), icons = iconPage(), backgrounds = backgroundPage(), lines = linesPage(),
  })
  local names = group("Names & labels", { names = namesPage(), labels = labelPage() })
  local args = { general = general, layout = layout, appearance = appearance, names = names }
  for _, tab in pairs(args) do thirds({ tab }) end
  return { type = "group", name = "ClickGrid", childGroups = "tab", args = args }
end

local function libraries()
  if not LibStub then return nil end
  local config, dialog = LibStub("AceConfig-3.0", true), LibStub("AceConfigDialog-3.0", true)
  if config and dialog then return config, dialog end
  return nil
end

-- Registers the settings, for ClickGrid's own window and for the game's Options > AddOns. Safe to call again.
function Options.register()
  if Options.registered then return true end
  local config, dialog = libraries()
  if not config then return false end
  local ok, err = pcall(function()
    Options.registerWidgets()
    config:RegisterOptionsTable("ClickGrid", Options.table)
  end)
  if not ok then
    print("ClickGrid: the settings could not be set up: " .. tostring(err))
    return false
  end
  Options.registered = true
  local added, problem = pcall(function() dialog:AddToBlizOptions("ClickGrid", "ClickGrid") end)
  if not added then print("ClickGrid: not added to the game's AddOns options: " .. tostring(problem)) end
  return true
end

function Options.open()
  if not libraries() then
    print("ClickGrid: the settings screen libraries did not load.")
    return
  end
  if Options.register() then ns.Window.open() end
end
