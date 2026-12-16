-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local addonName, ns = ...

local ADDON_EVENTS = {
  "SPELLS_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED", "PLAYER_LOGIN",
  "SPELL_DATA_LOAD_RESULT", "GET_ITEM_INFO_RECEIVED", "UPDATE_MACROS", "UPDATE_BINDINGS",
}
-- Events after which everything is drawn again.
local REDRAW = {
  SPELLS_CHANGED = true, PLAYER_EQUIPMENT_CHANGED = true, UI_SCALE_CHANGED = true, DISPLAY_SIZE_CHANGED = true,
  UPDATE_MACROS = true, UPDATE_BINDINGS = true,
}
local TARGET_EVENTS = { "UNIT_HEALTH", "UNIT_FLAGS", "UNIT_FACTION" }

local queued, complained, loggedIn
local lastEntries = {}

function ns.settings() return ns.Config.get(ns.db, ns.charKey) end
-- The labels saved for this character, or with `global` those saved for all characters.
function ns.overrides(global)
  if global then return ns.db.overrides end
  return ns.db.chars[ns.charKey].overrides
end

local function say(text)
  print("ClickGrid: " .. text)
end

local function updateTarget()
  ns.Grid.setTargetLine(ns.TargetLine.pick(ns.Game.unit("target")))
end

local function complain(text)
  if complained then return end
  complained = true
  say(text)
end

