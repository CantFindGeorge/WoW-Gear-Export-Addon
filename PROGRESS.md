# PROGRESS.md

Handoff notes for Gear Export. This file holds everything learned so far: in-game test results, decisions and the reasons for them, bugs found, and the detailed plan for the next version. Read CLAUDE.md for working rules.

**Status:** Version 1.0.0 works in game (see the real export below). Version 1.1.0 is planned but **not built yet**. It now includes the AI prompt generator (6.8), a Config.lua file (6.9) and a custom icon (6.6). Two in-game tests must be run before building it (see Action items).

---

## 1. Project basics

- **Goal:** a WoW Forever addon that exports the character's gear (with all stats), level, character stats and professions as plain text, so it can be pasted into a Claude chat for gear upgrade advice.
- **Game:** World of Warcraft: Forever (Blizzard's "Classic Plus"; launched November 4, 2026). Classic-style game, but it runs on the **modern WoW addon API** with Midnight addon restrictions.
- **Interface version:** `16001` (confirmed in game with `/run print((select(4, GetBuildInfo())))`).
- **Player platform:** Windows.
- **Install path:** `World of Warcraft\_forever_\Interface\AddOns\GearExport\` (the `.toc` must sit directly inside `GearExport`). Close WoW fully after adding a new addon; `/reload` may not pick it up.
- **Saved data:** `World of Warcraft\_forever_\WTF\Account\<ACCOUNT>\SavedVariables\GearExport.lua` (only stores the minimap button angle and hidden state).

### Repo layout

Current:

```
README.md
PROGRESS.md
CLAUDE.md
GearExport/
  GearExport.toc
  GearExport.lua
```

Planned for v1.1.0:

```
README.md
PROGRESS.md
CLAUDE.md
CURSEFORGE.md
art/                          (not shipped with the addon)
  GearExport-curseforge-avatar-400.png
  GearExport-curseforge-avatar-400-dark-background.png
  make_icons.py               (rebuilds the logo files; needs the Cinzel font)
  GearExport-logo.svg
  GearExport-logo-512.png
  GearExport-logo-512-dark-background.png
  GearExport-logo-256.png
  icon-64-preview.png
GearExport/                   (this folder is what gets installed / uploaded)
  GearExport.toc
  Config.lua
  GearExport.lua
  icon.tga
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

### Test 2: talents (NOT RUN YET)

```
/run print(GetNumTalentTabs~=nil, GetTalentInfo~=nil, C_ClassTalents~=nil, C_Traits~=nil)
```

Also need to know: are Forever talents the Classic three-tree layout, or a new system? Result decides which talent API the next version uses.

### Test 3: clipboard (NOT RUN YET)

```
/run CopyToClipboard("test")
```

Then paste into Notepad.

- If `test` pastes: the Copy button can call `CopyToClipboard` directly. Keep select-all as a fallback in case a patch blocks it.
- If an "AddOn blocked" / "action forbidden" error appears, or nothing pastes: direct copy is not possible (my expectation; Blizzard normally restricts this function to its own UI). Fallback plan: keep select-all, then detect Ctrl+C in the edit box (`OnKeyDown`, key `C` with `IsControlKeyDown()`), show "Copied!" and close the window shortly after.

---

## 3. Decisions so far (and why)

1. **No .txt file export.** WoW addons cannot write arbitrary files. The only route is SavedVariables, which is written on `/reload` or logout and is a Lua file, not plain text. A converter script was offered and declined. **Decision:** copy window only.
2. **No direct clipboard access (pending Test 3).** The Copy button currently selects all text and tells the player to press Ctrl+C.
3. **Character limit is not a concern.** A full export is about 4,000 to 8,000 characters. The edit box uses `SetMaxLetters(0)` (no limit). Claude chats accept far more; very long pastes become an attachment, which is fine.
4. **Modern API first, Classic only as fallback.** Learned the hard way: v1.0.0 was first written Classic-first, which was the wrong assumption for Forever.
5. **Everything wrapped in `Safe()`** (pcall). Missing or restricted APIs skip a line instead of erroring.
6. **Export is blocked in combat** (`InCombatLockdown()`), because Midnight restrictions hide some values during combat.
7. **Ratings shown separately** in a "Ratings from gear" block, only when above zero.
8. **Tooltip noise filtered:** durability, soulbound / binds lines, sell price, `<...>` hint lines, item level line, Unique.
9. **No external libraries.** Minimap button is hand-built (draggable around the minimap edge, angle saved in `GearExportDB.minimapAngle`).
10. **Slash command:** `/gearexport` toggles the window; `/gearexport minimap` hides/shows the minimap button.
11. **Custom logo, not Blizzard art** (see 6.6). Original artwork works for both the game and CurseForge.
12. **Prompt and export are copied as two separate messages** (see 6.8), so no AI chat hits a message size limit.
13. **Prompt options live in a panel in the export window**, saved per character (see 6.8).
14. **AH budget is a percent of current gold, per upgrade**, in six tiers from Zero to Splurge (see 6.9).
15. **Game version in the prompt is read at runtime**, not hard-coded; only the `.toc` Interface line needs a manual edit on patch day (see 6.10).
16. **License: All Rights Reserved** for now (mostly personal use); may switch to an open license later.
17. **The addon says it was vibe coded with Claude** in the README and CurseForge description (player's choice; CurseForge did not require it as of December 2026).
18. **Support link points to the GitHub repo** for bug reports and feature ideas.

---

## 4. Real export from v1.0.0 (test data)

Level 34 Undead Rogue. Taken **with a buff active** (appears to be +8 all stats, likely Mark of the Wild).

```
=== WOW FOREVER CHARACTER EXPORT ===
Name: George
Level: 34
Race: Undead (Female)
Class: Rogue
Exported: 2026-12-13 00:01
Note: Stats below include any active buffs.

=== CHARACTER STATS ===
Health: 1701
Energy: 100
Strength: 66 (base 47, +19 from buffs)
Agility: 123 (base 71, +52 from buffs)
Stamina: 97 (base 47, +50 from buffs)
Intellect: 33 (base 25, +8 from buffs)
Spirit: 51 (base 39, +12 from buffs)
Armor: 1005
Melee Attack Power: 314
Ranged Attack Power: 276
Melee Crit: 8.25%
Ranged Crit: 6.69%
Hit Bonus (non-rating): 3.00%
Attack Speed: 2.30 / 1.80 off-hand
Expertise: 2
Dodge: 17.39%
Parry: 10.88%
Block: 0.00%
Block Value: 2
Spell Damage: 0
Bonus Healing: 0
Spell Crit: 0.00%
Spell Hit Bonus (non-rating): 3.00%
Resistances: Fire 7, Nature 7, Frost 7, Shadow 7, Arcane 7

--- Ratings from gear ---
Hit Rating (melee): 4 (+0.40%)
Hit Rating (ranged): 4 (+0.40%)
Hit Rating (spell): 4 (+0.40%)

=== EQUIPPED GEAR ===
[Head] Flying Tiger Goggles (Uncommon, iLvl 20, ItemID 4368)
  Head, Cloth
  27 Armor
  +4 Stamina
  +4 Spirit
  Requires Engineering (100)
[Neck] Erudite's Amulet (Uncommon, iLvl 23, ItemID 277204)
  Neck
  +2 Agility
  +3 Stamina
[Shoulder] Rawhide Shoulderpads (Poor, iLvl 25, ItemID 1801)
  Shoulder, Leather
  58 Armor
  Requires Level 20
[Back] Crystal Thread Cloak (Uncommon, iLvl 29, ItemID 273654)
  Back
  21 Armor
  +4 Stamina
  +40 Armor
[Chest] Panther Armor (Uncommon, iLvl 27, ItemID 6670)
  Chest, Leather
  89 Armor
  +2 Strength
  +9 Agility
[Wrist] Loamflake Bracers (Uncommon, iLvl 25, ItemID 15462)
  Wrist, Leather
  37 Armor
  +5 Agility
[Hands] Dervish Gloves of the Monkey (Uncommon, iLvl 28, ItemID 6605)
  Hands, Leather
  56 Armor
  +5 Agility
  +5 Stamina
  Enchanted: Stamina +2 and Armor +16
  Requires Level 23
  (Has enchant, EnchantID 8481)
[Waist] Ringtail Girdle (Uncommon, iLvl 35, ItemID 15587)
  Waist, Leather
  57 Armor
  +5 Stamina
  Equip: +16 Attack Power.
[Legs] Bard's Trousers of Strength (Uncommon, iLvl 18, ItemID 6553)
  Legs, Leather
  65 Armor
  +5 Strength
  Enchanted: Stamina +1 and Armor +8
  Requires Level 13
  (Has enchant, EnchantID 15)
[Feet] Stomping Boots (Uncommon, iLvl 24, ItemID 3741)
  Feet, Leather
  58 Armor
  +4 Strength
  +4 Agility
  Enchanted: Stamina +3 and Armor +24
  (Has enchant, EnchantID 8484)
[Ring 1] Pyrewood Signet Ring (Rare, iLvl 25, ItemID 277210)
  Finger
  +4 Agility
  +4 Stamina
  Equip: Improves your chance to hit by 0.4%.
  Classes: Rogue
[Ring 2] Prairie Ring of Agility (Uncommon, iLvl 25, ItemID 12007)
  Finger
  +5 Agility
  Requires Level 20
[Trinket 1] (empty)
[Trinket 2] (empty)
[Main Hand] Ruby-Adorned Blade (Rare, iLvl 36, ItemID 277246)
  One-Hand, Sword
  38 - 72 Damage, Speed 2.30
  (23.9 damage per second)
  +3 Agility
  +8 Stamina
  Instant Poison (7 min) (54 |4Charge:Charges;)
  Classes: Rogue
[Off Hand] Dagger of Deals (Uncommon, iLvl 33, ItemID 277515)
  One-Hand, Dagger
  21 - 40 Damage, Speed 1.80
  (16.9 damage per second)
  +4 Agility
  +3 Stamina
[Ranged] Iron Star (Uncommon, iLvl 27, ItemID 281660)
  Thrown, Thrown
  17 - 33 Damage, Speed 2.00
  (12.5 damage per second)
  +3 Agility
[Ammo] (empty)

=== PROFESSIONS ===
Mining: 182/225 [Profession]
Engineering: 170/225 [Profession]
Cooking: 225/225 [Secondary]
Fishing: 225/225 [Secondary]
First Aid: 150/150 [Secondary]

=== END OF EXPORT ===
```

### What this export confirmed

- Tooltip reading via `C_TooltipInfo` works; enchant lines come through as `Enchanted: Stamina +2 and Armor +16`.
- Item IDs above 270000 are Forever-specific items.
- Professions (including First Aid) work through `GetProfessions`.
- Ratings block works.

### Gear math check (proves the unbuffed-stat plan works)

`UnitStat` returns `base, total, posBuff, negBuff`. **Important:** `posBuff` is NOT just buffs; it is every positive bonus lumped together (gear, enchants, talents and buffs). Summing the stats on the gear tooltips and subtracting from the bonus:

| Stat | Bonus (posBuff) | From gear + enchants | Leftover (buffs) |
|---|---|---|---|
| Strength | +19 | 11 | 8 |
| Agility | +52 | 44 | 8 |
| Stamina | +50 | 42 | 8 |
| Intellect | +8 | 0 | 8 |
| Spirit | +12 | 4 | 8 |

Every stat had exactly +8 left over, consistent with a single +8 all-stats buff. So unbuffed Agility was 115, not 123.

---

## 5. Bugs found in v1.0.0

1. **Grammar escape not stripped.** `(54 |4Charge:Charges;)` should read `(54 Charges)`. WoW's `|4singular:plural;` code needs handling in `StripColors()`; pick the plural form, or the singular if the number before it is 1.
2. **Duplicate left/right tooltip text.** `Thrown, Thrown`. When left and right text are identical, print it once.
3. **Hit rating listed three times.** Melee, ranged and spell hit rating are the same value from the same ring. When identical, show one line: `Hit Rating: 4 (+0.40%)`. Only split them if they differ. Apply the same rule to crit and haste ratings.
4. **Zero stats shown.** Block 0.00%, Spell Damage 0, Bonus Healing 0, Spell Crit 0.00% are noise for a rogue. **Decision:** hide any stat that is zero (same rule the ratings block already uses). Exceptions: always show Health, primary power and the five primary stats. Block Value should hide when Block chance is zero.
5. **Wrong "from buffs" label (my bug).** Stat lines say `+52 from buffs`, but that number includes gear, enchants and talents (see the gear math check). Replaced by the unbuffed-stat feature below.

---

## 6. Next version (v1.1.0): detailed plan

Agreed with the player. Not built yet.

### 6.1 Unbuffed stats (player wants stats WITHOUT buffs)

- Addons cannot remove buffs for the player (`CancelUnitBuff` is restricted in modern WoW, and it would wipe buffs the player wants to keep), and the game does not report what each buff adds. So the unbuffed number is **calculated**.
- **Method:** for each primary stat, sum the values from every equipped item's tooltip lines, including:
  - Plain stat lines like `+5 Agility`.
  - Enchant lines like `Enchanted: Stamina +2 and Armor +16` (note the reversed `Stat +N` order, and multiple stats joined by "and").
  - Then: `unbuffed = base + gearSum`, and `buffs = (posBuff + negBuff) - gearSum`.
- **Display:** unbuffed first, buffed in brackets, for example `Agility: 115 (123 with buffs)`. If there is no leftover, just `Agility: 115`.
- **Percentage buffs like Blessing of Kings:** Kings is a buff, so it is correctly counted in the buff leftover. Player confirmed this is the desired behavior.
- **Flat-stat talents** would also land in the leftover. The talents export (6.3) lets the receiving Claude chat tell talent bonuses apart from buffs.
- **Tooltip wording:** Forever uses the same wording as Classic for nearly everything. If something unusual slips through, the receiving Claude chat can infer it; no need to over-engineer parsing.
- **Edge cases to handle or note:**
  - Set bonuses with flat stats only count when active. Inactive set bonus lines are gray in the tooltip; colors are stripped, so check the line color via `C_TooltipInfo` line data (`leftColor`) before stripping, or skip `(N) Set:` lines that are not active.
  - If `gearSum` is greater than the bonus (a parsing mistake), do not show a negative buff number; show the total only and add a note.
  - Random suffix items (`of the Monkey`) list their stats as normal lines; no special handling needed.

### 6.2 Active buff list

- When the window opens, list the player's active buffs: `Active buffs: Mark of the Wild, Well Fed`.
- Show the list in the export text (top, under the header) and as a warning in the window, with a hint to right-click buffs off and click Refresh for clean numbers.
- API: `C_UnitAuras.GetBuffDataByIndex("player", i)` (modern) with `UnitBuff` as a fallback; wrap in `Safe()`.
- Stealth and other class effects count as buffs and will appear in the list. Acceptable.

### 6.3 Talents export (blocked on Test 2)

- Reason: lets the receiving chat see which talents give stats (separating them from buffs in 6.1) and improves upgrade advice (for example, Combat Swords vs Assassination Daggers want different weapons).
- Format:

```
=== TALENTS ===
Assassination (0) / Combat (24) / Subtlety (10)
Combat: Precision 5/5, Improved Sinister Strike 2/2, Sword Specialization 5/5, ...
Subtlety: Master of Deception 5/5, ...
```

- Only list talents with at least 1 point. Trees with 0 points get no detail line.
- Classic-style API would be `GetNumTalentTabs` / `GetTalentTabInfo` / `GetNumTalents` / `GetTalentInfo`. Modern would be `C_ClassTalents` / `C_Traits`. Pick based on Test 2.

### 6.4 Bug fixes

All five bugs in section 5.

### 6.5 Copy button copies to the clipboard (depends on Test 3)

See Test 3 for both outcomes. Player wants a true one-click copy if possible.

### 6.6 Icons (custom logo; replaces the earlier Seal of Might plan)

- **Bug:** the icon in the in-game AddOns list does not match the minimap icon. Cause: the `.toc` has no icon line, so the AddOns list shows the default.
- **Decision change:** the player first wanted Blizzard's Seal of Might icon for both. They then chose a custom logo instead: concept "B: Crest" (a gold-bordered dark navy shield with a gold "GE" monogram in the Cinzel font), **with the star removed**. Original artwork, so it is also safe to use as the CurseForge logo (Blizzard art could get flagged there).
- **Icon files** (made already; to be added to the repo):
  - `GearExport/icon.tga`: 64x64, transparent background, thicker border and bigger letters for small sizes. Used in game. WoW reads `.tga` for addon textures.
  - `icon-64-preview.png`: same image as PNG, for viewing only (do not ship).
  - `GearExport-logo-512.png`: CurseForge logo, transparent, with padding so the shield point is not cropped by rounded avatars.
  - `GearExport-logo-512-dark-background.png`: same on solid #0e1118, in case transparent looks washed out.
  - `GearExport-logo-256.png`: smaller copy (README badges, etc.).
  - `GearExport-curseforge-avatar-400.png` (and a dark-background version): **the CurseForge avatar. CurseForge requires exactly 400x400**, so use this one, not the 512.
  - `make_icons.py`: the script that builds every logo file from the Cinzel font (`python make_icons.py <path to cinzel 700 .woff> <output folder>`; needs `fonttools`, `cairosvg`, `pillow`, `brotli`).
  - `GearExport-logo.svg`: master vector file.
  - Colors: navy fill #1b2233, gold gradient #f8dc84 to #d39b34 to #93601a (small icon uses flat #e0ae48 border, #f0c860 letters).
- **Suggested repo location** for the non-shipping art: an `art/` folder at the repo root (not inside `GearExport/`, so it is not packaged with the addon).
- **Code changes needed:**
  1. Put `icon.tga` inside the `GearExport` addon folder.
  2. In `GearExport.toc`: `## IconTexture: Interface\AddOns\GearExport\icon` (no file extension).
  3. In `GearExport.lua`: change the minimap icon from `Interface\Icons\INV_Chest_Chain_05` to `Interface\AddOns\GearExport\icon`.
  4. In `GearExport.lua`: remove `icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)`. That crop was for Blizzard icons and would trim the shield's border; use the full texture.
  5. Check in game that both the AddOns list and the minimap show the shield. If the minimap version looks too small inside the round border, enlarge the icon texture slightly (currently 17x17).

### 6.7 Author and metadata

- `## Author:` in the `.toc` currently says `You`. Replace with the player's chosen name (also used in README).
- Bump `## Version:` to `1.1.0`.

### 6.8 AI prompt generator (new feature)

**Goal:** the player starts a fresh AI chat (Claude, ChatGPT, etc.) without writing the opening message themselves. The addon generates a ready-made prompt that explains the situation, carries the player's preferences, and tells the AI what to do with the export. Useful for new chats when a conversation gets too long, and for alts.

**Two messages, in order (decided):**
1. **Copy Prompt**: the prompt only. It tells the AI the export is coming in the NEXT message and to reply that it is ready and wait.
2. **Copy Export**: the existing export.

Reason: keeping them separate keeps each paste small, so no AI chat hits a message size limit. (This replaced an earlier idea of one combined copy.)

**Options panel** sits at the top of the export window (not a separate settings window), so the whole flow is one simple screen. Layout:

```
+------------------------------------------------------------+
|  Gear Export                                           [X] |
+------------------------------------------------------------+
|  GEAR SOURCES                                              |
|  [x] Quests   [x] Dungeons   [x] My crafting               |
|  [x] Crafted by others   [x] World drops / BoE             |
|  [x] Rep / vendors   [ ] PvP   [ ] Raids                   |
|                                                            |
|  AH budget [Low v]    Look ahead [Next 5 levels v]         |
|  Goal [Leveling v]    Play style [Solo v]                  |
|  Notes [_________________________________________]         |
+------------------------------------------------------------+
|  (text box: shows prompt or export)                        |
+------------------------------------------------------------+
|  Step 1: [Copy Prompt]   Step 2: [Copy Export]   [Refresh] |
+------------------------------------------------------------+
```

- Clicking **Copy Prompt** fills the text box with the prompt and selects it (or copies it directly if Test 3 shows `CopyToClipboard` works). **Copy Export** does the same with the export. "Step 1" / "Step 2" labels make the order obvious.
- The window gets taller to fit the panel. If it is too tall on the player's screen, make the options panel collapsible behind a small toggle.
- **Choices are saved per character** (SavedVariablesPerCharacter, for example `GearExportCharDB`), so a main and an alt keep their own settings. Needs `## SavedVariablesPerCharacter: GearExportCharDB` in the `.toc`.

**Player choices:**

| Option | Choices | Default |
|---|---|---|
| Gear sources (checkboxes) | Quests, Dungeons, My crafting (own professions), Crafted by others, World drops / BoE, Rep / vendors, PvP, Raids | All ticked except **PvP and Raids** (unticked; raids mostly matter at 60 and would clutter leveling advice) |
| AH budget (dropdown) | Zero, Cheap, Low, Mid, High, Splurge (see 6.9) | Low |
| Look ahead (dropdown) | Current level only, Next 5 levels, Next 10 levels | Next 5 levels |
| Main goal (dropdown) | Leveling, Dungeons, PvP, Farming | Leveling |
| Play style (dropdown) | Solo, Group | Solo |
| Notes (text box) | Free text, e.g. "I hate Gnomeregan" or "keep my sword, it is a transmog" | Empty |

**Filled in automatically** (read fresh on every click, so a new chat always gets current info):

| Placeholder | Source |
|---|---|
| `{GAME_VERSION}` | `select(4, GetBuildInfo())` at runtime, so it is always right after a patch. **Not hard-coded.** |
| `{FACTION}` | `UnitFactionGroup("player")` |
| `{ZONE}` | `GetRealZoneText()` (or `GetZoneText()`) |
| `{GOLD}` | `GetMoney()`, formatted as gold (e.g. `42g`) |
| `{BUDGET}` | Tier name + its % + the per-item gold cap worked out from `{GOLD}` |
| `{SOURCES}`, `{LOOKAHEAD}`, `{GOAL}`, `{SOLO_OR_GROUP}`, `{NOTES}` | The panel choices. Empty notes become "None". |

Level, class, race, stats, gear, talents and professions are already in the export, so the prompt does not repeat them.

**Prompt text (agreed draft).** Store it in `Config.lua` (6.9) so it can be reworded without touching the main code. Placeholders in `{BRACES}` are replaced at copy time.

```
I'm playing World of Warcraft: Forever (Blizzard's 2026 "Classic Plus" game, game version
{GAME_VERSION}). I want help finding gear upgrades for my character.

My character export (gear, stats, talents and professions) is coming in my NEXT message.
Please don't start yet; just reply that you're ready and wait for it.

IMPORTANT: Forever has new zones, dungeons and items that may be newer than your training
data (item IDs above 270000 are Forever-only). If you can search the web, look items up on
Wowhead or another Forever database before recommending them. Never invent an item, its
stats or where it comes from. If you can't verify something, ask me to check it on Wowhead
and I'll tell you what it says.

My preferences:
- Gear sources I'm open to: {SOURCES}
- Auction House budget: {BUDGET} (I have {GOLD} on hand)
- Look ahead: {LOOKAHEAD}
- Main goal: {GOAL}
- I usually play: {SOLO_OR_GROUP}
- Faction: {FACTION}. Current zone: {ZONE}
- Notes: {NOTES}

Once you have my export, here's what I'd like back:
1. The best upgrades, ordered by how much they improve my character compared with the
   effort to get them.
2. For each one: slot, item name, what it replaces, why it's better (the stat change),
   where to get it (quest name and who gives it, dungeon and boss, recipe, or rough AH
   price), and the level needed.
3. Any slot where my current item is already fine; say so and skip it.
4. Quick wins I can do right now in or near my current zone.
5. Ask me questions only if something critical is missing; otherwise give your best
   recommendations.

The stats in my export are unbuffed; any active buffs are listed separately.
```

**Key prompt rules the player specifically wanted kept:**
- Never invent an item, its stats or its source.
- If the AI cannot verify something, it should ask the player to check Wowhead (or a similar site) rather than guess.
- The prompt must say the export comes in the next message, and the AI should wait.

**Why the Forever warning matters:** Forever launched November 2026, after most AI models' training data. Without it, models will confidently recommend Classic items that do not exist in Forever or drop somewhere else.

### 6.9 Config.lua (new file)

A third addon file holding values a person may want to tweak, so they can be edited without digging through the main code. Load it **before** `GearExport.lua` in the `.toc` file list.

Contents:
- The prompt template (6.8).
- The game's display name: `World of Warcraft: Forever`.
- The AH budget tiers (below).
- Default panel choices for new characters (6.8 table).

**AH budget tiers** (percent of current gold, **per upgrade**, not a total for everything; a single cap is easier for an AI to track than a shared pot). Roughly doubling each step so the tiers are evenly weighted, with Cheap capped at about 5% as the player asked:

| Tier | Max spend per upgrade |
|---|---|
| Zero | 0% (no AH) |
| Cheap | 5% of current gold |
| Low | 15% |
| Mid | 30% |
| High | 50% |
| Splurge | 100% (anything affordable) |

Example prompt line: `Auction House budget: Low (up to 15% of my gold per item; about 6g each) (I have 42g on hand)`. Tidy the wording when building so the gold is not stated twice awkwardly.

### 6.10 Interface number and patch day

- The **prompt** reads the game version at runtime (`GetBuildInfo()`), so it never needs editing.
- The **`## Interface:` line in `GearExport.toc` cannot use a variable.** WoW reads the `.toc` before any addon code runs, to decide whether the addon is out of date. After each Forever patch that changes the interface number, edit that one line by hand (check the new number with `/run print((select(4, GetBuildInfo())))`).

---

## 7. Action items (in order)

1. [ ] **Player:** run Test 2 (talents) in game and record the result in section 2.
2. [ ] **Player:** answer whether Forever talents are the Classic three-tree layout.
3. [ ] **Player:** run Test 3 (clipboard) in game and record the result in section 2.
4. [ ] **Player:** choose the author name (replace `YOUR_NAME_HERE` in the README, CURSEFORGE.md and the `.toc`) and a repo name if not `GearExport`. Fill in `GITHUB_URL` once the repo exists. License is decided: All Rights Reserved.
5. [x] Icon files added to the repo (`icon.tga` in `GearExport/`, the rest in `art/`). The `.toc` and Lua changes in 6.6 are still to do.
6. [ ] **Claude:** confirm the plan, then build v1.1.0 (sections 6.1 to 6.10).
7. [ ] **Player:** test v1.1.0 in game. Checklist:
   - Export unbuffed and buffed; the unbuffed numbers should match and the leftover should match the buff.
   - No `|4` text, no doubled words, hit rating on one line, no zero stats.
   - Talents section present and correct.
   - Copy button behavior matches the Test 3 outcome.
   - AddOns list icon and minimap icon both show the GE shield, not cropped.
   - Options panel: choices save, and are separate on a second character.
   - Copy Prompt fills in game version, faction, zone, gold and the budget cap correctly.
   - Paste the prompt into a fresh AI chat: it should reply that it is ready and wait. Then paste the export.
8. [ ] **Claude:** update this file with results.
9. [ ] **Later:** publish to CurseForge. Everything needed (checklist, ready-to-paste text, zip steps, upload fields, changelog) is in **CURSEFORGE.md**.

## 8. Known risks

- Midnight addon restrictions may hide more values than expected (so far only combat is guarded).
- English client only; tooltip parsing depends on English text.
- Forever is new and patches may rename APIs. Re-run Test 1 if something breaks after a patch.
