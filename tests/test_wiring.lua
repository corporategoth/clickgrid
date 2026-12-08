-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local h = require("tests.helpers")
local Wow = require("tests.wow")
local fx = Wow.fx

local function started(bindings, setup)
  local w = Wow.new{ bindings = bindings }
  if setup then setup(w) end
  w.login()
  return w
end

local function redraw(w) w.ns.Refresh(); w.flush() end
local function alpha(w, text) return w.visible()[text] and w.visible()[text].alpha end

local function spell(key, name, over)
  local o = { keybind = key, spell = name, global = true }
  for k, v in pairs(over or {}) do o[k] = v end
  return fx.binding(o)
end

local function dimming(w)
  w.ns.settings().dimUnusable.enabled = true
  redraw(w)
end

test("the grid is made only of plain frames", function()
  local w = started({ spell("BUTTON5", "Blink") })
  w.env.SlashCmdList.CLICKGRID("debug")
  w.ns.settings().layout.mode = "manual"
  redraw(w)
  w.ns.EditMode.start(); w.flush()
  for _, made in ipairs(w.templates) do
    if made.template and made.template:match("Secure") then error("secure frame: " .. made.template) end
  end
end)

test("newly learned spells appear", function()
  local w = started({ spell("BUTTON5", 100) }, function(w) w.spells[100] = "Blink"; w.unknown[100] = true end)
  h.eq(w.visible()["Blink"], nil)
  w.unknown[100] = nil
  w.fire("SPELLS_CHANGED"); w.flush()
  h.eq(w.visible()["Blink"] ~= nil, true)
end)

test("the target line follows a faction or flag change of the target", function()
  local bindings = { spell("BUTTON1", "Smite", { global = false, frame = { "HARM", "ALIVE" } }) }
  for _, event in ipairs({ "UNIT_FACTION", "UNIT_FLAGS", "UNIT_HEALTH" }) do
    local w = started(bindings)
    w.units.target = {}
    w.fire("PLAYER_TARGET_CHANGED")
    w.units.target = { attackable = true }
    w.fire(event, "player")
    h.eq({ event, w.visible()["Smite"] }, { event, nil })
    w.fire(event, "target")
    h.eq({ event, w.visible()["Smite"] ~= nil }, { event, true })
  end
end)

test("an item whose data arrives late appears", function()
  local w = started({ fx.binding{ keybind = "BUTTON5", type = "ITEM", item = "555", global = true } }, function(w)
    local info = w.env.C_Item.GetItemInfo
    w.env.C_Item.GetItemInfo = function(v) if not w.loaded then return nil end return info(v) end
  end)
  h.eq(w.visible()["555"], nil)
  w.loaded = true
  w.fire("GET_ITEM_INFO_RECEIVED", 555, true); w.flush()
  h.eq(w.visible()["555"] ~= nil, true)
end)

test("each dimming event redoes the dimming", function()
  local events = {
    { "SPELL_UPDATE_COOLDOWN" }, { "SPELL_UPDATE_USABLE" }, { "PLAYER_REGEN_DISABLED" },
    { "PLAYER_REGEN_ENABLED" }, { "UPDATE_SHAPESHIFT_FORM" }, { "PLAYER_TARGET_CHANGED" },
    { "UPDATE_MOUSEOVER_UNIT" }, { "BAG_UPDATE_COOLDOWN" }, { "UNIT_POWER_UPDATE", "player" },
    { "UNIT_PET", "player" },
  }
  for _, event in ipairs(events) do
    local w = started({ spell("BUTTON5", 100) }, function(w) w.spells[100] = "Blink" end)
    dimming(w)
    w.noPower[100] = true
    w.fire(event[1], event[2]); w.flush()
    h.eq({ event[1], alpha(w, "Blink") }, { event[1], 0.4 })
  end
end)

