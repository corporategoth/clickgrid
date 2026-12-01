-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- Saved settings: one shared set, or a set of a character's own. Typed labels are always per character.
local _, ns = ...
local Config = {}
ns.Config = Config

local function copy(value)
  if type(value) ~= "table" then return value end
  local out = {}
  for k, v in pairs(value) do out[k] = copy(v) end
  return out
end

function Config.defaults()
  local gold = { 1, 0.82, 0, 1 }
  local gray = { 0.6, 0.6, 0.6, 1 }
  return {
    layout = { mode = "full", fixedW = 0, fixedH = 0, manualWidths = {}, padding = 4, gap = 8 },
    styles = {
      default = { font = "Friz Quadrata TT", size = 16, shadow = "on", color = { 1, 1, 1, 1 } },
      headers = { row = { color = copy(gold) }, col = { color = copy(gold) } },
      kinds = {
        friend = { color = { 0.1, 1, 0.1, 1 } }, enemy = { color = { 1, 0.1, 0.1, 1 } },
        friendDead = { color = copy(gray) }, enemyDead = { color = copy(gray) },
        global = { color = { 0.75, 0.3, 1, 1 } }, special = { color = { 1, 1, 1, 1 } },
      },
      rows = {}, cols = {}, cells = {},
    },
    backgrounds = { rows = {}, cols = {}, cells = {} },
    border = { enabled = false, texture = "Blizzard Tooltip", size = 12, color = { 1, 1, 1, 1 } },
    headerAlign = { col = "CENTER", row = "MIDDLE" },
    cellAlign = "LEFT",
    unlearned = "hide", unlearnedAlpha = 0.4,
    castDisplay = "name", iconSize = 0, iconBorder = true,
    headers = { row = "words", col = "words" },
    dimUnusable = { enabled = false, alpha = 0.4, cooldown = true, resource = true, range = true, conditions = true },
    buttonNames = {}, colNames = {},
    order = { rows = {}, cols = {} },
    gear = true, rightClick = "off",
    lines = { enabled = false, color = { 1, 1, 1, 0.5 }, thickness = 1, headers = true },
    headerIcons = { row = {}, col = {}, rows = {}, cols = {} },
    dropEmpty = true, locked = false, shown = true,
    position = { point = "CENTER", x = 0, y = 0 },
  }
end

local function fill(target, defaults)
  for key, value in pairs(defaults) do
    if target[key] == nil then
      target[key] = copy(value)
    elseif type(target[key]) == "table" and type(value) == "table" then
      fill(target[key], value)
    end
  end
  return target
end

function Config.init(db, charKey)
  -- The first build with the right-click setting switched it on without being asked.
  if (db.version or 1) < 2 then
    local stored = { db.shared }
    for _, char in pairs(db.chars or {}) do stored[#stored + 1] = char.own end
    for _, settings in pairs(stored) do
      if settings.rightClick then settings.rightClick = "off" end
    end
    db.version = 2
  end
  db.shared = fill(db.shared or {}, Config.defaults())
  db.chars = db.chars or {}
  local char = db.chars[charKey] or { useShared = true }
  char.overrides = char.overrides or {}
  if char.own then fill(char.own, Config.defaults()) end
  db.chars[charKey] = char
  return db
end

function Config.get(db, charKey)
  local char = db.chars[charKey]
  if char and not char.useShared and char.own then
    return fill(char.own, Config.defaults())
  end
  return db.shared
end

function Config.setUseShared(db, charKey, flag)
  local char = db.chars[charKey]
  if not flag and not char.own then char.own = copy(db.shared) end
  char.useShared = flag and true or false
end

function Config.copyFrom(db, charKey, otherKey)
  local settings = copy(Config.get(db, otherKey))
  local char = db.chars[charKey]
  char.own, char.useShared = settings, false
end

function Config.otherCharacters(db, charKey)
  local out = {}
  for key in pairs(db.chars) do
    if key ~= charKey then out[#out + 1] = key end
  end
  table.sort(out)
  return out
end
