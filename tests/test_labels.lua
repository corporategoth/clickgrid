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

test("the label form offers the choices and the list shows them", function()
  local w, O = started()
  local function page() return O.table().args.names.args.labels.args end
  local args = page()
  args.line.set(nil, "friend")
  h.eq(args.always.hidden(), true)
  args.line.set(nil, "enemy")
  h.eq(args.always.hidden(), false)
  args.button.set(nil, 1); args.mods.set(nil, ""); args.text.set(nil, "Hurt")
  args.always.set(nil, true); args.noDim.set(nil, true)
  args.add.func(); w.flush()
  h.eq(w.ns.overrides()["1||enemy"], { text = "Hurt", always = true, noDim = true })
  h.eq(page().label1.name, "Normal Left, Enemy: Hurt (always shown, no dimming)")
  args.always.set(nil, false); args.noDim.set(nil, false); args.text.set(nil, "")
end)
