-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.
-- Game reads shared by the source, the grid and dimming. Every value goes through read(): a value the game hides
-- from addons comes back as nil and is never compared or computed with. The known-spell check follows Rotation
-- Master (Platform/spells.lua).
local _, ns = ...
local Game = {}
ns.Game = Game

local function read(value)
  if issecretvalue and issecretvalue(value) then return nil end
  return value
end
Game.read = read

-- Calls fn safely and returns its readable results (hidden ones become nil).
function Game.call(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c = pcall(fn, ...)
  if not ok then return nil end
  return read(a), read(b), read(c)
end

-- A readable boolean, or nil. The legacy API answers 1 and 0.
function Game.boolean(value)
  value = read(value)
  if value == true or value == 1 then return true end
  if value == false or value == 0 then return false end
  return nil
end

function Game.spellInfo(spell)
  local info = Game.call(C_Spell and C_Spell.GetSpellInfo, spell)
  if type(info) == "table" then return info end
  return nil
end

function Game.spellId(spell)
  if type(spell) == "number" then return spell end
  local info = Game.spellInfo(spell)
  return info and read(info.spellID) or nil
end

local function knownIn(id, pet)
  local banks = Enum and Enum.SpellBookSpellBank
  local ok, known
  if C_SpellBook and C_SpellBook.IsSpellKnown and banks then
    ok, known = pcall(C_SpellBook.IsSpellKnown, id, pet and banks.Pet or banks.Player)
  elseif IsSpellKnown then
    ok, known = pcall(IsSpellKnown, id, pet)
  else
    return nil
  end
  if not ok then return nil end
  return Game.boolean(known)
end

-- false only when the game plainly says neither you nor your pet knows it.
function Game.isKnown(spell)
  local id = Game.spellId(spell)
  if not id then
    -- A name the game cannot resolve is not in your spellbook.
    if type(spell) == "string" then return false end
    return nil
  end
  local player = knownIn(id, false)
  if player then return true end
  local pet = knownIn(id, true)
  if pet then return true end
  if player == false and pet == false then return false end
  return nil
end

function Game.unit(unit)
  local exists = Game.boolean(Game.call(UnitExists, unit))
  if not exists then return { exists = exists } end
  return {
    exists = true,
    dead = Game.boolean(Game.call(UnitIsDeadOrGhost, unit)),
    friendly = Game.boolean(Game.call(UnitIsFriend, "player", unit)),
    attackable = Game.boolean(Game.call(UnitCanAttack, "player", unit)),
  }
end
