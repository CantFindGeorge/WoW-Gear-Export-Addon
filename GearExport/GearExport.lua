-- Gear Export
-- Builds a plain text summary of your character (level, stats, gear, professions)
-- and shows it in a window so you can copy it with Ctrl+C.
-- Open with /gearexport or the minimap button.

local ADDON_NAME = ...
local GE = {}

------------------------------------------------------------
-- Constants
------------------------------------------------------------

local GE_GAME_NAME = "World of Warcraft: Forever"

local GE_BUDGET_TIERS = {
    { name = "Zero",    pct = 0   },
    { name = "Cheap",   pct = 5   },
    { name = "Low",     pct = 15  },
    { name = "Mid",     pct = 30  },
    { name = "High",    pct = 50  },
    { name = "Splurge", pct = 100 },
}

local GE_SOURCE_LABELS = {
    { key = "quests",     label = "Quests" },
    { key = "dungeons",   label = "Dungeons" },
    { key = "crafting",   label = "My crafting" },
    { key = "crafted",    label = "Crafted by others" },
    { key = "worlddrops", label = "World drops / BoE" },
    { key = "rep",        label = "Rep / vendors" },
    { key = "pvp",        label = "PvP" },
    { key = "raids",      label = "Raids" },
}

local GE_DEFAULTS = {
    sources   = { quests=true, dungeons=true, crafting=true, crafted=true, worlddrops=true, rep=true, pvp=false, raids=false },
    budget    = "Low",
    lookahead = "Next 5 levels",
    playstyle = "Solo",
    notes     = "",
}

local GE_PROMPT = [[I'm playing {GAME_NAME} (Blizzard's 2026 "Classic Plus" game, game version {GAME_VERSION}). I want help finding gear upgrades for my character.

My character export (gear, stats, talents and professions) is coming in my NEXT message. Please don't start yet; just reply that you're ready and wait for it.

IMPORTANT: Forever has new zones, dungeons and items that may be newer than your training data (item IDs above 270000 are Forever-only). If you can search the web, look items up on Wowhead or another Forever database before recommending them. Never invent an item, its stats or where it comes from. If you can't verify something, ask me to check it on Wowhead and I'll tell you what it says.

My preferences:
- Gear sources I'm open to: {SOURCES}
- Auction House budget: {BUDGET}
- Look ahead: {LOOKAHEAD}
- I usually play: {SOLO_OR_GROUP}
- Current zone: {ZONE}
- Notes: {NOTES}

Once you have my export, here's what I'd like back:
1. The best upgrades, ordered by how much they improve my character compared with the effort to get them.
2. For each one: slot, item name, what it replaces, why it's better (the stat change), where to get it (quest name and who gives it, dungeon and boss, recipe, or rough AH price), and the level needed.
3. Any slot where my current item is already fine; say so and skip it.
4. Quick wins I can do right now in or near my current zone.
5. Ask me questions only if something critical is missing; otherwise give your best recommendations.

The stats in my export are unbuffed; any active buffs are listed separately.]]

local GE_ABOUT = [[HOW TO USE GEAR EXPORT

Step 1 - Open the Prompt tab and set your preferences.
Step 2 - Click Select All, then press Ctrl+C. Paste into a new AI chat (Claude, ChatGPT, etc.). The AI will say it is ready and wait.
Step 3 - Switch to the Export tab. Click Select All, Ctrl+C, and paste as your next message. The AI will analyze your gear and suggest upgrades.

TIP: Remove your buffs before exporting for the most accurate stat numbers, then click Refresh.

GEAR SOURCES
Check the sources you are open to for gear upgrades. PvP and Raids are off by default since they are less relevant while leveling.

AH BUDGET
How much you are willing to spend per upgrade at the Auction House, as a percent of your current gold on hand.

  Zero    - No Auction House purchases.
  Cheap   - Up to 5% of your gold per upgrade.
  Low     - Up to 15% per upgrade.
  Mid     - Up to 30% per upgrade.
  High    - Up to 50% per upgrade.
  Splurge - Up to 100% (anything you can currently afford).

LOOK AHEAD
  Current level  - Only suggest upgrades for your current level.
  Next 5 levels  - Include upgrades for the next 5 levels.
  Next 10 levels - Plan up to 10 levels ahead.

PLAY STYLE
  Solo  - Questing, leveling and farming alone.
  Duo   - Playing with one other person.
  Group - Dungeons and grouped content (3 or more).]]

------------------------------------------------------------
-- Helpers
------------------------------------------------------------

-- Call a function safely; returns nil instead of erroring if the API
-- does not exist in this client or the value is unavailable.
local function Safe(fn, ...)
    if type(fn) ~= "function" then return nil end
    local results = { pcall(fn, ...) }
    if not results[1] then return nil end
    return unpack(results, 2)
end

local function StripColors(text)
    if not text then return nil end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
    text = text:gsub("|r", "")
    text = text:gsub("|T.-|t", "")      -- inline textures
    text = text:gsub("|A.-|a", "")      -- inline atlases
    text = text:gsub("|H.-|h(.-)|h", "%1") -- hyperlinks
    -- WoW grammar escape: "54 |4Charge:Charges;" -> "54 Charges"
    text = text:gsub("(%d+)(%s*)|4([^:]-):([^;]-);", function(n, sp, sing, plural)
        return n .. sp .. (tonumber(n) == 1 and sing or plural)
    end)
    text = text:gsub("|4[^:]-:[^;]-;", "") -- remove any leftover |4 patterns
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function IsGrayColor(r, g, b)
    if not (r and g and b) then return false end
    return r < 0.6 and g < 0.6 and b < 0.6
        and math.abs(r - g) < 0.15 and math.abs(g - b) < 0.15
