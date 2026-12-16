-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- ClickGrid as the game runs it: its own TOC, its real libraries, on the Forever API surface (WoW Addon Tester).
local spec = require("wow-addon-tester")

local function bind(key, spell, ...)
  local sets = {}
  for _, name in ipairs({ ... }) do sets[name] = true end
  return { key = key, type = "spell", spell = spell, sets = sets }
end

local function started(bindings, saved)
  local wow = spec.client{ edition = "forever" }
  wow:add_spell{ name = "Healing Wave", helpful = true }
  wow:add_spell{ name = "Lightning Bolt", harmful = true }
  wow:add_spell{ name = "Chain Heal", helpful = true }
  wow:global("Clique", { db = { profile = { bindings = bindings or {
    bind("BUTTON1", "Healing Wave", "default"), bind("BUTTON3", "Chain Heal", "default"),
    bind("BUTTON2", "Lightning Bolt", "default") } } }, RegisterMessage = function() end })
  local addon = wow:load_addon(".", { name = "ClickGrid", saved = saved })
  wow:login()
  return wow, addon.namespace
end

local function shows(wow, text)
  for _, found in ipairs(wow:texts()) do
    if found == text then return true end
  end
  return false
end

describe("ClickGrid in a fake Forever client", function()
  it("loads from its TOC and draws what is bound", function()
    local wow = started()
    expect(wow:texts()):to_contain("Healing Wave")
    expect(wow:texts()):to_contain("Chain Heal")
    expect(wow.printed):to_equal({})
  end)

  it("shows the enemy line only with an enemy targeted", function()
    local wow = started()
    expect(shows(wow, "Lightning Bolt")):to_be_false()
    wow.units.target = { name = "Hogger", attackable = true }
    wow:fire("PLAYER_TARGET_CHANGED")
    expect(shows(wow, "Lightning Bolt")):to_be_true()
  end)

  it("leaves the target line blank when the game hides the answer", function()
    local wow = started()
    wow:stub("UnitCanAttack", function() return wow:secret(true) end)
    wow.units.target = { name = "Boss" }
    wow:fire("PLAYER_TARGET_CHANGED")
    expect(shows(wow, "Lightning Bolt")):to_be_false()
  end)

  it("keeps the cells of a column aligned", function()
    local wow = started()
    local left = {}
    for _, text in ipairs({ "Healing Wave", "Chain Heal" }) do left[#left + 1] = wow:find({ text = text }):GetLeft() end
    expect(left[1] > 0):to_be_true()
    expect(left[1]):to_be(left[2])
  end)

  it("shows and hides with combat when asked to", function()
    local wow = started()
    wow:slash("/clickgrid")
    wow:click("Only in combat")
    wow:flush()
    wow.env.ClickGridOptions:Hide()
    wow:flush()
    expect(shows(wow, "Healing Wave")):to_be_false()
    wow:combat(true)
    expect(shows(wow, "Healing Wave")):to_be_true()
    wow:combat(false)
    expect(shows(wow, "Healing Wave")):to_be_false()
  end)

  it("draws every settings tab without an error", function()
    local wow = started()
    wow:slash("/clickgrid")
    wow:flush()
    -- Each tab shows something only it has, so a click that does nothing cannot pass.
    for _, page in ipairs({ { "Layout", "Edit order on the grid" }, { "Appearance", "Change the text of" },
        { "Names & labels", "Ignore dimming" }, { "General", "Enable the grid" } }) do
      wow:click(page[1])
      wow:flush()
      expect(wow:texts()):to_contain(page[2])
    end
  end)

  it("keeps settings across a logout", function()
    local wow = started()
    wow:slash("/clickgrid hide")
    local saved = wow:logout().ClickGridDB
    local again = started(nil, { ClickGridDB = saved })
    expect(shows(again, "Healing Wave")):to_be_false()
  end)

  it("binds the show/hide key through the game, and not in combat", function()
    local wow, ns = started()
    ns.Hotkey.set("F9")
    expect(wow.keys.F9):to_be("CLICKGRID_TOGGLE")
    wow:combat(true)
    ns.Hotkey.set("")
    expect(wow.keys.F9):to_be("CLICKGRID_TOGGLE")
    expect(wow.blocked):to_equal({})
  end)
end)
