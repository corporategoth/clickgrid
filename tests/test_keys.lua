-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local h = require("tests.helpers")
local K = h.load("Core/Keys.lua").Keys

test("parse canonicalizes modifier order", function()
  h.eq({ K.parse("ALT-CTRL-SHIFT-BUTTON4") }, { 4, "CTRL-SHIFT-ALT" })
  h.eq({ K.parse("BUTTON1") }, { 1, "" })
  h.eq({ K.parse("SHIFT-MOUSEWHEELUP") }, { "WHEELUP", "SHIFT" })
end)

test("parse rejects non-mouse keys", function()
  for _, bad in ipairs({ "", "F1", "CTRL-Q", "BUTTON", "META-BUTTON1", "BUTTON0", "BUTTON32" }) do h.eq(K.parse(bad), nil) end
  h.eq(K.parse(nil), nil)
end)

test("slot", function() h.eq(K.slot(5, "CTRL"), "5|CTRL"); h.eq(K.slot(1, ""), "1|") end)

test("row and column order", function()
  h.eq(K.rowOrder({ "WHEELDOWN", 4, 12, 1, 5, 2, 6, 3, "WHEELUP" }),
       { 1, 3, 2, 5, 4, 6, 12, "WHEELUP", "WHEELDOWN" })
  h.eq(K.colOrder({ "CTRL-SHIFT", "ALT", "", "SHIFT", "CTRL" }), { "", "CTRL", "SHIFT", "ALT", "CTRL-SHIFT" })
  h.eq(K.colOrder({ "CTRL-SHIFT-ALT", "SHIFT-ALT", "CTRL-ALT", "CTRL-SHIFT" }),
       { "CTRL-SHIFT", "CTRL-ALT", "SHIFT-ALT", "CTRL-SHIFT-ALT" })
end)

test("button names", function()
  h.eq(K.buttonName(4, {}), "Back"); h.eq(K.buttonName(5, {}), "Forward")
  h.eq(K.buttonName(9, {}), "Button 9"); h.eq(K.buttonName(9, { [9] = "Thumb" }), "Thumb")
  h.eq(K.buttonName(1, { [1] = "x" }), "x"); h.eq(K.buttonName(1, { [1] = "" }), "Left"); h.eq(K.buttonName("WHEELUP", {}), "Wheel Up")
end)
