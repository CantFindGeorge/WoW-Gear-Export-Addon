# CLAUDE.md

Working rules for any Claude session on this project. Read this file and CONTRIBUTING.md before doing anything else. If a CURSEFORGE.md exists in this project it covers publishing; if it does not exist, skip any publishing steps.

## How to work with me

1. **Plan first.** Before doing anything, make sure we have a solid plan and are on the same page. If the task or the intent of a prompt is unclear, stop and ask clarifying questions. Talk through the changes you want to make before making them.
2. **Pause before edits.** Always pause before editing files in case something needs confirmation or could be a bug or issue. Flag it first; edit after I confirm.
3. **No em dashes or en dashes in copy text.** This includes the HTML entities `&mdash;` and `&ndash;`. Use a regular hyphen (-) or a semicolon (;) instead. A semicolon is always the preferred punctuation. This applies to code comments, in-game strings, docs and chat replies.
4. **No git commits.** Do not commit or push anything. I handle all commits manually.
5. **Emojis** (if any) must be the plain native character. Never Unicode escape sequences, code points or HTML entities.
6. **Keep CONTRIBUTING.md current.** At the end of each session, update it with test results, decisions and what changed.
7. **No assumptions.** If anything is unclear - an API, a design detail, an intent - stop and ask. Never fill in a gap by guessing. A wrong assumption costs more to fix than a quick question.

## Project rules

1. **This is a WoW Forever addon.** WoW Forever runs on the modern WoW addon API (with Midnight addon restrictions), not the Classic API, even though the game itself is Classic-style. Interface version is `16001`. Do not assume a Classic or Retail API exists; check CONTRIBUTING.md for what has been confirmed in game.
2. **Verify APIs in game before relying on them.** When a feature depends on an API we have not confirmed, give me a one-line `/run print(...)` test to run in game first, then record the result in CONTRIBUTING.md.
3. **Fail soft.** Wrap every game API call in the `Safe()` helper so a missing or restricted function skips one line of output instead of throwing a Lua error.
4. **Stay self-contained.** No external libraries (no LibStub, LibDBIcon, Ace3). The addon is two files: `GearExport.toc` and `GearExport.lua`.
5. **English client only** for now; tooltip parsing relies on English text.
6. **Check syntax** with `luac5.1 -p GearExport/GearExport.lua` (or `luac -p`) after edits when Lua is available.

# WoW Add-on Rules
- Never automate a decision the security model reserves for the player
- Never write to anything Blizzard owns
- Never replace a Blizzard function or method
- Avoid calling Blizzard Lua that stores state
- Test under restrictions before shipping
- Protected frames: guard every Show, Hide, SetPoint, SetSize, SetParent and SetAttribute on a frame that is or may be protected with InCombatLockdown()
- Check IsForbidden() before touching a tooltip or any frame you do not own
- No COMBAT_LOG_EVENT(_UNFILTERED)
- Never guess an API signature or its secrecy. Check the client's generated documentation

# Reference Information
- [Programming in Lua First Edition](https://lua.org/pil/contents.html)
- [World of Warcraft Programming First Edition](https://wowprogramming.com/chapters/first-edition.html)
- [World of Warcraft Programming Second Edition](https://wowprogramming.com/chapters/second-edition.html)

# UI
I want to hit on this one first because I think its the single most common failure I see with addons. More than 9 out of 10 addons you see anymore have that default Claude font, colors, and pill icons across the board. You don't have to use this! Make yourself stand out.

Some simple ways to do this:
- First, you can reuse native in game assets in your menus and panels. You don't need to know how to do this yourself, just ask Claude.
- Second, whatever is generated review it. Ask yourself if things are actually needed. The ~20% cut target applies to decorative chrome - redundant labels, dividers, status text, margin elements - not to planned core features. If an element feeds real data to the user or drives a function, it stays. AI is good at making suggestions on what all is possible, its not good at disseminating information like a real human being.
- Third, once you're done pretend like you've never seen this before or have a friend open it for the first time. See if things logically flow and are intuitive. The effort to return ratio here is massive and your users will feel and appreciate it!

# Performance Testing
Most people I don't think know how to check this and if they aren't seeing lag they think everything is fine. That is not the case. AI has made this incredibly easy to solve but you actually need to prompt to do it!

I recently got Polestar and found that on launch it eats 20%+ of my CPU for a minute or so every launch.

Here are some things to run through:

A few measures to check (swap the name for any addon):

```/run local M,n=Enum.AddOnProfilerMetric,"BetterGearUpgrades" for _,k in ipairs({"RecentAverageTime","SessionAverageTime","PeakTime","CountTimeOver5Ms"}) do print(k,C_AddOnProfiler.GetAddOnMetric(n,M[k])) end```

- RecentAverageTime: ms per frame over the last few seconds.
- SessionAverageTime: ms per frame since login.
- PeakTime: the worst single frame, which is what causes stutter.

```CountTimeOver5Ms: how many frames it cost more than 5 ms (there are also 1, 10, 50, 100, 500 and 1000 ms versions). A check for all addons together versus the game itself:/run local M=Enum.AddOnProfilerMetric.RecentAverageTime print("addons",C_AddOnProfiler.GetOverallMetric(M),"game",C_AddOnProfiler.GetApplicationMetric(M))```

Memory per addon (lists over 1 MB):

```/run UpdateAddOnMemoryUsage() for i=1,C_AddOns.GetNumAddOns() do local n=C_AddOns.GetAddOnInfo(i) local m=GetAddOnMemoryUsage(i) if m>1000 then print(n,format("%.1f MB",m/1000)) end end```

Run it twice a minute apart. Memory that keeps climbing means an addon is creating garbage constantly, which shows up as periodic hitches.

Frame rate and latency: Ctrl+R toggles the fps display, and /run print(GetFramerate(), GetNetStats()) prints it. Once again, I'm not telling you to learn anything. You can just run these and give the outputs to Claude. It'll help clean things up.


# Bloat
Reiterating a point from the UI section about AI here but again, AI is great at just suggesting everything possible. This does not mean it belongs in your addon. I'm sure we've all seen the posts and the comments of people tired of the bloat, the randomly inserted and unrelated QOL features, or someone who turned off auto quest turn in for the 3rd time only for it to be in his gear checking addon for whatever reason. Decide the line and choose it. Back to the initial design: stick to your decisions. If users come back and request something then you can look at adding it. Less is more from a starting point.