test("items dim too, and their range is not asked about in combat", function()
  local w = started({ fx.binding{ keybind = "BUTTON5", type = "ITEM", item = "Potion", global = true } })
  w.units.target = { attackable = true }
  dimming(w)
  w.noPower["Potion"] = true
  w.ns.Dimmer.update()
  h.eq(alpha(w, "Potion"), 0.4)
  w.noPower["Potion"], w.outOfRange["Potion"] = nil, true
  w.ns.Dimmer.update()
  h.eq(alpha(w, "Potion"), 0.4)
  w.inCombat = true
  local asked = w.itemRangeChecks
  w.ns.Dimmer.update()
  h.eq({ alpha(w, "Potion"), w.itemRangeChecks }, { 1, asked })
end)

test("select and menu never dim", function()
  local w = started({ fx.binding{ keybind = "ALT-BUTTON1", type = "UNIT_SELECT", frame = { "ANY", "ANY" } } })
  local select = w.bindings[1]
  select.load.combat = { selected = true, value = true }
  dimming(w)
  h.eq(alpha(w, "Select"), 1)
end)

test("combat, pet and form requirements dim the cast that does not meet them", function()
  local combat, pet, form = spell("BUTTON5", "In combat"), spell("BUTTON4", "With pet"), spell("BUTTON3", "In form")
  combat.load.combat = { selected = true, value = true }
  pet.load.pet = { selected = 1, value = true }
  form.load.form = { selected = 1, single = 2 }
  local w = started({ combat, pet, form })
  dimming(w)
  h.eq({ alpha(w, "In combat"), alpha(w, "With pet"), alpha(w, "In form") }, { 0.4, 0.4, 0.4 })
  w.inCombat, w.units.pet, w.form = true, {}, 1
  w.ns.Dimmer.update()
  h.eq({ alpha(w, "In combat"), alpha(w, "With pet"), alpha(w, "In form") }, { 1, 1, 1 })
end)

