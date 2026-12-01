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
  h.eq(Icons.header("row", 1)[1].texture:match("mouse%-left") ~= nil, true)
  h.eq(Icons.header("row", 1)[1].label, nil)
  h.eq(Icons.header("row", "WHEELUP")[1].texture:match("mouse%-wheelup") ~= nil, true)
end)
