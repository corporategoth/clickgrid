-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local h = require("tests.helpers")
local Wow = require("tests.wow")
local fx = Wow.fx

local function started()
  local w = Wow.new{ bindings = {
    fx.binding{ keybind = "BUTTON1", spell = "Blink", frame = { "HELP", "ALIVE" }, uid = 1 },
    fx.binding{ keybind = "CTRL-SHIFT-BUTTON3", spell = "Fear", global = true, uid = 2 } } }
  w.login()
  return w, w.ns.Options
end

local function shown(w, text) return w.visible()[text] ~= nil end

test("any row and column can be renamed, and a blank name restores the default", function()
  local w, O = started()
  O.setButtonName(1, "LMB")
  O.setColumnName("", "Plain")
  O.setColumnName("CTRL-SHIFT", "Both")
  w.flush()
  h.eq({ shown(w, "LMB"), shown(w, "Left"), shown(w, "Plain"), shown(w, "Normal"), shown(w, "Both") },
       { true, false, true, false, true })
  O.setButtonName(1, ""); O.setColumnName("", ""); w.flush()
  h.eq({ shown(w, "Left"), shown(w, "Normal"), w.ns.settings().colNames[""] }, { true, true, nil })
end)

test("the new names are used on the order page", function()
  local w, O = started()
  O.setButtonName(3, "Wheel click")
  O.setColumnName("CTRL-SHIFT", "Both")
  w.flush()
  local found = {}
  local function walk(node)
    if node.type == "group" then
      for _, child in pairs(node.args) do walk(child) end
    elseif node.type == "description" then
      found[type(node.name) == "function" and node.name() or node.name] = true
    end
  end
  walk(O.table())
  h.eq({ found["Wheel click"], found["Both"] }, { true, true })
end)
