-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- Saved settings: one shared set, or a set of a character's own. Typed labels are part of the settings.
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
        either = { color = { 1, 0.7, 0.1, 1 } }, global = { color = { 0.75, 0.3, 1, 1 } }, special = { color = { 1, 1, 1, 1 } },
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
    labels = {},
    order = { rows = {}, cols = {} },
    gear = true, rightClick = "off",
    lines = { enabled = false, color = { 1, 1, 1, 0.5 }, thickness = 1, headers = true },
    headerIcons = { row = {}, col = {}, rows = {}, cols = {} },
    dropEmpty = true, locked = false, shown = true, showWhen = "always",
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

-- A value of the wrong shape cannot be used. It is kept in db.damaged rather than discarded, and the default takes
-- its place. false is a meaningful value ("inherit") wherever it is stored.
local function setAside(db, holder, key, path)
  if type(db.damaged) ~= "table" then db.damaged = {} end
  db.damaged[path] = holder[key]
  holder[key] = nil
end

local function wantTable(db, holder, key, path)
  if holder[key] ~= nil and type(holder[key]) ~= "table" then setAside(db, holder, key, path) end
end

local function repair(db, target, defaults, path)
  for key, value in pairs(defaults) do
    local held = target[key]
    if type(value) == "table" and held ~= nil and held ~= false then
      if type(held) ~= "table" then setAside(db, target, key, path .. "." .. key)
      else repair(db, held, value, path .. "." .. key) end
    end
  end
end

local function sound(db, holder, key, path)
  wantTable(db, holder, key, path)
  if holder[key] then repair(db, holder[key], Config.defaults(), path) end
end

function Config.otherCharacters(db, charKey)
  local out = {}
  for key in pairs(db.chars) do
    if key ~= charKey then out[#out + 1] = key end
  end
  table.sort(out)
  return out
end

-- Labels were once kept apart from the settings. One whose line is already labelled where it is going is kept in
-- db.damaged rather than lost.
local function moveLabels(db, source, settings, path)
  for key, label in pairs(source or {}) do
    if settings.labels[key] == nil then
      settings.labels[key] = copy(label)
    else
      if type(db.damaged) ~= "table" then db.damaged = {} end
      db.damaged[path .. "." .. tostring(key)] = label
    end
  end
end

-- Each character's labels go into the settings it is using, the one logging in first; those saved for all characters
-- then fill what is left of every set.
local function labelsIntoSettings(db, charKey)
  local others = Config.otherCharacters(db, charKey)
  table.insert(others, 1, charKey)
  for _, key in ipairs(others) do
    local char = db.chars[key]
    moveLabels(db, char.overrides, (not char.useShared and char.own) or db.shared, "labels." .. tostring(key))
    char.overrides = nil
  end
  moveLabels(db, db.overrides, db.shared, "labels.all")
  for _, key in ipairs(others) do
    local own = db.chars[key].own
    if own then moveLabels(db, db.overrides, own, "labels.all." .. tostring(key)) end
  end
  db.overrides = nil
end

-- oldKey is how the character was named by earlier builds; what was saved under it moves to charKey once.
function Config.init(db, charKey, oldKey)
  if db.version ~= nil and type(db.version) ~= "number" then setAside(db, db, "version", "version") end
  sound(db, db, "shared", "shared")
  wantTable(db, db, "overrides", "overrides")
  wantTable(db, db, "chars", "chars")
  db.chars = db.chars or {}
  for key in pairs(db.chars) do
    wantTable(db, db.chars, key, "chars." .. tostring(key))
    local char = db.chars[key]
    if char then
      sound(db, char, "own", "chars." .. tostring(key) .. ".own")
      wantTable(db, char, "overrides", "chars." .. tostring(key) .. ".overrides")
    end
  end
  if oldKey and oldKey ~= charKey and not db.chars[charKey] and db.chars[oldKey] then
    db.chars[charKey], db.chars[oldKey] = db.chars[oldKey], nil
  end

  -- The first build with the right-click setting switched it on without being asked.
  if (db.version or 1) < 2 then
    local stored = { db.shared }
    for _, char in pairs(db.chars) do stored[#stored + 1] = char.own end
    for _, settings in pairs(stored) do
      if settings.rightClick then settings.rightClick = "off" end
    end
    db.version = 2
  end
  db.version = db.version or 2
  db.shared = fill(db.shared or {}, Config.defaults())
  db.chars[charKey] = db.chars[charKey] or { useShared = true }
  for _, char in pairs(db.chars) do
    if char.own then fill(char.own, Config.defaults()) end
  end
  if db.version < 3 then
    labelsIntoSettings(db, charKey)
    db.version = 3
  end
  return db
end

-- Whether the grid is on screen: switched on, and allowed in this combat state. Something that needs the grid in view
-- (moving it, the settings window) passes `forced`, so an "only in combat" grid can still be placed.
function Config.visible(settings, inCombat, forced)
  if not settings.shown then return false end
  if forced then return true end
  if settings.showWhen == "combat" then return inCombat == true end
  if settings.showWhen == "nocombat" then return inCombat ~= true end
  return true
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