end

local function Round(n, places)
    if type(n) ~= "number" then return nil end
    local m = 10 ^ (places or 0)
    return math.floor(n * m + 0.5) / m
end

local function Pct(n)
    local r = Round(n, 2)
    if not r then return nil end
    return string.format("%.2f%%", r)
end

local QUALITY_NAMES = {
    [0] = "Poor", [1] = "Common", [2] = "Uncommon", [3] = "Rare",
    [4] = "Epic", [5] = "Legendary", [6] = "Artifact", [7] = "Heirloom",
}

local function GetItemInfoCompat(link)
    if C_Item and C_Item.GetItemInfo then
        return Safe(C_Item.GetItemInfo, link)
    end
    return Safe(GetItemInfo, link)
end

------------------------------------------------------------
-- Active buff list
------------------------------------------------------------

function GE.GetBuffNames()
    local names = {}
    local i = 1
    while true do
        local name
        if C_UnitAuras and C_UnitAuras.GetBuffDataByIndex then
            local data = Safe(C_UnitAuras.GetBuffDataByIndex, "player", i)
            name = data and data.name
        end
        if not name then
            name = Safe(UnitBuff, "player", i)
        end
        if not name then break end
        table.insert(names, name)
        i = i + 1
    end
    return names
end

------------------------------------------------------------
-- Character header
------------------------------------------------------------

local function BuildHeader(lines)
    local name = Safe(UnitName, "player") or "Unknown"
    local realm = Safe(GetRealmName) or ""
    local level = Safe(UnitLevel, "player") or "?"
    local race = Safe(UnitRace, "player") or ""
    local className = Safe(UnitClass, "player") or ""
    local sex = Safe(UnitSex, "player")
    local sexText = (sex == 2 and "Male") or (sex == 3 and "Female") or nil

    table.insert(lines, "=== WOW FOREVER CHARACTER EXPORT ===")
    table.insert(lines, "Name: " .. name .. (realm ~= "" and (" (" .. realm .. ")") or ""))
    table.insert(lines, "Level: " .. tostring(level))
    table.insert(lines, "Race: " .. race .. (sexText and (" (" .. sexText .. ")") or ""))
    table.insert(lines, "Class: " .. className)
    local copper = Safe(GetMoney) or 0
    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = copper % 100
    table.insert(lines, string.format("Gold: %dg %ds %dc", g, s, c))
    table.insert(lines, "Exported: " .. (Safe(date, "%Y-%m-%d %H:%M") or "unknown"))
    local buffNames = GE.GetBuffNames()
    local buffText = #buffNames > 0 and table.concat(buffNames, ", ") or "none"
    table.insert(lines, "Active buffs: " .. buffText)
    table.insert(lines, "")
end

------------------------------------------------------------
-- Character stats
------------------------------------------------------------

local PRIMARY_STATS = { "Strength", "Agility", "Stamina", "Intellect", "Spirit" }
local SPELL_SCHOOLS = { [2] = "Holy", [3] = "Fire", [4] = "Nature", [5] = "Frost", [6] = "Shadow", [7] = "Arcane" }
local RESISTANCES = { [2] = "Fire", [3] = "Nature", [4] = "Frost", [5] = "Shadow", [6] = "Arcane" }

-- Hit/crit/haste ratings: show one line when melee/ranged/spell are equal, split when they differ
local RATING_TRIPLES = {
    { label = "Hit Rating",   melee = "CR_HIT_MELEE",   ranged = "CR_HIT_RANGED",   spell = "CR_HIT_SPELL" },
    { label = "Crit Rating",  melee = "CR_CRIT_MELEE",  ranged = "CR_CRIT_RANGED",  spell = "CR_CRIT_SPELL" },
    { label = "Haste Rating", melee = "CR_HASTE_MELEE", ranged = "CR_HASTE_RANGED", spell = "CR_HASTE_SPELL" },
}
-- Ratings that have only one value
local RATING_SINGLES = {
    { "CR_EXPERTISE",              "Expertise Rating" },
    { "CR_DEFENSE_SKILL",          "Defense Rating" },
    { "CR_DODGE",                  "Dodge Rating" },
    { "CR_PARRY",                  "Parry Rating" },
    { "CR_BLOCK",                  "Block Rating" },
    { "CR_RESILIENCE_CRIT_TAKEN",  "Resilience" },
    { "CR_MASTERY",                "Mastery Rating" },
    { "CR_VERSATILITY_DAMAGE_DONE","Versatility Rating" },
}

-- Forward declaration; body is assigned after SLOTS below
local SumGearStats

local function AddStat(lines, label, value)
    if value ~= nil then
        table.insert(lines, label .. ": " .. tostring(value))
    end
end

