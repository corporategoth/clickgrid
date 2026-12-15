-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local h = require("tests.helpers")
local C = h.load("Core/Castable.lua").Castable

local function opts(over)
  local o = { enabled = true, cooldown = true, resource = true, range = true, conditions = true }
  for k, v in pairs(over or {}) do o[k] = v end
  return o
end

test("off never dims", function()
  h.eq(C.dimmed({ onCooldown = true, outOfRange = true, noResource = true, unusable = true }, opts{ enabled = false }), false)
end)

test("each reason dims only when its toggle is on", function()
  for fact, toggle in pairs({ onCooldown = "cooldown", noResource = "resource", outOfRange = "range",
                              unusable = "conditions", conditionBlocked = "conditions" }) do
    h.eq(C.dimmed({ [fact] = true }, opts()), true)
    h.eq(C.dimmed({ [fact] = true }, opts{ [toggle] = false }), false)
  end
end)

test("nil facts never dim", function() h.eq(C.dimmed({}, opts()), false) end)

test("range unit table", function()
  local friend, foe, none = { exists = true, friendly = true }, { exists = true, friendly = false }, { exists = false }
  for _, line in ipairs({ "friend", "friendDead" }) do
    h.eq(C.rangeUnit(line, friend, foe), "mouseover")
    h.eq(C.rangeUnit(line, foe, friend), "target")
    h.eq(C.rangeUnit(line, none, foe), nil)
    h.eq(C.rangeUnit(line, { exists = true }, none), nil)
  end
  for _, line in ipairs({ "enemy", "enemyDead", "global" }) do
    h.eq(C.rangeUnit(line, friend, foe), "target")
    h.eq(C.rangeUnit(line, foe, none), nil)
  end
  h.eq(C.rangeUnit("either", friend, foe), "target")
  h.eq(C.rangeUnit("either", foe, none), nil)
  h.eq(C.rangeUnit("special", friend, foe), nil)
end)

-- Cooldown readiness, following Rotation Master. A record holds only readable fields.
local function times(start, duration, enabled) return { start = start, duration = duration, enabled = enabled ~= false } end
local function flags(active, onGCD, enabled) return { enabled = enabled ~= false, active = active, onGCD = onGCD } end

test("readable times", function()
  h.eq(C.ready(times(0, 0), nil, 100), true)
  h.eq(C.ready(times(90, 5), nil, 100), true)
  h.eq(C.ready(times(99, 10), times(0, 0), 100), false)
  h.eq(C.ready(times(99.5, 1.5), times(99.5, 1.5), 100), true) -- only the global cooldown
  h.eq(C.ready(times(95, 5.5), times(99.5, 1.5), 100), true)   -- ends inside the global cooldown
  h.eq(C.ready(times(99, 10, false), nil, 100), false)
end)

test("hidden times use the flags", function()
  local running, idle = flags(true), flags(false)
  h.eq(C.ready(flags(false), idle, 100), true)
  h.eq(C.ready(flags(true, false), running, 100), false)
  h.eq(C.ready(flags(true, true), running, 100), true)
  -- isOnGCD is not trusted unless a global cooldown is really running
  h.eq(C.ready(flags(true, true), idle, 100), false)
  h.eq(C.ready(flags(true, nil), running, 100), nil)
  h.eq(C.ready(flags(true, true), nil, 100), nil)
  h.eq(C.ready(flags(false, nil, false), idle, 100), false)
end)

test("unreadable cooldown decides nothing", function()
  h.eq(C.ready(nil, nil, 100), nil)
  h.eq(C.ready({}, nil, 100), nil)
end)

test("conditions", function()
  local world = { inCombat = true, petOut = false, form = 2 }
  h.eq(C.blocked({ combat = false }, world), true)
  h.eq(C.blocked({ combat = true }, world), false)
  h.eq(C.blocked(nil, world), false)
  local function load(over) return { binding = { load = over } } end
  h.eq(C.blocked(load({ pet = { selected = true, value = true } }), world), true)
  h.eq(C.blocked(load({ form = { selected = 1, single = 3 } }), world), false) -- stored forms are one-based
  h.eq(C.blocked(load({ form = { selected = 1, single = 1 } }), world), true)
  h.eq(C.blocked(load({ form = { selected = 2, multiple = { 1, 3 } } }), world), false)
  h.eq(C.blocked(load({ form = { selected = 0, single = 1 } }), world), false)
  h.eq(C.blocked({ combat = false }, {}), false)
end)

test("a negated form blocks the listed forms instead", function()
  local function load(single) return { binding = { load = { form = { selected = 1, single = single, negated = true } } } } end
  h.eq(C.blocked(load(3), { form = 2 }), true)
  h.eq(C.blocked(load(1), { form = 2 }), false)
end)