test("a hidden grid is not polled", function()
  local w = started({ spell("BUTTON5", "Blink") })
  dimming(w)
  local ticker = w.tickers[#w.tickers]
  h.eq(ticker.cancelled, nil)
  w.env.SlashCmdList.CLICKGRID("hide"); w.flush()
  h.eq(ticker.cancelled, true)
end)

test("a spell only your pet knows counts as learned", function()
  local w = started({ spell("BUTTON5", 100) }, function(w)
    w.spells[100] = "Spell Lock"; w.unknown[100] = true; w.petSpells[100] = true
  end)
  h.eq(w.visible()["Spell Lock"] ~= nil, true)
end)

test("an equipment slot shows the item in it", function()
  local w = started({ fx.binding{ keybind = "BUTTON5", type = "ITEM", item = "13", global = true } }, function(w)
    w.equipped[13] = 777
  end)
  h.eq(w.visible()["777"] ~= nil, true)
end)

test("rank text is not shown", function()
  local w = started({ spell("BUTTON5", "Holy Light(Rank 3)") })
  h.eq(w.visible()["Holy Light"] ~= nil, true)
end)

test("hidden cooldown numbers never dim, and the debug box does not print hidden values", function()
  local w = started({ spell("BUTTON5", 100) }, function(w) w.spells[100] = "Blink" end)
  w.cooldowns[100] = { startTime = 999, duration = 30, isEnabled = true, isActive = true, isOnGCD = false }
  dimming(w)
  h.eq(alpha(w, "Blink"), 0.4)
  w.cooldowns[100] = { startTime = 999, duration = 30, isEnabled = true }
  w.secret[999], w.secret[30] = true, true
  w.ns.Dimmer.update()
  h.eq(alpha(w, "Blink"), 1)
  w.units.target = { attackable = true }
  w.secret[true] = true
  w.env.SlashCmdList.CLICKGRID("debug")
  h.eq(w.ns.debugBox.text:find("UnitCanAttack = (hidden) / true", 1, true) ~= nil, true)
end)

test("entering and leaving combat shows and hides the grid as chosen, without a rebuild", function()
  local w = started({ spell("BUTTON5", "Blink") })
  local frame = w.ns.Grid.frame
  local function shown() return frame:IsShown() end
  w.ns.settings().showWhen = "combat"
  w.ns.Refresh(); w.flush()
  h.eq(shown(), false)
  w.inCombat = true
  w.fire("PLAYER_REGEN_DISABLED")
  h.eq(shown(), true)
  w.inCombat = false
  w.fire("PLAYER_REGEN_ENABLED")
  h.eq(shown(), false)
  w.ns.settings().showWhen = "nocombat"
  w.ns.Refresh(); w.flush()
  h.eq(shown(), true)
  local layout = w.ns.Grid.layout
  w.inCombat = true
  w.fire("PLAYER_REGEN_DISABLED")
  h.eq(shown(), false)
  h.eq(w.ns.Grid.layout == layout, true)
end)

test("a login in combat is respected", function()
  local w = Wow.new{ bindings = { spell("BUTTON5", "Blink") } }
  w.inCombat = true
  w.login()
  w.ns.settings().showWhen = "nocombat"
  w.ns.Refresh(); w.flush()
  h.eq(w.ns.Grid.frame:IsShown(), false)
end)

test("the show/hide key switches the grid, and says so when combat rules keep it off screen", function()
  local w = started({ spell("BUTTON5", "Blink") })
  w.env.ClickGrid_Toggle(); w.flush()
  h.eq(w.ns.Grid.frame:IsShown(), false)
  w.env.ClickGrid_Toggle(); w.flush()
  h.eq({ w.ns.Grid.frame:IsShown(), #w.printed }, { true, 0 })
  w.ns.settings().showWhen = "combat"
  w.env.ClickGrid_Toggle(); w.env.ClickGrid_Toggle(); w.flush()
  h.eq(w.printed, { "ClickGrid: on; the grid shows only in combat." })
end)

test("the key is unset until chosen, replaces the old one, reports a taken key and waits out combat", function()
  local w = started({ spell("BUTTON5", "Blink") })
  h.eq({ w.ns.Hotkey.get(), next(w.keys) }, {})
  w.ns.Hotkey.set("F9")
  h.eq({ w.ns.Hotkey.get(), w.savedBindings, #w.printed }, { "F9", 1, 0 })
  w.keys["F10"] = "JUMP"
  w.ns.Hotkey.set("F10")
  h.eq({ w.keys["F9"], w.keys["F10"] }, { nil, "CLICKGRID_TOGGLE" })
  h.eq(w.printed, { "ClickGrid: F10 was bound to JUMP; it now shows or hides the grid." })
  w.inCombat = true
  w.ns.Hotkey.set("")
  h.eq({ w.ns.Hotkey.get(), w.printed[2] }, { "F10", "ClickGrid: key bindings cannot change in combat." })
  w.inCombat = false
  w.ns.Hotkey.set("")
  h.eq(w.ns.Hotkey.get(), nil)
end)

test("Bindings.xml names a binding with its labels and a function that exists", function()
  local w = started({ spell("BUTTON5", "Blink") })
  local xml = io.open("Bindings.xml"):read("*a")
  local name, header = xml:match('name="([%u_]+)" header="([%u_]+)"')
  h.eq(type(w.env["BINDING_NAME_" .. name]), "string")
  h.eq(type(w.env["BINDING_HEADER_" .. header]), "string")
  h.eq(type(w.env[xml:match("([%w_]+)%(%)")]), "function")
end)

test("the debug report lists other click casting without needing any of it", function()
  local w = started({ spell("BUTTON5", "Blink") })
  local function report() return table.concat(w.ns.Report.describe(w.ns.settings(), w.ns.overrides()), "\n") end
  h.eq(report():find("addons loaded: none known", 1, true) ~= nil, true)
  h.eq(report():find("built-in click casting: not on this client", 1, true) ~= nil, true)
  w.keys.BUTTON4 = "ACTIONBUTTON1"
  w.env.C_ClickBindings = { GetProfileInfo = function()
    return { { type = 1, actionID = 370, button = "MiddleButton", modifiers = 0 } }
  end }
  local text = report()
  h.eq(text:find("type=1 action=370 button=MiddleButton modifiers=0", 1, true) ~= nil, true)
  h.eq(text:find("BUTTON4 = ACTIONBUTTON1", 1, true) ~= nil, true)
  w.env.C_ClickBindings = { GetProfileInfo = function() error("refused") end }
  h.eq(report():find("built-in click casting: nothing readable", 1, true) ~= nil, true)
end)
