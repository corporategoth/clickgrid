-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- Turns Clicked's binding tables into grid entries. Mirrors the rules Clicked applies when it builds its clicks.
local _, ns = ...
local Map = {}
ns.ClickedMap = Map

local SPECIAL = { UNIT_SELECT = "Select", UNIT_MENU = "Menu" }

local function frameLines(hovercast)
  local hostility = hovercast and hovercast.hostility or "ANY"
  local dead = hovercast and hovercast.vitals == "DEAD"
  local out = {}
  if hostility ~= "HARM" then out[#out + 1] = dead and "friendDead" or "friend" end
  if hostility ~= "HELP" then out[#out + 1] = dead and "enemyDead" or "enemy" end
  return out
end

local function restricted(hovercast)
  return hovercast ~= nil and (hovercast.hostility ~= "ANY" or hovercast.vitals ~= "ANY")
end

local function loadCombat(binding)
  local combat = binding.load and binding.load.combat
  if combat and combat.selected then return combat.value == true end
  return nil
end

local function usable(binding)
  return type(binding) == "table" and type(binding.targets) == "table" and type(binding.action) == "table"
end

-- Which sides Clicked really binds. Plain left and right clicks, select and menu never work outside unit frames.
local function sides(binding)
  local kind, targets = binding.actionType, binding.targets
  if kind == "CANCELAURA" then return false, true end
  local frame = targets.hovercastEnabled == true
  local global = targets.regularEnabled == true and not SPECIAL[kind]
      and binding.keybind ~= "BUTTON1" and binding.keybind ~= "BUTTON2"
  return frame, global
end

function Map.entries(bindings, env)
  local found, sequence = {}, 0
  -- Clicked keeps only one type of binding per key and side: the first one in its active order wins.
  local buckets = { frame = {}, global = {} }

  local function claim(side, binding)
    local group = SPECIAL[binding.actionType] and binding.actionType or "MACRO"
    local held = buckets[side][binding.keybind]
    if not held then
      buckets[side][binding.keybind] = group
      return true
    end
    return held == group
  end

  local function add(binding, button, mods, line, text, extra)
    sequence = sequence + 1
    local entry = { button = button, mods = mods, line = line, text = text }
    for k, v in pairs(extra or {}) do entry[k] = v end
    found[#found + 1] = {
      entry = entry, order = binding.action.executionOrder or 1, uid = binding.uid or 0, sequence = sequence,
    }
  end

  local function addMacro(binding, button, mods, frame, global)
    local casts = ns.Macro.parse(binding.action.macroValue)
    local function castExtra(cast)
      local combat = cast.combat
      if combat == nil then combat = loadCombat(binding) end
      -- /use takes an item or a spell; it is an item unless the game knows a spell by that name.
      local item = cast.item and not (env.isSpell and env.isSpell(cast.name))
      local unknown = not cast.item and not env.knowsSpell(cast.name) or nil
      return {
        source = "macro", unknown = unknown, icon = env.spellIcon(cast.name),
        ref = { type = item and "item" or "spell", id = cast.name },
        when = { combat = combat, binding = binding },
      }
    end
    local function fallback()
      add(binding, button, mods, "global", binding.action.macroName or "Run custom macro",
          { source = "macro", icon = binding.action.macroIcon, when = { combat = loadCombat(binding), binding = binding } })
    end

    if frame then
      local placed = casts ~= nil
      for _, cast in ipairs(casts or {}) do
        if #cast.lines == 0 then placed = false end
      end
      if not placed then return fallback() end
      for _, cast in ipairs(casts) do
        for _, line in ipairs(cast.lines) do add(binding, button, mods, line, cast.name, castExtra(cast)) end
      end
    elseif global then
      if not casts then return fallback() end
      for _, cast in ipairs(casts) do add(binding, button, mods, "global", cast.name, castExtra(cast)) end
    end
  end

  local function map(binding)
    if not usable(binding) then return end
    local button, mods = ns.Keys.parse(binding.keybind)
    if not button then return end

    local frame, global = sides(binding)
    if frame then frame = claim("frame", binding) end
    if global then global = claim("global", binding) end
    if not frame and not global then return end

    local kind = binding.actionType
    if SPECIAL[kind] then
      add(binding, button, mods, "special", SPECIAL[kind])
    elseif kind == "MACRO" then
      addMacro(binding, button, mods, frame, global)
    elseif kind == "SPELL" or kind == "ITEM" or kind == "CANCELAURA" then
      local name = env.name(binding)
      if not name or name == "" then return end
      if kind == "CANCELAURA" then
        add(binding, button, mods, "global", "Cancel " .. name, { icon = env.icon(binding) })
        return
      end
      local extra = {
        source = "spell", icon = env.icon(binding),
        unknown = kind == "SPELL" and not env.knowsBinding(binding) or nil,
        ref = kind == "ITEM" and { type = "item", id = binding.action.itemValue }
            or { type = "spell", id = binding.action.spellValue },
        when = { combat = loadCombat(binding), binding = binding },
      }
      local hovercast = binding.targets.hovercast
      if frame and (not global or restricted(hovercast)) then
        for _, line in ipairs(frameLines(hovercast)) do add(binding, button, mods, line, name, extra) end
      end
      if global then add(binding, button, mods, "global", name, extra) end
    end
  end

  for _, binding in ipairs(bindings) do map(binding) end

  table.sort(found, function(a, b)
    if a.order ~= b.order then return a.order < b.order end
    if a.uid ~= b.uid then return a.uid < b.uid end
    return a.sequence < b.sequence
  end)

  -- A custom macro runs ahead of the casts Clicked generates, so it owns every line it fills.
  local owned = {}
  local function place(entry)
    return ns.Keys.slot(entry.button, entry.mods) .. "|" .. entry.line
  end
  for _, item in ipairs(found) do
    if item.entry.source == "macro" and not item.entry.unknown then owned[place(item.entry)] = true end
  end

  local out = {}
  for _, item in ipairs(found) do
    local entry = item.entry
    if not (entry.source == "spell" and owned[place(entry)]) then
      entry.source = nil
      out[#out + 1] = entry
    end
  end
  return out
end
