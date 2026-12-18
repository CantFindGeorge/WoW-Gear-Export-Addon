-- Gear Export
-- Builds a plain text summary of your character (level, stats, gear, professions)
-- and shows it in a window so you can copy it with Ctrl+C.
-- Open with /gearexport or the minimap button.

local ADDON_NAME = ...
local GE = {}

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
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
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
    table.insert(lines, "Exported: " .. (Safe(date, "%Y-%m-%d %H:%M") or "unknown"))
    table.insert(lines, "Note: Stats below include any active buffs.")
    table.insert(lines, "")
end

------------------------------------------------------------
-- Character stats
------------------------------------------------------------

local PRIMARY_STATS = { "Strength", "Agility", "Stamina", "Intellect", "Spirit" }
local SPELL_SCHOOLS = { [2] = "Holy", [3] = "Fire", [4] = "Nature", [5] = "Frost", [6] = "Shadow", [7] = "Arcane" }
local RESISTANCES = { [2] = "Fire", [3] = "Nature", [4] = "Frost", [5] = "Shadow", [6] = "Arcane" }

-- Combat ratings: { global constant name, label }
local RATINGS = {
    { "CR_HIT_MELEE", "Hit Rating (melee)" },
    { "CR_HIT_RANGED", "Hit Rating (ranged)" },
    { "CR_HIT_SPELL", "Hit Rating (spell)" },
    { "CR_CRIT_MELEE", "Crit Rating (melee)" },
    { "CR_CRIT_RANGED", "Crit Rating (ranged)" },
    { "CR_CRIT_SPELL", "Crit Rating (spell)" },
    { "CR_HASTE_MELEE", "Haste Rating (melee)" },
    { "CR_HASTE_RANGED", "Haste Rating (ranged)" },
    { "CR_HASTE_SPELL", "Haste Rating (spell)" },
    { "CR_EXPERTISE", "Expertise Rating" },
    { "CR_DEFENSE_SKILL", "Defense Rating" },
    { "CR_DODGE", "Dodge Rating" },
    { "CR_PARRY", "Parry Rating" },
    { "CR_BLOCK", "Block Rating" },
    { "CR_RESILIENCE_CRIT_TAKEN", "Resilience" },
    { "CR_MASTERY", "Mastery Rating" },
    { "CR_VERSATILITY_DAMAGE_DONE", "Versatility Rating" },
}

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

    -- Primary stats
    for i, statName in ipairs(PRIMARY_STATS) do
        local base, total, posBuff, negBuff = Safe(UnitStat, "player", i)
        if total then
            local bonus = (posBuff or 0) + (negBuff or 0)
            if bonus ~= 0 then
                AddStat(lines, statName, string.format("%d (base %d, %+d from buffs)", total, total - bonus, bonus))
            else
                AddStat(lines, statName, total)
            end
        end
    end

    -- Armor
    local _, effectiveArmor = Safe(UnitArmor, "player")
    AddStat(lines, "Armor", effectiveArmor)

    -- Melee / ranged attack power
    local apBase, apPos, apNeg = Safe(UnitAttackPower, "player")
    if apBase then AddStat(lines, "Melee Attack Power", apBase + (apPos or 0) + (apNeg or 0)) end
    local rapBase, rapPos, rapNeg = Safe(UnitRangedAttackPower, "player")
    if rapBase and rapBase > 0 then AddStat(lines, "Ranged Attack Power", rapBase + (rapPos or 0) + (rapNeg or 0)) end

    -- Melee / ranged numbers
    AddStat(lines, "Melee Crit", Pct(Safe(GetCritChance)))
    AddStat(lines, "Ranged Crit", Pct(Safe(GetRangedCritChance)))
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
    AddStat(lines, "Dodge", Pct(Safe(GetDodgeChance)))
    AddStat(lines, "Parry", Pct(Safe(GetParryChance)))
    AddStat(lines, "Block", Pct(Safe(GetBlockChance)))
    local blockValue = Safe(GetShieldBlock)
    if blockValue and blockValue > 0 then AddStat(lines, "Block Value", blockValue) end

    -- Spell numbers: report the highest school, list others only if they differ
    local bestDmg, bestCrit = nil, nil
    local dmgBySchool, critBySchool = {}, {}
    for school, schoolName in pairs(SPELL_SCHOOLS) do
        local d = Safe(GetSpellBonusDamage, school)
        local c = Safe(GetSpellCritChance, school)
        if d then dmgBySchool[schoolName] = d; if not bestDmg or d > bestDmg then bestDmg = d end end
        if c then critBySchool[schoolName] = c; if not bestCrit or c > bestCrit then bestCrit = c end end
    end
    if bestDmg then
        -- Generic spell damage is the lowest school; list schools with extra on top
        local minDmg = bestDmg
        for _, d in pairs(dmgBySchool) do if d < minDmg then minDmg = d end end
        local parts = {}
        for school = 2, 7 do
            local d = dmgBySchool[SPELL_SCHOOLS[school]]
            if d and d > minDmg then table.insert(parts, SPELL_SCHOOLS[school] .. " " .. d) end
        end
        AddStat(lines, "Spell Damage", minDmg .. (#parts > 0 and (" (higher for: " .. table.concat(parts, ", ") .. ")") or ""))
    end
    AddStat(lines, "Bonus Healing", Safe(GetSpellBonusHealing))
    if bestCrit then AddStat(lines, "Spell Crit", Pct(bestCrit)) end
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
        if total then table.insert(resParts, RESISTANCES[i] .. " " .. total) end
    end
    if #resParts > 0 then AddStat(lines, "Resistances", table.concat(resParts, ", ")) end

    -- Ratings from gear (only shown when above zero)
    local ratingLines = {}
    for _, r in ipairs(RATINGS) do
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
                        if left and right then
                            text = left .. ", " .. right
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

------------------------------------------------------------
-- Export window
------------------------------------------------------------

local exportFrame

local function CreateExportFrame()
    local f = CreateFrame("Frame", "GearExportFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(620, 520)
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
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 32,
            insets = { left = 11, right = 12, top = 12, bottom = 11 },
        })
    end
    table.insert(UISpecialFrames, "GearExportFrame") -- Esc closes it

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", 0, -18)
    title:SetText("Gear Export")

    local hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOP", title, "BOTTOM", 0, -6)
    hint:SetText("Click Copy, then press Ctrl+C. Paste into your chat with Ctrl+V.")

    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -6, -6)

    local scroll = CreateFrame("ScrollFrame", "GearExportScrollFrame", f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 22, -60)
    scroll:SetPoint("BOTTOMRIGHT", -40, 56)

    local edit = CreateFrame("EditBox", "GearExportEditBox", scroll)
    edit:SetMultiLine(true)
    edit:SetMaxLetters(0) -- no character limit
    edit:SetAutoFocus(false)
    edit:SetFontObject(ChatFontNormal)
    edit:SetSize(550, 400)
    edit:SetScript("OnEscapePressed", function() f:Hide() end)
    -- Keep the text read-only: if you type in it, it snaps back
    edit:SetScript("OnTextChanged", function(self, userInput)
        if userInput and f.exportText then
            self:SetText(f.exportText)
            self:HighlightText()
        end
    end)
    scroll:SetScrollChild(edit)
    f.edit = edit
    f.scroll = scroll

    local status = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    status:SetPoint("BOTTOMLEFT", 24, 22)
    f.status = status

    local copy = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    copy:SetSize(110, 24)
    copy:SetPoint("BOTTOMRIGHT", -22, 18)
    copy:SetText("Copy")
    copy:SetScript("OnClick", function()
        edit:SetFocus()
        edit:HighlightText()
        status:SetText("Text selected; press Ctrl+C now.")
    end)

    local refresh = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    refresh:SetSize(110, 24)
    refresh:SetPoint("RIGHT", copy, "LEFT", -8, 0)
    refresh:SetText("Refresh")
    refresh:SetScript("OnClick", function() GE.ShowExport() end)

    f:Hide()
    return f
end

function GE.ShowExport()
    if InCombatLockdown and InCombatLockdown() then
        print("|cff33ff99Gear Export:|r Some stats are hidden during combat; leave combat and try again.")
        return
    end
    exportFrame = exportFrame or CreateExportFrame()
    local text = GE.BuildExport()
    exportFrame.exportText = text
    exportFrame.edit:SetText(text)
    exportFrame.status:SetText(string.format("%d characters", #text))
    exportFrame:Show()
    exportFrame.edit:SetFocus()
    exportFrame.edit:SetCursorPosition(0)
    exportFrame.edit:HighlightText()
    exportFrame.scroll:SetVerticalScroll(0)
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
    icon:SetTexture("Interface\\Icons\\INV_Chest_Chain_05")
    icon:SetSize(17, 17)
    icon:SetPoint("TOPLEFT", 7, -6)
    icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)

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
