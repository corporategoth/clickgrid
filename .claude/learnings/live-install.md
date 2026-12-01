# The live install

`tools/link.sh <AddOns folder>` links this folder into the game, so the checked-out working tree is what runs.

- A `/reload` re-reads changed files. A **new** file (Lua or image, or a new TOC line) needs a full game restart.
- Saved variables are written when the game logs out or reloads, by the code that was loaded, before new code reads
  them. The file on disk can therefore lag behind what the player is looking at.
- Never edit saved variables while the game runs: it overwrites them.
- In a linked folder the TOC shows `@project-version@` as the version; the packager fills it in.
- To see what the game would draw without the game, load the player's saved bindings and settings into
  `tests/wow.lua` from a scratch script. It cannot show real text measurement, scale or frame behavior. Load
  Clicked's account-wide bindings as well as the character's profile: they are stored apart.
