-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local h = require("tests.helpers")
local Config = h.load("Core/Config.lua").Config

test("defaults", function()
  local d = Config.defaults()
  h.eq({ d.layout.mode, d.unlearned, d.castDisplay, d.headers.row, d.dimUnusable.enabled, d.dropEmpty, d.locked },
       { "full", "hide", "name", "words", false, true, false })
  h.eq(d.styles.kinds.friend.color, { 0.1, 1, 0.1, 1 })
  h.eq(d.styles.default.size, 16)
end)

test("init fills gaps and keeps values including false", function()
  local db = Config.init({ shared = { locked = true, dropEmpty = false, layout = { manualWidths = { ALT = 90 } },
                                      styles = { kinds = { friend = { color = false } } } } }, "A")
  local s = Config.get(db, "A")
  h.eq({ s.locked, s.dropEmpty, s.layout.manualWidths.ALT, s.layout.mode }, { true, false, 90, "full" })
  h.eq(s.styles.kinds.friend.color, false)
  h.eq(s.styles.kinds.enemy.color, { 1, 0.1, 0.1, 1 })
  h.eq(db.chars.A.useShared, true)
  h.eq({ s.labels, db.chars.A.overrides }, { {} })
end)

test("switching to own copies shared and later edits do not leak", function()
  local db = Config.init(Config.init({}, "A"), "B")
  Config.setUseShared(db, "A", false)
  Config.get(db, "A").layout.padding = 99
  h.eq(Config.get(db, "B").layout.padding, 4)
  Config.setUseShared(db, "A", true)
  h.eq(Config.get(db, "A").layout.padding, 4)
  Config.setUseShared(db, "A", false)
  h.eq(Config.get(db, "A").layout.padding, 99)
end)

test("copyFrom is deep, works from shared or own, and takes the labels", function()
  local db = Config.init(Config.init(Config.init({}, "A"), "B"), "C")
  db.chars.B.own = nil
  Config.setUseShared(db, "B", false)
  Config.get(db, "B").labels = { y = { text = "theirs" } }
  Config.setUseShared(db, "B", false)
  Config.get(db, "B").layout.gap = 50
  Config.copyFrom(db, "A", "B")
  h.eq({ db.chars.A.useShared, Config.get(db, "A").layout.gap }, { false, 50 })
  Config.get(db, "A").layout.gap = 1
  h.eq(Config.get(db, "B").layout.gap, 50)
  h.eq(Config.get(db, "A").labels, { y = { text = "theirs" } })
  Config.copyFrom(db, "A", "C")
  h.eq(Config.get(db, "A").layout.gap, 8)
end)

test("otherCharacters excludes self and sorts", function()
  local db = Config.init(Config.init(Config.init({}, "b"), "c"), "a")
  h.eq(Config.otherCharacters(db, "b"), { "a", "c" })
end)

-- The first build with this setting switched it on without being asked.
test("right-click is switched off once for settings from before, and a later choice is kept", function()
  local db = Config.init({ shared = { rightClick = "unlocked" },
    chars = { B = { useShared = false, overrides = {}, own = { rightClick = "unlocked" } } } }, "A")
  h.eq({ db.shared.rightClick, db.chars.B.own.rightClick }, { "off", "off" })
  db.shared.rightClick = "unlocked"
  Config.init(db, "A")
  h.eq(db.shared.rightClick, "unlocked")
end)

test("the grid shows always, only in combat or only out of it, and a window or edit mode keeps it in view", function()
  local function when(showWhen, inCombat, forced, shown)
    return Config.visible({ shown = shown ~= false, showWhen = showWhen }, inCombat, forced)
  end
  h.eq(Config.defaults().showWhen, "always")
  h.eq({ when("always", true), when("always", false), when(nil, true) }, { true, true, true })
  h.eq({ when("combat", true), when("combat", false) }, { true, false })
  h.eq({ when("nocombat", true), when("nocombat", false) }, { false, true })
  h.eq({ when("combat", false, true), when("nocombat", true, true) }, { true, true })
  h.eq({ when("always", false, true, false), when("combat", true, true, false) }, { false, false })
  h.eq(when("nonsense", true), true)
end)

-- Labels were once kept for each character apart from the settings, and briefly for all characters beside them.
test("labels kept apart from the settings move into the settings in use", function()
  local function old(text) return { text = text } end
  local db = Config.init({ version = 2,
    overrides = { ["2||global"] = old("account"), ["1||friend"] = old("account loses") },
    chars = {
      Me = { useShared = true, overrides = { ["1||friend"] = old("mine") } },
      Alt = { useShared = true, overrides = { ["1||friend"] = old("alt loses"), ["3||enemy"] = old("alt") } },
      Own = { useShared = false, own = {}, overrides = { ["4||friend"] = old("own") } },
    } }, "Me")
  h.eq(Config.get(db, "Me").labels,
    { ["1||friend"] = old("mine"), ["3||enemy"] = old("alt"), ["2||global"] = old("account") })
  h.eq(Config.get(db, "Own").labels,
    { ["4||friend"] = old("own"), ["2||global"] = old("account"), ["1||friend"] = old("account loses") })
  h.eq({ db.version, db.overrides, db.chars.Me.overrides, db.chars.Alt.overrides }, { 3 })
  -- What lost its place is kept.
  h.eq(db.damaged["labels.Alt.1||friend"], old("alt loses"))
  -- Once moved, a deleted label stays deleted.
  Config.get(db, "Me").labels["1||friend"] = nil
  Config.init(db, "Alt")
  h.eq(Config.get(db, "Alt").labels["1||friend"], nil)
end)
