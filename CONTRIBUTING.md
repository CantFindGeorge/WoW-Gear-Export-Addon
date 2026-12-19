# CONTRIBUTING.md

Handoff notes for Gear Export. This file holds everything learned so far: in-game test results, decisions and the reasons for them, and the roadmap. Read CLAUDE.md for working rules.

**Status:** Version 1.1.0 complete and fully tested in game (2026-12-18). Ready to publish. See section 5.

---

## 1. Project basics

- **Goal:** a WoW Forever addon that exports the character's gear (with all stats), level, character stats and professions as plain text, so it can be pasted into a Claude chat for gear upgrade advice.
- **Game:** World of Warcraft: Forever (Blizzard's "Classic Plus"; launched November 4, 2026). Classic-style game, but it runs on the **modern WoW addon API** with Midnight addon restrictions.
- **Interface version:** `16001` (confirmed in game with `/run print((select(4, GetBuildInfo())))`).
- **Player platform:** Windows.
- **Install path:** `World of Warcraft\_forever_\Interface\AddOns\GearExport\` (the `.toc` must sit directly inside `GearExport`). Close WoW fully after adding a new addon; `/reload` may not pick it up.
- **Saved data:** `World of Warcraft\_forever_\WTF\Account\<ACCOUNT>\SavedVariables\GearExport.lua` (only stores the minimap button angle and hidden state).

### Repo layout

```
README.md
CONTRIBUTING.md
CLAUDE.md
CURSEFORGE.md                 (to be created before publishing)
art/                          (not shipped with the addon)
  GearExport-curseforge-avatar-400.png
  GearExport-curseforge-avatar-400-dark-background.png
  make_icons.py               (rebuilds all logo files; needs the Cinzel font)
  GearExport-logo.svg
  GearExport-logo-512.png
  GearExport-logo-512-dark-background.png
  GearExport-logo-256.png
  icon-64-preview.png
GearExport/                   (this folder is what gets installed / uploaded)
  GearExport.toc
  GearExport.lua
  icon.tga
  logo.tga                    (512x512 RGBA; reserved for semi-transparent window background)
```

---

## 2. In-game API test results

### Test 1 (run)

```
/run print(C_TooltipInfo~=nil, GetSkillLineInfo~=nil, GetProfessions~=nil, GetHitModifier~=nil, GetCombatRatingBonus~=nil, GetSpellBonusDamage~=nil)
```

Result: `true false true true true true`

| API | Exists | What it means |
|---|---|---|
| `C_TooltipInfo` | true | Gear tooltips are read with the modern `C_TooltipInfo.GetInventoryItem`. The legacy hidden-tooltip scan is a fallback only. |
| `GetSkillLineInfo` | **false** | The Classic skill list API is gone. Professions must use `GetProfessions` / `GetProfessionInfo`. Classic code path was removed in 1.0.0. |
| `GetProfessions` | true | Used for professions. **Confirmed working:** returns both primaries plus Cooking, Fishing and First Aid (First Aid is the 6th return value and does appear). |
| `GetHitModifier` | true | Returns hit from non-rating sources (talents, effects). Labeled "Hit Bonus (non-rating)". In the real export it returned 3.00% for a rogue with points in Precision. It did **not** appear to include the 0.4% from the hit rating ring. |
| `GetCombatRatingBonus` | true | Forever uses the modern combat rating system. **Confirmed by player:** Forever gear has hit rating. In the export, a ring with "Improves your chance to hit by 0.4%" reported as Hit Rating 4 (+0.40%), so 10 rating = 1% at level 34 (may scale by level). |
| `GetSpellBonusDamage` | true | Spell damage per school works. |

### Test 2: talents (RUN 2026-12-18)

```
/run print(GetNumTalentTabs~=nil, GetTalentInfo~=nil, C_ClassTalents~=nil, C_Traits~=nil)
```

Result: `false false true true`

| API | Exists | What it means |
|---|---|---|
| `GetNumTalentTabs` | false | Classic three-tree talent API is gone. |
| `GetTalentInfo` | false | Classic talent API is gone. |
| `C_ClassTalents` | true | Modern Dragonflight-style talent system present. `GetActiveConfigID()` returns a valid config ID (3839935). |
| `C_Traits` | true | Table exists, but `C_Traits.GetConfig` is nil - the traversal functions are absent or restricted. |

Follow-up test run: `/run local c=C_Traits.GetConfig(3839935) ...` errored with "attempt to call a nil value". Tree node traversal is not available. **Conclusion: talents section is not buildable in v1.1.0. Skipped; revisit in a future version.**

### UnitStat behavior in Forever (confirmed 2026-12-18)

`UnitStat` returns `base, total, posBuff, negBuff`. In Forever, the first return value (`base`) equals the effective total - it is **not** the racial/level base. Do not use it. Compute the racial/level base as `total - (posBuff + negBuff)`. Unbuffed stat = `(total - posBuff - negBuff) + gearSum`, where `gearSum` is the sum of flat stat bonuses parsed from the equipped item tooltips.

### Test 3: clipboard (RUN 2026-12-18)

```
/run CopyToClipboard("test")
```

Result: `ADDON_ACTION_FORBIDDEN` - `CopyToClipboard` is a protected function. Direct copy is not possible.

**Decided fallback:** Select All button highlights the text. `OnKeyDown` + `IsControlKeyDown()` detects Ctrl+C, shows "Copied!" in the status line for 2 seconds. Window stays open.

---

## 3. Decisions so far (and why)

1. **No .txt file export.** WoW addons cannot write arbitrary files. The only route is SavedVariables, which is written on `/reload` or logout and is a Lua file, not plain text. A converter script was offered and declined. **Decision:** copy window only.
2. **No direct clipboard access (confirmed blocked).** `CopyToClipboard` is a protected function (Test 3, 2026-12-18). Fallback: Select All button highlights text; `OnKeyDown` + `IsControlKeyDown()` detects Ctrl+C, shows "Copied!" for 2 seconds. Window stays open.
3. **Character limit is not a concern.** A full export is about 4,000 to 8,000 characters. The edit box uses `SetMaxLetters(0)` (no limit). Claude chats accept far more; very long pastes become an attachment, which is fine.
4. **Modern API first, Classic only as fallback.** Learned the hard way: v1.0.0 was first written Classic-first, which was the wrong assumption for Forever.
5. **Everything wrapped in `Safe()`** (pcall). Missing or restricted APIs skip a line instead of erroring.
6. **Export is blocked in combat** (`InCombatLockdown()`), because Midnight restrictions hide some values during combat.
7. **Ratings shown separately** in a "Ratings from gear" block, only when above zero.
8. **Tooltip noise filtered:** durability, soulbound / binds lines, sell price, `<...>` hint lines, item level line, Unique.
9. **No external libraries.** Minimap button is hand-built (draggable around the minimap edge, angle saved in `GearExportDB.minimapAngle`).
10. **Slash command:** `/gearexport` toggles the window; `/gearexport minimap` hides/shows the minimap button.
11. **Custom logo, not Blizzard art.** Original artwork works for both the game and CurseForge.
12. **Prompt and export are copied as two separate messages**, so no AI chat hits a message size limit.
13. **Prompt options live in a three-tab window**, saved per character in `GearExportCharDB`.
14. **AH budget is a percent of current gold, per upgrade**, in six tiers from Zero to Splurge.
15. **Game version in the prompt is read at runtime** via `GetBuildInfo()`; only the `.toc` Interface line needs a manual edit on patch day.
16. **License: All Rights Reserved** for now (mostly personal use); may switch to an open license later.
17. **The addon says it was vibe coded with Claude** in the README and CurseForge description (player's choice; CurseForge did not require it as of December 2026).
18. **Support link points to the GitHub repo** for bug reports and feature ideas.

---

## 4. Post-v1.1.0 roadmap

### Minimap button icon positioning

The GE shield icon appears top-left aligned inside the round minimap button border instead of centered. `SetPoint("CENTER")` is set on the icon but is not taking effect. Investigate the icon frame anchor and size (currently 20x20) to get the shield properly centered and sized within the circular border.

### Semi-transparent window background

A 512x512 `logo.tga` exists in the addon folder for use as a faint background watermark behind the export text. The texture at `BACKGROUND` sublevel -7 renders beneath the backdrop `bgFile` tile and is invisible. Fix is changing the layer to `ARTWORK`; needs in-game testing to confirm no visual conflict before shipping.

### Talents section (blocked on API)

`C_ClassTalents.GetActiveConfigID()` returns a valid config ID but `C_Traits.GetConfig` is nil - tree traversal is unavailable (Test 2, 2026-12-18). Revisit when Blizzard expands the trait API. Would let the AI distinguish talent stat bonuses from buff stat bonuses, and give better weapon/spec-specific advice.

---

## 5. Next steps

1. [ ] **Later:** publish to CurseForge. Everything needed (checklist, ready-to-paste text, zip steps, upload fields, changelog) is in **CURSEFORGE.md**.

## 6. Known risks

- Midnight addon restrictions may hide more values than expected (so far only combat is guarded).
- English client only; tooltip parsing depends on English text.
- Forever is new and patches may rename APIs. Re-run Test 1 if something breaks after a patch.
- **Semi-transparent logo background not working.** Placing a texture at BACKGROUND sublevel -7 on the main frame renders it beneath the backdrop's bgFile tile, making it invisible. Fix: switch to ARTWORK layer (1-line change), but needs in-game testing to confirm it doesn't conflict with other visible elements. Removed for now; revisit post-v1.1.0.
- **Set bonus gray-color check not yet validated.** `SumGearStats()` skips tooltip lines where `leftColor` is gray to avoid counting inactive set bonus stats. The test character (level 34 rogue) has no set items, so this path has never run. When a character with an active set bonus is available: equip two or more pieces, run the export, verify the unbuffed primary stats are correct. Then break the set (remove one piece), re-export, and confirm any flat stat from the set bonus drops from the unbuffed total.
