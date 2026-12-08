-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- A small fake of the game API: enough to load the addon in TOC order and watch what it draws.
local fx = require("tests.fixtures")

local Wow = {}

-- The game's bit library, which plain Lua 5.1 lacks. LibSharedMedia reads it from the real globals, and uses band.
bit = bit or {
  band = function(a, b)
    local out, place = 0, 1
    while a > 0 and b > 0 do
      if a % 2 == 1 and b % 2 == 1 then out = out + place end
      a, b, place = math.floor(a / 2), math.floor(b / 2), place * 2
    end
    return out
  end,
}

-- The game adds split to strings; Ace3 calls it as a method.
string.split = string.split or function(separator, text)
  local out = {}
  for piece in (text .. separator):gmatch("(.-)" .. separator:gsub("%p", "%%%0")) do out[#out + 1] = piece end
  return unpack(out)
end

local Object = {}

-- Client methods the fake accepts and ignores. A call to anything else fails, as a misspelled or missing method would
-- in the game. Add a name here only after checking that the client has it.
for name in ([[ClearFocus ClearText Disable Enable EnableMouseWheel GetTexture HighlightText IsOwned RegisterForDrag
  SetAllPoints SetAutoFocus SetBackdropBorderColor SetBackdropColor SetBlendMode SetClampedToScreen
  SetClampRectInsets SetCursorPosition SetDisabledFontObject SetDrawLayer SetFixedFrameLevel SetFixedFrameStrata
  SetFocus SetFontObject SetFontString SetFrameStrata SetHighlightFontObject SetHighlightTexture SetHitRectInsets
  SetJustifyV SetMaxLetters SetMinMaxValues SetMinResize SetMovable SetMultiLine SetNormalFontObject SetNormalTexture
  SetOrientation SetOwner SetParent SetPushedTexture SetResizable SetResizeBounds SetScrollChild SetShadowColor
  SetShadowOffset SetTexCoord SetTextInsets SetThumbTexture SetToplevel SetValue SetValueStep SetWordWrap StartMoving
  StartSizing StopMovingOrSizing
  EnableGamePadButton EnableKeyboard EnableMouseWheel RegisterForClicks SetBackdropColor SetFrameStrata]]):gmatch("%S+") do
  Object[name] = function() end
end

Object.__index = function(self, key)
  local method = Object[key]
  if method then return method end
  return nil
end

local function new(world, kind, parent)
  local o = setmetatable({ world = world, kind = kind, parent = parent, shown = true, alpha = 1, scripts = {}, events = {} }, Object)
  world.objects[#world.objects + 1] = o
  return o
end

function Object:CreateFontString() return new(self.world, "fontstring", self) end
function Object:CreateTexture() return new(self.world, "texture", self) end
function Object:SetScript(name, fn) self.scripts[name] = fn end
function Object:GetScript(name) return self.scripts[name] end
function Object:RegisterEvent(event) self.events[event] = true end
function Object:RegisterUnitEvent(event, ...)
  local wanted = {}
  for i = 1, select("#", ...) do wanted[select(i, ...)] = true end
  self.events[event] = wanted
end
function Object:UnregisterEvent(event) self.events[event] = nil end
function Object:UnregisterAllEvents() self.events = {} end
function Object:Show() self.shown = true end
function Object:Hide() self.shown = false end
function Object:SetShown(v) self.shown = v and true or false end
function Object:IsShown() return self.shown end
function Object:IsVisible()
  local o = self
  while o do
    if not o.shown then return false end
    o = o.parent
  end
  return true
end
function Object:SetAlpha(a) self.alpha = a end
function Object:GetAlpha() return self.alpha end
function Object:SetText(t) self.text = t end
function Object:GetText() return self.text end
function Object:SetFont(path, size, flags) self.font, self.fontSize, self.flags = path, size, flags; return true end
function Object:GetFont() return self.font, self.fontSize, self.flags end
function Object:GetName() return self.name end
function Object:SetFrameLevel(level) self.level = level end
function Object:GetFrameLevel() return self.level or 1 end
function Object:GetChildren() end
function Object:CreateAnimationGroup() return new(self.world, "animation", self) end
function Object:GetFontString() self.fontString = self.fontString or new(self.world, "fontstring", self); return self.fontString end
function Object:GetVerticalScroll() return 0 end
function Object:SetTextColor(r, g, b, a) self.color = { r, g, b, a } end
function Object:SetWidth(w) self.width = w end
function Object:GetWidth() return self.width or 0 end
function Object:SetHeight(hh) self.height = hh end
function Object:GetHeight() return self.height or 0 end
function Object:SetSize(w, hh) self.width, self.height = w, hh end
function Object:SetJustifyH(value) self.justifyH = value end
function Object:GetJustifyH() return self.justifyH or "CENTER" end
function Object:GetStringWidth() return math.floor(#(self.text or "") * (self.fontSize or 12) / 2) end
function Object:GetUnboundedStringWidth() return self:GetStringWidth() end
function Object:GetStringHeight() return self.fontSize or 12 end
function Object:SetPoint(...) self.point = { ... }; self.world.setPoints = self.world.setPoints + 1 end
function Object:GetPoint() return unpack(self.point or { "CENTER", nil, "CENTER", 0, 0 }) end
function Object:ClearAllPoints() self.point = nil end
function Object:GetLeft() return 100 end
function Object:GetTop() return 500 end
function Object:GetEffectiveScale() return 1 end
function Object:EnableMouse(v) self.mouse = v and true or false end
function Object:SetTexture(t) self.texture = t end
function Object:SetBackdrop(backdrop) self.backdrop = backdrop end
for _, name in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture" }) do
  Object[name] = function(self) self["made" .. name] = self["made" .. name] or self:CreateTexture() return self["made" .. name] end
end
function Object:SetVertexColor(r, g, b, a) self.vertex = { r, g, b, a } end
function Object:SetColorTexture(r, g, b, a) self.colorTexture = { r, g, b, a } end
function Object:SetDesaturated(v) self.desaturated = v and true or false end

function Wow.new(opts)
  opts = opts or {}
  local world = {
    objects = {}, setPoints = 0, timers = {}, tickers = {}, printed = {}, hooks = {},
    bindings = opts.bindings or {}, units = {}, secret = {}, spells = {}, unknown = {},
    helpful = {}, harmful = {}, macros = {},
    cooldowns = {}, outOfRange = {}, noPower = {}, items = {}, inCombat = false,
    equipped = {}, petSpells = {}, itemRangeChecks = 0,
  }
  local env = setmetatable({}, { __index = _G })
  world.env = env
  env._G = env
  -- The game's xpcall passes extra arguments to the function, as LuaJIT's does and plain Lua 5.1's does not.
  env.xpcall = function(fn, handler, ...)
    local args, count = { ... }, select("#", ...)
    return xpcall(function() return fn(unpack(args, 1, count)) end, handler)
  end

  world.templates = {}
  env.CreateFrame = function(kind, name, parent, template)
    world.templates[#world.templates + 1] = { kind = kind, name = name, template = template }
    local o = new(world, kind, parent)
    o.name = name
    -- As in the game, a child frame starts one level above its parent and so draws over it.
    if parent and parent.GetFrameLevel then o.level = parent:GetFrameLevel() + 1 end
    if name then env[name] = o end
    -- The dropdown template creates named children that Ace3 looks up.
    if name and template == "UIDropDownMenuTemplate" then
      for _, part in ipairs({ "Left", "Middle", "Right", "Button", "Text" }) do
        local child = new(world, part == "Text" and "fontstring" or "frame", o)
        child.font, child.fontSize, child.flags = "Fonts\\default.ttf", 10, ""
        env[name .. part] = child
      end
    end
    return o
  end
  env.UIParent = new(world, "frame")
  world.libraryErrors = {}
  env.geterrorhandler = function()
    return function(err) world.libraryErrors[#world.libraryErrors + 1] = tostring(err) end
  end
  env.GameTooltip = new(world, "tooltip", env.UIParent)
  env.PlaySound = function() end
  env.securecallfunction = function(fn, ...) return fn(...) end
  env.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
  env.table = setmetatable({ wipe = env.wipe }, { __index = table })
  env.GetLocale = function() return "enUS" end
  env.C_UIFileAsset = { IsKnownFile = function() return true end }
  env.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
  env.SlashCmdList = {}
  env.print = function(...) world.printed[#world.printed + 1] = table.concat({ ... }, " ") end
  env.C_Timer = {
    After = function(_, fn) world.timers[#world.timers + 1] = fn end,
    NewTicker = function(_, fn)
      local ticker = { fn = fn }
      function ticker:Cancel() self.cancelled = true end
      world.tickers[#world.tickers + 1] = ticker
      return ticker
    end,
  }
  env.hooksecurefunc = function(tbl, name, fn)
    local original = tbl[name]
    tbl[name] = function(...) original(...); fn(...) end
  end
  if not opts.noClicked then
    env.Clicked = {
      IterateActiveBindings = function() return ipairs(world.bindings) end,
      ProcessActiveBindings = function() end,
    }
  end
  env.issecretvalue = function(v) return world.secret[v] == true end
  env.GetTime = function() return 1000 end
  env.UnitName = function() return "Tester" end
  env.GetRealmName = function() return "Realm" end
  env.UnitExists = function(u) return world.units[u] ~= nil end
  local function unit(field)
    return function(a, b)
      local u = world.units[b or a]
      if not u then return false end
      return u[field] or false
    end
  end
  env.UnitIsDeadOrGhost = unit("dead")
  env.UnitIsFriend = unit("friendly")
  env.UnitCanAttack = unit("attackable")
  env.UnitIsVisible = function(u) return world.units[u] ~= nil end
  env.UnitAffectingCombat = function() return world.inCombat end
  env.InCombatLockdown = function() return world.inCombat end
  -- Key bindings: key to action. SetBinding with no action clears the key.
  world.keys, world.savedBindings = {}, 0
  env.GetBindingKey = function(action)
    local out = {}
    for key, bound in pairs(world.keys) do if bound == action then out[#out + 1] = key end end
    table.sort(out)
    return unpack(out)
  end
  env.GetBindingAction = function(key) return world.keys[key] or "" end
  env.SetBinding = function(key, action) world.keys[key] = action; return true end
  env.GetCurrentBindingSet = function() return 1 end
  env.SaveBindings = function() world.savedBindings = world.savedBindings + 1 end
  env.GetShapeshiftForm = function() return world.form or 0 end
  env.GetInventoryItemID = function(_, slot) return world.equipped[slot] end
  env.Enum = { SpellBookSpellBank = { Player = 0, Pet = 1 } }
  local function spellName(id)
    if type(id) == "string" then return id end
    return world.spells[id]
  end
  env.C_Spell = {
    GetSpellName = function(id) return spellName(id) end,
    GetSpellInfo = function(id)
      local name = spellName(id)
      if not name then return nil end
      return { name = name, spellID = type(id) == "number" and id or 9000 + #name, iconID = 42 }
    end,
    RequestLoadSpellData = function() end,
    GetSpellCooldown = function(id)
      return world.cooldowns[id] or { startTime = 0, duration = 0, isEnabled = true, isActive = false, isOnGCD = false }
    end,
    IsSpellUsable = function(id) if world.noPower[id] then return false, true end return true, false end,
    IsSpellInRange = function(id) if world.outOfRange[id] then return false end return true end,
    IsSpellHelpful = function(id) return world.helpful[spellName(id)] == true end,
    IsSpellHarmful = function(id) return world.harmful[spellName(id)] == true end,
  }
  -- Game macros, by name or index.
  env.GetMacroInfo = function(which)
    local macro = world.macros[which]
    if macro then return macro.name, 7, macro.body end
  end
  env.C_SpellBook = {
    IsSpellKnown = function(id, bank)
      if bank == 1 then return world.petSpells[id] == true end
      return not world.unknown[id]
    end,
  }
  env.C_Item = {
    GetItemInfo = function(v) return tostring(v), nil, nil, nil, nil, nil, nil, nil, nil, 7 end,
    GetItemInfoInstant = function(v) if type(v) == "number" or world.items[v] then return 123 end return nil end,
    RequestLoadItemDataByID = function() end,
    IsUsableItem = function(v) if world.noPower[v] then return false, true end return true, false end,
    IsItemInRange = function(v)
      world.itemRangeChecks = world.itemRangeChecks + 1
      return not world.outOfRange[v]
    end,
  }

  function world.load()
    local ns = {}
    for line in io.lines("ClickGrid.toc") do
      line = line:gsub("\r", "")
      if line:match("%.lua$") and not line:match("^#") then
        local chunk = assert(loadfile((line:gsub("\\", "/"))))
        setfenv(chunk, env)
        chunk("ClickGrid", ns)
      end
    end
    world.ns = ns
    return ns
  end

  function world.fire(event, ...)
    for _, o in ipairs(world.objects) do
      local wanted = o.events[event]
      -- A unit event reaches only a frame that asked for that unit.
      if wanted and (wanted == true or wanted[(...)]) and o.scripts.OnEvent then o.scripts.OnEvent(o, event, ...) end
    end
  end

  function world.flush()
    while #world.timers > 0 do
      local pending = world.timers
      world.timers = {}
      for _, fn in ipairs(pending) do fn() end
    end
  end

  function world.login()
    world.load()
    world.fire("ADDON_LOADED", "ClickGrid")
    world.fire("PLAYER_LOGIN")
    world.flush()
    return world.ns
  end

  -- Texts currently visible on screen, mapped to the font string drawing them.
  function world.visible()
    local out = {}
    for _, o in ipairs(world.objects) do
      if o.kind == "fontstring" and not o.isMeasure and o.text and o:IsVisible() then out[o.text] = o end
    end
    return out
  end

  return world
end

Wow.fx = fx
return Wow
