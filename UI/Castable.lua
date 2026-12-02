-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.
-- Reads whether a cast can be used right now and dims it. The reads follow Rotation Master: Core/action_policy.lua
-- (buildReadiness), Platform:IsSpellUsable and Platform/spells.lua (IsSpellReady). A value the game hides is
-- nil, and nil never dims. Cooldown times are used only when the game lets us read them.
local _, ns = ...
local Dimmer = {}
ns.Dimmer = Dimmer

local GCD_SPELLS = { 61304, 29515 }
local EVENTS = {
  "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_USABLE", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
  "UPDATE_SHAPESHIFT_FORM", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "BAG_UPDATE_COOLDOWN",
}
local UNIT_EVENTS = { UNIT_POWER_UPDATE = "player", UNIT_PET = "player" }

local enabled, ticker, frame, queued
local memo, units, world, options = {}, {}, {}, nil
-- Reused for every cast on every pass, so that the ticker makes little garbage.
local facts, keys = {}, setmetatable({}, { __mode = "k" })

local function number(value)
  value = ns.Game.read(value)
  if type(value) == "number" then return value end
  return nil
end

local function cooldownRecord(spell)
  local info = ns.Game.call(C_Spell and C_Spell.GetSpellCooldown, spell)
  if type(info) ~= "table" then return nil end
  local active = ns.Game.boolean(info.isActive)
  return {
    enabled = ns.Game.boolean(info.isEnabled), start = number(info.startTime), duration = number(info.duration),
    active = active, onGCD = ns.Game.boolean(info.isOnGCD),
  }
end

local function globalCooldown()
  for _, id in ipairs(GCD_SPELLS) do
    local record = cooldownRecord(id)
    if record then return record end
  end
  return nil
end

local function spellFacts(id)
  local facts = {}
  local ready = ns.Castable.ready(cooldownRecord(id), world.gcd, GetTime())
  if ready == false then facts.onCooldown = true end
  local usable, lacking = ns.Game.call((C_Spell and C_Spell.IsSpellUsable) or IsUsableSpell, id)
  usable, lacking = ns.Game.boolean(usable), ns.Game.boolean(lacking)
  if lacking then facts.noResource = true
  elseif usable == false then facts.unusable = true end
  return facts
end

local function itemFacts(value)
  local facts = {}
  local input = ns.Game.itemInput(value)
  if not input then return facts end
  local usable, lacking = ns.Game.call(C_Item and C_Item.IsUsableItem, input)
  usable, lacking = ns.Game.boolean(usable), ns.Game.boolean(lacking)
  if lacking then facts.noResource = true
  elseif usable == false then facts.unusable = true end
  local id = type(input) == "number" and input or ns.Game.call(C_Item and C_Item.GetItemInfoInstant, input)
  if id and C_Container and C_Container.GetItemCooldown then
    local start, duration = ns.Game.call(C_Container.GetItemCooldown, id)
    start, duration = number(start), number(duration)
    -- 1.5 seconds or less is the global cooldown.
    if start and duration and duration > 1.5 and start + duration > GetTime() then facts.onCooldown = true end
  end
  return facts
end

local function inRange(ref, unit)
  if ref.type == "spell" then
    return ns.Game.boolean((ns.Game.call((C_Spell and C_Spell.IsSpellInRange) or IsSpellInRange, ref.id, unit)))
  end
  -- Item range checks are protected during combat on current clients.
  if world.inCombat ~= false then return nil end
  return ns.Game.boolean((ns.Game.call(C_Item and C_Item.IsItemInRange, ns.Game.itemInput(ref.id), unit)))
end

local function predicate(run, kind)
  if kind == "special" then return false end
  for k in pairs(facts) do facts[k] = nil end
  local ref = run.ref
  if ref then
    local key = keys[ref]
    if not key then
      key = ref.type .. ":" .. tostring(ref.id)
      keys[ref] = key
    end
    local cached = memo[key]
    if not cached then
      cached = ref.type == "item" and itemFacts(ref.id) or spellFacts(ref.id)
      memo[key] = cached
    end
    for k, v in pairs(cached) do facts[k] = v end
    local unit = ns.Castable.rangeUnit(kind, units.mouseover, units.target)
    if unit and options.range and inRange(ref, unit) == false then facts.outOfRange = true end
  end
  if ns.Castable.blocked(run.when, world) then facts.conditionBlocked = true end
  return ns.Castable.dimmed(facts, options)
end

function Dimmer.update()
  queued = false
  if not enabled then return end
  for k in pairs(memo) do memo[k] = nil end
  units = { mouseover = ns.Game.unit("mouseover"), target = ns.Game.unit("target") }
  local inCombat = ns.Game.boolean(ns.Game.call(UnitAffectingCombat, "player"))
  local petOut = ns.Game.boolean(ns.Game.call(UnitIsVisible, "pet"))
  world = {
    inCombat = inCombat, petOut = petOut, form = number((ns.Game.call(GetShapeshiftForm))), gcd = globalCooldown(),
  }
  ns.Grid.setRunDim(predicate)
end

local function queue()
  if queued then return end
  queued = true
  C_Timer.After(0, Dimmer.update)
end

-- Called after every rebuild. With the option off, or the grid hidden, nothing is registered or polled.
function Dimmer.apply(settings)
  options = settings.dimUnusable
  local wanted = options.enabled and ns.Grid.visible()
  if wanted and not enabled then
    enabled = true
    frame = frame or CreateFrame("Frame")
    frame:SetScript("OnEvent", queue)
    for _, event in ipairs(EVENTS) do frame:RegisterEvent(event) end
    for event, unit in pairs(UNIT_EVENTS) do frame:RegisterUnitEvent(event, unit) end
    ticker = C_Timer.NewTicker(0.2, Dimmer.update)
  elseif not wanted and enabled then
    enabled = false
    frame:UnregisterAllEvents()
    ticker:Cancel()
    ticker = nil
    ns.Grid.setRunDim(nil)
  end
  if enabled then Dimmer.update() end
end
