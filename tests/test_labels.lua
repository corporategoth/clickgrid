-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local h = require("tests.helpers")
local Wow = require("tests.wow")
local fx = Wow.fx

local function started()
  local w = Wow.new{ bindings = {
    fx.binding{ keybind = "BUTTON1", spell = 100, frame = { "HARM", "ALIVE" }, uid = 1 },
    fx.binding{ keybind = "BUTTON1", spell = 200, frame = { "HELP", "ALIVE" }, uid = 2 } } }
  w.spells[100], w.spells[200] = "Smite", "Heal"
  w.login()
  return w, w.ns.Options
end

local function shown(w, text) return w.visible()[text] ~= nil end

local function target(w, unit)
  w.units.target = unit
  w.fire("PLAYER_TARGET_CHANGED"); w.flush()
end

local function dimming(w)
  w.ns.settings().dimUnusable.enabled = true
  w.ns.Refresh(); w.flush()
end

test("a target-line label follows the target unless it is set to always show", function()
  local w, O = started()
  O.setOverride(1, "", "enemy", "Hurt", false); w.flush()
  target(w, nil)
  h.eq(shown(w, "Hurt"), false)
  O.setOverride(1, "", "enemy", "Hurt", false, { always = true }); w.flush()
  h.eq({ shown(w, "Hurt"), shown(w, "Heal"), shown(w, "Smite") }, { true, true, false })
  target(w, { attackable = true })
  h.eq(shown(w, "Hurt"), true)
  -- It keeps the enemy color, and its own line: it overlaps nothing.
  h.eq(w.visible()["Hurt"].color, { 1, 0.1, 0.1, 1 })
  O.setOverride(1, "", "enemyDead", "Corpse", false, { always = true })
  O.setOverride(1, "", "friendDead", "Raise", false); w.flush()
  target(w, nil)
  local seen = {}
  for _, text in ipairs({ "Heal", "Hurt", "Corpse", "Raise" }) do
    local y = w.visible()[text].point[5]
    h.eq({ text, seen[y] }, { text, nil })
    seen[y] = text
  end
end)

test("a label that replaces a cast dims when that cast would, unless told to ignore dimming", function()
  local w, O = started()
  O.setOverride(1, "", "friend", "Mend", false); w.flush()
  w.noPower[200] = true
  dimming(w)
  h.eq(w.visible()["Mend"].alpha, 0.4)
  w.noPower[200] = false
  w.ns.Dimmer.update()
  h.eq(w.visible()["Mend"].alpha, 1)
  w.noPower[200] = true
  O.setOverride(1, "", "friend", "Mend", false, { noDim = true }); w.flush()
  h.eq(w.visible()["Mend"].alpha, 1)
end)

test("a label on a line where nothing was read stays bright", function()
  local w, O = started()
  O.setOverride(1, "", "global", "Note", false); w.flush()
  w.noPower[100], w.noPower[200] = true, true
  dimming(w)
  h.eq(w.visible()["Note"].alpha, 1)
end)

test("a label replacing an unlearned cast dims with it", function()
  local w, O = started()
  w.unknown[200] = true
  w.ns.settings().unlearned = "dim"
  O.setOverride(1, "", "friend", "Mend", false); w.flush()
  h.eq(w.visible()["Mend"].alpha, 0.4)
  O.setOverride(1, "", "friend", "Mend", false, { noDim = true }); w.flush()
  h.eq(w.visible()["Mend"].alpha, 1)
end)

test("a label stays words when casts are shown as icons", function()
  local w, O = started()
  w.ns.settings().castDisplay = "icon"
  O.setOverride(1, "", "friend", "Mend", false); w.flush()
  h.eq(shown(w, "Mend"), true)
end)

test("the label form offers its choices on every line, and the list shows them", function()
  local w, O = started()
  local function page() return O.table().args.names.args.labels.args end
  local args = page()
  for _, line in ipairs({ "friend", "global", "special", "enemy" }) do
    args.line.set(nil, line)
    h.eq({ line, args.mode.hidden, args.noDim.hidden }, { line, nil, nil })
  end
  args.button.set(nil, 1); args.mods.set(nil, ""); args.text.set(nil, "Hurt")
  args.mode.set(nil, "always"); args.noDim.set(nil, true)
  args.save.func(); w.flush()
  h.eq(w.ns.overrides()["1||enemy"], { text = "Hurt", always = true, noDim = true })
  h.eq(page().label1.name, "Normal Left, Enemy: Hurt (always shown, no dimming)")
end)

local function page(O) return O.table().args.names.args.labels.args end

