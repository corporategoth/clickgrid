-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- Turns Clicked's binding tables into grid entries. Mirrors the rules Clicked applies when it builds its clicks.
local _, ns = ...
local Map = {}
ns.ClickedMap = Map

local SPECIAL = { UNIT_SELECT = "Select", UNIT_MENU = "Menu" }
-- The command Clicked writes for each kind. A custom macro or an append writes none of its own.
local PREFIX = { SPELL = "cast", ITEM = "use", CANCELAURA = "cancelaura" }
local CASTING = { cast = true, use = true, castsequence = true, castrandom = true, userandom = true }

local function castsAnything(text)
  if type(text) ~= "string" then return false end
  for line in text:gmatch("[^\r\n]+") do
    local command = line:match("^%s*/(%a+)")
    if command and CASTING[command:lower()] then return true end
  end
  return false
end

-- What a frame target asks for: "HELP", "HARM" or "ANY", and "ALIVE", "DEAD" or "ANY". Clicked keeps these as the
-- flags friendly 1, hostile 2, alive 4, dead 8 (the earlier versions as two strings); one of a pair narrows it.
local function reading(hovercast)
  if not hovercast then return "ANY", "ANY" end
  local flags = hovercast.flags
  if type(flags) ~= "number" then return hovercast.hostility or "ANY", hovercast.vitals or "ANY" end
  local function has(bit) return flags % (bit * 2) >= bit end
  local hostility = (has(1) and not has(2)) and "HELP" or (has(2) and not has(1)) and "HARM" or "ANY"
  local vitals = (has(4) and not has(8)) and "ALIVE" or (has(8) and not has(4)) and "DEAD" or "ANY"
  return hostility, vitals
end

local function frameLines(hovercast)
  local hostility, vitals = reading(hovercast)
  local dead = vitals == "DEAD"
  -- A cast for friend and foe alike is one line of its own, not the same cast twice.
  if hostility == "ANY" and not dead then return { "either" } end
  local out = {}
  if hostility ~= "HARM" then out[#out + 1] = dead and "friendDead" or "friend" end
  if hostility ~= "HELP" then out[#out + 1] = dead and "enemyDead" or "enemy" end
  return out
end

local function restricted(hovercast)
  local hostility, vitals = reading(hovercast)
  return hovercast ~= nil and (hostility ~= "ANY" or vitals ~= "ANY")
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

  -- Within one execution order on one click and side, the first binding's command is the group's; Clicked drops
  -- later bindings that need another one. Custom macros need none, so they are always kept.
  local groups = {}
  local function joins(side, binding)
    local id = side .. "|" .. binding.keybind .. "|" .. tostring(binding.action.executionOrder or 1)
    local prefix = PREFIX[binding.actionType]
    local group = groups[id]
    if not group then
      group = { prefix = prefix }
      groups[id] = group
    end
    return prefix == nil or prefix == group.prefix
  end

  -- owners[side][slot|line] is the earliest order at which a custom macro casts there.
  local owners = { frame = {}, global = {} }
  local function own(side, button, mods, line, order)
    local place = ns.Keys.slot(button, mods) .. "|" .. line
    if not owners[side][place] or order < owners[side][place] then owners[side][place] = order end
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
      local item = (cast.item and not (env.isSpell and env.isSpell(cast.name)))
          or (env.isItem and env.isItem(cast.name)) or false
      local unknown = not cast.item and not env.knowsSpell(cast.name) or nil
      return {
        source = "macro", unknown = unknown, icon = env.spellIcon(cast.name),
        ref = { type = item and "item" or "spell", id = cast.name },
        when = { combat = combat, binding = binding },
      }
    end
    local side = frame and "frame" or "global"
    local order = binding.action.executionOrder or 1
    local function fallback()
      add(binding, button, mods, "global", binding.action.macroName or "Run custom macro",
          { source = "macro", icon = binding.action.macroIcon, when = { combat = loadCombat(binding), binding = binding } })
      if castsAnything(binding.action.macroValue) then own(side, button, mods, "global", order) end
    end
    -- Only the first cast that always runs on a line does anything: the game casts one spell per click.
    local taken = {}
    local function place(cast, line)
      if taken[line] then return end
      local extra = castExtra(cast)
      add(binding, button, mods, line, cast.name, extra)
      -- A cast the character has not learned does nothing, so it hides nothing and the next one is tried.
      if not extra.unknown then
        own(side, button, mods, line, order)
        if cast.always and not (line == "global" and cast.targeted) then taken[line] = true end
      end
    end

    if frame then
      local placed = casts ~= nil
      for _, cast in ipairs(casts or {}) do
        if #cast.lines == 0 then placed = false end
      end
      if not placed then return fallback() end
      for _, cast in ipairs(casts) do
        for _, line in ipairs(cast.lines) do place(cast, line) end
      end
    elseif global then
      if not casts then return fallback() end
      for _, cast in ipairs(casts) do place(cast, "global") end
    end
  end

  local function map(binding)
    if not usable(binding) then return end
    local button, mods = ns.Keys.parse(binding.keybind)
    if not button then return end

    local frame, global = sides(binding)
    if frame then frame = claim("frame", binding) end
    if global then global = claim("global", binding) end
    if not SPECIAL[binding.actionType] then
      if frame then frame = joins("frame", binding) end
      if global then global = joins("global", binding) end
    end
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
      local function with(side)
        local out = { side = side }
        for k, v in pairs(extra) do out[k] = v end
        return out
      end
      if frame and (not global or restricted(hovercast)) then
        for _, line in ipairs(frameLines(hovercast)) do add(binding, button, mods, line, name, with("frame")) end
      end
      if global then add(binding, button, mods, "global", name, with("global")) end
    end
  end

  for _, binding in ipairs(bindings) do map(binding) end

  table.sort(found, function(a, b)
    if a.order ~= b.order then return a.order < b.order end
    if a.uid ~= b.uid then return a.uid < b.uid end
    return a.sequence < b.sequence
  end)

  -- A custom macro that casts, and runs before a spell's /cast on the same side and line (an earlier order, or
  -- the same one, where macro text goes first), is what that click does: the spell is not shown there.
  local out = {}
  for _, item in ipairs(found) do
    local entry = item.entry
    local first
    if entry.source == "spell" then
      first = owners[entry.side][ns.Keys.slot(entry.button, entry.mods) .. "|" .. entry.line]
    end
    if not (first and first <= item.order) then
      entry.source, entry.side = nil, nil
      out[#out + 1] = entry
    end
  end
  return out
end
