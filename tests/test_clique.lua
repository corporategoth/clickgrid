-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local h = require("tests.helpers")
local Wow = require("tests.wow")

local function bind(key, spell, ...)
  local sets = {}
  for _, name in ipairs({ ... }) do sets[name] = true end
  return { key = key, type = "spell", spell = spell, sets = sets }
end

local function clique(bindings, setup)
  local w = Wow.new{ noClicked = true }
  w.helpful.Heal, w.helpful.Renew, w.harmful.Bolt, w.harmful.Smite = true, true, true, true
  w.handlers = {}
  w.env.Clique = {
    db = { profile = { bindings = bindings } },
    RegisterMessage = function(_, message, fn) w.handlers[message] = fn end,
  }
  if setup then setup(w) end
  w.login()
  return w
end

-- "slot line text", with "!c" for a cast only in combat and "!o" for one only out of it.
local function drawn(w, spec)
  local out = {}
  for _, entry in ipairs(w.ns.CliqueMap.entries(w.env.Clique.db.profile.bindings, w.ns.spellEnv, spec)) do
    local combat = entry.when and entry.when.combat
    out[#out + 1] = string.format("%s%s %s %s%s", entry.mods == "" and "" or entry.mods .. "-", tostring(entry.button),
      entry.line, entry.text, combat == true and " !c" or combat == false and " !o" or "")
  end
  table.sort(out)
  return out
end

test("a default binding is on unit frames, on the side the spell can act on", function()
  local w = clique({ bind("BUTTON1", "Heal", "default"), bind("BUTTON2", "Bolt", "default"),
    bind("BUTTON3", "Blink", "default"), bind("BUTTON4", "Heal") })
  h.eq(drawn(w), { "1 friend Heal", "2 enemy Bolt", "3 enemy Blink", "3 friend Blink" })
end)

test("friend and enemy restrict a binding and beat an unrestricted one on that unit", function()
  local w = clique({ bind("BUTTON3", "Blink", "default"), bind("BUTTON3", "Heal", "friend"),
    bind("BUTTON3", "Smite", "enemy") })
  h.eq(drawn(w), { "3 enemy Smite", "3 friend Heal" })
end)

test("combat and out-of-combat bindings share a click and say when they apply", function()
  local w = clique({ bind("BUTTON1", "Heal", "default", "combat"), bind("BUTTON1", "Renew", "default", "ooc") })
  h.eq(drawn(w), { "1 friend Heal !c", "1 friend Renew !o" })
  -- Beside a binding with no phase, the one that names a phase wins its phase and the other keeps the rest.
  w = clique({ bind("BUTTON1", "Renew", "default"), bind("BUTTON1", "Heal", "default", "combat") })
  h.eq(drawn(w), { "1 friend Heal !c", "1 friend Renew !o" })
end)

test("global and hovercast bindings are the purple line, except plain left and right clicks", function()
  local w = clique({ bind("BUTTON3", "Blink", "global"), bind("SHIFT-BUTTON3", "Heal", "hovercast", "friend"),
    bind("BUTTON1", "Bolt", "global"), bind("F", "Bolt", "global") })
  h.eq(drawn(w), { "3 global Blink", "SHIFT-3 friend Heal", "SHIFT-3 global Heal" })
end)

test("a specialization set limits a binding to that talent group", function()
  local w = clique({ bind("BUTTON1", "Heal", "default", "spec1"), bind("BUTTON1", "Renew", "default", "spec2") })
  h.eq(drawn(w, 2), { "1 friend Renew" })
  h.eq(drawn(w, 1), { "1 friend Heal" })
end)

test("macros, items, target and menu are read", function()
  local w = clique({
    { key = "BUTTON3", type = "macro", macrotext = "/cast [help] Heal; [harm] Bolt", sets = { default = true } },
    { key = "BUTTON4", type = "macro", macro = "Mine", sets = { default = true } },
    { key = "BUTTON5", type = "item", item = "Healthstone", sets = { default = true, friend = true } },
    { key = "ALT-BUTTON1", type = "target", sets = { default = true } },
    { key = "ALT-BUTTON2", type = "menu", sets = { default = true } },
    { key = "BUTTON2", type = "unheard-of", sets = { default = true } },
  }, function(w) w.macros.Mine = { name = "Mine", body = "/dance" } end)
  h.eq(drawn(w), { "3 enemy Bolt", "3 friend Heal", "4 global Mine", "5 friend Healthstone",
    "ALT-1 special Select", "ALT-2 special Menu" })
end)

test("Clique alone draws the grid without complaint and redraws when it says its bindings changed", function()
  local bindings = { bind("BUTTON5", "Heal", "default") }
  local w = clique(bindings)
  h.eq({ w.visible().Heal ~= nil, #w.printed }, { true, 0 })
  bindings[1] = bind("BUTTON5", "Renew", "default")
  w.handlers.BINDINGS_CHANGED("BINDINGS_CHANGED")
  w.flush()
  h.eq({ w.visible().Renew ~= nil, w.visible().Heal }, { true, nil })
end)

test("the grid follows the active specialization, asked the way Forever offers it", function()
  local w = clique({ bind("BUTTON5", "Renew", "default", "spec2"), bind("BUTTON5", "Heal", "default", "spec1") },
    function(w) w.env.C_SpecializationInfo = { GetActiveSpecGroup = function() return 2 end } end)
  h.eq({ w.visible().Heal, w.visible().Renew ~= nil }, { nil, true })
end)
