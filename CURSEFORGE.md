# CURSEFORGE.md

Everything needed to publish Gear Export on CurseForge: a checklist, ready-to-paste text for every field, how to package the zip, what moderation looks like, and how to release updates.

Researched December 2026. CurseForge changes its rules from time to time, so skim the linked pages in Sources before submitting.

Placeholders to replace: `YOUR_NAME_HERE` (author name) and `GITHUB_URL` (the repo link, once it exists).

---

## 1. Before you submit

- [ ] **CurseForge account** created, and the Author Portal opened once: https://authors.curseforge.com
- [ ] **Author name** chosen and filled in everywhere `YOUR_NAME_HERE` appears (README, this file, `## Author:` in `GearExport.toc`).
- [ ] **Project name checked**: search CurseForge for "Gear Export". Duplicate names are rejected. Backups in section 2.
- [ ] **v1.1.0 built** and passed the in-game checklist in CONTRIBUTING.md section 7.
- [ ] **GitHub repo created** and `GITHUB_URL` filled in (it is the support link).
- [ ] **Screenshots taken** (shot list in section 2).
- [ ] **Zip made** that contains only the `GearExport` folder (section 3).

---

## 2. Project page fields

### Name

**Gear Export**

CurseForge rules for names: English, unique, and **no game name, class name or version number** (so not "Gear Export Forever" or "Gear Export 1.1"). Technical details go in the description instead.

Backups if the name is taken:
1. GearExport (one word)
2. Gear Scribe
3. Kit Ledger

### Summary

Shown in search results, not on the project page. One sentence, and not copied from the description.

```
Export your gear, stats, talents and professions as text, plus a ready-made AI prompt for finding gear upgrades.
```

### Description

CurseForge sends back descriptions that are vague, wordy or generic, so this is short and specific. Use the default WYSIWYG editor and paste it in, adding headings and bullets with the toolbar. Links go at the bottom, as CurseForge asks.

```
Gear Export turns your character into clean text you can paste into an AI chat (Claude, ChatGPT and others) to get gear upgrade advice.

WHAT IT EXPORTS
- Character: level, race, class, faction and current zone
- Stats: unbuffed primary stats (with buffs shown separately), armor, attack power, crit, hit, haste, dodge, parry, spell power, resistances and combat ratings. Stats that are zero are hidden.
- Gear: every equipped item with quality, item level, item ID and its full tooltip (stats, Equip effects, enchants, weapon damage)
- Talents: points per tree and every talent you have points in
- Professions: primary and secondary skills with skill levels
- Active buffs, so the AI knows what is temporary

READY-MADE AI PROMPT
Pick your preferences in the export window:
- Gear sources: quests, dungeons, your own crafting, crafted gear from others, world drops and BoEs, reputation and vendors, PvP, raids
- Auction House budget: Zero, Cheap, Low, Mid, High or Splurge (worked out as a share of your current gold)
- Look ahead: current level, next 5 levels or next 10 levels
- Goal (leveling, dungeons, PvP, farming), solo or group, and your own notes

The prompt tells the AI how to read your export, warns it that Forever has new items it may not know, and asks it never to invent items and to ask you to check Wowhead when it is unsure. Your choices are saved per character.

HOW TO USE
1. Click the shield button on your minimap, or type /gearexport
2. Set your preferences
3. Step 1: click Copy Prompt and paste it into a new AI chat
4. Step 2: click Copy Export and paste it as your next message

Tip: remove your buffs before exporting for the cleanest numbers. Exporting is disabled during combat.

COMMANDS
/gearexport - open or close the window
/gearexport minimap - hide or show the minimap button

LIMITATIONS
- English game client only
- WoW does not let addons write files, so the export is copied, not saved

ABOUT THIS ADDON
Gear Export was vibe coded with Claude (Anthropic's AI): the code, the logo and this page were written with Claude's help, then tested in game by me.

Bug reports and feature ideas: GITHUB_URL
```

