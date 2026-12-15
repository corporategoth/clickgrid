-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local h = require("tests.helpers")
local ns = h.load("Core/Keys.lua", "Core/Macro.lua", "Core/ClickedMap.lua")
local fx = require("tests.fixtures")
local Map = ns.ClickedMap

local function env(over)
  local e = {
    name = function(b)
      if b.actionType == "ITEM" then return b.action.itemValue end
      if b.actionType == "CANCELAURA" then return b.action.auraName end
      return b.action.spellValue
    end,
    knowsBinding = function() return true end,
    knowsSpell = function() return true end,
    icon = function(b) return "icon:" .. b.actionType end,
    spellIcon = function(name) return "icon:" .. name end,
  }
  for k, v in pairs(over or {}) do e[k] = v end
  return e
end

local function t(bindings, e)
  local out = {}
  for _, x in ipairs(Map.entries(bindings, e or env())) do
    out[#out + 1] = ns.Keys.slot(x.button, x.mods) .. " " .. x.line .. " " .. x.text .. (x.unknown and " ?" or "")
  end
  table.sort(out)
  return out
end

test("frame placement table", function()
  local function lines(hostility, vitals, global, key)
    return t({ fx.binding{ keybind = key or "CTRL-BUTTON4", spell = "X", frame = { hostility, vitals }, global = global } })
  end
  h.eq(lines("HELP", "ALIVE"), { "4|CTRL friend X" })
  h.eq(lines("HARM", "ANY"),   { "4|CTRL enemy X" })
  h.eq(lines("HELP", "DEAD"),  { "4|CTRL friendDead X" })
  h.eq(lines("HARM", "DEAD"),  { "4|CTRL enemyDead X" })
  h.eq(lines("ANY", "ALIVE"),  { "4|CTRL enemy X", "4|CTRL friend X" })
  h.eq(lines("ANY", "DEAD"),   { "4|CTRL enemyDead X", "4|CTRL friendDead X" })
  h.eq(lines("ANY", "ANY", true), { "4|CTRL global X" })
  h.eq(lines("HELP", "ANY", true), { "4|CTRL friend X", "4|CTRL global X" })
  h.eq(lines("ANY", "ANY", true, "BUTTON1"), { "1| enemy X", "1| friend X" })
  h.eq(t({ fx.binding{ keybind = "SHIFT-BUTTON3", spell = "X", global = true } }), { "3|SHIFT global X" })
end)

test("frame placement from Clicked's flags (friendly 1, hostile 2, alive 4, dead 8)", function()
  local function lines(flags, global)
    local binding = fx.binding{ keybind = "CTRL-BUTTON4", spell = "X", frame = { "ANY", "ANY" }, global = global }
    binding.targets.hovercast = { flags = flags }
    return t({ binding })
  end
  h.eq(lines(0),  { "4|CTRL enemy X", "4|CTRL friend X" })
  h.eq(lines(1),  { "4|CTRL friend X" })
  h.eq(lines(2),  { "4|CTRL enemy X" })
  h.eq(lines(1 + 8), { "4|CTRL friendDead X" })
  h.eq(lines(2 + 4), { "4|CTRL enemy X" })
  h.eq(lines(3),  { "4|CTRL enemy X", "4|CTRL friend X" })
  h.eq(lines(1, true), { "4|CTRL friend X", "4|CTRL global X" })
  h.eq(lines(0, true), { "4|CTRL global X" })
end)

test("macros", function()
  local mac = fx.binding{ keybind = "CTRL-BUTTON1", type = "MACRO", macro = fx.PALADIN, frame = { "ANY", "ANY" }, global = true }
  h.eq(t({ mac }), { "1|CTRL enemy Holy Strike", "1|CTRL enemyDead Cannibalize",
                     "1|CTRL friend Flash of Light", "1|CTRL friendDead Redemption" })
  mac.action.macroValue = "/cast [help]Renew; Smite"
  h.eq(t({ mac }), { "1|CTRL global Run custom macro" })
  mac.targets.hovercastEnabled = false
  h.eq(t({ mac }), { "1|CTRL global Renew", "1|CTRL global Smite" })
  mac.action.macroValue = "/startattack"
  mac.action.macroName = "Attack!"
  h.eq(t({ mac }), { "1|CTRL global Attack!" })
end)

test("unlearned spells and macro casts are flagged", function()
  local e = env{ knowsBinding = function(b) return b.action.spellValue ~= "Y" end,
                 knowsSpell = function(n) return n ~= "Cannibalize" end }
  h.eq(t({ fx.binding{ keybind = "BUTTON1", type = "MACRO", macro = fx.PALADIN, frame = { "ANY", "ANY" } },
           fx.binding{ keybind = "BUTTON4", spell = "Y", frame = { "HELP", "ALIVE" } },
           fx.binding{ keybind = "BUTTON1", spell = "Z", frame = { "HARM", "DEAD" }, order = 2 } }, e),
    { "1| enemy Holy Strike", "1| enemyDead Cannibalize ?", "1| enemyDead Z",
      "1| friend Flash of Light", "1| friendDead Redemption", "4| friend Y ?" })
end)

test("items, names from /use and macro fallbacks are never unknown", function()
  local no = env{ knowsBinding = function() return false end, knowsSpell = function() return false end }
  h.eq(t({ fx.binding{ keybind = "BUTTON4", type = "ITEM", item = "Bandage", frame = { "HELP", "ALIVE" } },
           fx.binding{ keybind = "BUTTON5", type = "MACRO", macro = "/use [help]Potion", frame = { "ANY", "ANY" } },
           fx.binding{ keybind = "BUTTON3", type = "MACRO", macro = "/run x()", frame = { "ANY", "ANY" } } }, no),
    { "3| global Run custom macro", "4| friend Bandage", "5| friend Potion" })
end)

-- The rules below follow Clicked's BindingProcessor: GenerateBuckets and GetMacroForBindings.
local function spell(name, over)
  local o = { keybind = "BUTTON4", spell = name, frame = { "HELP", "ALIVE" } }
  for k, v in pairs(over or {}) do o[k] = v end
  return fx.binding(o)
end

local function mac(text, over)
  local o = { keybind = "BUTTON4", type = "MACRO", macro = text, frame = { "ANY", "ANY" } }
  for k, v in pairs(over or {}) do o[k] = v end
  return fx.binding(o)
end

test("within one order, the first binding's command wins: other kinds are dropped", function()
  h.eq(t({ spell("Frost Nova"), fx.binding{ keybind = "BUTTON4", type = "ITEM", item = "Healthstone",
                                            frame = { "HELP", "ALIVE" } } }),
    { "4| friend Frost Nova" })
  h.eq(t({ spell("A", { global = true, frame = false }),
           fx.binding{ keybind = "BUTTON4", type = "CANCELAURA", aura = "Ghost Wolf" } }), { "4| global A" })
  -- A macro first drops every spell of that order, on lines it does not fill too.
  h.eq(t({ mac("/cast [help]Flash of Light"), spell("Exorcism", { frame = { "HARM", "ALIVE" } }) }),
    { "4| friend Flash of Light" })
  -- A different order is its own group.
  h.eq(t({ spell("Frost Nova"), fx.binding{ keybind = "BUTTON4", type = "ITEM", item = "Healthstone",
                                            frame = { "HELP", "ALIVE" }, order = 2 } }),
    { "4| friend Frost Nova", "4| friend Healthstone" })
end)

test("a macro hides a spell only when it runs first on that line", function()
  -- Same order: macro text goes ahead of the spell's /cast, wherever the macro is listed.
  h.eq(t({ spell("A"), spell("B", { frame = { "HELP", "DEAD" } }), mac("/cast [help]Heal;[harm]Smite") }),
    { "4| enemy Smite", "4| friend Heal", "4| friendDead B" })
  -- An earlier order runs first, so the spell is shown with the later macro.
  h.eq(t({ spell("Blink", { order = 1 }), mac("/cast [help]Frost Nova", { order = 2 }) }),
    { "4| friend Blink", "4| friend Frost Nova" })
  h.eq(t({ mac("/cast [help]First", { order = 1 }), spell("Second", { order = 2 }) }), { "4| friend First" })
end)

test("a macro on one side hides nothing on the other", function()
  h.eq(t({ mac("/cast Cleanse"),
           fx.binding{ keybind = "BUTTON4", spell = "Judgement", global = true, order = 2 } }),
    { "4| global Judgement", "4| global Run custom macro" })
end)

test("a macro that casts nothing hides nothing", function()
  h.eq(t({ fx.binding{ keybind = "SHIFT-BUTTON4", spell = "Blink", global = true },
           mac("/run Announce()", { keybind = "SHIFT-BUTTON4", frame = false, global = true,
                                    macroName = "Announce" }) }),
    { "4|SHIFT global Announce", "4|SHIFT global Blink" })
end)

test("a macro shows only the first known cast that always runs", function()
  local function shield(text, e)
    return t({ mac(text, { keybind = "BUTTON5", frame = false, global = true }) }, e)
  end
  local two = "/cast Water Shield\n/cast Lightning Shield"
  h.eq(shield(two), { "5| global Water Shield" })
  h.eq(shield("/cast Water Shield; Lightning Shield"), { "5| global Water Shield" })
  -- A cast the character has not learned does nothing, so the next one is the one that runs.
  local noWater = env{ knowsSpell = function(n) return n ~= "Water Shield" end }
  h.eq(shield(two, noWater), { "5| global Lightning Shield", "5| global Water Shield ?" })
  -- A cast that depends on something else does not hide what follows it.
  h.eq(shield("/cast [mod:shift] Water Shield\n/cast Lightning Shield"),
    { "5| global Lightning Shield", "5| global Water Shield" })
  h.eq(shield("/cast [combat] Water Shield\n/cast Lightning Shield"),
    { "5| global Lightning Shield", "5| global Water Shield" })
  h.eq(shield("/cast [help] Water Shield\n/cast Lightning Shield"),
    { "5| global Lightning Shield", "5| global Water Shield" })
  -- Each line of a unit frame is its own: the first cast there runs, the second does not.
  h.eq(t({ mac("/cast [help] Heal\n/cast [help] Renew\n/cast [harm] Smite", { keybind = "BUTTON5" }) }),
    { "5| enemy Smite", "5| friend Heal" })
end)

test("a macro the grid cannot sort still hides what runs after it, if it casts", function()
  h.eq(t({ mac("/castsequence A, B", { frame = false, global = true, macroName = "Rotation" }),
           fx.binding{ keybind = "BUTTON4", spell = "Later", global = true, order = 2 } }),
    { "4| global Rotation" })
end)

test("select versus spell on one click: first wins", function()
  local function pair(first, second)
    return t({ first, second })
  end
  local select_ = fx.binding{ keybind = "ALT-BUTTON1", type = "UNIT_SELECT", frame = { "ANY", "ANY" } }
  local menu = fx.binding{ keybind = "ALT-BUTTON1", type = "UNIT_MENU", frame = { "ANY", "ANY" } }
  local spell = fx.binding{ keybind = "ALT-BUTTON1", spell = "X", frame = { "HELP", "ALIVE" } }
  h.eq(pair(select_, spell), { "1|ALT special Select" })
  h.eq(pair(spell, select_), { "1|ALT friend X" })
  h.eq(pair(menu, select_), { "1|ALT special Menu" })
  -- the other side is a separate bucket
  h.eq(pair(select_, fx.binding{ keybind = "ALT-BUTTON1", spell = "G", global = true }),
       { "1|ALT global G", "1|ALT special Select" })
end)

test("specials, cancel aura, append, keyboard and empty keybinds", function()
  h.eq(t({ fx.binding{ keybind = "ALT-BUTTON1", type = "UNIT_SELECT", frame = { "ANY", "ANY" }, global = true },
           fx.binding{ keybind = "BUTTON5", type = "CANCELAURA", aura = "Ghost Wolf", spell = "Old Spell" },
           fx.binding{ keybind = "BUTTON4", type = "APPEND", macro = "/startattack", frame = { "ANY", "ANY" } },
           fx.binding{ keybind = "F", spell = "X", global = true },
           fx.binding{ keybind = "", spell = "X", global = true } }),
    { "1|ALT special Select", "5| global Cancel Ghost Wolf" })
end)

test("order is executionOrder then uid", function()
  local out = Map.entries({
    fx.binding{ keybind = "BUTTON4", spell = "C", global = true, uid = 30, order = 2 },
    fx.binding{ keybind = "BUTTON4", spell = "B", global = true, uid = 20 },
    fx.binding{ keybind = "BUTTON4", spell = "A", global = true, uid = 10 } }, env())
  h.eq({ out[1].text, out[2].text, out[3].text }, { "A", "B", "C" })
end)

test("icon, ref and when are carried", function()
  local spell = fx.binding{ keybind = "BUTTON4", spell = 133, global = true, uid = 1 }
  spell.load.combat = { selected = true, value = false }
  local item = fx.binding{ keybind = "BUTTON5", type = "ITEM", item = "Potion", global = true, uid = 2 }
  local mac = fx.binding{ keybind = "BUTTON3", type = "MACRO", macro = "/cast [help,combat]Heal", frame = { "ANY", "ANY" }, uid = 3 }
  local sel = fx.binding{ keybind = "ALT-BUTTON1", type = "UNIT_SELECT", frame = { "ANY", "ANY" }, uid = 4 }
  local out = Map.entries({ spell, item, mac, sel }, env{ name = function(b) return "n" .. b.uid end })
  h.eq({ out[1].icon, out[1].ref, out[1].when.combat }, { "icon:SPELL", { type = "spell", id = 133 }, false })
  h.eq(out[1].when.binding == spell, true)
  h.eq({ out[2].icon, out[2].ref, out[2].when.combat }, { "icon:ITEM", { type = "item", id = "Potion" }, nil })
  h.eq({ out[3].icon, out[3].ref, out[3].when.combat }, { "icon:Heal", { type = "spell", id = "Heal" }, true })
  h.eq({ out[4].ref, out[4].when }, {})
end)

test("unloaded names and broken bindings are skipped", function()
  h.eq(t({ fx.binding{ keybind = "BUTTON4", spell = 133, global = true } }, env{ name = function() return nil end }), {})
  local noTargets = fx.binding{ keybind = "BUTTON4", spell = "X", global = true }
  noTargets.targets = nil
  local noAction = fx.binding{ keybind = "BUTTON4", spell = "X", global = true }
  noAction.action = nil
  h.eq(t({ noTargets, noAction, false }), {})
end)
