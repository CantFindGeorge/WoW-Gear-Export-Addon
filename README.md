# Gear Export

A World of Warcraft: Forever addon that exports your character's gear (with every stat), level, character stats and professions as plain text. Paste the text into an AI chat (or anywhere else) to get help finding gear upgrades.

- **Game:** World of Warcraft: Forever
- **Interface:** 16001
- **Version:** 1.1.0
- **Author:** CantFindGeorge
- **License:** All Rights Reserved

## Features

- One-click export window from a **minimap button** or the `/gearexport` command.
- **Three-tab window:** About (usage guide), Prompt (AI prompt builder) and Export (character data).
- **Character info:** name, realm, level, race, sex, class and gold on hand.
- **Unbuffed primary stats:** each stat shows its unbuffed value, with the buffed total in brackets when buffs are active (e.g. `Agility: 115 (123 with buffs)`). Stats that are zero are hidden.
- **Active buff list:** listed at the top of the export so the AI knows which values are inflated.
- **Character stats:** health, power, the five primary stats, armor, attack power, crit, hit, haste, expertise, dodge, parry, block, spell damage, healing, mana regen and resistances.
- **Ratings from gear:** hit, crit, haste, expertise, defense, dodge, parry and block ratings with the % each one gives.
- **Equipped gear:** every slot with item name, quality, item level, item ID and the full tooltip stats, including "Equip:" effects, enchants and weapon damage.
- **Professions:** both primary professions plus Cooking, Fishing and First Aid, with skill levels.
- **Ready-made AI prompt:** set your gear sources, AH budget, look-ahead window, play style and free-text notes. Saved per character. Game version, current zone and gold fill in automatically.
- Select All button with Ctrl+C support; "Copied!" confirmation shown on copy. No character limit.
- Draggable minimap button that remembers its position.
- No dependencies; no other addons needed.

## Installation

1. Download or clone this repo.
2. Copy the `GearExport` folder into:

   ```
   World of Warcraft\_forever_\Interface\AddOns\
   ```

   The files `GearExport.toc` and `GearExport.lua` must sit directly inside `AddOns\GearExport\`, not in an extra nested folder.
3. Close WoW completely and start it again (a `/reload` may not detect a new addon).
4. At character select, click **AddOns** and make sure **Gear Export** is ticked.

## Usage

| Action | How |
|---|---|
| Open or close the window | Click the minimap button, or type `/gearexport` |
| Generate the AI prompt | Go to the **Prompt** tab, set your options, click **Refresh** |
| Copy text | Click **Select All**, then press **Ctrl+C** |
| Rebuild the export after changing gear | Go to the **Export** tab and click **Refresh** |
| Move the minimap button | Drag it around the minimap edge |
| Hide or show the minimap button | `/gearexport minimap` |
| Close the window | **Esc** or the X button |

**Tip:** remove your buffs before exporting for the most accurate stat numbers. The export does not work during combat.

## How it works

- **Gear:** reads each equipped item's tooltip with `C_TooltipInfo.GetInventoryItem` (with a hidden-tooltip scan as a fallback), strips color codes and filters out noise lines such as durability, binding text and sell price. Item quality and item level come from `C_Item.GetItemInfo`.
- **Unbuffed stats:** for each primary stat, the addon sums every stat line from each equipped item's tooltip (including enchant lines). Unbuffed = base + gear total. Any leftover bonus is counted as buffs and shown in brackets.
- **Active buffs:** listed using `C_UnitAuras.GetBuffDataByIndex` with a `UnitBuff` fallback.
- **Stats:** gathered from the standard character stat functions (`UnitStat`, `UnitArmor`, `UnitAttackPower`, `GetCritChance`, `GetSpellBonusDamage` and others). Ratings come from `GetCombatRating` and `GetCombatRatingBonus` and only appear when above zero.
- **AI prompt:** game version is read from `GetBuildInfo()` at runtime so it stays correct after patches. Zone comes from `GetRealZoneText()`. Prompt preferences are saved per character in `GearExportCharDB`.
- **Professions:** `GetProfessions` and `GetProfessionInfo`.
- **Safety:** every game API call is wrapped in a protected call, so a missing or restricted function skips one line instead of causing a Lua error. The export is blocked in combat because WoW hides some values from addons during combat.
- **Saved data:** minimap button position and hidden state in `GearExportDB`; prompt preferences per character in `GearExportCharDB`.

## Limitations

- **No file export.** WoW addons cannot write .txt files, so the export is a copy window.
- **No direct clipboard access.** `CopyToClipboard` is a protected function in Forever. The Select All button highlights the text; press Ctrl+C to copy.
- **English game client only.** Tooltip parsing depends on English text.

## Example output

```
=== WOW FOREVER CHARACTER EXPORT ===
Name: George
Level: 36
Race: Undead (Female)
Class: Rogue
Gold: 42g 15s 3c
Exported: 2026-12-18 19:18
Active buffs: Mark of the Wild

=== CHARACTER STATS ===
Health: 1701
Agility: 115 (123 with buffs)
Melee Attack Power: 314
Melee Crit: 8.25%
...

--- Ratings from gear ---
Hit Rating: 4 (+0.40%)

=== EQUIPPED GEAR ===
[Hands] Dervish Gloves of the Monkey (Uncommon, iLvl 28, ItemID 6605)
  Hands, Leather
  56 Armor
  +5 Agility
  +5 Stamina
  Enchanted: Stamina +2 and Armor +16
...

=== PROFESSIONS ===
Mining: 182/225 [Profession]
Cooking: 225/225 [Secondary]
...
```

## Roadmap

### Minimap button icon centering

The GE shield icon on the minimap button is offset instead of centered within the circular border. A small positioning fix is planned for the next release.

### Semi-transparent window background

The `logo.tga` shield will be shown at low opacity as a watermark behind the export text in the window, once the correct render layer is confirmed in game.

### Talents section

A talents section is planned once Blizzard makes the talent tree API available to addons. It would show points per tree and every invested talent, so the AI can tell talent stat bonuses apart from buff bonuses and give better spec-specific advice.

## Support

Bug reports and feature ideas: [https://github.com/CantFindGeorge/WoW-Gear-Export-Addon](https://github.com/CantFindGeorge/WoW-Gear-Export-Addon)

## About

This addon was built entirely through vibe coding with Claude (Anthropic's AI). That means the author did not write the Lua, Python or docs by hand; instead, every part of the project was built section by section in conversation with Claude. The author directed what to build, made every design decision, shot down ideas that did not fit, and did all the in-game testing.

The workflow looked like this: start with a goal, talk through the approach, let Claude write the code, test it in game, report back what worked or broke, and repeat. Features like the unbuffed stat calculation, the AI prompt generator and the tab layout all went through multiple rounds of this before they felt right. The logo was designed the same way - concept described in words, options generated, one chosen, refined.

This is an honest attempt to show what vibe coding can produce when the human stays in the loop on every decision. The code is Claude's; the addon is the author's.

## License

All Rights Reserved. You may download and use the addon. Please do not re-upload it, or publish modified copies, without permission.
