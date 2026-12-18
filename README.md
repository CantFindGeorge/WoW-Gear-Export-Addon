# Gear Export

A World of Warcraft: Forever addon that exports your character's gear (with every stat), level, character stats and professions as plain text. Paste the text into an AI chat (or anywhere else) to get help finding gear upgrades.

- **Game:** World of Warcraft: Forever
- **Interface:** 16001
- **Version:** 1.0.0
- **Author:** YOUR_NAME_HERE
- **License:** All Rights Reserved

## Features

- One-click export window from a **minimap button** or the `/gearexport` command.
- **Character info:** name, realm, level, race, sex and class.
- **Character stats:** health, power, the five primary stats, armor, attack power, crit, hit, haste, expertise, dodge, parry, block, spell damage, healing, mana regen and resistances.
- **Ratings from gear:** hit, crit, haste, expertise, defense, dodge, parry and block ratings with the % each one gives.
- **Equipped gear:** every slot with item name, quality, item level, item ID and the full tooltip stats, including "Equip:" effects, enchants and weapon damage.
- **Professions:** both primary professions plus Cooking, Fishing and First Aid, with skill levels.
- Read-only text box with no character limit.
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
| Open or close the export window | Click the minimap button, or type `/gearexport` |
| Copy the export | Click **Copy**, then press **Ctrl+C** |
| Rebuild after changing gear | Click **Refresh** |
| Move the minimap button | Drag it around the minimap edge |
| Hide or show the minimap button | `/gearexport minimap` |
| Close the window | **Esc** or the X button |

**Tip:** remove your buffs before exporting for clean stat numbers. The export does not work during combat.

## How it works

- **Gear:** reads each equipped item's tooltip with `C_TooltipInfo.GetInventoryItem` (with a hidden-tooltip scan as a fallback), strips color codes and filters out noise lines such as durability, binding text and sell price. Item quality and item level come from `C_Item.GetItemInfo`.
- **Stats:** gathered from the standard character stat functions (`UnitStat`, `UnitArmor`, `UnitAttackPower`, `GetCritChance`, `GetSpellBonusDamage` and others). Ratings come from `GetCombatRating` and `GetCombatRatingBonus` and only appear when above zero.
- **Professions:** `GetProfessions` and `GetProfessionInfo`.
- **Safety:** every game API call is wrapped in a protected call, so a missing or restricted function skips one line instead of causing a Lua error. The export is blocked in combat because WoW hides some values from addons during combat.
- **Saved data:** only the minimap button position and hidden state, stored in `GearExportDB`.

## Limitations

- **No file export.** WoW addons cannot write .txt files, so the export is a copy window.
- **No direct clipboard access (for now).** The Copy button highlights the text and you press Ctrl+C. See the roadmap.
- **Stats currently include buffs.** Fixed in the next version.
- **English game client only.** Tooltip reading depends on English text.

## Example output

```
=== WOW FOREVER CHARACTER EXPORT ===
Name: Examplename
Level: 34
Race: Undead (Female)
Class: Rogue

=== CHARACTER STATS ===
Health: 1701
Agility: 123 (base 71, +52 from buffs)
Melee Attack Power: 314
Melee Crit: 8.25%
...

--- Ratings from gear ---
Hit Rating (melee): 4 (+0.40%)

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

## Roadmap: version 1.1.0

Planned and agreed; not built yet. Full technical detail is in [PROGRESS.md](PROGRESS.md).

### Unbuffed stats

The game lumps gear, enchants, talents and buffs into one bonus number per stat, and it does not report what each buff adds. Addons also cannot remove your buffs for you. So the addon will **calculate** unbuffed stats:

1. Add up each primary stat from every equipped item's tooltip, including enchant lines like `Enchanted: Stamina +2 and Armor +16`.
2. Unbuffed stat = base stat + gear total. Whatever is left of the bonus is counted as buffs.
3. Show the unbuffed number first: `Agility: 115 (123 with buffs)`.

Notes:
- Percentage buffs such as Blessing of Kings are buffs, so they are correctly counted as buffs.
- Talents that add flat stats would also land in the buff leftover; the new talents section lets the reader tell them apart.
- Only active set bonuses count toward gear stats.
- If the gear total ever comes out larger than the bonus (a parsing mistake), the addon shows the total only instead of a negative buff number.
- Tested by hand against a real export: every stat had exactly +8 left over, matching a single +8 all-stats buff.

### Active buff list

Your active buffs will be listed at the top of the export and as a warning in the window (for example, `Active buffs: Mark of the Wild, Well Fed`), with a hint to remove them and click Refresh. Stealth and other class effects count as buffs and will show up too.

### Talents section

A new section showing points per tree and every talent with at least one point, so the reader can see which talents add stats and give better upgrade advice:

```
=== TALENTS ===
Assassination (0) / Combat (24) / Subtlety (10)
Combat: Precision 5/5, Sword Specialization 5/5, ...
```

Which talent API is used depends on an in-game test that has not been run yet.

### One-click clipboard copy

If WoW Forever allows addons to use `CopyToClipboard`, the Copy button will copy the export straight to your clipboard. If it is blocked, the window will instead detect Ctrl+C, show "Copied!" and close itself.

### Ready-made AI prompt

A new options panel at the top of the export window builds an opening message for any AI chat (Claude, ChatGPT and others), so you never have to write one yourself. It is copied in two steps to keep each message small:

1. **Copy Prompt:** explains the situation and your preferences, and tells the AI the export is coming in your next message.
2. **Copy Export:** the character export.

Your choices (saved per character):

| Option | Choices |
|---|---|
| Gear sources | Quests, Dungeons, My crafting, Crafted by others, World drops / BoE, Rep / vendors, PvP, Raids (PvP and Raids off by default) |
| AH budget | Zero, Cheap (5% of your gold per item), Low (15%), Mid (30%), High (50%), Splurge (100%) |
| Look ahead | Current level, next 5 levels, next 10 levels |
| Goal | Leveling, Dungeons, PvP, Farming |
| Play style | Solo, Group |
| Notes | Free text |

Filled in automatically: game version (read from the game, so it stays correct after patches), faction, current zone and gold.

The prompt warns the AI that Forever has new items it may not know, tells it never to invent items, and asks it to have you check Wowhead when it is unsure.

### Config.lua

A new file for things you might want to tweak without touching the main code: the prompt text, the budget tier percentages, the game's display name and the default choices.

### Custom icon

A new shield logo with a gold "GE" monogram replaces the default icon in both the in-game AddOns list and the minimap button. Logo files for CurseForge and GitHub live in the `art/` folder.

### Bug fixes

- `(54 |4Charge:Charges;)` on poisoned weapons will read `(54 Charges)`.
- Tooltip lines with the same text on both sides (`Thrown, Thrown`) will print once.
- Hit, crit and haste ratings will show on one line when melee, ranged and spell values match.
- Stats that are zero will be hidden (Health, power and the five primary stats always show).
- The incorrect "from buffs" label on stat lines will be replaced by the unbuffed stat display.

## Support

Bug reports and feature ideas: GITHUB_URL

## About

Gear Export was vibe coded with Claude (Anthropic's AI): the code, logo and docs were written with Claude's help and tested in game by the author.

## License

All Rights Reserved. You may download and use the addon. Please do not re-upload it, or publish modified copies, without permission.