local function BuildStats(lines)
    table.insert(lines, "=== CHARACTER STATS ===")

    AddStat(lines, "Health", Safe(UnitHealthMax, "player"))

    local powerType, powerToken = Safe(UnitPowerType, "player")
    local maxPower = Safe(UnitPowerMax, "player")
    if maxPower and maxPower > 0 then
        local label = powerToken and (powerToken:sub(1, 1) .. powerToken:sub(2):lower()) or "Power"
        AddStat(lines, label, maxPower)
    end
    -- Druids and others: always show mana if they have it as a secondary pool
    if powerType ~= 0 then
        local mana = Safe(UnitPowerMax, "player", 0)
        if mana and mana > 0 then AddStat(lines, "Mana", mana) end
    end

    -- Primary stats (unbuffed where possible)
    local gearStats = SumGearStats()
    for i, statName in ipairs(PRIMARY_STATS) do
        local _, total, posBuff, negBuff = Safe(UnitStat, "player", i)
        if total then
            if gearStats then
                local bonus = (posBuff or 0) + (negBuff or 0)
                local gearSum = gearStats[i] or 0
                -- naked_base = total - bonus (excludes gear, enchants, talents AND buffs)
                local unbuffed = total - bonus + gearSum
                if unbuffed > total then
                    -- Parsing overcount; fall back to total
                    AddStat(lines, statName, total)
                elseif bonus > gearSum then
                    AddStat(lines, statName, string.format("%d (%d with buffs)", unbuffed, total))
                else
                    AddStat(lines, statName, unbuffed)
                end
            else
                local bonus = (posBuff or 0) + (negBuff or 0)
                if bonus ~= 0 then
                    AddStat(lines, statName, string.format("%d (base %d, %+d from buffs)", total, total - bonus, bonus))
                else
                    AddStat(lines, statName, total)
                end
            end
        end
    end

    -- Armor
    local _, effectiveArmor = Safe(UnitArmor, "player")
    if effectiveArmor and effectiveArmor > 0 then AddStat(lines, "Armor", effectiveArmor) end

    -- Melee / ranged attack power
    local apBase, apPos, apNeg = Safe(UnitAttackPower, "player")
    if apBase then AddStat(lines, "Melee Attack Power", apBase + (apPos or 0) + (apNeg or 0)) end
    local rapBase, rapPos, rapNeg = Safe(UnitRangedAttackPower, "player")
    if rapBase and rapBase > 0 then AddStat(lines, "Ranged Attack Power", rapBase + (rapPos or 0) + (rapNeg or 0)) end

    -- Melee / ranged numbers
    local meleeCrit = Safe(GetCritChance)
    if meleeCrit and meleeCrit > 0 then AddStat(lines, "Melee Crit", Pct(meleeCrit)) end
    local rangedCrit = Safe(GetRangedCritChance)
    if rangedCrit and rangedCrit > 0 then AddStat(lines, "Ranged Crit", Pct(rangedCrit)) end
    local hit = Safe(GetHitModifier)
    if hit then AddStat(lines, "Hit Bonus (non-rating)", Pct(hit)) end
    local speedMain, speedOff = Safe(UnitAttackSpeed, "player")
    if speedMain then
        AddStat(lines, "Attack Speed", string.format("%.2f", speedMain) .. (speedOff and string.format(" / %.2f off-hand", speedOff) or ""))
    end

    -- Haste (only shown when above zero)
    local meleeHaste = Safe(GetMeleeHaste)
    if meleeHaste and meleeHaste > 0 then AddStat(lines, "Melee Haste", Pct(meleeHaste)) end
    local rangedHaste = Safe(GetRangedHaste)
    if rangedHaste and rangedHaste > 0 then AddStat(lines, "Ranged Haste", Pct(rangedHaste)) end
    local spellHaste = Safe(UnitSpellHaste, "player")
    if spellHaste and spellHaste > 0 then AddStat(lines, "Spell Haste", Pct(spellHaste)) end

    -- Expertise (only shown when above zero)
    local expertise = Safe(GetExpertise)
    if expertise and expertise > 0 then AddStat(lines, "Expertise", expertise) end

    -- Defense
    local defBase, defMod = Safe(UnitDefense, "player")
    if defBase and defBase > 0 then AddStat(lines, "Defense", defBase + (defMod or 0)) end
    local dodge = Safe(GetDodgeChance)
    if dodge and dodge > 0 then AddStat(lines, "Dodge", Pct(dodge)) end
    local parry = Safe(GetParryChance)
    if parry and parry > 0 then AddStat(lines, "Parry", Pct(parry)) end
    local blockChance = Safe(GetBlockChance)
    if blockChance and blockChance > 0 then
        AddStat(lines, "Block", Pct(blockChance))
        local blockValue = Safe(GetShieldBlock)
        if blockValue and blockValue > 0 then AddStat(lines, "Block Value", blockValue) end
    end

    -- Spell numbers: report the highest school, list others only if they differ
    local bestDmg, bestCrit = nil, nil
    local dmgBySchool, critBySchool = {}, {}
    for school, schoolName in pairs(SPELL_SCHOOLS) do
        local d = Safe(GetSpellBonusDamage, school)
        local c = Safe(GetSpellCritChance, school)
        if d then dmgBySchool[schoolName] = d; if not bestDmg or d > bestDmg then bestDmg = d end end
        if c then critBySchool[schoolName] = c; if not bestCrit or c > bestCrit then bestCrit = c end end
    end
    if bestDmg and bestDmg > 0 then
        local minDmg = bestDmg
        for _, d in pairs(dmgBySchool) do if d < minDmg then minDmg = d end end
        local parts = {}
        for school = 2, 7 do
            local d = dmgBySchool[SPELL_SCHOOLS[school]]
            if d and d > minDmg then table.insert(parts, SPELL_SCHOOLS[school] .. " " .. d) end
        end
        AddStat(lines, "Spell Damage", minDmg .. (#parts > 0 and (" (higher for: " .. table.concat(parts, ", ") .. ")") or ""))
    end
    local healing = Safe(GetSpellBonusHealing)
    if healing and healing > 0 then AddStat(lines, "Bonus Healing", healing) end
    if bestCrit and bestCrit > 0 then AddStat(lines, "Spell Crit", Pct(bestCrit)) end
    local spellHit = Safe(GetSpellHitModifier)
    if spellHit then AddStat(lines, "Spell Hit Bonus (non-rating)", Pct(spellHit)) end

    -- Mana regen
    local regenBase, regenCasting = Safe(GetManaRegen)
    if regenBase and regenBase > 0 then
        AddStat(lines, "Mana Regen (per sec, not casting / casting)", string.format("%.1f / %.1f", regenBase, regenCasting or 0))
    end

    -- Resistances
    local resParts = {}
    for i = 2, 6 do
        local _, total = Safe(UnitResistance, "player", i)
        if total and total > 0 then table.insert(resParts, RESISTANCES[i] .. " " .. total) end
    end
    if #resParts > 0 then AddStat(lines, "Resistances", table.concat(resParts, ", ")) end

    -- Ratings from gear (only shown when above zero)
    local ratingLines = {}
    local tripleSuffix = { " (melee)", " (ranged)", " (spell)" }
    for _, grp in ipairs(RATING_TRIPLES) do
        local vals, ids = {}, { _G[grp.melee], _G[grp.ranged], _G[grp.spell] }
        for i, id in ipairs(ids) do
            if id then
                local r = Safe(GetCombatRating, id)
                if r and r > 0 then vals[i] = r end
            end
        end
        local vM, vR, vS = vals[1], vals[2], vals[3]
        if vM or vR or vS then
            if vM == vR and vR == vS and vM then
                local bonus = Safe(GetCombatRatingBonus, ids[1])
                local text = tostring(vM) .. (bonus and bonus > 0 and " (+" .. Pct(bonus) .. ")" or "")
                table.insert(ratingLines, { grp.label, text })
            else
                for i, v in ipairs(vals) do
                    if v then
                        local bonus = Safe(GetCombatRatingBonus, ids[i])
                        local text = tostring(v) .. (bonus and bonus > 0 and " (+" .. Pct(bonus) .. ")" or "")
                        table.insert(ratingLines, { grp.label .. tripleSuffix[i], text })
                    end
                end
            end
        end
    end
    for _, r in ipairs(RATING_SINGLES) do
        local id = _G[r[1]]
        if id then
            local rating = Safe(GetCombatRating, id)
            if rating and rating > 0 then
                local bonus = Safe(GetCombatRatingBonus, id)
                local text = tostring(rating)
                if bonus and bonus > 0 then text = text .. " (+" .. Pct(bonus) .. ")" end
                table.insert(ratingLines, { r[2], text })
            end
        end
    end
    if #ratingLines > 0 then
        table.insert(lines, "")
        table.insert(lines, "--- Ratings from gear ---")
        for _, rl in ipairs(ratingLines) do AddStat(lines, rl[1], rl[2]) end
    end

    table.insert(lines, "")
end

------------------------------------------------------------
-- Equipped gear
------------------------------------------------------------

local SLOTS = {
    { "HeadSlot", "Head" }, { "NeckSlot", "Neck" }, { "ShoulderSlot", "Shoulder" },
    { "BackSlot", "Back" }, { "ChestSlot", "Chest" }, { "WristSlot", "Wrist" },
    { "HandsSlot", "Hands" }, { "WaistSlot", "Waist" }, { "LegsSlot", "Legs" },
    { "FeetSlot", "Feet" }, { "Finger0Slot", "Ring 1" }, { "Finger1Slot", "Ring 2" },
    { "Trinket0Slot", "Trinket 1" }, { "Trinket1Slot", "Trinket 2" },
    { "MainHandSlot", "Main Hand" }, { "SecondaryHandSlot", "Off Hand" },
    { "RangedSlot", "Ranged" }, { "AmmoSlot", "Ammo" },
}

-- Tooltip lines that add noise without helping gear decisions
local SKIP_PATTERNS = {
    "^Durability", "^Soulbound", "^Binds when", "^Binds to", "^Account Bound",
    "^Sell Price", "^<.*>$", "^Item Level", "^Unique", "^Shift",
}

local function ShouldSkip(text)
    for _, pattern in ipairs(SKIP_PATTERNS) do
        if text:find(pattern) then return true end
    end
    return false
end

-- Primary-stat keys for tooltip parsing (lowercase)
local STAT_KEYS = { strength = 1, agility = 2, stamina = 3, intellect = 4, spirit = 5 }

-- Sum primary stats from all equipped items' tooltips.
-- Returns {str, agi, sta, int, spi} totals, or nil if C_TooltipInfo is unavailable.
SumGearStats = function()
    if not (C_TooltipInfo and C_TooltipInfo.GetInventoryItem) then return nil end
    local totals = {0, 0, 0, 0, 0}
    for _, slot in ipairs(SLOTS) do
        local slotId = Safe(GetInventorySlotInfo, slot[1])
        local link = slotId and Safe(GetInventoryItemLink, "player", slotId)
        if link then
            local data = Safe(C_TooltipInfo.GetInventoryItem, "player", slotId)
            if data and data.lines then
                for li, line in ipairs(data.lines) do
                    if li > 1 and line.leftText then
                        local lc = line.leftColor
                        local skip = lc and IsGrayColor(lc.r, lc.g, lc.b)
                        if not skip then
                            local s = StripColors(line.leftText)
                            if s then
                                -- "+N StatName" plain stat lines, e.g. "+5 Agility"
                                local nStr, stat = s:match("^%+(%d+) (%a+)$")
                                if nStr then
                                    local idx = STAT_KEYS[stat:lower()]
                                    if idx then totals[idx] = totals[idx] + tonumber(nStr) end
                                end
                                -- Enchant lines, e.g. "Enchanted: Stamina +2 and Armor +16"
                                if s:find("^Enchanted:") then
                                    for stat2, nStr2 in s:gmatch("(%a+) %+(%d+)") do
                                        local idx = STAT_KEYS[stat2:lower()]
                                        if idx then totals[idx] = totals[idx] + tonumber(nStr2) end
                                    end
                                    for nStr2, stat2 in s:gmatch("%+(%d+) (%a+)") do
                                        local idx = STAT_KEYS[stat2:lower()]
                                        if idx then totals[idx] = totals[idx] + tonumber(nStr2) end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return totals
end

-- Hidden tooltip for older clients that lack C_TooltipInfo
local scanTip
local function GetLegacyTooltipLines(slotId)
    if not scanTip then
        scanTip = CreateFrame("GameTooltip", "GearExportScanTooltip", UIParent, "GameTooltipTemplate")
    end
    scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
    scanTip:ClearLines()
    scanTip:SetInventoryItem("player", slotId)
    local out = {}
    for i = 1, scanTip:NumLines() do
        local left = _G["GearExportScanTooltipTextLeft" .. i]
        local right = _G["GearExportScanTooltipTextRight" .. i]
        table.insert(out, {
            left = left and left:IsShown() and left:GetText() or nil,
            right = right and right:IsShown() and right:GetText() or nil,
        })
    end
    scanTip:Hide()
    return out
end

local function GetTooltipLines(slotId)
    if C_TooltipInfo and C_TooltipInfo.GetInventoryItem then
        local data = Safe(C_TooltipInfo.GetInventoryItem, "player", slotId)
        if data and data.lines then
            local out = {}
            for _, line in ipairs(data.lines) do
                table.insert(out, { left = line.leftText, right = line.rightText })
            end
            return out
        end
    end
    return GetLegacyTooltipLines(slotId)
end

local function BuildGear(lines)
    table.insert(lines, "=== EQUIPPED GEAR ===")
    for _, slot in ipairs(SLOTS) do
        local slotId = Safe(GetInventorySlotInfo, slot[1])
        if slotId then
            local link = Safe(GetInventoryItemLink, "player", slotId)
            if link then
                local name, _, quality, itemLevel = GetItemInfoCompat(link)
                name = name or StripColors(link:match("%[(.-)%]")) or "Unknown item"
                local itemId = link:match("item:(%d+)")
                local enchantId = link:match("item:%d+:(%d*)")

                local info = {}
                if quality and QUALITY_NAMES[quality] then table.insert(info, QUALITY_NAMES[quality]) end
                if itemLevel then table.insert(info, "iLvl " .. itemLevel) end
                if itemId then table.insert(info, "ItemID " .. itemId) end
                table.insert(lines, string.format("[%s] %s (%s)", slot[2], name, table.concat(info, ", ")))

                local tipLines = Safe(GetTooltipLines, slotId) or {}
                for i, tl in ipairs(tipLines) do
                    if i > 1 then -- line 1 is the item name
                        local left = StripColors(tl.left)
                        local right = StripColors(tl.right)
                        if left == "" then left = nil end
                        if right == "" then right = nil end
                        local text = left
                        if left and right and left ~= right then
                            text = left .. ", " .. right
                        elseif left and right then
                            text = left -- identical on both sides; print once
                        elseif right then
                            text = right
                        end
                        if text and not ShouldSkip(text) then
                            table.insert(lines, "  " .. text)
                        end
                    end
                end
                if enchantId and enchantId ~= "" and enchantId ~= "0" then
                    table.insert(lines, "  (Has enchant, EnchantID " .. enchantId .. ")")
                end
            else
                table.insert(lines, string.format("[%s] (empty)", slot[2]))
            end
        end
    end
    table.insert(lines, "")
end

------------------------------------------------------------
-- Professions
------------------------------------------------------------

local function BuildProfessions(lines)
    table.insert(lines, "=== PROFESSIONS ===")
    local found = false
    if type(GetProfessions) == "function" then
        -- Return order: primary 1, primary 2, archaeology, fishing, cooking, first aid
        local p1, p2, arch, fish, cook, firstAid = GetProfessions()
        local order = {
            { p1, "Profession" }, { p2, "Profession" },
            { firstAid, "Secondary" }, { cook, "Secondary" }, { fish, "Secondary" }, { arch, "Secondary" },
        }
        for _, entry in ipairs(order) do
            if entry[1] then
                local name, _, rank, maxRank, _, _, _, modifier = Safe(GetProfessionInfo, entry[1])
                if name then
                    local bonus = (modifier and modifier > 0) and string.format(" (+%d bonus)", modifier) or ""
                    table.insert(lines, string.format("%s: %d/%d%s [%s]", name, rank or 0, maxRank or 0, bonus, entry[2]))
                    found = true
                end
            end
        end
    end
    if not found then
        table.insert(lines, "(none found)")
    end
    table.insert(lines, "")
end

------------------------------------------------------------
-- Build everything
------------------------------------------------------------

function GE.BuildExport()
    local lines = {}
    BuildHeader(lines)
    BuildStats(lines)
    BuildGear(lines)
    BuildProfessions(lines)
    table.insert(lines, "=== END OF EXPORT ===")
    return table.concat(lines, "\n")
end

function GE.BuildPrompt()
    local db = GearExportCharDB or GE_DEFAULTS
    local _, _, _, buildNum = Safe(GetBuildInfo)
    local version = buildNum and tostring(buildNum) or "unknown"
    local zone = Safe(GetRealZoneText) or Safe(GetZoneText) or "Unknown"

    local budgetName = db.budget or GE_DEFAULTS.budget
    local tier
    for _, t in ipairs(GE_BUDGET_TIERS) do
        if t.name == budgetName then tier = t; break end
    end
    tier = tier or GE_BUDGET_TIERS[3]
    local budgetStr
    if tier.pct == 0 then
        budgetStr = "Zero (no Auction House)"
    else
        budgetStr = string.format("%s (up to %d%% of gold per upgrade)", tier.name, tier.pct)
    end

    local srcParts = {}
    local sources = db.sources or GE_DEFAULTS.sources
    for _, s in ipairs(GE_SOURCE_LABELS) do
        if sources[s.key] then table.insert(srcParts, s.label) end
    end
    local sourcesStr = #srcParts > 0 and table.concat(srcParts, ", ") or "none selected"

    local notes = (db.notes and db.notes ~= "") and db.notes or "None"

    local text = GE_PROMPT
    local replacements = {
        ["{GAME_NAME}"]     = GE_GAME_NAME,
        ["{GAME_VERSION}"]  = version,
        ["{SOURCES}"]       = sourcesStr,
        ["{BUDGET}"]        = budgetStr,
        ["{LOOKAHEAD}"]     = db.lookahead or GE_DEFAULTS.lookahead,
        ["{SOLO_OR_GROUP}"] = db.playstyle or GE_DEFAULTS.playstyle,
        ["{ZONE}"]          = zone,
        ["{NOTES}"]         = notes,
    }
    for placeholder, value in pairs(replacements) do
        text = text:gsub(placeholder, function() return value end)
    end
    return text
end

------------------------------------------------------------
-- Export window
------------------------------------------------------------

local exportFrame

local function CreateExportFrame()
    local f = CreateFrame("Frame", "GearExportFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(620, 700)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetClampedToScreen(true)
    if f.SetBackdrop then
        f:SetBackdrop({
            bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 32,
            insets = { left = 11, right = 12, top = 12, bottom = 11 },
        })
    end
    table.insert(UISpecialFrames, "GearExportFrame")

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", 0, -16)
    title:SetText("Gear Export")

    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -6, -6)

    local activeTab    = "export"
    local dropdownOpen = nil
    local TAB_KEYS     = { "about", "prompt", "export" }
    local TAB_LABELS   = { prompt = "Prompt", export = "Export", about = "About" }
    local tabBtns      = {}

    local tabDiv = f:CreateTexture(nil, "ARTWORK")
    tabDiv:SetColorTexture(0.3, 0.3, 0.3, 0.5)
    tabDiv:SetHeight(1)
    tabDiv:SetPoint("TOPLEFT",  22, -68)
    tabDiv:SetPoint("TOPRIGHT", -22, -68)

    -- Options panel (Prompt tab only)
    local panel = CreateFrame("Frame", nil, f)
    panel:SetPoint("TOPLEFT",  22, -72)
    panel:SetPoint("TOPRIGHT", -22, -72)
    panel:SetHeight(160)
    panel:Hide()

    local srcHdr = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    srcHdr:SetPoint("TOPLEFT", 2, -2)
    srcHdr:SetText("Gear Sources")

    f.sourceChecks = {}
    local colW = 140
    for idx, src in ipairs(GE_SOURCE_LABELS) do
        local row = idx <= 4 and 1 or 2
        local col = (idx - 1) % 4
        local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
        cb:SetSize(20, 20)
        cb:SetPoint("TOPLEFT", col * colW, -18 + (row - 1) * (-22))
        local lbl = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lbl:SetPoint("LEFT", cb, "RIGHT", 2, 0)
        lbl:SetText(src.label)
        local key = src.key
        cb:SetScript("OnClick", function(self)
            GearExportCharDB = GearExportCharDB or {}
            GearExportCharDB.sources = GearExportCharDB.sources or {}
            GearExportCharDB.sources[key] = self:GetChecked() and true or false
        end)
        cb.srcKey = key
        table.insert(f.sourceChecks, cb)
    end

    local BUDGET_OPTIONS    = { "Zero", "Cheap", "Low", "Mid", "High", "Splurge" }
    local LOOKAHEAD_OPTIONS = { "Current level", "Next 5 levels", "Next 10 levels" }
    local PLAYSTYLE_OPTIONS = { "Solo", "Duo", "Group" }

    local function MakeDropdown(parent, options, dbKey, x, y, w)
        local btn = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
        btn:SetSize(w, 22)
        btn:SetPoint("TOPLEFT", x, y)

        local function GetVal()
            local db = GearExportCharDB
            return (db and db[dbKey]) or GE_DEFAULTS[dbKey]
        end
        local function RefreshBtn()
            btn:SetText(GetVal() .. " v")
        end

        local popup = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
        popup:SetFrameStrata("FULLSCREEN_DIALOG")
        popup:SetWidth(w)
        popup:SetHeight(#options * 20 + 4)
        popup:Hide()
        if popup.SetBackdrop then
            popup:SetBackdrop({
                bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                tile = true, tileSize = 16, edgeSize = 8,
                insets = { left = 2, right = 2, top = 2, bottom = 2 },
            })
        end

        for i, opt in ipairs(options) do
            local row = CreateFrame("Button", nil, popup)
            row:SetPoint("TOPLEFT",  2, -(i - 1) * 20 - 2)
            row:SetPoint("TOPRIGHT", -2, -(i - 1) * 20 - 2)
            row:SetHeight(20)
            row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
            local rowLbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            rowLbl:SetPoint("LEFT", 4, 0)
            rowLbl:SetText(opt)
            local optVal = opt
            row:SetScript("OnClick", function()
                GearExportCharDB = GearExportCharDB or {}
                GearExportCharDB[dbKey] = optVal
                RefreshBtn()
                popup:Hide()
                dropdownOpen = nil
            end)
        end

        btn:SetScript("OnClick", function()
            if dropdownOpen and dropdownOpen ~= popup then
                dropdownOpen:Hide()
                dropdownOpen = nil
            end
            if popup:IsShown() then
                popup:Hide()
                dropdownOpen = nil
            else
                popup:ClearAllPoints()
                popup:SetPoint("TOPLEFT", btn, "BOTTOMLEFT", 0, -2)
                popup:Show()
                dropdownOpen = popup
            end
        end)

        btn.Refresh = RefreshBtn
        RefreshBtn()
        return btn
    end

    local function AddLabel(parent, text, x, y)
        local lbl = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lbl:SetPoint("TOPLEFT", x, y)
        lbl:SetText(text)
    end

    AddLabel(panel, "AH Budget",  2,   -66)
    f.budgetBtn    = MakeDropdown(panel, BUDGET_OPTIONS,    "budget",    70,  -70, 120)
    AddLabel(panel, "Look ahead", 240, -66)
    f.lookaheadBtn = MakeDropdown(panel, LOOKAHEAD_OPTIONS, "lookahead", 310, -70, 150)
    AddLabel(panel, "Play style", 2,   -96)
    f.playstyleBtn = MakeDropdown(panel, PLAYSTYLE_OPTIONS, "playstyle", 70, -100, 100)
    AddLabel(panel, "Notes", 2, -126)

    local notesBox = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    notesBox:SetPoint("TOPLEFT",  50, -122)
    notesBox:SetPoint("TOPRIGHT",  0, -122)
    notesBox:SetHeight(22)
    notesBox:SetMaxLetters(500)
    notesBox:SetAutoFocus(false)
    notesBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    notesBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    notesBox:SetScript("OnEditFocusLost", function(self)
        GearExportCharDB = GearExportCharDB or {}
        GearExportCharDB.notes = self:GetText()
    end)
    f.notesBox = notesBox

    f.RefreshPanel = function()
        local db = GearExportCharDB or GE_DEFAULTS
        local sources = db.sources or GE_DEFAULTS.sources
        for _, cb in ipairs(f.sourceChecks) do
            cb:SetChecked(sources[cb.srcKey] == true)
        end
        f.budgetBtn.Refresh()
        f.lookaheadBtn.Refresh()
        f.playstyleBtn.Refresh()
        f.notesBox:SetText(db.notes or "")
    end

    local scroll = CreateFrame("ScrollFrame", "GearExportScrollFrame", f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",    22, -72)
    scroll:SetPoint("BOTTOMRIGHT", -40, 56)

    local edit = CreateFrame("EditBox", "GearExportEditBox", scroll)
    edit:SetMultiLine(true)
    edit:SetMaxLetters(0)
    edit:SetAutoFocus(false)
    edit:SetFontObject(ChatFontNormal)
    edit:SetSize(550, 400)
    edit:SetScript("OnEscapePressed", function() f:Hide() end)
    edit:SetScript("OnKeyDown", function(self, key)
        if key == "C" and IsControlKeyDown() then
            f.status:SetText("Copied!")
            C_Timer.After(2, function()
                if f.activeText then
                    f.status:SetText(string.format("%d characters", #f.activeText))
                end
            end)
        end
    end)
    edit:SetScript("OnTextChanged", function(self, userInput)
        if userInput and f.activeText then
            self:SetText(f.activeText)
            self:HighlightText()
        end
    end)
    scroll:SetScrollChild(edit)
    f.edit   = edit
    f.scroll = scroll

    local status = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    status:SetPoint("BOTTOMLEFT", 24, 22)
    f.status = status

    local btmDiv = f:CreateTexture(nil, "ARTWORK")
    btmDiv:SetColorTexture(0.3, 0.3, 0.3, 0.5)
    btmDiv:SetHeight(1)
    btmDiv:SetPoint("BOTTOMLEFT",  22, 50)
    btmDiv:SetPoint("BOTTOMRIGHT", -22, 50)

    local btnSelectAll = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    btnSelectAll:SetSize(100, 24)
    btnSelectAll:SetPoint("BOTTOMRIGHT", -22, 18)
    btnSelectAll:SetText("Select All")
    btnSelectAll:SetScript("OnClick", function()
        edit:SetFocus()
        edit:HighlightText()
    end)

    local btnRefresh = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    btnRefresh:SetSize(90, 24)
    btnRefresh:SetPoint("RIGHT", btnSelectAll, "LEFT", -8, 0)
    btnRefresh:SetText("Refresh")

    local function SetTab(name, refresh)
        activeTab = name
        if f.notesBox then
            GearExportCharDB = GearExportCharDB or {}
            GearExportCharDB.notes = f.notesBox:GetText()
        end
        if dropdownOpen then
            dropdownOpen:Hide()
            dropdownOpen = nil
        end
        if name == "prompt" then
            panel:Show()
        else
            panel:Hide()
        end
        scroll:ClearAllPoints()
        if name == "prompt" then
            scroll:SetPoint("TOPLEFT", 22, -246)
        else
            scroll:SetPoint("TOPLEFT", 22, -72)
        end
        scroll:SetPoint("BOTTOMRIGHT", -40, 56)
        for _, key in ipairs(TAB_KEYS) do
            if tabBtns[key] then
                if key == name then
                    tabBtns[key]:SetText("|cffffd100" .. TAB_LABELS[key] .. "|r")
                else
                    tabBtns[key]:SetText(TAB_LABELS[key])
                end
            end
        end
        local text
        if name == "prompt" then
            text = refresh and GE.BuildPrompt() or ""
        elseif name == "export" then
            text = GE.BuildExport()
        else
            text = GE_ABOUT
        end
        f.activeText = text
        edit:SetText(text)
        edit:SetFocus()
        edit:HighlightText()
        scroll:SetVerticalScroll(0)
        status:SetText(string.format("%d characters", #text))
    end

    f.SetTab = SetTab
    btnRefresh:SetScript("OnClick", function() SetTab(activeTab, true) end)

    for i, key in ipairs(TAB_KEYS) do
        local tb = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        tb:SetSize(90, 24)
        tb:SetPoint("TOPLEFT", 22 + (i - 1) * 98, -40)
        tb:SetText(TAB_LABELS[key])
        local k = key
        tb:SetScript("OnClick", function() SetTab(k) end)
        tabBtns[key] = tb
    end

    f:SetScript("OnHide", function()
        if dropdownOpen then
            dropdownOpen:Hide()
            dropdownOpen = nil
        end
    end)

    f:Hide()
    return f
end

function GE.ShowExport()
    if InCombatLockdown and InCombatLockdown() then
        print("|cff33ff99Gear Export:|r Some stats are hidden during combat; leave combat and try again.")
        return
    end
    exportFrame = exportFrame or CreateExportFrame()
    exportFrame.RefreshPanel()
    exportFrame:Show()
    exportFrame.SetTab("about")
end

function GE.ToggleExport()
    if exportFrame and exportFrame:IsShown() then
        exportFrame:Hide()
    else
        GE.ShowExport()
    end
end

------------------------------------------------------------
-- Minimap button
------------------------------------------------------------

local minimapButton

local function UpdateMinimapPosition()
    local angle = math.rad(GearExportDB.minimapAngle or 220)
    local radius = (Minimap:GetWidth() / 2) + 5
    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function CreateMinimapButton()
    local b = CreateFrame("Button", "GearExportMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetSize(20, 20)
    bg:SetPoint("TOPLEFT", 7, -5)

    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\AddOns\\GearExport\\icon")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER", b, "CENTER")

    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")

    b:SetScript("OnClick", function() GE.ToggleExport() end)

    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local px, py = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            px, py = px / scale, py / scale
            GearExportDB.minimapAngle = math.deg(math.atan2(py - my, px - mx))
            UpdateMinimapPosition()
        end)
    end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)

    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("Gear Export")
        GameTooltip:AddLine("Click to open the export window.", 1, 1, 1)
        GameTooltip:AddLine("Drag to move this button.", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)

    minimapButton = b
    UpdateMinimapPosition()
    if GearExportDB.hideMinimap then b:Hide() end
end

------------------------------------------------------------
-- Startup and slash command
------------------------------------------------------------

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, event, name)
    if name ~= ADDON_NAME then return end
    GearExportDB = GearExportDB or {}
    GearExportCharDB = GearExportCharDB or {}
    if not GearExportCharDB.sources then
        GearExportCharDB.sources = {}
        for k, v in pairs(GE_DEFAULTS.sources) do
            GearExportCharDB.sources[k] = v
        end
    end
    GearExportCharDB.budget    = GearExportCharDB.budget    or GE_DEFAULTS.budget
    GearExportCharDB.lookahead = GearExportCharDB.lookahead or GE_DEFAULTS.lookahead
    GearExportCharDB.playstyle = GearExportCharDB.playstyle or GE_DEFAULTS.playstyle
    if GearExportCharDB.notes == nil then GearExportCharDB.notes = "" end
    CreateMinimapButton()
    self:UnregisterEvent("ADDON_LOADED")
end)

SLASH_GEAREXPORT1 = "/gearexport"
SlashCmdList["GEAREXPORT"] = function(msg)
    msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if msg == "minimap" then
        GearExportDB.hideMinimap = not GearExportDB.hideMinimap
        if GearExportDB.hideMinimap then
            minimapButton:Hide()
            print("|cff33ff99Gear Export:|r Minimap button hidden. Type /gearexport minimap to show it again.")
        else
            minimapButton:Show()
            print("|cff33ff99Gear Export:|r Minimap button shown.")
        end
    else
        GE.ToggleExport()
    end
end
