-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- Clique's rules (core/attributes.lua, core/bindings.lua, version 5.1.8): which of its bindings a click runs.
local _, ns = ...
local Map = {}
ns.CliqueMap = Map

local KINDS = { spell = "SPELL", item = "ITEM", macro = "MACRO", target = "UNIT_SELECT", menu = "UNIT_MENU" }
local LINES = { "friend", "enemy" }
local PHASES = { "ooc", "combat" }

local function hasSpec(sets)
  for name, on in pairs(sets) do
    if on and tostring(name):match("^spec%d+$") then return true end
  end
  return false
end

-- Away from unit frames: "hovercast" is units in the world, "global" is no unit at all. Plain clicks stay the game's.
local function appliesElsewhere(sets, key)
  return (sets.hovercast or sets.global) and key ~= "BUTTON1" and key ~= "BUTTON2" or false
end

-- Any other set means unit frames; the two above reach them too, except for plain left and right.
local function appliesOnFrames(sets, key)
  for name, on in pairs(sets) do
    if on and name ~= "global" and name ~= "hovercast" then return true end
  end
  local isClick = key:match("BUTTON%d+$") ~= nil
  if key == "BUTTON1" or key == "BUTTON2" then return false end
  return (sets.hovercast or (sets.global and isClick)) and true or false
end

local function inPhase(sets, phase)
  if sets.ooc and not sets.combat then return phase == "ooc" end
  if sets.combat and not sets.ooc then return phase == "combat" end
  return true
end

local function priority(sets, side)
  local worldOnly = side == "frame" and (sets.hovercast or sets.global) and not sets.default
  return (worldOnly and 0 or 4) + ((sets.ooc or sets.combat) and 2 or 0) + (hasSpec(sets) and 1 or 0)
end

-- A friend or enemy restriction beats an unrestricted binding on that unit; then priority; then the later one.
local function beats(a, b, side)
  if a.restricted ~= b.restricted then return a.restricted end
  local pa, pb = priority(a.sets, side), priority(b.sets, side)
  if pa ~= pb then return pa > pb end
  return a.index > b.index
end

local function candidate(binding, index, env, spec)
  if type(binding) ~= "table" or type(binding.key) ~= "string" or type(binding.sets) ~= "table" then return nil end
  local sets, kind = binding.sets, KINDS[binding.type]
  if not kind or not next(sets) or not ns.Keys.parse(binding.key) then return nil end
  if spec and hasSpec(sets) and not sets["spec" .. spec] then return nil end

  local one = { sets = sets, index = index, key = binding.key, kind = kind }
  if kind == "SPELL" then
    one.value = binding.spell
  elseif kind == "ITEM" then
    one.value = binding.item
  elseif kind == "MACRO" then
    one.value, one.name, one.icon = binding.macrotext, nil, binding.icon
    if not one.value or one.value == "" then
      one.name, one.icon, one.value = env.macro(binding.macro)
    end
  end
  if (kind == "SPELL" or kind == "ITEM" or kind == "MACRO") and (one.value == nil or one.value == "") then return nil end

  local hostility = "ANY"
  if sets.friend and not sets.enemy then hostility = "HELP" elseif sets.enemy and not sets.friend then hostility = "HARM" end
  one.restricted = hostility ~= "ANY"
  if kind == "SPELL" then hostility = ns.Records.narrow(hostility, one.value, env) end
  one.line = { friend = hostility ~= "HARM", enemy = hostility ~= "HELP" }
  return one
end

-- Per key, side, unit and combat phase there is one winner; each winner remembers where it won.
local function winners(candidates, side, applies)
  local best, order, won = {}, {}, {}
  for _, one in ipairs(candidates) do
    if applies(one.sets, one.key) then
      for _, line in ipairs(LINES) do
        for _, phase in ipairs(PHASES) do
          if one.line[line] and inPhase(one.sets, phase) then
            local place = one.key .. "|" .. line .. "|" .. phase
            if not best[place] then order[#order + 1] = place end
            if not best[place] or beats(one, best[place].one, side) then
              best[place] = { one = one, line = line, phase = phase }
            end
          end
        end
      end
    end
  end
  for _, place in ipairs(order) do
    local result = best[place]
    local mine = won[result.one]
    if not mine then
      mine = {}
      won[result.one] = mine
    end
    mine[result.line], mine[result.phase] = true, true
  end
  return won
end

local function record(one, won, side)
  local combat
  if won.ooc and not won.combat then combat = false elseif won.combat and not won.ooc then combat = true end
  local hostility = "ANY"
  if won.friend and not won.enemy then hostility = "HELP" elseif won.enemy and not won.friend then hostility = "HARM" end
  return ns.Records.make{ key = one.key, kind = one.kind, value = one.value, name = one.name, icon = one.icon,
    side = side, hostility = hostility, combat = combat, uid = one.index }
end

-- bindings: Clique's active profile list. spec: the active talent group, or nil when the game does not say.
function Map.entries(bindings, env, spec)
  local candidates = {}
  for index, binding in ipairs(bindings) do
    local one = candidate(binding, index, env, spec)
    if one then candidates[#candidates + 1] = one end
  end
  local frames = winners(candidates, "frame", appliesOnFrames)
  local elsewhere = winners(candidates, "global", appliesElsewhere)
  local out = {}
  for _, one in ipairs(candidates) do
    -- An unrestricted cast that works everywhere is one purple line, not three.
    local covered = elsewhere[one] and not one.restricted and one.kind ~= "UNIT_SELECT" and one.kind ~= "UNIT_MENU"
    if elsewhere[one] then ns.Records.add(out, record(one, elsewhere[one], "global"), env) end
    if frames[one] and not covered then ns.Records.add(out, record(one, frames[one], "frame"), env) end
  end
  return out
end