local function readSources()
  local entries, taken, overriding, beneath, any = {}, nil, {}, {}, false
  for _, source in ipairs(ns.sources) do
    if source.available() then
      any = true
      local found, reason, slots = source.read()
      if not found then
        complain(reason)
      elseif source.underneath then
        for _, entry in ipairs(found) do beneath[#beneath + 1] = entry end
      elseif slots then
        -- The game's own bindings replace the addons' on the same click, so they are added after the others.
        taken = slots
        for _, entry in ipairs(found) do overriding[#overriding + 1] = entry end
      else
        for _, entry in ipairs(found) do entries[#entries + 1] = entry end
      end
    end
  end
  if not any then
    complain("no click bindings to read. It reads Clicked, Clique and the game's own click casting.")
  end
  if taken then entries = ns.BlizzardMap.override(entries, taken) end
  for _, entry in ipairs(overriding) do entries[#entries + 1] = entry end
  -- Key bindings are the lowest priority: an addon's binding on the same click away from unit frames replaces them.
  local covered = {}
  for _, entry in ipairs(entries) do
    if entry.line == "global" then covered[ns.Keys.slot(entry.button, entry.mods)] = true end
  end
  for _, entry in ipairs(beneath) do
    if not covered[ns.Keys.slot(entry.button, entry.mods)] then entries[#entries + 1] = entry end
  end
  return entries
end

-- Named as Clicked and its settings library name a character: first name and surname, with the realm unless names
-- are unique across a region. The second value is the first-name-only key earlier builds used.
local function characterKeys()
  local name, surname
  if UnitNameUnmodified then name, surname = UnitNameUnmodified("player") end
  name = name or UnitName("player")
  if surname and surname ~= "" then name = name .. " " .. surname end
  local oldKey = UnitName("player") .. "-" .. GetRealmName()
  if RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled() then return name, oldKey end
  return name .. "-" .. GetRealmName(), oldKey
end

local function rebuild()
  queued = false
  if not loggedIn then return end
  ns.pending.spell, ns.pending.item = {}, {}
  lastEntries = readSources()
  local settings = ns.settings()
  local model = ns.Model.build(lastEntries, ns.Config.labels(ns.db, ns.charKey), settings.dropEmpty, settings.unlearned,
    settings.order)
  ns.Grid.rebuild(model, settings)
  updateTarget()
  ns.Dimmer.apply(settings)
end

-- Several changes in one frame cause one rebuild.
function ns.Refresh()
  if queued then return end
  queued = true
  C_Timer.After(0, rebuild)
end

local function debugText()
  local lines = {
    "ClickGrid debug. It lists your macro names, items and typed labels: check it for names before you share it.",
    "", "Target values (value / hidden from addons):",
  }
  local calls = {
    { "UnitExists", UnitExists, "target" }, { "UnitIsDeadOrGhost", UnitIsDeadOrGhost, "target" },
    { "UnitIsFriend", UnitIsFriend, "player", "target" }, { "UnitCanAttack", UnitCanAttack, "player", "target" },
  }
  for _, call in ipairs(calls) do
    local ok, value = pcall(call[2], call[3], call[4])
    local hidden = issecretvalue and issecretvalue(value) or false
    lines[#lines + 1] = string.format("  %s = %s / %s", call[1],
      hidden and "(hidden)" or tostring(value), tostring(hidden))
    if not ok then lines[#lines] = "  " .. call[1] .. " raised an error" end
  end
  lines[#lines + 1] = "  target line = " .. tostring(ns.TargetLine.pick(ns.Game.unit("target")))
  lines[#lines + 1] = ""
  lines[#lines + 1] = "Entries (button|modifiers line text):"
  for _, e in ipairs(lastEntries) do
    lines[#lines + 1] = string.format("  %s %s %s%s%s", ns.Keys.slot(e.button, e.mods), e.line, e.text,
      e.unknown and " (unlearned)" or "",
      e.ref and string.format(" [%s %s]", e.ref.type, tostring(e.ref.id)) or "")
  end
  lines[#lines + 1] = ""
  lines[#lines + 1] = "Text placement:"
  for _, line in ipairs(ns.Grid.describe()) do lines[#lines + 1] = line end
  for _, line in ipairs(ns.Report.describe(ns.settings(), ns.overrides(), ns.overrides(true))) do lines[#lines + 1] = line end
  -- "|" starts an escape code in the game's text boxes.
  return (table.concat(lines, "\n"):gsub("|", "/"))
end

-- A window with the text selected, ready for Ctrl-C.
local debugFrame
local function showDebug()
  if not debugFrame then
    debugFrame = CreateFrame("Frame", "ClickGridDebug", UIParent, "BackdropTemplate")
    debugFrame:SetSize(640, 420)
    debugFrame:SetPoint("CENTER")
    debugFrame:SetFrameStrata("DIALOG")
    local back = debugFrame:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(debugFrame)
    back:SetColorTexture(0, 0, 0, 0.9)
    local scroll = CreateFrame("ScrollFrame", nil, debugFrame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 10, -30)
    scroll:SetPoint("BOTTOMRIGHT", -30, 10)
    local box = CreateFrame("EditBox", nil, scroll)
    box:SetMultiLine(true)
    box:SetAutoFocus(false)
    box:SetFontObject("ChatFontNormal")
    box:SetWidth(590)
    box:SetScript("OnEscapePressed", function() debugFrame:Hide() end)
    scroll:SetScrollChild(box)
    ns.debugBox = box
    local close = CreateFrame("Button", nil, debugFrame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 0, 0)
    close:SetScript("OnClick", function() debugFrame:Hide() end)
    ns.debugClose = close
  end
  debugFrame:Show()
  ns.debugBox:SetText(debugText())
  ns.debugBox:SetFocus()
  ns.debugBox:HighlightText()
end

local COMMANDS = {
  show = function(s) s.shown = true end,
  hide = function(s) s.shown = false end,
  lock = function(s) s.locked = true end,
  unlock = function(s) s.locked = false end,
}

-- The show/hide key: Bindings.xml names it, the game's Key Bindings screen and our settings both set it.
local BINDING = "CLICKGRID_TOGGLE"
BINDING_HEADER_CLICKGRID = "ClickGrid"
BINDING_NAME_CLICKGRID_TOGGLE = "Show or hide the grid"

local Hotkey = {}
ns.Hotkey = Hotkey

function Hotkey.toggle()
  if not loggedIn then return end
  local settings = ns.settings()
  settings.shown = not settings.shown
  ns.Options.externalChange()
  ns.Refresh()
  -- Switched on but not on screen: say why, or the key looks broken.
  if settings.shown and not ns.Config.visible(settings, ns.Grid.inCombat) then
    say(settings.showWhen == "combat" and "on; the grid shows only in combat."
      or "on; the grid shows only out of combat.")
  end
end

_G.ClickGrid_Toggle = Hotkey.toggle

function Hotkey.get()
  return (GetBindingKey(BINDING))
end

-- An empty key clears it. The game refuses binding changes in combat.
function Hotkey.set(key)
  if InCombatLockdown() then return say("key bindings cannot change in combat.") end
  local old = { GetBindingKey(BINDING) }
  for _, bound in ipairs(old) do SetBinding(bound) end
  if key and key ~= "" then
    local taken = GetBindingAction(key)
    if SetBinding(key, BINDING) and taken and taken ~= "" and taken ~= BINDING then
      say(key .. " was bound to " .. (_G["BINDING_NAME_" .. taken] or taken) .. "; it now shows or hides the grid.")
    end
  end
  SaveBindings(GetCurrentBindingSet())
end

SLASH_CLICKGRID1 = "/clickgrid"
SlashCmdList.CLICKGRID = function(message)
  local command = (message or ""):lower():match("^%s*(%S*)")
  if command == "debug" then return showDebug() end
  if command == "edit" then return ns.EditMode.toggle() end
  if command == "toggle" then return ns.Hotkey.toggle() end
  if COMMANDS[command] then
    COMMANDS[command](ns.settings())
    ns.Options.externalChange()
    return ns.Refresh()
  end
  if command ~= "" then say("commands: show, hide, toggle, lock, unlock, edit, debug; or no command for settings") return end
  ns.Options.open()
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
for _, event in ipairs(ADDON_EVENTS) do events:RegisterEvent(event) end

local targetEvents = CreateFrame("Frame")
targetEvents:RegisterEvent("PLAYER_TARGET_CHANGED")
targetEvents:RegisterEvent("PLAYER_FLAGS_CHANGED")
for _, event in ipairs(TARGET_EVENTS) do targetEvents:RegisterUnitEvent(event, "target") end
targetEvents:SetScript("OnEvent", function()
  if loggedIn and ns.Grid.frame then updateTarget() end
end)

-- Entering and leaving combat only show or hide the grid.
local combatEvents = CreateFrame("Frame")
combatEvents:RegisterEvent("PLAYER_REGEN_DISABLED")
combatEvents:RegisterEvent("PLAYER_REGEN_ENABLED")
combatEvents:SetScript("OnEvent", function(_, event)
  ns.Grid.inCombat = event == "PLAYER_REGEN_DISABLED"
  if loggedIn then ns.Grid.applyVisibility() end
end)

events:SetScript("OnEvent", function(_, event, arg, success)
  if event == "ADDON_LOADED" then
    if arg ~= addonName then return end
    ClickGridDB = ClickGridDB or {}
    ns.db = ClickGridDB
  elseif event == "PLAYER_LOGIN" then
    ns.db = ns.db or {}
    local key, oldKey = characterKeys()
    ns.charKey = key
    ns.Config.init(ns.db, key, oldKey)
    loggedIn = true
    ns.Grid.inCombat = InCombatLockdown() and true or false
    ns.Options.register()
    for _, source in ipairs(ns.sources) do source.onChange(ns.Refresh) end
    ns.Refresh()
  elseif REDRAW[event] then
    ns.Refresh()
  elseif success ~= false then
    -- Only data we asked for matters; other addons load plenty. A failed load is not asked for again right away.
    local waiting = event == "SPELL_DATA_LOAD_RESULT" and ns.pending.spell or ns.pending.item
    if waiting[arg] then ns.Refresh() end
  end
end)