local function fill(O, button, mods, line, text, always, noDim)
  local args = page(O)
  args.button.set(nil, button); args.mods.set(nil, mods); args.line.set(nil, line)
  args.mode.set(nil, always and "always" or "show"); args.text.set(nil, text); args.noDim.set(nil, noDim)
end

test("both choices are kept on any line", function()
  local w, O = started()
  fill(O, 1, "", "friend", "Mend", true, true)
  page(O).save.func(); w.flush()
  h.eq(w.ns.overrides()["1||friend"], { text = "Mend", always = true, noDim = true })
end)

test("a label keeps working after its binding is removed", function()
  local w, O = started()
  O.setOverride(1, "", "enemy", "Hurt", false, { always = true }); w.flush()
  for i = #w.bindings, 1, -1 do w.bindings[i] = nil end
  w.env.Clicked:ProcessActiveBindings(); w.flush()
  target(w, nil)
  h.eq(shown(w, "Hurt"), true)
  target(w, { attackable = true })
  h.eq(shown(w, "Hurt"), true)
end)

test("editing a label fills the form, and saving can move it", function()
  local w, O = started()
  O.setOverride(1, "", "enemy", "Hurt", false, { always = true }); w.flush()
  fill(O, 5, "ALT", "global", "something else", false, false)
  page(O).label1edit.func()
  local args = page(O)
  h.eq({ args.button.get(), args.mods.get(), args.line.get(), args.text.get(), args.mode.get(), args.noDim.get() },
       { 1, "", "enemy", "Hurt", "always", false })
  args.button.set(nil, 3); args.text.set(nil, "Harm"); args.noDim.set(nil, true)
  page(O).save.func(); w.flush()
  h.eq(w.ns.overrides(), { ["3||enemy"] = { text = "Harm", always = true, noDim = true } })
  args = page(O)
  h.eq({ args.mode.get(), args.text.get() }, { "show", "" })
end)

test("cancel leaves the label as it was, and a new label after it replaces nothing", function()
  local w, O = started()
  O.setOverride(1, "", "enemy", "Hurt", false); w.flush()
  page(O).label1edit.func()
  page(O).text.set(nil, "Changed")
  page(O).cancel.func()
  h.eq(page(O).text.get(), "")
  fill(O, 1, "", "friend", "Mend", false, false)
  page(O).save.func(); w.flush()
  h.eq(w.ns.overrides(), { ["1||enemy"] = { text = "Hurt" }, ["1||friend"] = { text = "Mend" } })
end)

test("delete removes a label, even the one being edited", function()
  local w, O = started()
  O.setOverride(1, "", "enemy", "Hurt", false); w.flush()
  page(O).label1edit.func()
  page(O).label1delete.func(); w.flush()
  h.eq(w.ns.overrides(), {})
  h.eq(page(O).text.get(), "")
end)

test("a hidden line can be edited back into a label", function()
  local w, O = started()
  O.setOverride(1, "", "friend", "", true); w.flush()
  page(O).label1edit.func()
  h.eq({ page(O).line.get(), page(O).mode.get(), page(O).text.get() }, { "friend", "hide", "" })
  page(O).mode.set(nil, "show")
  page(O).text.set(nil, "Mend")
  page(O).save.func(); w.flush()
  h.eq(w.ns.overrides(), { ["1||friend"] = { text = "Mend" } })
end)

test("each label's buttons stay on its own line", function()
  local w, O = started()
  O.setOverride(1, "", "enemy", "Hurt", false); w.flush()
  local args = page(O)
  for _, id in ipairs({ "label1", "label1edit", "label1delete" }) do h.eq(args[id].width, "relative") end
  local used = args.label1.relWidth + args.label1edit.relWidth + args.label1delete.relWidth
  h.eq({ used <= 1, 1 - used < args.label1.relWidth }, { true, true })
end)

-- A label saved for all characters, and one of this character's own, on the same line.

local function scoped(w, O, text, global, hidden)
  O.setOverride(1, "", "friend", text, hidden or false, { global = global })
  w.flush()
end

test("a label saved for all characters shows, and this character's own replaces it", function()
  local w, O = started()
  scoped(w, O, "Everyone", true)
  h.eq({ shown(w, "Everyone"), shown(w, "Heal"), w.ns.db.overrides["1||friend"] }, { true, false, { text = "Everyone" } })
  h.eq(w.ns.overrides(), {})
  scoped(w, O, "Mine", false)
  h.eq({ shown(w, "Mine"), shown(w, "Everyone") }, { true, false })
  O.removeOverride("1||friend"); w.flush()
  h.eq({ shown(w, "Everyone"), shown(w, "Mine") }, { true, false })
  O.removeOverride("1||friend", true); w.flush()
  h.eq({ shown(w, "Heal"), shown(w, "Everyone") }, { true, false })
end)

