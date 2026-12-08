-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- Loads add-ons the way the client does: the edition's TOC, its files in order (with XML includes), a private
-- table per add-on, saved variables, then the login events.
local _, self = ...

local function readFile(path)
  local handle = io.open(path, "rb")
  if not handle then return nil end
  local text = handle:read("*a")
  handle:close()
  return (text:gsub("^\239\187\191", ""))
end

local function wanted(list)
  for item in list:lower():gmatch("[%w_]+") do
    for _, game in ipairs(self.edition.game) do
      if item == game then return true end
    end
  end
  return false
end

local function findToc(dir, name)
  for _, suffix in ipairs(self.edition.suffixes) do
    for _, joined in ipairs({ suffix, (suffix:gsub("^_", "-")) }) do
      local path = dir .. "/" .. name .. joined .. ".toc"
      if readFile(path) then return path end
    end
  end
  local path = dir .. "/" .. name .. ".toc"
  if readFile(path) then return path end
  error("addonspec: no TOC for " .. self.edition.name .. " in " .. dir .. " (add-on name '" .. name .. "')", 3)
end

local function run(path, name, namespace)
  local source = readFile(path)
  if not source then error("addonspec: missing file " .. path, 0) end
  local chunk, problem = loadstring(source, "@" .. path)
  if not chunk then error("addonspec: " .. problem, 0) end
  setfenv(chunk, self.env)
  self:call("loading " .. path, chunk, name, namespace)
end

local function loadFile(path, name, namespace)
  if not path:lower():match("%.xml$") then return run(path, name, namespace) end
  local text = readFile(path)
  if not text then error("addonspec: missing file " .. path, 0) end
  text = text:gsub("<!%-%-.-%-%->", "")
  local dir = path:match("^(.*)/[^/]*$") or "."
  for tag, file in text:gmatch('<(%a+)%s+file%s*=%s*"([^"]+)"') do
    if tag == "Script" or tag == "Include" then loadFile(dir .. "/" .. file:gsub("\\", "/"), name, namespace) end
  end
  if text:match("<Frame[%s>]") or text:match("<Button[%s>]") then
    -- Frames declared in XML are not built.
    self.unmocked["XML frames in " .. path] = 1
  end
end

-- dir: the add-on's folder. options: name (default: the folder's name), saved = { VariableName = value }.
-- Returns the add-on: { name, namespace, metadata, files, savedVariables }.
function self:load_addon(dir, options)
  options = options or {}
  dir = dir:gsub("/+$", "")
  local name = options.name or dir:match("([^/]+)$")
  if name == "." or name == ".." then error("addonspec: pass { name = ... } with a relative folder", 2) end
  local addon = { name = name, dir = dir, namespace = {}, metadata = {}, files = {}, savedVariables = {} }
  for line in readFile(findToc(dir, name)):gmatch("[^\r\n]+") do
    local key, value = line:match("^##%s*([^:]+):%s*(.-)%s*$")
    if key then
      addon.metadata[key] = value
      if key == "SavedVariables" or key == "SavedVariablesPerCharacter" then
        for variable in value:gmatch("[%w_]+") do addon.savedVariables[#addon.savedVariables + 1] = variable end
      end
    elseif not line:match("^%s*#") and line:match("%S") then
      local keep = true
      local file = line:gsub("%[([^%]]*)%]", function(directive)
        local verb, list = directive:match("^(%a+)%s+(.*)$")
        if verb == "AllowLoadGameType" then keep = keep and wanted(list) end
        if verb == "ExcludeLoadGameType" then keep = keep and not wanted(list) end
        if directive == "Family" then return (wanted("classic") and "Classic" or "Mainline") end
        if directive == "Game" then return self.edition.game[1] end
        return ""
      end)
      file = file:match("^%s*(.-)%s*$"):gsub("\\", "/")
      if keep and file ~= "" then addon.files[#addon.files + 1] = file end
    end
  end
  self.addons[name] = addon
  self.addonOrder[#self.addonOrder + 1] = name
  for _, file in ipairs(addon.files) do loadFile(dir .. "/" .. file, name, addon.namespace) end
  -- Saved values arrive after the files and before ADDON_LOADED, as in game.
  for variable, value in pairs(options.saved or {}) do self:global(variable, value) end
  return addon
end

-- ADDON_LOADED for every add-on loaded since the last login, then PLAYER_LOGIN and PLAYER_ENTERING_WORLD.
function self:login()
  for _, name in ipairs(self.addonOrder) do
    if not self.addons[name].announced then
      self.addons[name].announced = true
      self:fire("ADDON_LOADED", name)
    end
  end
  self:fire("PLAYER_LOGIN")
  self:fire("PLAYER_ENTERING_WORLD", true, false)
  self:flush()
end

-- PLAYER_LOGOUT, then each add-on's saved variables: { VariableName = value }.
function self:logout()
  self:fire("PLAYER_LOGOUT")
  local out = {}
  for _, addon in pairs(self.addons) do
    for _, variable in ipairs(addon.savedVariables) do out[variable] = rawget(self.env, variable) end
  end
  return out
end
