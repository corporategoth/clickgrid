-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local h = require("tests.helpers")
local Wow = require("tests.wow")
local fx = Wow.fx

local function started()
  local w = Wow.new{ bindings = { fx.binding{ keybind = "BUTTON5", spell = "Blink", global = true } } }
  w.login()
  return w, w.ns.Options
end

test("labels are set and removed per character", function()
  local w, O = started()
  O.setOverride(5, "CTRL", "friend", "Mine", false)
  h.eq(w.ns.overrides()["5|CTRL|friend"], { text = "Mine" })
  w.flush()
  h.eq(w.visible()["Mine"] ~= nil, true)
  O.setOverride(5, "", "global", "", true)
  h.eq(w.ns.overrides()["5||global"], { hidden = true })
  O.removeOverride("5|CTRL|friend")
  h.eq(w.ns.overrides()["5|CTRL|friend"], nil)
end)

test("inherit stores false", function()
  local w, O = started()
  O.setStyle({ type = "kind", kind = "friend" }, "color", nil)
  h.eq(w.ns.settings().styles.kinds.friend.color, false)
  O.setStyle({ type = "cell", button = 5, mods = "CTRL" }, "size", 20)
  h.eq(w.ns.settings().styles.cells["5|CTRL"].size, 20)
end)

test("button names", function()
  local w, O = started()
  O.setButtonName(5, "Thumb")
  h.eq(w.ns.settings().buttonNames[5], "Thumb")
  w.flush()
  h.eq(w.visible()["Thumb"] ~= nil, true)
  O.setButtonName(5, "")
  h.eq(w.ns.settings().buttonNames[5], nil)
end)

test("sharing and copying from another character", function()
  local w, O = started()
  w.ns.db.chars["Other-Realm"] = { useShared = false, overrides = {}, own = { locked = true } }
  local options = O.table()
  options.args.general.args.copyFrom.set(nil, "Other-Realm")
  h.eq({ w.ns.settings().locked, w.ns.db.chars[w.ns.charKey].useShared }, { true, false })
  options.args.general.args.useShared.set(nil, true)
  h.eq(w.ns.settings().locked, false)
end)

