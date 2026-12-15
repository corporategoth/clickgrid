-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.
-- Decides whether a cast should be dimmed. The cooldown rules follow Rotation Master (Platform/spells.lua,
-- IsSpellReady and flagReadiness). No game calls: callers pass only values the game allowed them to read.
local _, ns = ...
local Castable = {}
ns.Castable = Castable

local FRIENDLY = { friend = true, friendDead = true }
local TARGETED = { enemy = true, enemyDead = true, either = true, global = true }

function Castable.rangeUnit(line, mouseover, target)
  if FRIENDLY[line] then
    if mouseover.exists and mouseover.friendly == true then return "mouseover" end
    if target.exists and target.friendly == true then return "target" end
  elseif TARGETED[line] and target.exists then
    return "target"
  end
  return nil
end

function Castable.dimmed(facts, opts)
  if not opts.enabled then return false end
  return (opts.cooldown and facts.onCooldown == true)
      or (opts.resource and facts.noResource == true)
      or (opts.range and facts.outOfRange == true)
      or (opts.conditions and (facts.unusable == true or facts.conditionBlocked == true))
      or false
end

local function hasTimes(record)
  return record.start ~= nil and record.duration ~= nil
end

local function gcdRunning(gcd, now)
  if not gcd then return nil end
  if hasTimes(gcd) then return gcd.enabled == true and gcd.duration > 0 and gcd.start + gcd.duration > now end
  if gcd.active == nil then return nil end
  return gcd.enabled == true and gcd.active
end

-- true: ready (the global cooldown alone does not count). false: on cooldown. nil: cannot tell.
-- record = { enabled, start?, duration?, active?, onGCD? }
function Castable.ready(record, gcd, now)
  if not record or record.enabled == nil then return nil end
  if hasTimes(record) then
    if not record.enabled then return false end
    local expires = record.start + record.duration
    if record.duration == 0 or expires <= now then return true end
    if not gcd then return nil end
    if hasTimes(gcd) then
      if not gcd.enabled or gcd.duration == 0 then return false end
      local gcdExpires = gcd.start + gcd.duration
      return gcdExpires > now and expires <= gcdExpires + 0.001
    end
    if gcd.active ~= nil and (not gcd.enabled or not gcd.active) then return false end
    return nil
  end

  if not record.enabled then return false end
  if record.active == nil then return nil end
  if not record.active then return true end
  if record.onGCD == false then return false end
  -- isOnGCD is only trustworthy at some events, so a global cooldown must really be running.
  local running = gcdRunning(gcd, now)
  if running == false then return false end
  if running == true and record.onGCD == true then return true end
  return nil
end

local function formAllowed(form, current)
  local wanted = {}
  if form.selected == 1 then wanted[1] = form.single
  elseif form.selected == 2 then wanted = form.multiple or {}
  end
  if #wanted == 0 then return true end
  for _, stored in ipairs(wanted) do
    if stored - 1 == current then return true end
  end
  return false
end

-- when = { combat?, binding? }; world = { inCombat?, petOut?, form? }
function Castable.blocked(when, world)
  if not when then return false end
  if when.combat ~= nil and world.inCombat ~= nil and when.combat ~= world.inCombat then return true end
  local load = when.binding and when.binding.load
  if not load then return false end
  local pet = load.pet
  if pet and pet.selected and pet.selected ~= 0 and world.petOut ~= nil and (pet.value == true) ~= world.petOut then
    return true
  end
  local form = load.form
  if form and world.form ~= nil and (form.selected == 1 or form.selected == 2) then
    local allowed = formAllowed(form, world.form)
    -- A negated condition ("not in these forms") turns the answer around.
    if form.negated then return allowed end
    return not allowed
  end
  return false
end
