-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- Mouse buttons bound in the game's Key Bindings (and by addons that set keys, such as ShamanPower). They work
-- away from unit frames, under whatever an addon's own click binding does on the same click.
local _, ns = ...
local Map = {}
ns.KeyMap = Map

local MODIFIERS = { "", "ALT-", "CTRL-", "ALT-CTRL-", "SHIFT-", "ALT-SHIFT-", "CTRL-SHIFT-", "ALT-CTRL-SHIFT-" }
-- What the game binds to the mouse until you change it.
local DEFAULTS = {
  CAMERAORSELECTORMOVE = true, TURNORACTION = true, CAMERAZOOMIN = true, CAMERAZOOMOUT = true,
}

-- Every mouse key the grid has a place for, in the game's own spelling.
function Map.keys()
  local out = {}
  for _, mods in ipairs(MODIFIERS) do
    for button = 1, 31 do out[#out + 1] = mods .. "BUTTON" .. button end
    out[#out + 1] = mods .. "MOUSEWHEELUP"
    out[#out + 1] = mods .. "MOUSEWHEELDOWN"
  end
  return out
end

-- The text to show for a command that is not a spell, item or macro.
local function label(action, env)
  local click = action:match("^CLICK%s+([^:]+)")
  if click then return "Click " .. click end
  local name = env.bindingName(action)
  if name then return (name:gsub("^Cast ", "")) end
  return (action:lower():gsub("_", " "):gsub("(%a)(%a*)", function(a, b) return a:upper() .. b end))
end

local function cast(action, env)
  local kind, value = action:match("^(%u+)%s+(.+)$")
  if kind == "SPELL" or kind == "ITEM" then return { kind = kind, value = value } end
  local spell = env.actionSpell and env.actionSpell(action)
  if type(spell) == "string" and spell ~= "" then return { kind = "SPELL", value = spell } end
  if kind == "MACRO" then
    local name, icon, body = env.macro(value)
    if body then return { kind = "MACRO", value = body, name = name, icon = icon } end
    return { kind = "MACRO", value = "", name = value }
  end
  return { kind = "MACRO", value = "", name = label(action, env) }
end

-- actionOf(key) is the command a key runs, or nil or "" for none. Returns the entries.
function Map.entries(actionOf, env)
  local out, uid = {}, 0
  for _, key in ipairs(Map.keys()) do
    local action = actionOf(key)
    if type(action) == "string" and action ~= "" and not (DEFAULTS[action] and not key:find("^%u+%-")) then
      local made = cast(action, env)
      uid = uid + 1
      made.key, made.side, made.uid = key, "global", uid
      ns.Records.add(out, ns.Records.make(made), env)
    end
  end
  return out
end