-- Calls every getter, list and visibility function in the settings table, and sets every value back to itself.
test("every control reads and writes without error", function()
  local w, O = started()
  O.setOverride(5, "", "global", "Mine", false)
  local count = 0
  local function walk(node, path, inherited)
    local get, set = node.get or inherited.get, node.set or inherited.set
    for _, key in ipairs({ "name", "values", "hidden", "disabled" }) do
      if type(node[key]) == "function" then node[key]({ path[#path] }) end
    end
    if node.type == "group" then
      for name, child in pairs(node.args) do
        local nextPath = { unpack(path) }
        nextPath[#nextPath + 1] = name
        walk(child, nextPath, { get = get, set = set })
      end
    elseif node.type ~= "execute" and node.type ~= "description" and node.type ~= "header" then
      count = count + 1
      local info = { path[#path] }
      if node.type == "color" then
        local r, g, b, a = get(info)
        set(info, r or 1, g or 1, b or 1, a or 1)
      else
        set(info, get(info))
      end
      w.flush()
    end
  end
  walk(O.table(), { "root" }, {})
  h.eq(count > 25, true)
end)

-- The real library rejects unknown keys and wrong types, which the fake game would not notice.
test("Ace3 accepts the settings table", function()
  local w, O = started()
  for _, file in ipairs({ "Libs/LibStub/LibStub.lua", "Libs/CallbackHandler-1.0/CallbackHandler-1.0.lua",
                          "Libs/AceConfig-3.0/AceConfigRegistry-3.0/AceConfigRegistry-3.0.lua" }) do
    local chunk = assert(loadfile(file))
    setfenv(chunk, w.env)
    chunk("ClickGrid", {})
  end
  O.setOverride(5, "", "global", "Mine", false)
  local registry = w.env.LibStub("AceConfigRegistry-3.0")
  registry:ValidateOptionsTable(O.table(), "ClickGrid")
  local bad = O.table()
  bad.args.general.args.shown.nonsense = true
  h.eq(pcall(registry.ValidateOptionsTable, registry, bad, "ClickGrid"), false)
end)

test("the dimming sliders are named for what they store", function()
  local _, O = started()
  local args = O.table().args.general.args
  h.eq({ args.unlearnedAlpha.name, args.dimAlpha.name }, { "Unlearned opacity", "Dimmed cast opacity" })
end)

test("cell alignment can be chosen", function()
  local w, O = started()
  local control = O.table().args.layout.args.cells.args.cellAlign
  control.set(nil, "RIGHT")
  h.eq({ w.ns.settings().cellAlign, control.get() }, { "RIGHT", "RIGHT" })
end)

test("the font list and the chosen font are shown in their own typeface", function()
  local w, O = started()
  for _, file in ipairs({ "Libs/LibStub/LibStub.lua", "Libs/CallbackHandler-1.0/CallbackHandler-1.0.lua",
                          "Libs/LibSharedMedia-3.0/LibSharedMedia-3.0.lua", "Libs/AceGUI-3.0/AceGUI-3.0.lua",
                          "Libs/AceGUI-3.0/widgets/AceGUIWidget-DropDown-Items.lua",
                          "Libs/AceGUI-3.0/widgets/AceGUIWidget-DropDown.lua" }) do
    local chunk = assert(loadfile(file))
    setfenv(chunk, w.env)
    chunk("ClickGrid", {})
  end
  local media = w.env.LibStub("LibSharedMedia-3.0")
  media:Register("font", "Test Font", "Interface\\Fonts\\test.ttf")
  O.registerWidgets()
  local gui = w.env.LibStub("AceGUI-3.0")
  local control = O.table().args.appearance.args.text.args.font
  h.eq({ control.itemControl, control.dialogControl }, { "ClickGridFontItem", "ClickGridFontDropdown" })
  local item = gui:Create(control.itemControl)
  item:SetText("Test Font")
  h.eq({ item.text.font, item:GetText() }, { "Interface\\Fonts\\test.ttf", "Test Font" })
  local box = gui:Create(control.dialogControl)
  box:SetList({ ["Test Font"] = "Test Font", inherit = "Inherit" }, nil, control.itemControl)
  box:SetValue("Test Font")
  h.eq(box.text.font, "Interface\\Fonts\\test.ttf")
  box:SetValue("inherit")
  h.eq(box.text.font ~= "Interface\\Fonts\\test.ttf", true)
end)

test("the highlight color is offered only for pictures that have a highlight", function()
  local _, O = started()
  local args = O.table().args.appearance.args.icons.args
  for _, case in ipairs({ { "rows", false }, { "row", false }, { "cols", true }, { "col", true } }) do
    args.target.set(nil, case[1])
    h.eq({ case[1], args.hot.hidden() }, { case[1], case[2] })
  end
  args.target.set(nil, "rows")
end)

-- In the game a control one unit wide shows about 24 characters of its name, and a check box 22.
test("no control name is too long for its width", function()
  local w, O = started()
  O.setOverride(5, "", "global", "Mine", false)
  local sizes = { half = 0.5, double = 2, full = 4 }
  local long = {}
  local function walk(node, id)
    if node.type == "group" then
      for name, child in pairs(node.args) do walk(child, name) end
    elseif node.type ~= "description" and node.type ~= "header" then
      local units = sizes[node.width] or (node.width == "relative" and node.relWidth * 3) or 1
      local room = math.floor(units * (node.type == "toggle" and 22 or 24))
      local name = type(node.name) == "function" and node.name() or node.name
      if #name > room then long[#long + 1] = id .. ": " .. name end
    end
  end
  walk(O.table(), "root")
  table.sort(long)
  h.eq(long, {})
end)

test("right-clicking the grid does nothing unless turned on", function()
  local w = started()
  h.eq(w.ns.settings().rightClick, "off")
end)

test("four tabs, each made of titled boxes", function()
  local _, O = started()
  local tabs = {}
  for key, page in pairs(O.table().args) do
    local boxes = {}
    for _, child in pairs(page.args) do
      if child.type == "group" then
        h.eq(child.inline, true)
        boxes[#boxes + 1] = child
      end
    end
    table.sort(boxes, function(a, b) return a.order < b.order end)
    for i, box in ipairs(boxes) do boxes[i] = box.name end
    tabs[#tabs + 1] = { page.order, page.name, boxes }
  end
  table.sort(tabs, function(a, b) return a[1] < b[1] end)
  for i, tab in ipairs(tabs) do tabs[i] = { tab[2], tab[3] } end
  h.eq(tabs, {
    { "General", {} },
    { "Layout", { "Cells and headers", "Order" } },
    { "Appearance", { "Text", "Header icons", "Backgrounds", "Lines and border" } },
    { "Names & labels", { "Names", "My labels" } },
  })
end)

-- A fixed width leaves a gap at the end of a line wider than three of them.
test("controls take thirds of a line, so a line of three fills it", function()
  local _, O = started()
  local seen = 0
  local function walk(args)
    for key, control in pairs(args) do
      if control.type == "group" then walk(control.args)
      elseif control.type ~= "description" and control.type ~= "header" then
        seen = seen + 1
        h.eq({ key, control.width }, { key, "relative" })
        if control.relWidth > 0.3 then
          local thirds = control.relWidth * 3
          h.eq({ key, thirds > 0.99 * math.floor(thirds + 0.5) and thirds <= math.floor(thirds + 0.5) },
               { key, true })
        end
      end
    end
  end
  walk(O.table().args)
  h.eq(seen > 40, true)
  local layout = O.table().args.layout.args
  local general = O.table().args.general.args
  h.eq({ general.locked.relWidth, general.dropEmpty.relWidth, layout.order.args.edit.relWidth },
       { 0.333, 0.333, 0.666 })
end)

test("hiding unlearned spells is a checkbox on one line with their opacity", function()
  local w, O = started()
  local function general() return O.table().args.general.args end
  local box = general().hideUnlearned
  h.eq({ box.type, box.name, box.get(), general().unlearned }, { "toggle", "Hide unlearned spells", true, nil })
  h.eq({ general().dropEmpty.order + 1, box.order + 1 }, { box.order, general().unlearnedAlpha.order })
  box.set(nil, false)
  h.eq({ w.ns.settings().unlearned, general().unlearnedAlpha.disabled() }, { "dim", false })
  general().hideUnlearned.set(nil, true)
  h.eq({ w.ns.settings().unlearned, general().unlearnedAlpha.disabled() }, { "hide", true })
end)
