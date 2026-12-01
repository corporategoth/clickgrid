-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local h = require("tests.helpers")
local Wow = require("tests.wow")
local fx = Wow.fx
local Keys = h.load("Core/Keys.lua").Keys

test("nothing saved gives the default order", function()
  h.eq(Keys.arrange({ 4, 1, 5, "WHEELUP", 2 }, {}), { 1, 2, 5, 4, "WHEELUP" })
  h.eq(Keys.arrange({ "ALT", "", "CTRL" }, nil, "col"), { "", "CTRL", "ALT" })
end)

test("saved order wins, and unsaved keys follow their default neighbor", function()
  h.eq(Keys.arrange({ 1, 2, 3, 5 }, { 2, 99, 1 }), { 2, 5, 1, 3 })
  h.eq(Keys.arrange({ 1, 2, 3 }, { 2, 3 }), { 1, 2, 3 })
  h.eq(Keys.arrange({ "", "CTRL", "SHIFT" }, { "SHIFT", "" }, "col"), { "SHIFT", "", "CTRL" })
end)

test("moving swaps visible neighbors and keeps hidden keys in place", function()
  -- Middle (3) is saved but not on the grid.
  local saved = Keys.move({ 1, 3, 2, 5 }, { 1, 2, 5 }, 2, -1)
  h.eq(saved, { 2, 3, 1, 5 })
  h.eq(Keys.arrange({ 1, 2, 3, 5 }, saved), { 2, 3, 1, 5 })
  h.eq(Keys.move({}, { 1, 2 }, 1, -1), { 1, 2 })
  h.eq(Keys.move({}, { 1, 2 }, 2, 1), { 1, 2 })
end)

test("moving changes only the two neighbors, even when the saved order names keys that are gone", function()
  local present = { 1, 2, 4 }
  local saved = { 3, 1 }
  h.eq(Keys.arrange(present, saved), { 1, 2, 4 })
  local after = Keys.move(saved, Keys.arrange(present, saved), 4, -1)
  h.eq(Keys.arrange(present, after), { 1, 4, 2 })
  -- Middle is still saved above Left for when it comes back.
  h.eq(Keys.arrange({ 1, 2, 3, 4 }, after), { 3, 1, 4, 2 })
end)

local function started()
  local w = Wow.new{ bindings = {
    fx.binding{ keybind = "BUTTON5", spell = "Blink", global = true, uid = 1 },
    fx.binding{ keybind = "CTRL-BUTTON4", spell = "Fear", global = true, uid = 2 } } }
  w.login()
  return w
end

test("the grid follows the saved order", function()
  local w = started()
  h.eq(w.ns.Grid.layout.rows[5].y < w.ns.Grid.layout.rows[4].y, true)
  w.ns.Options.move("rows", 4, -1); w.flush()
  w.ns.Options.move("cols", "CTRL", -1); w.flush()
  local layout = w.ns.Grid.layout
  h.eq({ layout.rows[4].y < layout.rows[5].y, layout.cols.CTRL.x < layout.cols[""].x }, { true, true })
  w.ns.Options.resetOrder(); w.flush()
  layout = w.ns.Grid.layout
  h.eq({ layout.rows[5].y < layout.rows[4].y, layout.cols[""].x < layout.cols.CTRL.x }, { true, true })
end)

test("the order page lists what is on the grid, with the ends disabled", function()
  local w = started()
  local args = w.ns.Options.table().args.layout.args.order.args
  h.eq({ args.rows1.name, args.rows2.name, args.cols1.name, args.cols2.name }, { "Forward", "Back", "Normal", "Ctrl" })
  h.eq({ args.rows1up.disabled, args.rows1down.disabled, args.rows2down.disabled }, { true, false, true })
  args.rows2up.func(); w.flush()
  h.eq(w.ns.Options.table().args.layout.args.order.args.rows1.name, "Back")
end)

-- AceGUI wraps one control at a time, so each entry must fill its line closely enough that the next one cannot start on it.
test("each entry on the order page takes a line of its own at any window width", function()
  local w = started()
  local args = w.ns.Options.table().args.layout.args.order.args
  for _, id in ipairs({ "rows1", "rows2", "cols1", "cols2" }) do
    local label, back, forward = args[id], args[id .. "up"], args[id .. "down"]
    h.eq({ label.width, back.width, forward.width }, { "relative", "relative", "relative" })
    local used = label.relWidth + back.relWidth + forward.relWidth
    h.eq({ used <= 1, 1 - used < label.relWidth }, { true, true })
  end
end)
