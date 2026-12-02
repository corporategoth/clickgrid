-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local h = require("tests.helpers")
local Wow = require("tests.wow")
local fx = Wow.fx

-- Loads the bundled libraries the way the game does: every file embeds.xml names, in order.
local function loadLibraries(w, xml, dir)
  local text = io.open(xml):read("*a"):gsub("<!%-%-.-%-%->", "")
  for tag, file in text:gmatch('<(%a+) file="([^"]+)"') do
    local path = dir .. file:gsub("\\", "/")
    if tag == "Include" then
      loadLibraries(w, path, path:match("^(.*/)"))
    else
      local chunk = assert(loadfile(path))
      setfenv(chunk, w.env)
      chunk("ClickGrid", {})
    end
  end
end

local function started()
  local w = Wow.new{ bindings = { fx.binding{ keybind = "BUTTON5", spell = "Blink", global = true } } }
  w.env.Settings = {
    RegisterCanvasLayoutCategory = function(_, name) return { ID = name, name = name } end,
    RegisterAddOnCategory = function() end,
  }
  w.env.UISpecialFrames = {}
  loadLibraries(w, "embeds.xml", "")
  w.login()
  return w, w.ns.Window
end

-- Every AceGUI widget under a container, by type.
local function widgets(container, out)
  out = out or {}
  for _, child in ipairs(container.children or {}) do
    out[child.type] = out[child.type] or {}
    out[child.type][#out[child.type] + 1] = child
    widgets(child, out)
  end
  return out
end

test("the settings open in ClickGrid's own window: title, X, no status bar or Close button", function()
  local w, Window = started()
  w.ns.Options.open()
  local frame = w.env.ClickGridOptions
  h.eq({ frame:IsShown(), frame.title.text }, { true, "ClickGrid" })
  local dialog = w.env.LibStub("AceConfigDialog-3.0")
  h.eq(next(dialog.OpenFrames), nil)
  local found = widgets(Window.container)
  h.eq({ #found.TabGroup, found.Frame }, { 1, nil })
  h.eq(w.libraryErrors, {})
  h.eq(found.CheckBox ~= nil, true)
  h.eq(w.env.UISpecialFrames, { "ClickGridOptions" })
  frame.close.scripts.OnClick(frame.close)
  h.eq(frame:IsShown(), false)
end)

test("it opens again, resizes its contents, and every tab draws", function()
  local w, Window = started()
  w.ns.Options.open()
  Window.close()
  w.ns.Options.open()
  local frame = w.env.ClickGridOptions
  h.eq({ frame:IsShown(), #w.env.UISpecialFrames }, { true, 1 })
  frame.width, frame.height = 900, 700
  frame.scripts.OnSizeChanged(frame)
  h.eq({ Window.container.frame.width, Window.container.frame.height }, { 868, 644 })
  local tabs = widgets(Window.container).TabGroup[1]
  for _, key in ipairs({ "general", "layout", "appearance", "names" }) do
    tabs:SelectTab(key)
    if #tabs.children == 0 then error("nothing drawn on " .. key) end
  end
  h.eq(w.libraryErrors, {})
end)

test("a slash command redraws the open window", function()
  local w, Window = started()
  w.ns.Options.open()
  local function locked()
    for _, box in ipairs(widgets(Window.container).CheckBox) do
      if box.text.text == "Lock position" then return box:GetValue() and true or false end
    end
  end
  h.eq(locked(), false)
  w.env.SlashCmdList.CLICKGRID("lock"); w.flush()
  h.eq(locked(), true)
  h.eq(w.libraryErrors, {})
end)

test("the window's edit check box turns edit mode on, keeps the window, and follows other changes", function()
  local w, Window = started()
  w.ns.Options.open()
  widgets(Window.container).TabGroup[1]:SelectTab("layout")
  local function box()
    for _, widget in ipairs(widgets(Window.container).CheckBox) do
      if widget.text:GetText() == "Edit order on the grid" then return widget end
    end
    error("no edit check box")
  end
  box():Fire("OnValueChanged", true); w.flush()
  h.eq(w.libraryErrors, {})
  h.eq({ w.env.ClickGridOptions:IsShown(), w.ns.EditMode.active, box():GetValue() }, { true, true, true })
  -- Combat ends it from outside the window.
  w.inCombat = true
  w.fire("PLAYER_REGEN_DISABLED"); w.flush()
  h.eq(w.libraryErrors, {})
  h.eq({ w.ns.EditMode.active, box():GetValue() and true or false }, { false, false })
end)

test("an only-in-combat grid is in view while the settings window is open", function()
  local w, Window = started()
  w.ns.settings().showWhen = "combat"
  w.ns.Refresh(); w.flush()
  h.eq(w.ns.Grid.frame:IsShown(), false)
  w.ns.Options.open(); w.flush()
  h.eq({ Window.isOpen(), w.ns.Grid.frame:IsShown() }, { true, true })
  Window.close(); w.flush()
  h.eq({ Window.isOpen(), w.ns.Grid.frame:IsShown() }, { false, false })
end)
