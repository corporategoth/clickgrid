-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- Stand-in click bindings and a pretend spellbook, for looking at ClickGrid in a simulator. Never installed in game.
local function b(key, spell, ...)
  local sets = {} for _, n in ipairs({ ... }) do sets[n] = true end
  return { key = key, type = "spell", spell = spell, sets = sets }
end
Clique = { db = { profile = { bindings = {
  b("BUTTON1", "Healing Wave", "default", "friend"), b("SHIFT-BUTTON1", "Lesser Healing Wave", "default", "friend"),
  b("BUTTON2", "Lightning Bolt", "default", "enemy"), b("BUTTON3", "Chain Heal", "default", "friend"),
  b("BUTTON3", "Purge", "default", "enemy"), b("BUTTON4", "Earth Shock", "global"),
  b("CTRL-BUTTON1", "Cure Poison", "default", "friend"),
  { key = "ALT-BUTTON1", type = "target", sets = { default = true } },
  { key = "ALT-BUTTON2", type = "menu", sets = { default = true } },
} } }, RegisterMessage = function() end }

local harmful = { ["Lightning Bolt"] = true, ["Purge"] = true, ["Earth Shock"] = true }
local ids, names = {}, {}
local function name(spell) return type(spell) == "string" and spell or names[(spell or 0) - 50000] end
local function id(spell)
  if type(spell) == "number" then return spell end
  if not ids[spell] then names[#names + 1] = spell; ids[spell] = 50000 + #names end
  return ids[spell]
end
local old = C_Spell
C_Spell = setmetatable({
  GetSpellName = name,
  GetSpellInfo = function(spell) return name(spell) and { name = name(spell), spellID = id(spell), iconID = 136052 } end,
  IsSpellHelpful = function(spell) return not harmful[name(spell)] end,
  IsSpellHarmful = function(spell) return harmful[name(spell)] == true end,
}, { __index = old })
C_SpellBook = setmetatable({ IsSpellKnown = function() return true end }, { __index = C_SpellBook })
