# The game, Clicked and Ace3

- **Secret values** (Forever and Retail): check `issecretvalue` before any use. `ns.Game.read` and `ns.Game.boolean`
  turn a secret into nil. Rules for readiness follow Rotation Master (`Core/action_policy.lua`, `Platform/spells.lua`).
- **Usable is not ready**: `IsSpellUsable` says nothing about cooldowns; combine it with the cooldown reads. `isOnGCD`
  alone is not trustworthy when polled.
- **Corpses**: check death before attackability, because a corpse may not be attackable.
- **Clicked** keeps account-wide bindings (`ClickedDB.global`) apart from profiles; `IterateActiveBindings` gives both.
  It never casts unmodified left or right click away from unit frames, whatever a binding's flags say.
- **Ace3 custom containers**: AceConfigDialog redraws a window of our own after a change made inside it, but not on
  `NotifyChange`. Closing that window from inside one of its own controls breaks the library mid-callback; defer it.
- **Frames**: a child frame draws above its parent's textures and text unless it is given the parent's level.
- **LibSharedMedia** reads the interpreter's real globals (`getfenv(0)`), not a replaced environment.
- WoW's `xpcall` passes extra arguments to the function; plain Lua 5.1's does not.