Notes on the description:
- The "vibe coded with Claude" paragraph is your choice to be upfront. As of December 2026 CurseForge's general rules do not require disclosing AI-written code; they only require a visible disclaimer on AI-made showcase images that could misrepresent the addon. Being open about it heads off complaints.
- Only mention features that ship in the uploaded version. If you upload before every v1.1.0 feature is done, trim the list to match.
- `/gearexport - open...` uses plain hyphens on purpose.

### Categories

**Main category:** Data Export

**Additional categories** (up to 4; categories that do not fit can get the project sent back, so stay relevant):
- Bags & Inventory (where gear helpers like Pawn are listed)
- Quests & Leveling

### License

**All Rights Reserved** (pick it from the License dropdown).

What it means: people can download and use the addon, but cannot re-upload it, copy the code into their own project or publish a modified version without your permission. Good fit for a mostly personal project; you can switch to an open license (like MIT) later.

Things to know:
- A project with no license is treated as All Rights Reserved anyway, but set it explicitly.
- If the GitHub repo later uses a different license, CurseForge goes by the license on the CurseForge page for anything hosted there.
- People can still open issues and suggest changes on GitHub. Under All Rights Reserved you decide what gets merged.

### Logo (project avatar)

Use **`art/GearExport-curseforge-avatar-400.png`**.

CurseForge requires the avatar to be **exactly 400x400 pixels**, not a solid color, with no copyrighted images, and **not webp** (known bug). The file meets all of these. If the transparent version looks washed out on the page, use `art/GearExport-curseforge-avatar-400-dark-background.png` instead.

Do not use Blizzard icons (such as Seal of Might) as the avatar; that is copyrighted art.

### Screenshots (Images tab)

Optional for addons, but they help a lot. Take **real in-game screenshots** (not AI-made images). Shot list:
1. The export window with the options panel, on a nicely lit background.
2. The minimap button, close up, with its hover tooltip showing.
3. The export text in the window (scrolled to the gear section).
4. The generated prompt in the window.
5. Optional: an AI chat reply to a real export (crop out anything personal).

---

## 3. Packaging the zip

**What goes in:** only the `GearExport` folder, with these files directly inside it:

```
GearExport-v1.1.0.zip
  GearExport/
    GearExport.toc
    Config.lua
    GearExport.lua
    icon.tga
```

**What stays out:** `art/`, `README.md`, `CONTRIBUTING.md`, `CLAUDE.md`, `CURSEFORGE.md`, and anything else in the repo.

**How to make it on Windows:**
1. Right-click the `GearExport` folder (the folder itself, not the files inside it).
2. Choose **Send to > Compressed (zipped) folder** (Windows 11: **Compress to ZIP file**).
3. Rename the zip to `GearExport-v1.1.0.zip`.

**Check it:** open the zip. You should see one folder, `GearExport`, and the four files inside it. Not files loose at the top, and not `GearExport/GearExport/...`.

Rules: it must be a real `.zip` (not a renamed `.rar`), and no Mac files like `__MACOSX` or `.DS_Store`.

---

## 4. Upload form (Files tab, "Upload file")

| Field | What to enter |
|---|---|
| File | `GearExport-v1.1.0.zip` |
| Display name | `GearExport v1.1.0` |
| Release type | **Beta** for the first upload. Beta and Alpha files are not auto-installed by the CurseForge app unless users opt in, so early bugs reach fewer people. Switch to **Release** once a few people have used it without problems. Note: the project only shows up in the CurseForge app once it has at least one Release file. |
| Release options | Publish when approved |
| Game version | **Forever (16001)**. CurseForge lists Forever as its own game version, separate from Classic Era. Make sure the `## Interface:` line in the `.toc` says `16001`. |
| Changelog | Required. See below. |
| Related projects | None (no dependencies) |

**Changelog for 1.1.0** (first public release):

