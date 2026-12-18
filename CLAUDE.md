# CLAUDE.md

Working rules for any Claude session on this project. Read this file and PROGRESS.md before doing anything else. CURSEFORGE.md covers publishing.

## How to work with me

1. **Plan first.** Before doing anything, make sure we have a solid plan and are on the same page. If the task or the intent of a prompt is unclear, stop and ask clarifying questions. Talk through the changes you want to make before making them.
2. **Pause before edits.** Always pause before editing files in case something needs confirmation or could be a bug or issue. Flag it first; edit after I confirm.
3. **No em dashes or en dashes in copy text.** This includes the HTML entities `&mdash;` and `&ndash;`. Use a regular hyphen (-) or a semicolon (;) instead. A semicolon is always the preferred punctuation. This applies to code comments, in-game strings, docs and chat replies.
4. **No git commits.** Do not commit or push anything. I handle all commits manually.
5. **Emojis** (if any) must be the plain native character. Never Unicode escape sequences, code points or HTML entities.

## Project rules

1. **This is a WoW Forever addon.** WoW Forever runs on the modern WoW addon API (with Midnight addon restrictions), not the Classic API, even though the game itself is Classic-style. Interface version is `16001`. Do not assume a Classic or Retail API exists; check PROGRESS.md for what has been confirmed in game.
2. **Verify APIs in game before relying on them.** When a feature depends on an API we have not confirmed, give me a one-line `/run print(...)` test to run in game first, then record the result in PROGRESS.md.
3. **Fail soft.** Wrap every game API call in the `Safe()` helper so a missing or restricted function skips one line of output instead of throwing a Lua error.
4. **Stay self-contained.** No external libraries (no LibStub, LibDBIcon, Ace3). The addon is two files: `GearExport.toc` and `GearExport.lua`.
5. **English client only** for now; tooltip parsing relies on English text.
6. **Check syntax** with `luac5.1 -p GearExport/GearExport.lua` (or `luac -p`) after edits when Lua is available.
7. **Keep PROGRESS.md current.** At the end of each session, update it with test results, decisions and what changed.