test("this character can hide a line labelled for all, and label a line hidden for all", function()
  local w, O = started()
  scoped(w, O, "Everyone", true)
  scoped(w, O, "", false, true)
  h.eq({ shown(w, "Everyone"), shown(w, "Heal") }, { false, false })
  scoped(w, O, "", true, true)
  scoped(w, O, "Mine", false)
  h.eq(shown(w, "Mine"), true)
end)

test("the form saves for this character unless told otherwise, and the list says which are for all", function()
  local w, O = started()
  local args = page(O)
  h.eq(args.scope.get(), "char")
  args.scope.set(nil, "all")
  fill(O, 1, "", "friend", "Everyone", false, false)
  page(O).save.func(); w.flush()
  h.eq({ w.ns.db.overrides["1||friend"], w.ns.overrides() }, { { text = "Everyone" }, {} })
  h.eq(page(O).label1.name, "Normal Left, Friendly: Everyone (all characters)")
  h.eq(page(O).scope.get(), "char")
  fill(O, 1, "", "friend", "Mine", false, false)
  page(O).save.func(); w.flush()
  args = page(O)
  h.eq({ args.label1.name, args.label2.name },
    { "Normal Left, Friendly: Mine", "Normal Left, Friendly: Everyone (all characters, overridden here)" })
end)

test("editing keeps a label's scope, and changing it moves the label", function()
  local w, O = started()
  scoped(w, O, "Everyone", true)
  page(O).label1edit.func()
  h.eq(page(O).scope.get(), "all")
  page(O).scope.set(nil, "char")
  page(O).save.func(); w.flush()
  h.eq({ w.ns.db.overrides, w.ns.overrides() }, { {}, { ["1||friend"] = { text = "Everyone" } } })
  page(O).label1edit.func()
  page(O).scope.set(nil, "all")
  page(O).save.func(); w.flush()
  h.eq({ w.ns.db.overrides, w.ns.overrides() }, { { ["1||friend"] = { text = "Everyone" } }, {} })
end)

test("deleting from the list removes the label of that row only", function()
  local w, O = started()
  scoped(w, O, "Everyone", true)
  scoped(w, O, "Mine", false)
  page(O).label2delete.func(); w.flush()
  h.eq({ w.ns.db.overrides, w.ns.overrides() }, { {}, { ["1||friend"] = { text = "Mine" } } })
end)

test("the debug report lists labels of both kinds", function()
  local w, O = started()
  scoped(w, O, "Everyone", true)
  O.setOverride(3, "", "friend", "Mine", false); w.flush()
  local report = table.concat(w.ns.Report.describe(w.ns.settings(), w.ns.overrides(), w.ns.db.overrides), "\n")
  h.eq(report:find("1||friend [all characters]: Everyone", 1, true) ~= nil, true)
  h.eq(report:find("3||friend: Mine", 1, true) ~= nil, true)
end)

test("the form is save and cancel, with how the line shows chosen before its text", function()
  local w, O = started()
  local args = page(O)
  h.eq({ args.save.name, args.cancel.name, args.cancel.hidden, args.add, args.hide, args.always },
       { "Save", "Cancel", nil, nil, nil, nil })
  h.eq({ args.mode.values, args.mode.sorting },
       { { show = "Show", always = "Always show", hide = "Always hide" }, { "show", "always", "hide" } })
  h.eq(args.mode.order < args.text.order, true)
end)

test("always hide turns the text off and saves a hidden line", function()
  local w, O = started()
  local function off() local args = page(O); return { args.text.disabled(), args.noDim.disabled() } end
  h.eq(off(), { false, false })
  fill(O, 1, "", "friend", "typed first", false, true)
  page(O).mode.set(nil, "hide")
  h.eq(off(), { true, true })
  page(O).save.func(); w.flush()
  h.eq(w.ns.overrides(), { ["1||friend"] = { hidden = true } })
  h.eq(shown(w, "Heal"), false)
  h.eq(page(O).mode.get(), "show")
end)

test("editing a label to always hide replaces it, and cancel forgets the choice", function()
  local w, O = started()
  O.setOverride(1, "", "friend", "Mend", false); w.flush()
  page(O).label1edit.func()
  page(O).mode.set(nil, "hide")
  page(O).cancel.func()
  h.eq({ page(O).mode.get(), w.ns.overrides()["1||friend"] }, { "show", { text = "Mend" } })
  page(O).label1edit.func()
  page(O).mode.set(nil, "hide")
  page(O).save.func(); w.flush()
  h.eq(w.ns.overrides(), { ["1||friend"] = { hidden = true } })
end)