```
First public release.

- Exports gear with full tooltips, unbuffed stats, combat ratings, talents, professions and active buffs
- New ready-made AI prompt with preferences for gear sources, Auction House budget, look-ahead levels, goal and play style; saved per character
- Two-step copy: prompt first, export second
- Custom minimap and AddOns list icon
- Zero stats hidden; hit/crit/haste ratings combined when they match
- Fixed charge text on poisoned weapons and doubled words on thrown weapons
```

---

## 5. Moderation

- After upload the file shows **Under Review**. Every file goes through automated checks plus a manual review, including every future update.
- Three outcomes: **approved**, **changes requested** (you get notes at https://www.curseforge.com/my-notifications), or **rejected**.
- Common reasons projects get sent back:
  - description too vague, too long or generic
  - name not unique, or contains the game name or a version number
  - wrong file structure
  - copyrighted art in the logo or images
  - missing changelog
- If it is sent back: **fix what they asked and resubmit. Do not delete the project and upload it again**; CurseForge says that only makes things harder.
- Approval times vary; there is no queue position shown.

---

## 6. Releasing updates

For each new version:
1. Make and test the changes in game.
2. Bump `## Version:` in `GearExport.toc` (for example `1.1.1` for fixes, `1.2.0` for features).
3. Write a short changelog of what changed. Required on every file; uploads with no real changes are not allowed.
4. Zip the `GearExport` folder exactly as in section 3, named with the new version.
5. Upload it on the project's Files tab. It goes through review again.

**Patch day:** when Forever gets a patch that changes the interface number:
1. In game, run `/run print((select(4, GetBuildInfo())))` to get the new number.
2. Change the `## Interface:` line in `GearExport.toc`.
3. Test, bump the version, and upload with the new game version selected.

The prompt reads the game version automatically, so it needs no change.

**Optional, later: automatic uploads from GitHub.** Once the project exists, CurseForge gives it a project ID. Add `## X-Curse-Project-ID: <id>` to the `.toc`, and a GitHub Actions workflow using the BigWigs packager can build the zip and upload it to CurseForge every time you push a version tag. Not needed for the first release.

---

## 7. Policy checks (do these right before submitting)

- [ ] Logo and screenshots contain **no Blizzard art** (our logo is original).
- [ ] Screenshots are **real in-game captures**. If any image is AI-edited in a way that could misrepresent the addon, it needs a visible disclaimer.
- [ ] Description mentions it was **vibe coded with Claude** (your choice; see section 2).
- [ ] Name has no game name, class name or version number.
- [ ] Avatar is 400x400 PNG.
- [ ] Changelog filled in.
- [ ] No external **download** links in the description. A link to the GitHub repo for bug reports is fine, at the bottom.
- [ ] Description only lists features that are in the uploaded file.
- [ ] The addon respects Blizzard's addon rules (it only reads your own character's data; no automation).

---

## Sources

- [Creating and submitting a project](https://support.curseforge.com/en/support/solutions/articles/9000197241-creating-and-submitting-a-project): steps and upload fields
- [CurseForge moderation policies](https://support.curseforge.com/en/support/solutions/articles/9000197279): name, summary, avatar (400x400), changelog, links, AI image disclosure
- [How to pass moderation review](https://blog.curseforge.com/how-to-pass-moderation-review-on-curseforge-2/): description and naming tips, common rejections
- [Project statuses](https://support.curseforge.com/en/support/solutions/articles/9000197905-project-statuses-101)
- [Project page tips](https://support.curseforge.com/support/solutions/articles/9000199552): licenses, page text
- [Copyright claims and license conflicts](https://support.curseforge.com/support/solutions/articles/9000222335-submitting-a-copyright-claim-on-curseforge)
- [WoW addon categories](https://www.curseforge.com/wow/addon)
- [Using the BigWigs packager with GitHub Actions](https://warcraft.wiki.gg/wiki/Using_the_BigWigs_Packager_with_GitHub_Actions): automatic uploads
- [WoW Forever addon versions](https://games.gg/world-of-warcraft/guides/wow-forever-addons-how-to-install-them-and-which-ones-work/): Forever is listed as its own game version (16001)
