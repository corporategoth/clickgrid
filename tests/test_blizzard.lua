-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local h = require("tests.helpers")
local Wow = require("tests.wow")
local fx = Wow.fx

local NAMES = { [0] = "", [1] = "SHIFT", [2] = "CTRL", [3] = "SHIFT-CTRL", [4] = "ALT", [64] = "META" }
local function info(kind, action, button, modifiers)
  return { type = kind, actionID = action, button = button, modifiers = modifiers or 0 }
end

local function game(profile, opts)
  local w = Wow.new(opts or { noClicked = true })
  w.spells[1], w.spells[2], w.spells[3] = "Heal", "Bolt", "Blink"
  w.helpful.Heal, w.harmful.Bolt = true, true
  w.profile = profile
  w.env.C_ClickBindings = {
    GetProfileInfo = function() return w.profile end,
    SetProfileByInfo = function(list) w.profile = list end,
    ResetCurrentProfile = function() w.profile = {} end,
  }
  w.env.GetStringFromModifiers = function(n) return NAMES[n] end
  w.login()
  return w
end

local function drawn(w)
  local entries, taken = w.ns.BlizzardMap.entries(w.profile, w.ns.spellEnv, w.env.GetStringFromModifiers)
  local out, slots = {}, {}
  for _, entry in ipairs(entries) do
    out[#out + 1] = string.format("%s|%s %s %s", tostring(entry.button), entry.mods, entry.line, entry.text)
  end
  for slot in pairs(taken) do slots[#slots + 1] = slot end
  table.sort(out)
  table.sort(slots)
  return out, slots
end

test("spells, macros, pet actions and added target or menu clicks are read; the game's own two are not", function()
  local w = game({ info(1, 1, "LeftButton", 1), info(1, 2, "MiddleButton"), info(4, 3, "Button4", 3),
    info(2, 5, "Button5", 4), info(3, 1, "LeftButton"), info(3, 2, "RightButton"), info(3, 2, "LeftButton", 2),
    info(1, 1, "Button6", 64), info(1, 1, "Nonsense") })
  w.macros[5] = { name = "Greet", body = "/wave" }
  local out, slots = drawn(w)
  h.eq(out, { "1|CTRL special Menu", "1|SHIFT friend Heal", "3| enemy Bolt", "4|CTRL-SHIFT enemy Blink",
    "4|CTRL-SHIFT friend Blink", "5|ALT global Greet" })
  h.eq(slots, { "1|SHIFT", "3|", "4|CTRL-SHIFT", "5|ALT" })
end)

test("the game's binding replaces an addon's on unit frames, not away from them", function()
  local w = game({ info(1, 1, "Button5") }, { bindings = {
    fx.binding{ keybind = "BUTTON5", spell = "Fear", frame = { "ANY", "ANY" } },
    fx.binding{ keybind = "BUTTON5", spell = "Sprint", global = true, uid = 2 },
    fx.binding{ keybind = "BUTTON4", spell = "Charge", frame = { "HELP", "ANY" }, uid = 3 } } })
  local seen = w.visible()
  h.eq({ seen.Heal ~= nil, seen.Fear, seen.Sprint ~= nil, seen.Charge ~= nil }, { true, nil, true, true })
end)

test("with only the game's own clicks it counts as nothing to read, and a change redraws", function()
  local w = game({ info(3, 1, "LeftButton"), info(3, 2, "RightButton") })
  h.eq(w.printed, { "ClickGrid: no click bindings to read. It reads Clicked, Clique and the game's own click casting." })
  w.env.C_ClickBindings.SetProfileByInfo({ info(1, 1, "Button5") })
  w.flush()
  h.eq(w.visible().Heal ~= nil, true)
  w.env.C_ClickBindings.ResetCurrentProfile()
  w.flush()
  h.eq(w.visible().Heal, nil)
end)
