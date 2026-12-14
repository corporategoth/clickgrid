-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local h = require("tests.helpers")
local Wow = require("tests.wow")
local fx = Wow.fx

local function game(keys, opts)
  local w = Wow.new(opts or { noClicked = true })
  w.spells[1], w.spells[2] = "Water Shield", "Lightning Shield"
  w.helpful["Water Shield"] = true
  for key, action in pairs(keys) do w.keys[key] = action end
  w.env.BINDING_NAME_SHAMANPOWER_CD_IMBUE = "Weapon imbue"
  w.env.GetBindingText = function(action, prefix) return w.env[prefix .. action] end
  w.login()
  return w
end

local function drawn(w)
  local entries = w.ns.Sources.Keys.read()
  local out = {}
  for _, entry in ipairs(entries) do
    out[#out + 1] = string.format("%s|%s %s %s%s", tostring(entry.button), entry.mods, entry.line, entry.text,
      entry.unknown and " ?" or "")
  end
  table.sort(out)
  return out
end

test("mouse keys bound in the game's Key Bindings are read: spells, macros and addons' own actions", function()
  local w = game({
    ["ALT-BUTTON5"] = "SPELL Water Shield", ["BUTTON4"] = "MACRO Greet", ["SHIFT-BUTTON5"] = "SHAMANPOWER_CD_IMBUE",
    ["ALT-CTRL-SHIFT-BUTTON3"] = "SPELL Nothing Learned", ["CTRL-MOUSEWHEELUP"] = "SPELL Lightning Shield",
    ["F8"] = "SPELL Lightning Shield", ["CTRL-BUTTON4"] = "CLICK BT4Button1:Keybind",
  })
  w.macros.Greet = { name = "Greet", body = "/wave" }
  w.unknown[9000 + #"Nothing Learned"] = true  -- the fake gives a name this ID
  h.eq(drawn(w), {
    "3|CTRL-SHIFT-ALT global Nothing Learned ?", "4| global Greet", "4|CTRL global Click BT4Button1",
    "5|ALT global Water Shield", "5|SHIFT global Weapon imbue", "WHEELUP|CTRL global Lightning Shield" })
end)

test("the game's own camera and turn clicks are not drawn", function()
  local w = game({ ["BUTTON1"] = "CAMERAORSELECTORMOVE", ["BUTTON2"] = "TURNORACTION",
                   ["MOUSEWHEELUP"] = "CAMERAZOOMIN", ["MOUSEWHEELDOWN"] = "CAMERAZOOMOUT" })
  h.eq(drawn(w), {})
  h.eq(w.ns.Sources.Keys.available(), false)
  h.eq(w.printed, { "ClickGrid: no click bindings to read. It reads Clicked, Clique and the game's own click casting." })
end)

test("a key binding shows on the grid, and a change to the bindings redraws it", function()
  local w = game({ ["BUTTON5"] = "SPELL Water Shield" })
  h.eq(w.visible()["Water Shield"] ~= nil, true)
  w.keys["BUTTON5"] = "SPELL Lightning Shield"
  w.fire("UPDATE_BINDINGS")
  w.flush()
  h.eq({ w.visible()["Water Shield"], w.visible()["Lightning Shield"] ~= nil }, { nil, true })
end)

test("Clicked's own binding on the same click wins over a key binding", function()
  local w = game({ ["BUTTON5"] = "SPELL Water Shield", ["BUTTON4"] = "SPELL Lightning Shield" }, { bindings = {
    fx.binding{ keybind = "BUTTON5", spell = "Fear", global = true },
    fx.binding{ keybind = "BUTTON4", spell = "Charge", frame = { "HELP", "ANY" }, uid = 2 } } })
  local seen = w.visible()
  h.eq({ seen.Fear ~= nil, seen["Water Shield"], seen.Charge ~= nil, seen["Lightning Shield"] ~= nil },
    { true, nil, true, true })
end)

local function shaman(w)
  w.env.ShamanPower = {
    CooldownBarKeybinds = { SHAMANPOWER_CD_IMBUE = 7, SHAMANPOWER_CD_SHIELD = 1 },
    CooldownTypeToButtonType = { [7] = "imbue", [1] = "shield" },
    TotemBarElementMap = { SHAMANPOWER_WATER_TOTEM = 3 },
    GetSpellNameForButton = function(_, kind, element)
      if kind == "imbue" then return "Windfury Weapon" end
      if kind == "shield" then return "Water Shield" end
      if kind == "totem" and element == 3 then return "Mana Spring Totem" end
    end,
  }
end

test("a ShamanPower key shows the spell ShamanPower says it casts", function()
  local w = game({ ["BUTTON5"] = "SHAMANPOWER_CD_IMBUE", ["ALT-BUTTON5"] = "SHAMANPOWER_CD_SHIELD",
                   ["CTRL-BUTTON5"] = "SHAMANPOWER_WATER_TOTEM" })
  shaman(w)
  h.eq(drawn(w), { "5| global Windfury Weapon", "5|ALT global Water Shield", "5|CTRL global Mana Spring Totem" })
end)

test("a ShamanPower key it cannot resolve shows the game's name for it, never the raw token", function()
  local w = game({ ["BUTTON5"] = "SHAMANPOWER_CD_IMBUE", ["BUTTON4"] = "SHAMANPOWER_CD_SOMETHING_NEW" })
  w.env.BINDING_NAME_SHAMANPOWER_CD_IMBUE = "Cast Weapon Imbue"
  w.env.GetBindingText = function(action) return action end -- the game gives the token back for an unknown name
  h.eq(drawn(w), { "4| global Shamanpower Cd Something New", "5| global Weapon Imbue" })
end)

test("a ShamanPower key follows the spell it casts when the imbue or shield changes", function()
  local w = game({ ["BUTTON5"] = "SHAMANPOWER_CD_IMBUE" })
  shaman(w)
  w.fire("UPDATE_BINDINGS")
  w.flush()
  h.eq(w.visible()["Windfury Weapon"] ~= nil, true)
  local imbue = "Rockbiter Weapon"
  w.env.ShamanPower.GetSpellNameForButton = function() return imbue end
  w.fire("UNIT_INVENTORY_CHANGED", "player")
  w.flush()
  h.eq({ w.visible()["Windfury Weapon"], w.visible()["Rockbiter Weapon"] ~= nil }, { nil, true })
end)

test("a ShamanPower key casts what its button is set to, which a right-click changes", function()
  local w = game({ ["BUTTON5"] = "SHAMANPOWER_CD_IMBUE", ["BUTTON4"] = "SHAMANPOWER_CD_SHIELD" })
  shaman(w)
  local sp = w.env.ShamanPower
  local attrs = { type1 = "macro", macrotext1 = "/cast [@none] Rockbiter Weapon\n/use 16\n/click StaticPopup1Button1",
                  type2 = "macro", macrotext2 = "/cast [@none] Flametongue Weapon\n/use 17" }
  local shield = { type1 = "spell", spell1 = "Lightning Shield" }
  local function button(name, set)
    return { GetName = function() return name end, GetAttribute = function(_, key) return set[key] end }
  end
  sp.GetCooldownButtonByCooldownType = function(_, cd) return button("B" .. cd, cd == 7 and attrs or shield) end
  sp.KeyMouseButton = function() return "LeftButton" end
  sp.SetShieldButtonSpell = function(_, name) shield.spell1 = name end
  w.fire("UPDATE_BINDINGS")
  w.flush()
  h.eq({ w.visible()["Rockbiter Weapon"] ~= nil, w.visible()["Windfury Weapon"], w.visible()["Lightning Shield"] ~= nil },
    { true, nil, true })
  -- the right-click picks Water Shield for the next cast; nothing is cast yet
  w.ns.Sources.Keys.onChange(w.ns.Refresh)
  sp:SetShieldButtonSpell("Water Shield")
  w.flush()
  h.eq({ w.visible()["Water Shield"] ~= nil, w.visible()["Lightning Shield"] }, { true, nil })
end)
