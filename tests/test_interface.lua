-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local h = require("tests.helpers")
local Wow = require("tests.wow")
local fx = Wow.fx

local function loadLibraries(w, xml, dir)
  local text = io.open(xml):read("*a"):gsub("<!%-%-.-%-%->", "")
  for tag, file in text:gmatch('<(%a+) file="([^"]+)"') do
    local path = dir .. file:gsub("\\", "/")
    if tag == "Include" then loadLibraries(w, path, path:match("^(.*/)"))
    else
      local chunk = assert(loadfile(path))
      setfenv(chunk, w.env)
      chunk("ClickGrid", {})
    end
  end
end

local function bindings()
  return { fx.binding{ keybind = "BUTTON5", spell = "Blink", global = true, uid = 1 },
           fx.binding{ keybind = "CTRL-BUTTON4", spell = "Fear", global = true, uid = 2 } }
end

local function started(libraries)
  local w = Wow.new{ bindings = bindings() }
  if libraries then
    w.env.Settings = {
      RegisterCanvasLayoutCategory = function(_, name) return { ID = name, name = name } end,
      RegisterAddOnCategory = function() end,
    }
    w.env.UISpecialFrames = {}
    loadLibraries(w, "embeds.xml", "")
  end
  w.login()
  return w, w.ns.Options
end

local function redraw(w) w.ns.Refresh(); w.flush() end

-- AceConfig redraws by itself at the right moments. A notice sent during a color or slider drag rebuilds the page
-- under the mouse, and the color picker then writes into whatever control took the old one's place.
test("changing a setting from the settings screen sends no redraw notice", function()
  local w, O = started(true)
  local registry = w.env.LibStub("AceConfigRegistry-3.0")
  local notices = 0
  registry.NotifyChange = function() notices = notices + 1 end
  local args = O.table().args
  args.appearance.args.lines.args.linesColor.set(nil, 1, 0, 0, 1)
  args.layout.args.cells.args.padding.set(nil, 7)
  w.flush()
  h.eq(notices, 0)
  w.env.SlashCmdList.CLICKGRID("lock"); w.flush()
  h.eq(notices, 1)
end)

test("redrawing the window from outside puts an open color picker away first", function()
  local w = started(true)
  local hidden = 0
  w.env.ColorPickerFrame = { IsShown = function() return true end, Hide = function() hidden = hidden + 1 end }
  w.ns.Options.open()
  w.env.SlashCmdList.CLICKGRID("lock"); w.flush()
  h.eq(hidden > 0, true)
end)

-- An AceGUI edit box saves only on Enter or its OK button; the label's own buttons must see what was typed.
test("typed label text is kept without pressing Enter", function()
  local w, O = started(true)
  O.registerWidgets()
  local control = O.table().args.names.args.labels.args.text
  local box = w.env.LibStub("AceGUI-3.0"):Create(control.dialogControl)
  box:Fire("OnTextChanged", "Mend")
  h.eq(O.table().args.names.args.labels.args.text.get(), "Mend")
  local args = O.table().args.names.args.labels.args
  args.save.func(); w.flush()
  h.eq(w.ns.overrides()["1||friend"].text, "Mend")
end)

local function scaled(w, scale, height)
  w.env.GetPhysicalScreenSize = function() return height * 16 / 9, height end
  w.ns.Grid.frame.GetEffectiveScale = function() return scale end
end

test("lines and icon borders are a whole number of screen pixels, never less than one", function()
  local w = started()
  scaled(w, 0.64, 1080)
  local s = w.ns.settings()
  s.lines.enabled, s.castDisplay = true, "icon"
  redraw(w)
  local pixel = 768 / 1080 / 0.64
  for _, rule in ipairs(w.ns.Grid.rules) do
    local thin = math.min(rule.w, rule.h)
    if math.abs(thin - pixel) > 1e-6 then error("line is " .. thin .. ", a pixel is " .. pixel) end
  end
  s.lines.thickness = 3
  redraw(w)
  local thin = math.min(w.ns.Grid.rules[1].w, w.ns.Grid.rules[1].h)
  h.eq(math.abs(thin / pixel - math.floor(thin / pixel + 0.5)) < 1e-6, true)
end)

test("a change of interface scale redraws", function()
  local w = started()
  w.ns.settings().lines.enabled = true
  redraw(w)
  for _, event in ipairs({ "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
    local points = w.setPoints
    w.fire(event); w.flush()
    h.eq({ event, w.setPoints > points }, { event, true })
  end
end)

test("headers keep inside a narrow column, words and pictures alike", function()
  local w = started()
  local s = w.ns.settings()
  s.layout.mode, s.layout.fixedW = "fixed", 30
  redraw(w)
  local column = w.ns.Grid.layout.cols.CTRL
  h.eq(w.visible()["Normal"].width <= 30, true)
  s.headers.col = "icons"
  redraw(w)
  column = w.ns.Grid.layout.cols.CTRL
  for _, o in ipairs(w.objects) do
    if o.kind == "texture" and o:IsVisible() and type(o.texture) == "string" and o.texture:match("keycap") then
      h.eq({ o.width <= column.w, o.point[4] - 6 >= column.x, o.point[4] - 6 + o.width <= column.x + column.w },
           { true, true, true })
    end
  end
end)

test("an empty row is still a line high", function()
  local w = started()
  local s = w.ns.settings()
  s.dropEmpty, s.headers.row, s.layout.padding = false, "none", 0
  redraw(w)
  h.eq(w.ns.Grid.layout.rows[1].h >= 16, true)
end)

test("controls that would do nothing are disabled", function()
  local w, O = started()
  local s = w.ns.settings()
  local function off(control)
    local value = control.disabled
    if type(value) == "function" then value = value() end
    return value and true or false
  end
  local function check(expected)
    local args = O.table().args
    local general, cells = args.general.args, args.layout.args.cells.args
    local lines = args.appearance.args.lines.args
    h.eq({ off(general.unlearnedAlpha), off(general.dimAlpha), off(general.dim_range), off(cells.iconSize),
           off(cells.iconBorder), off(lines.linesColor), off(lines.linesThickness), off(lines.linesHeaders),
           off(cells.colAlign), off(cells.rowAlign) }, expected)
  end
  s.headers = { row = "none", col = "none" }
  check({ true, true, true, true, true, true, true, true, true, true })
  s.unlearned, s.castDisplay, s.dimUnusable.enabled, s.lines.enabled = "dim", "both", true, true
  s.headers = { row = "words", col = "words" }
  check({ false, false, false, false, false, false, false, false, false, false })
  s.lines.enabled, s.border.enabled = false, true
  h.eq(off(O.table().args.appearance.args.lines.args.linesHeaders), false)
end)

test("a gear outside the grid is kept on screen with it", function()
  local w = started()
  local insets
  w.ns.Grid.frame.SetClampRectInsets = function(_, l, r, t, b) insets = { l, r, t, b } end
  w.ns.settings().headers.row = "none"
  redraw(w)
  h.eq(insets, { -16, 0, 0, 0 })
  w.ns.settings().headers.row = "words"
  redraw(w)
  h.eq(insets, { 0, 0, 0, 0 })
end)

test("dragging a column width holds the grid's top left corner still", function()
  local w = started()
  w.env.GetCursorPosition = function() return 0, 0 end
  w.ns.settings().layout.mode = "manual"
  redraw(w)
  h.eq(w.ns.settings().position.point, "CENTER")
  local handle = w.ns.Grid.handles[1]
  handle.scripts.OnMouseDown(handle)
  h.eq(w.ns.settings().position.point, "TOPLEFT")
end)
