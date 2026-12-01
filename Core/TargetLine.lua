-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- Which of the three target casts a cell shows. A nil field means the game would not say.
local _, ns = ...
local TargetLine = {}
ns.TargetLine = TargetLine

function TargetLine.pick(state)
  if state.exists == nil then return nil end
  if state.exists == false then return "friendDead" end
  if state.dead == nil then return nil end
  -- Death first: a corpse may not count as attackable.
  if state.dead then
    if state.friendly == nil then return nil end
    return state.friendly and "friendDead" or "enemyDead"
  end
  if state.attackable == nil then return nil end
  return state.attackable and "enemy" or "friendDead"
end
