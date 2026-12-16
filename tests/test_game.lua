-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local h = require("tests.helpers")
local Wow = require("tests.wow")
local fx = Wow.fx

local function bindings()
  return {
    fx.binding{ keybind = "BUTTON1", type = "MACRO", macro = fx.PALADIN, frame = { "ANY", "ANY" }, uid = 1 },
    fx.binding{ keybind = "CTRL-BUTTON5", spell = 100, global = true, uid = 2 },
  }
end

local function started(opts)
  local w = Wow.new(opts or { bindings = bindings() })
  w.spells[100] = "Blink"
  w.login()
  return w
end

local function shown(w, text) return w.visible()[text] ~= nil end

test("draws the grid with headers and drops what is empty", function()
  local w = started()
  for _, text in ipairs({ "Normal", "Ctrl", "Left", "Forward", "Flash of Light", "Blink", "Redemption" }) do
    if not shown(w, text) then error("missing " .. text) end
  end
  h.eq(shown(w, "Shift"), false)
  h.eq(shown(w, "Right"), false)
  h.eq(w.visible()["Flash of Light"].color, { 0.1, 1, 0.1, 1 })
end)

test("target line follows the target without moving anything", function()
  local w = started()
  h.eq({ shown(w, "Redemption"), shown(w, "Holy Strike"), shown(w, "Cannibalize") }, { true, false, false })
  local width, height, points = w.ns.Grid.frame.width, w.ns.Grid.frame.height, w.setPoints
  w.units.target = { attackable = true }
  w.fire("PLAYER_TARGET_CHANGED"); w.flush()
  h.eq({ shown(w, "Redemption"), shown(w, "Holy Strike"), shown(w, "Cannibalize") }, { false, true, false })
  w.units.target = { dead = true }
  w.fire("UNIT_HEALTH", "target"); w.flush()
  h.eq({ shown(w, "Redemption"), shown(w, "Holy Strike"), shown(w, "Cannibalize") }, { false, false, true })
  h.eq({ w.ns.Grid.frame.width, w.ns.Grid.frame.height, w.setPoints }, { width, height, points })
end)

test("a secret unit value blanks the target line", function()
  local w = started()
  -- A hidden value looks like any other: only issecretvalue tells them apart.
  w.units.target = { attackable = true }
  w.secret[true] = true
  w.fire("PLAYER_TARGET_CHANGED"); w.flush()
  h.eq({ shown(w, "Redemption"), shown(w, "Holy Strike"), shown(w, "Cannibalize") }, { false, false, false })
  h.eq(shown(w, "Flash of Light"), true)
end)

