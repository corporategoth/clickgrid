-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local fx = {}

fx.PALADIN = '/run RM_Announce("REZ", "mouseover", "Ancestral Spirit")\n' ..
  '/cast [@mouseover,help,nodead]Flash of Light;[@mouseover,help,dead,nocombat]Redemption; ' ..
  '[@mouseover,harm,dead,nocombat]Cannibalize; [@mouseover,harm,nodead]Holy Strike\n' ..
  '/click [@mouseover,help,nodead] RM_Bandages_mouseover'

local nextUid = 0

-- Builds a binding in Clicked's saved shape.
function fx.binding(opts)
  nextUid = nextUid + 1
  local frame = opts.frame or nil
  return {
    uid = opts.uid or nextUid,
    actionType = opts.type or "SPELL",
    keybind = opts.keybind,
    action = {
      spellValue = opts.spell or "", auraName = opts.aura or "", itemValue = opts.item or "", macroValue = opts.macro or "",
      macroName = opts.macroName or "Run custom macro", macroIcon = opts.macroIcon or 134400,
      executionOrder = opts.order or 1,
    },
    targets = {
      hovercastEnabled = frame ~= nil,
      hovercast = { hostility = frame and frame[1] or "ANY", vitals = frame and frame[2] or "ANY" },
      regularEnabled = opts.global or false,
      regular = { { unit = "DEFAULT", hostility = "ANY", vitals = "ANY" } },
    },
    load = { combat = { selected = false, value = true }, pet = { selected = false, value = true } },
  }
end

return fx
