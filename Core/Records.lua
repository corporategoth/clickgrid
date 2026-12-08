-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- Other click casters are translated into the binding tables Core/ClickedMap reads, one cast at a time, so that
-- names, macros, unlearned spells and dimming work the same for every source.
local _, ns = ...
local Records = {}
ns.Records = Records

local ACTION = { SPELL = "spellValue", ITEM = "itemValue", MACRO = "macroValue" }

-- cast: key, kind, value, side ("frame" or "global"), and for some name, icon, hostility, combat and uid.
function Records.make(cast)
  local action = { executionOrder = 1, macroName = cast.name, macroIcon = cast.icon }
  if ACTION[cast.kind] then action[ACTION[cast.kind]] = cast.value end
  return {
    keybind = cast.key, actionType = cast.kind, uid = cast.uid, action = action,
    targets = {
      hovercastEnabled = cast.side == "frame", regularEnabled = cast.side == "global",
      hovercast = { hostility = cast.hostility or "ANY", vitals = "ANY" },
    },
    load = { combat = { selected = cast.combat ~= nil, value = cast.combat } },
  }
end

-- A spell that only helps has no business on the enemy line, and the other way around. Unsaid or both: both.
function Records.narrow(hostility, spell, env)
  if hostility ~= "ANY" then return hostility end
  local helpful, harmful = env.helpful(spell), env.harmful(spell)
  if helpful and not harmful then return "HELP" end
  if harmful and not helpful then return "HARM" end
  return "ANY"
end

function Records.add(out, record, env)
  for _, entry in ipairs(ns.ClickedMap.entries({ record }, env)) do out[#out + 1] = entry end
end
