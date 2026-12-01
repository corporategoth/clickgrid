-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local h = require("tests.helpers")
local ns = h.load("Core/Keys.lua", "UI/Icons.lua")
local Icons = ns.Icons

test("run parts for each display", function()
  local run = { text = "Frostbolt", icon = 5, ref = { type = "spell", id = 1 } }
  h.eq(Icons.runParts(run, "name"), { text = "Frostbolt" })
  h.eq(Icons.runParts(run, "icon"), { icon = 5 })
  h.eq(Icons.runParts(run, "both"), { icon = 5, text = "Frostbolt" })
end)

test("labels and specials stay words; a macro fallback with an icon does not", function()
  h.eq(Icons.runParts({ text = "Mine" }, "icon"), { text = "Mine" })
  h.eq(Icons.runParts({ text = "Select", icon = 3 }, "icon"), { text = "Select" })
  h.eq(Icons.runParts({ text = "My macro", icon = 3, when = {} }, "icon"), { icon = 3 })
  h.eq(Icons.runParts({ text = "x", ref = { type = "spell", id = 1 } }, "icon"), { text = "x" })
end)

test("headers", function()
  h.eq(#Icons.header("col", ""), 0)
  local two = Icons.header("col", "CTRL-SHIFT")
  h.eq({ #two, two[1].label, two[2].label }, { 2, "Ctrl", "Shift" })
  h.eq(Icons.header("row", 9)[1].label, "9")
  h.eq(Icons.header("row", 1)[1].name, "mouse-left")
  h.eq(Icons.header("row", 1)[1].label, nil)
  h.eq(Icons.header("row", "WHEELUP")[1].name, "mouse-wheelup")
end)

local function parts(piece)
  local out = {}
  for i, layer in ipairs(piece.layers) do
    out[i] = layer.part
    local path = layer.texture:gsub("^Interface\\AddOns\\ClickGrid\\", ""):gsub("\\", "/")
    local file = io.open(path, "rb")
    if not file then error("missing " .. path) end
    file:close()
  end
  return out
end

test("each header picture has separate parts, and every file exists", function()
  for _, key in ipairs({ 1, 2, 3, 4, "WHEELUP", "WHEELDOWN" }) do
    h.eq(parts(Icons.header("row", key)[1]), { "fill", "line", "hot" })
  end
  h.eq(parts(Icons.header("col", "ALT")[1]), { "fill", "line" })
end)
