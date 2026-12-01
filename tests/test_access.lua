-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local h = require("tests.helpers")
local Wow = require("tests.wow")
local fx = Wow.fx

local function bindings()
  return { fx.binding{ keybind = "BUTTON5", spell = "Blink", global = true, uid = 1 } }
end

local function started()
  local w = Wow.new{ bindings = bindings() }
  w.login()
  w.opened = 0
  w.ns.Options.open = function() w.opened = w.opened + 1 end
  return w, w.ns.settings()
end

local function redraw(w) w.ns.Refresh(); w.flush() end

test("the gear sits in the corner and opens the settings", function()
  local w = started()
  local gear, L = w.ns.Grid.gear, w.ns.Grid.layout
  local size = math.min(16, L.rowHeaderW, L.colHeaderH)
  h.eq({ gear:IsShown(), gear.width, gear.point[1], gear.point[3] }, { true, size, "TOPLEFT", "TOPLEFT" })
  h.eq({ gear.point[4], gear.point[5] },
       { 6 + math.floor((L.rowHeaderW - size) / 2), -(6 + math.floor((L.colHeaderH - size) / 2)) })
  local art = io.open((gear.art.texture:gsub("^Interface\\AddOns\\ClickGrid\\", ""):gsub("\\", "/")), "rb")
  if not art then error("no gear art: " .. gear.art.texture) end
  art:close()
  gear.scripts.OnClick(gear, "LeftButton")
  h.eq(w.opened, 1)
end)

test("without both headers the gear sits just outside the top left", function()
  local w, s = started()
  for _, headers in ipairs({ { row = "none", col = "words" }, { row = "words", col = "none" } }) do
    s.headers = headers
    redraw(w)
    local gear = w.ns.Grid.gear
    h.eq({ gear:IsShown(), gear.point[1], gear.point[3], gear.width }, { true, "TOPRIGHT", "TOPLEFT", 16 })
  end
end)

test("the gear can be turned off, works while locked, and an empty locked grid has none", function()
  local w, s = started()
  s.locked = true
  redraw(w)
  h.eq({ w.ns.Grid.gear:IsShown(), w.ns.Grid.gear.mouse }, { true, true })
  s.gear = false
  redraw(w)
  h.eq(w.ns.Grid.gear:IsShown(), false)
  s.gear = true
  w.bindings[1] = nil
  redraw(w)
  h.eq(w.ns.Grid.gear:IsShown(), false)
  s.locked = false
  redraw(w)
  h.eq(w.ns.Grid.gear:IsShown(), true)
end)

local function click(w, button)
  local frame = w.ns.Grid.frame
  w.opened = 0
  -- A frame that takes no mouse input gets no clicks in the game.
  if frame.mouse then frame.scripts.OnMouseUp(frame, button) end
  return w.opened
end

test("right-click can open the settings only while unlocked", function()
  local w, s = started()
  s.rightClick = "unlocked"
  redraw(w)
  h.eq({ click(w, "RightButton"), click(w, "LeftButton") }, { 1, 0 })
  s.locked = true
  redraw(w)
  h.eq({ w.ns.Grid.frame.mouse, click(w, "RightButton") }, { false, 0 })
end)

test("right-click can be always or off", function()
  local w, s = started()
  s.locked, s.rightClick = true, "always"
  redraw(w)
  h.eq({ w.ns.Grid.frame.mouse, click(w, "RightButton") }, { true, 1 })
  w.ns.Grid.frame.scripts.OnDragStart(w.ns.Grid.frame)
  s.rightClick = "unlocked"
  redraw(w)
  h.eq(w.ns.Grid.frame.mouse, false)
  s.locked, s.rightClick = false, "off"
  redraw(w)
  h.eq(click(w, "RightButton"), 0)
end)

test("the access settings can be changed", function()
  local w = started()
  local args = w.ns.Options.table().args.general.args
  args.gear.set(nil, false)
  args.rightClick.set(nil, "always")
  h.eq({ w.ns.settings().gear, w.ns.settings().rightClick }, { false, "always" })
end)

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

test("login puts the settings under the game's AddOns options, once", function()
  local w = Wow.new{ bindings = bindings() }
  local added = {}
  w.env.Settings = {
    RegisterCanvasLayoutCategory = function(_, name) return { ID = name, name = name } end,
    RegisterAddOnCategory = function(category) added[#added + 1] = category.name end,
  }
  loadLibraries(w, "embeds.xml", "")
  w.login()
  w.fire("PLAYER_LOGIN"); w.flush()
  w.ns.Options.register()
  h.eq(added, { "ClickGrid" })
  h.eq(w.printed, {})
end)

test("options libraries that fail do not stop the grid", function()
  local w = Wow.new{ bindings = bindings() }
  local broken = { RegisterOptionsTable = function() error("broken") end }
  w.env.LibStub = function(name) if name:match("^AceConfig") then return broken end return nil end
  w.login()
  h.eq(w.visible()["Blink"] ~= nil, true)
end)