test("follows a binding added and removed", function()
  local w = started()
  w.bindings[#w.bindings + 1] = fx.binding{ keybind = "SHIFT-BUTTON2", spell = "Fire Blast", global = true, uid = 3 }
  w.env.Clicked:ProcessActiveBindings(); w.flush()
  h.eq({ shown(w, "Fire Blast"), shown(w, "Shift"), shown(w, "Right") }, { true, true, true })
  table.remove(w.bindings)
  w.env.Clicked:ProcessActiveBindings(); w.flush()
  h.eq({ shown(w, "Fire Blast"), shown(w, "Shift"), shown(w, "Right") }, { false, false, false })
end)

test("a name that loads late appears", function()
  local w = Wow.new{ bindings = bindings() }
  w.login()
  h.eq(shown(w, "Blink"), false)
  w.spells[100] = "Blink"
  w.fire("SPELL_DATA_LOAD_RESULT", 100, true); w.flush()
  h.eq(shown(w, "Blink"), true)
end)

test("unlearned spells hide, or dim without being faded twice", function()
  local w = Wow.new{ bindings = bindings() }
  w.spells[100] = "Blink"
  w.unknown[100] = true
  local ns = w.login()
  h.eq(shown(w, "Blink"), false)
  ns.settings().unlearned = "dim"
  ns.Refresh(); w.flush()
  h.eq(w.visible()["Blink"].alpha, 0.4)
  w.noPower[100] = true
  ns.settings().dimUnusable.enabled = true
  ns.Refresh(); w.flush()
  h.eq(w.visible()["Blink"].alpha, 0.4)
end)

test("a missing Clicked says so once and raises nothing", function()
  local w = Wow.new{ noClicked = true }
  local ns = w.login()
  ns.Refresh(); w.flush(); ns.Refresh(); w.flush()
  local count = 0
  for _, line in ipairs(w.printed) do if line:match("ClickGrid: ") then count = count + 1 end end
  h.eq(count, 1)
end)

test("a Clicked that errors says so once", function()
  local w = Wow.new{}
  w.load()
  w.env.Clicked.IterateActiveBindings = function() error("changed") end
  w.fire("ADDON_LOADED", "ClickGrid"); w.fire("PLAYER_LOGIN"); w.flush()
  w.ns.Refresh(); w.flush()
  h.eq(#w.printed, 1)
end)

test("lock stops mouse input; an empty grid keeps a handle only while unlocked", function()
  local w = Wow.new{}
  local ns = w.login()
  h.eq(shown(w, "ClickGrid (no bindings)"), true)
  w.env.SlashCmdList.CLICKGRID("lock"); w.flush()
  h.eq({ ns.Grid.frame.mouse, shown(w, "ClickGrid (no bindings)"), ns.settings().locked }, { false, false, true })
  w.env.SlashCmdList.CLICKGRID("unlock"); w.flush()
  h.eq(ns.Grid.frame.mouse, true)
  w.env.SlashCmdList.CLICKGRID("hide"); w.flush()
  h.eq(ns.Grid.frame:IsShown(), false)
  w.env.SlashCmdList.CLICKGRID("show"); w.flush()
  h.eq(ns.Grid.frame:IsShown(), true)
end)

local function drop(frame)
  frame.scripts.OnDragStart(frame)
  frame.scripts.OnDragStop(frame)
end

-- The fake's frame has its left edge at 100 and its top at 500.
local function corners(frame)
  local w, hh = frame:GetWidth(), frame:GetHeight()
  return {
    TOPLEFT = { 100, 500 }, TOP = { 100 + w / 2, 500 }, TOPRIGHT = { 100 + w, 500 },
    LEFT = { 100, 500 - hh / 2 }, CENTER = { 100 + w / 2, 500 - hh / 2 }, RIGHT = { 100 + w, 500 - hh / 2 },
    BOTTOMLEFT = { 100, 500 - hh }, BOTTOM = { 100 + w / 2, 500 - hh }, BOTTOMRIGHT = { 100 + w, 500 - hh },
  }
end

local function anchorControl(w) return w.ns.Options.table().args.general.args.anchor end

test("the anchor point is what stays put, and choosing one does not move the grid", function()
  local w = started()
  local frame = w.ns.Grid.frame
  local control = anchorControl(w)
  h.eq({ control.name, control.get(), #control.sorting }, { "Anchor point", "CENTER", 9 })
  for point, at in pairs(corners(frame)) do
    anchorControl(w).set(nil, point); w.flush()
    h.eq({ anchorControl(w).get(), w.ns.settings().position },
         { point, { point = point, relativePoint = "BOTTOMLEFT", x = at[1], y = at[2] } })
    h.eq({ frame.point[1], frame.point[3], frame.point[4], frame.point[5] }, { point, "BOTTOMLEFT", at[1], at[2] })
  end
end)

test("dragging the grid keeps its anchor point", function()
  local w = started()
  local frame = w.ns.Grid.frame
  drop(frame)
  local at = corners(frame).CENTER
  h.eq(w.ns.settings().position, { point = "CENTER", relativePoint = "BOTTOMLEFT", x = at[1], y = at[2] })
  anchorControl(w).set(nil, "BOTTOMRIGHT"); w.flush()
  drop(frame)
  h.eq(w.ns.settings().position.point, "BOTTOMRIGHT")
end)

test("dragging a column width holds the top left corner, then gives the anchor back", function()
  local w = started()
  w.env.GetCursorPosition = function() return 0, 0 end
  w.ns.settings().layout.mode = "manual"
  anchorControl(w).set(nil, "TOPRIGHT"); w.flush()
  local handle = w.ns.Grid.handles[1]
  handle.scripts.OnMouseDown(handle)
  h.eq(w.ns.settings().position.point, "TOPLEFT")
  handle.scripts.OnMouseUp(handle)
  h.eq({ w.ns.settings().position.point, w.ns.Grid.frame.point[1] }, { "TOPRIGHT", "TOPRIGHT" })
  handle.scripts.OnMouseDown(handle)
  w.env.SlashCmdList.CLICKGRID("lock"); w.flush()
  h.eq(w.ns.settings().position.point, "TOPRIGHT")
end)

test("manual width drag has a floor", function()
  local w = started()
  w.ns.settings().layout.mode = "manual"
  w.cursor = 500
  w.env.GetCursorPosition = function() return w.cursor, 0 end
  w.ns.Refresh(); w.flush()
  local handle = w.ns.Grid.handles[1]
  handle.scripts.OnMouseDown(handle)
  w.cursor = -500
  w.ns.Grid.frame.scripts.OnUpdate(w.ns.Grid.frame, 0.1); w.flush()
  handle.scripts.OnMouseUp(handle)
  h.eq(w.ns.settings().layout.manualWidths[""], 30)
end)

test("debug opens a focused copy box with the target values", function()
  local w = started()
  w.env.SlashCmdList.CLICKGRID("debug")
  local text = w.ns.debugBox and w.ns.debugBox.text
  h.eq(text ~= nil and text:match("UnitCanAttack") ~= nil and text:match("Flash of Light") ~= nil, true)
end)

test("dimming: cooldown, mana and range fade a cast; off does no work", function()
  local w = started()
  local function alpha() return w.visible()["Blink"].alpha end
  h.eq(#w.tickers, 0)
  w.cooldowns[100] = { startTime = 999, duration = 30, isEnabled = true, isActive = true, isOnGCD = false }
  h.eq(alpha(), 1)
  w.ns.settings().dimUnusable.enabled = true
  w.ns.Refresh(); w.flush()
  h.eq({ alpha(), #w.tickers }, { 0.4, 1 })
  w.cooldowns[100] = nil
  w.fire("SPELL_UPDATE_COOLDOWN"); w.flush()
  h.eq(alpha(), 1)
  w.noPower[100] = true
  w.fire("SPELL_UPDATE_USABLE"); w.flush()
  h.eq(alpha(), 0.4)
  w.noPower[100] = nil
  w.outOfRange[100] = true
  w.units.target = { attackable = true }
  w.tickers[1].fn()
  h.eq(alpha(), 0.4)
  w.ns.settings().dimUnusable.enabled = false
  w.ns.Refresh(); w.flush()
  h.eq({ alpha(), w.tickers[1].cancelled }, { 1, true })
end)

test("secret cooldown values never dim", function()
  local w = started()
  w.secret.SECRET = true
  w.cooldowns[100] = { startTime = "SECRET", duration = "SECRET", isEnabled = "SECRET", isActive = "SECRET" }
  w.ns.settings().dimUnusable.enabled = true
  w.ns.Refresh(); w.flush()
  h.eq(w.visible()["Blink"].alpha, 1)
end)

test("icon and header display modes draw", function()
  local w = started()
  local ns = w.ns
  ns.settings().castDisplay = "icon"
  ns.settings().headers = { row = "icons", col = "none" }
  ns.Refresh(); w.flush()
  h.eq({ shown(w, "Blink"), shown(w, "Left"), shown(w, "Normal"), shown(w, "5") }, { false, false, false, true })
  local icons = 0
  for _, o in ipairs(w.objects) do
    if o.kind == "texture" and o:IsVisible() and o.texture == 42 then icons = icons + 1 end
  end
  h.eq(icons >= 2, true)
end)

test("backgrounds, fixed truncation and every sizing mode draw without error", function()
  local w = started()
  local ns = w.ns
  ns.settings().backgrounds.grid = { 0, 0, 0, 0.5 }
  ns.settings().backgrounds.rows[1] = { 1, 0, 0, 0.5 }
  ns.settings().border.enabled = true
  for _, mode in ipairs({ "fixed", "rows", "columns", "full", "manual" }) do
    ns.settings().layout.mode = mode
    ns.settings().layout.fixedW = 40
    ns.Refresh(); w.flush()
    h.eq(shown(w, "Flash of Light") or shown(w, "Blink"), true)
  end
  ns.settings().layout.mode = "fixed"
  ns.Refresh(); w.flush()
  h.eq(w.visible()["Flash of Light"].width <= 40, true)
end)

test("a cancel aura binding is named from its aura, by name or id", function()
  local w = Wow.new{ bindings = {
    fx.binding{ keybind = "BUTTON4", type = "CANCELAURA", aura = "Ghost Wolf", spell = 100 },
    fx.binding{ keybind = "BUTTON5", type = "CANCELAURA", aura = 200 } } }
  w.spells[100], w.spells[200] = "Old Spell", "Slow Fall"
  w.login()
  h.eq({ shown(w, "Cancel Ghost Wolf"), shown(w, "Cancel Slow Fall"), shown(w, "Cancel Old Spell") }, { true, true, false })
end)

test("a /use that names a spell is read as a spell", function()
  local w = Wow.new{ bindings = { fx.binding{ keybind = "BUTTON4", type = "MACRO", macro = "/use Bandaging", global = true } } }
  local itemChecks = 0
  w.env.C_Item.IsUsableItem = function() itemChecks = itemChecks + 1 return false, false end
  local ns = w.login()
  ns.settings().dimUnusable.enabled = true
  ns.Refresh(); w.flush()
  h.eq({ w.visible()["Bandaging"].alpha, itemChecks }, { 1, 0 })
end)

test("only the data being waited for causes a rebuild", function()
  local w = Wow.new{ bindings = bindings() }
  w.login()
  w.fire("SPELL_DATA_LOAD_RESULT", 555, true)
  w.fire("GET_ITEM_INFO_RECEIVED", 100, true)
  w.fire("SPELL_DATA_LOAD_RESULT", 100, false)
  h.eq(#w.timers, 0)
  w.fire("SPELL_DATA_LOAD_RESULT", 100, true)
  h.eq(#w.timers, 1)
end)

test("the debug window has a close button", function()
  local w = started()
  w.env.SlashCmdList.CLICKGRID("debug")
  local close = w.ns.debugClose
  h.eq(close ~= nil, true)
  h.eq(w.env.ClickGridDebug:IsShown(), true)
  close.scripts.OnClick(close)
  h.eq(w.env.ClickGridDebug:IsShown(), false)
end)

local MARGIN = 6

-- Left edges (relative to their cell) of everything visible that matches, for one column.
local function edges(w, mods, match)
  local out = {}
  local L, frame = w.ns.Grid.layout, w.ns.Grid.frame
  for slot, cell in pairs(L.cells) do
    if slot:match("|(.*)$") == mods then
      for _, o in ipairs(w.objects) do
        if o.parent == frame and o.point and o:IsVisible() and not o.isMeasure and match(o) then
          local x, y = o.point[4] - MARGIN, -o.point[5] - MARGIN
          if x >= cell.x and x < cell.x + cell.w and y >= cell.y and y < cell.y + cell.h then
            out[#out + 1] = { left = x - cell.x, right = cell.x + cell.w - x - o.width, y = y, object = o }
          end
        end
      end
    end
  end
  return out
end

local function isText(o) return o.kind == "fontstring" and o.text ~= nil end
local function isIcon(o) return o.kind == "texture" and o.texture == 42 end

local function mixed()
  local w = started{ bindings = {
    fx.binding{ keybind = "BUTTON4", spell = "A", frame = { "HELP", "ALIVE" }, uid = 1 },
    fx.binding{ keybind = "BUTTON4", spell = "A much longer enemy spell", frame = { "HARM", "ALIVE" }, uid = 2 },
    fx.binding{ keybind = "BUTTON5", spell = "Medium name", global = true, uid = 3 } } }
  w.units.target = { attackable = true }
  w.fire("PLAYER_TARGET_CHANGED")
  return w
end

local function values(list, side)
  local out = {}
  for _, e in ipairs(list) do out[e[side]] = true end
  local keys = {}
  for k in pairs(out) do keys[#keys + 1] = k end
  table.sort(keys)
  return keys
end

test("cell text is left aligned by default", function()
  local w = mixed()
  h.eq(w.ns.settings().cellAlign, "LEFT")
  local found = edges(w, "", isText)
  h.eq({ #found, values(found, "left") }, { 3, { 4 } })
end)

test("cell text can be right aligned or centered", function()
  local w = mixed()
  w.ns.settings().cellAlign = "RIGHT"
  w.ns.Refresh(); w.flush()
  h.eq(values(edges(w, "", isText), "right"), { 4 })
  w.ns.settings().cellAlign = "CENTER"
  w.ns.Refresh(); w.flush()
  for _, e in ipairs(edges(w, "", isText)) do
    if math.abs(e.left - e.right) > 1 then error("not centered: " .. e.left .. " / " .. e.right) end
  end
end)

test("left aligned, the icons form a straight column", function()
  local w = mixed()
  w.ns.settings().cellAlign, w.ns.settings().castDisplay = "LEFT", "both"
  w.ns.Refresh(); w.flush()
  local found = edges(w, "", isIcon)
  h.eq({ #found, #values(found, "left") }, { 3, 1 })
end)

-- Each line is aligned by itself: its picture and name together, however long the others in the column are.
test("centered and right aligned, every line with an icon moves by itself", function()
  local function gaps(align)
    local w = mixed()
    w.ns.settings().cellAlign, w.ns.settings().castDisplay = align, "both"
    w.ns.Refresh(); w.flush()
    local icons, names = edges(w, "", isIcon), edges(w, "", isText)
    local function byRow(list)
      table.sort(list, function(a, b) return a.y < b.y end)
      return list
    end
    byRow(icons); byRow(names)
    local out = {}
    for i = 1, #icons do out[i] = { icons[i].left - 1, names[i].right } end
    return out
  end
  for _, line in ipairs(gaps("CENTER")) do
    if math.abs(line[1] - line[2]) > 1 then error("not centered: " .. line[1] .. " / " .. line[2]) end
  end
  for _, line in ipairs(gaps("RIGHT")) do h.eq(line[2], 4) end
end)

test("debug reports the alignment and where each cast text is", function()
  local w = mixed()
  w.env.SlashCmdList.CLICKGRID("debug")
  local text = w.ns.debugBox.text
  h.eq(text:find("cell alignment = LEFT, casts shown as = name, sizing = full", 1, true) ~= nil, true)
  h.eq(text:find("A much longer enemy spell: offset 4, box ", 1, true) ~= nil, true)
  h.eq(text:match("Medium name: offset 4, box %d+, drawn text [%d%.]+, cell %d+, justify LEFT") ~= nil, true)
end)

local function textures(w, pattern)
  local out = {}
  for _, o in ipairs(w.objects) do
    if o.kind == "texture" and type(o.texture) == "string" and o:IsVisible() and o.texture:match(pattern) then
      out[#out + 1] = o
    end
  end
  return out
end

test("header pictures take the chosen colors, and cast icons stay untinted when textures are reused", function()
  local w = mixed()
  local s = w.ns.settings()
  s.headers.row, s.castDisplay = "icons", "icon"
  w.ns.Options.setIconColor({ type = "rows" }, "line", { 1, 0, 0, 0.5 })
  w.ns.Options.setIconColor({ type = "row", button = 4 }, "hot", { 0, 1, 0, 1 })
  w.flush()
  local lines = textures(w, "mouse%-side%-line")
  h.eq(#lines > 0, true)
  for _, o in ipairs(lines) do h.eq(o.vertex, { 1, 0, 0, 0.5 }) end
  local greens = 0
  for _, o in ipairs(textures(w, "mouse%-side%-hot")) do
    if o.vertex[1] == 0 and o.vertex[2] == 1 then greens = greens + 1 end
  end
  h.eq(greens, 1)
  s.headers.row = "words"
  for _ = 1, 3 do
    w.ns.Refresh(); w.flush()
    for _, o in ipairs(w.objects) do
      if o.kind == "texture" and o.texture == 42 and o:IsVisible() then h.eq(o.vertex, { 1, 1, 1, 1 }) end
    end
  end
  w.ns.Options.resetIconColors({ type = "rows" }); w.flush()
  h.eq(next(s.headerIcons.row), nil)
end)

-- Select has no picture. It is aligned like any other line.
test("words in a column of icons follow the same alignment", function()
  local function select(align)
    local w = Wow.new{ bindings = {
      fx.binding{ keybind = "ALT-BUTTON1", type = "UNIT_SELECT", frame = { "ANY", "ANY" }, uid = 1 },
      fx.binding{ keybind = "ALT-BUTTON3", spell = "A much longer spell name", global = true, uid = 2 } } }
    w.login()
    w.ns.settings().cellAlign, w.ns.settings().castDisplay = align, "both"
    w.ns.Refresh(); w.flush()
    for _, e in ipairs(edges(w, "ALT", isText)) do
      if e.object.text == "Select" then return e.left, e.right end
    end
  end
  h.eq((select("LEFT")), 4)
  local left, right = select("CENTER")
  if math.abs(left - right) > 1 then error("not centered: " .. left .. " / " .. right) end
  h.eq(select("RIGHT") > 4, true)
  h.eq(({ select("RIGHT") })[2], 4)
end)
