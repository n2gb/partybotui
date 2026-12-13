-- ============================================================================
-- PartyBotUI: Comprehensive Management Addon for vMaNGOS Vanilla 1.12.1 Bots
-- Author: Adam & Antigravity
-- ============================================================================

PartyBotUIDB = PartyBotUIDB or {}


local PartyBotUI_ActiveBots = {}
local PartyBotUI_BotEquip = {}
local PartyBotUI_BotBags = {}
local PartyBotUI_BotMoney = {}
local PartyBotUI_BotProfessions = {}
local PartyBotUI_ProfessionRequests = {}
local PartyBotUI_PendingGivebacks = {}
local PartyBotUI_PendingBotBagUpgrade = nil
local PartyBotUI_DraggingBotItem = nil
local PartyBotUI_SelectedBot = 1

local function PartyBotUI_SetPendingBotBagUpgrade(pending)
    PartyBotUI_PendingBotBagUpgrade = pending
    for bagNum = 1, 4 do
        local border = getglobal("PBBagIconBtn" .. bagNum .. "Border")
        if border then
            if pending then
                border:SetVertexColor(1, 0.82, 0)
                border:Show()
            else
                border:Hide()
            end
        end
    end
end

function PartyBotUI_UpdateDockStatus()
    if PartyBotDockCountText then
        PartyBotDockCountText:SetText(string.format("Bots: %d/4", table.getn(PartyBotUI_ActiveBots)))
    end
    if PartyBotDockTargetText then
        local targetName = UnitName("target")
        if targetName and targetName ~= UNKNOWNOBJECT and targetName ~= "" and UnitInParty("target") then
            PartyBotDockTargetText:SetText("Target: |cff00ff00" .. targetName .. "|r")
        else
            PartyBotDockTargetText:SetText("Target: |cff999999None|r")
        end
    end
end
local PartyBotUI_CurrentTab = 1
local PartyBotUI_AOEState = false
local PartyBotUI_PendingInspect = nil
local PartyBotUI_LastCommandAt = nil
local PB_ACCOUNT_ALT_LIMIT = 9

-- Quest logs reported by the server (.partybot quests), keyed by bot name.
local PartyBotUI_BotQuests = {}
local PartyBotUI_BotQuestLoot = {}
local PartyBotUI_QuestRequests = {}
local PartyBotUI_PendingQuestRefresh = {}
local PartyBotUI_RewardPromptAt = {}
local PartyBotUI_PendingAbandon = nil

local PB_QUALITY_COLORS = {
    [0] = "9d9d9d", [1] = "ffffff", [2] = "1eff00",
    [3] = "0070dd", [4] = "a335ee", [5] = "ff8000"
}

-- Standard 1.12.1 Equipment Slot IDs and Names
local PB_SLOT_NAMES = {
    [1] = "Head", [2] = "Neck", [3] = "Shoulders", [4] = "Shirt",
    [5] = "Chest", [6] = "Waist", [7] = "Legs", [8] = "Feet",
    [9] = "Wrist", [10] = "Hands", [11] = "Finger 1", [12] = "Finger 2",
    [13] = "Trinket 1", [14] = "Trinket 2", [15] = "Back",
    [16] = "Main Hand", [17] = "Off Hand", [18] = "Ranged", [19] = "Tabard"
}

-- Mapping ItemEquipLoc to Slot IDs
local PB_EQUIPLOC_TO_SLOTS = {
    ["INVTYPE_HEAD"] = {1},
    ["INVTYPE_NECK"] = {2},
    ["INVTYPE_SHOULDER"] = {3},
    ["INVTYPE_BODY"] = {4},
    ["INVTYPE_CHEST"] = {5},
    ["INVTYPE_ROBE"] = {5},
    ["INVTYPE_WAIST"] = {6},
    ["INVTYPE_LEGS"] = {7},
    ["INVTYPE_FEET"] = {8},
    ["INVTYPE_WRIST"] = {9},
    ["INVTYPE_HAND"] = {10},
    ["INVTYPE_FINGER"] = {11, 12},
    ["INVTYPE_TRINKET"] = {13, 14},
    ["INVTYPE_CLOAK"] = {15},
    ["INVTYPE_WEAPON"] = {16, 17},
    ["INVTYPE_SHIELD"] = {17},
    ["INVTYPE_2HWEAPON"] = {16},
    ["INVTYPE_WEAPONMAINHAND"] = {16},
    ["INVTYPE_WEAPONOFFHAND"] = {17},
    ["INVTYPE_HOLDABLE"] = {17},
    ["INVTYPE_RANGED"] = {18},
    ["INVTYPE_THROWN"] = {18},
    ["INVTYPE_RANGEDRIGHT"] = {18},
    ["INVTYPE_TABARD"] = {19},
    ["INVTYPE_RELIC"] = {18},
}

-- Race and Class Name Lookups for Account Alts
local PB_RACE_NAMES = {
    [1] = "Human", [2] = "Orc", [3] = "Dwarf", [4] = "Night Elf",
    [5] = "Undead", [6] = "Tauren", [7] = "Gnome", [8] = "Troll"
}

local PB_CLASS_NAMES = {
    [1] = "Warrior", [2] = "Paladin", [3] = "Hunter", [4] = "Rogue",
    [5] = "Priest", [7] = "Shaman", [8] = "Mage", [9] = "Warlock", [11] = "Druid"
}

local PB_PRIMARY_PROFESSION_NAMES = {
    [164] = "Blacksmithing", [165] = "Leatherworking", [171] = "Alchemy",
    [182] = "Herbalism", [186] = "Mining", [197] = "Tailoring",
    [202] = "Engineering", [333] = "Enchanting", [393] = "Skinning"
}

local PB_CLASS_ICON_COORDS = {
    WARRIOR = {0, 0.25, 0, 0.25}, MAGE = {0.25, 0.49609375, 0, 0.25},
    ROGUE = {0.49609375, 0.7421875, 0, 0.25}, DRUID = {0.7421875, 0.98828125, 0, 0.25},
    HUNTER = {0, 0.25, 0.25, 0.5}, SHAMAN = {0.25, 0.49609375, 0.25, 0.5},
    PRIEST = {0.49609375, 0.7421875, 0.25, 0.5}, WARLOCK = {0.7421875, 0.98828125, 0.25, 0.5},
    PALADIN = {0, 0.25, 0.5, 0.75}
}

-- ============================================================================
-- Utility & Command Functions
-- ============================================================================

function PartyBotUI_Command(cmd)
    if cmd and cmd ~= "" then
        PartyBotUI_LastCommandAt = GetTime()
        SendChatMessage(".partybot " .. cmd, "SAY")
    end
end

-- The server treats an inspected unit as the player's selection, while the client
-- keeps showing the real target. After the addon inspects a bot (to read its gear),
-- .partybot commands that act on "your target" would see that bot instead.
local PartyBotUI_SelectionDirty = false

local function PartyBotUI_Inspect(unit)
    if not UnitIsUnit("target", unit) then
        PartyBotUI_SelectionDirty = true
    end
    NotifyInspect(unit)
end

-- Re-send the real target before a command that uses it. A hostile target is not
-- refreshed while you are in combat, so your melee auto-attack is never interrupted;
-- it is refreshed on the next out-of-combat command or target change.
function PartyBotUI_ResyncSelection()
    if not PartyBotUI_SelectionDirty or not UnitExists("target") then return end
    if UnitCanAttack("player", "target") and UnitAffectingCombat("player") then return end
    ClearTarget()
    TargetLastTarget()
    PartyBotUI_SelectionDirty = false
end

local function PartyBotUI_IsCommandError(msg)
    local lower = string.lower(msg or "")
    local errorText = {
        "cannot", "can't", "unable", "error", "failed", "failure",
        "not found", "not a party bot", "not wearing", "no suitable",
        "no item", "no character selected", "you are not", "usage:",
        "unknown", "invalid", "incorrect", "must ", "requires ",
        "is full", "while dead", "in combat", "you can only",
        "choose a bag", "replacement bag", "need ", "could not", "can't take",
        " accepted \"", " turned in ", " looted "
    }

    for _, text in ipairs(errorText) do
        if string.find(lower, text, 1, true) then
            return true
        end
    end
    return false
end

function PartyBotUI_ToggleAOE()
    PartyBotUI_AOEState = not PartyBotUI_AOEState
    if PartyBotUI_AOEState then
        PartyBotUI_Command("aoe on")
        if PartyBotDockAOEBtn then PartyBotDockAOEBtn:SetText("AOE*") end
    else
        PartyBotUI_Command("aoe off")
        if PartyBotDockAOEBtn then PartyBotDockAOEBtn:SetText("AOE") end
    end
end

function PartyBotUI_ToggleMain()
    if PartyBotMainFrame:IsShown() then
        PartyBotMainFrame:Hide()
    else
        PartyBotMainFrame:Show()
        PartyBotUI_UpdateAll()
    end
end

function PartyBotUI_OpenRoster()
    PartyBotMainFrame:Show()
    PartyBotUI_CurrentTab = 1
    PartyBotUI_UpdateAll()
end

function PartyBotUI_ToggleDock()
    if PartyBotDockFrame:IsShown() then
        PartyBotDockFrame:Hide()
    else
        PartyBotDockFrame:Show()
        PartyBotUI_UpdateDockStatus()
    end
    if PBRosterDockBtn then
        PBRosterDockBtn:SetText(PartyBotDockFrame:IsShown() and "Hide Dock" or "Show Dock")
    end
end

-- ============================================================================
-- Roster & Active Bots Detection
-- ============================================================================

function PartyBotUI_UpdateRoster()
    PartyBotUI_ActiveBots = {}
    local numParty = GetNumPartyMembers()
    for i = 1, numParty do
        local unit = "party" .. i
        local name = UnitName(unit)
        if name and name ~= UNKNOWNOBJECT and name ~= "" then
            local _, class = UnitClass(unit)
            local level = UnitLevel(unit)
            local race = UnitRace(unit)
            table.insert(PartyBotUI_ActiveBots, {
                unit = unit,
                name = name,
                class = class or "WARRIOR",
                level = level or 1,
                race = race or "Human",
                index = i
            })
        end
    end

    -- Update Dock status
    PartyBotUI_UpdateDockStatus()

    -- Trigger inspect for active bots
    for idx, bot in ipairs(PartyBotUI_ActiveBots) do
        if CheckInteractDistance(bot.unit, 1) then
            PartyBotUI_Inspect(bot.unit)
        end
    end
end

-- ============================================================================
-- Equipment Inspection & Paperdoll Caching
-- ============================================================================

function PartyBotUI_CacheBotEquipment(botUnit)
    if not botUnit or not UnitExists(botUnit) then return end
    local botName = UnitName(botUnit)
    if not botName then return end

    if not PartyBotUI_BotEquip[botName] then
        PartyBotUI_BotEquip[botName] = {}
    end

    for slotId = 1, 19 do
        local link = GetInventoryItemLink(botUnit, slotId)
        local texture = GetInventoryItemTexture(botUnit, slotId)
        if link then
            local _, _, itemQuality = GetItemInfo(link)
            PartyBotUI_BotEquip[botName][slotId] = {
                link = link,
                icon = texture,
                quality = itemQuality or 1
            }
        else
            PartyBotUI_BotEquip[botName][slotId] = nil
        end
    end
end

-- ============================================================================
-- Bag Message Parser ([PB_BAGS] Server Extension)
-- ============================================================================

local function PartyBotUI_ConfirmGiveback(msg)
    local _, _, itemId, botName = string.find(msg, "^Received .-|Hitem:(%d+):.- from (%S+)%.$")
    if not itemId then return end

    itemId = tonumber(itemId)
    for index = table.getn(PartyBotUI_PendingGivebacks), 1, -1 do
        local pending = PartyBotUI_PendingGivebacks[index]
        if GetTime() - pending.sentAt > 30 then
            table.remove(PartyBotUI_PendingGivebacks, index)
        elseif pending.botName == botName and pending.itemId == itemId then
            table.remove(PartyBotUI_PendingGivebacks, index)

            -- Giveback takes the first matching item in backpack/bag order.
            -- Clear that cached slot immediately, then request authoritative data.
            local bagData = PartyBotUI_BotBags[botName]
            if bagData then
                local removed = false
                for bagNum = 0, 4 do
                    local items = bagData.items[bagNum] or {}
                    local container = bagData.containers[bagNum]
                    local slots = container and container.slots or 0
                    for slot = 0, slots - 1 do
                        if items[slot] and items[slot].id == itemId then
                            items[slot] = nil
                            removed = true
                            break
                        end
                    end
                    if removed then break end
                end
            end

            if PartyBotMainFrame:IsShown() and PartyBotUI_CurrentTab == 3 then
                PartyBotUI_RenderBags()
            end
            PartyBotUI_Command("bags " .. botName)
            return
        end
    end
end

local function PartyBotUI_ConfirmBagUpgrade(msg)
    local _, _, botName = string.find(msg, "^Upgraded (%S+)'s bag with")
    if botName then
        PartyBotUI_Command("bags " .. botName)
    end
end

function PartyBotUI_ProcessPBMessage(msg)
    if not msg then return end

    if PartyBotUI_ProcessQuestMessage(msg) then return end

    -- Primary professions are supplied by the server for the selected PartyBot.
    local _, _, startProf = string.find(msg, "^%[PB_PROF_START%]%s+(%S+)")
    if startProf then
        PartyBotUI_BotProfessions[startProf] = { entries = {} }
        return
    end

    local _, _, profBot, skillId, skillValue, skillMax = string.find(
        msg, "^%[PB_PROF%]%s+(%S+)%s+(%d+)%s+(%d+)%s+(%d+)")
    if profBot and PartyBotUI_BotProfessions[profBot] then
        table.insert(PartyBotUI_BotProfessions[profBot].entries, {
            id = tonumber(skillId), value = tonumber(skillValue), maximum = tonumber(skillMax)
        })
        return
    end

    local _, _, hearthBot, hearthArea, hearthName = string.find(
        msg, "^%[PB_HEARTH%]%s+(%S+)%s+(%d+)%s+(.+)$")
    if hearthBot and PartyBotUI_BotProfessions[hearthBot] then
        PartyBotUI_BotProfessions[hearthBot].hearth = hearthName
        return
    end

    local _, _, endProf = string.find(msg, "^%[PB_PROF_END%]%s+(%S+)")
    if endProf and PartyBotUI_BotProfessions[endProf] then
        PartyBotUI_BotProfessions[endProf].fetchedAt = GetTime()
        PartyBotUI_ProfessionRequests[endProf] = nil
        local selected = PartyBotUI_ActiveBots[PartyBotUI_SelectedBot]
        if PartyBotMainFrame:IsShown() and PartyBotUI_CurrentTab == 2
            and selected and selected.name == endProf then
            PartyBotUI_RenderSheet()
        end
        return
    end

    -- 1. Start of bag listing: [PB_BAGS_START] <botName>
    local _, _, startBot = string.find(msg, "^%[PB_BAGS_START%]%s+(%S+)")
    if startBot then
        PartyBotUI_BotBags[startBot] = {
            containers = {
                [0] = { name = "Backpack", slots = 16, icon = "Interface\\Icons\\INV_Misc_Bag_08" },
                [1] = { name = "Bag 1", slots = 0 },
                [2] = { name = "Bag 2", slots = 0 },
                [3] = { name = "Bag 3", slots = 0 },
                [4] = { name = "Bag 4", slots = 0 },
            },
            items = {
                [0] = {}, [1] = {}, [2] = {}, [3] = {}, [4] = {}
            }
        }
        return
    end

    -- 2. Bag container info: [PB_BAG_CONTAINER] <botName> <bagNum> <entry> <slots> <link>
    local _, _, cBot, cBag, cEntry, cSlots, cLink = string.find(msg, "^%[PB_BAG_CONTAINER%]%s+(%S+)%s+(%d+)%s+(%d+)%s+(%d+)%s+(.+)")
    if cBot and cBag and PartyBotUI_BotBags[cBot] then
        local bNum = tonumber(cBag)
        local numSlots = tonumber(cSlots)
        local entry = tonumber(cEntry)
        local icon = nil
        local name = "Bag " .. bNum
        if entry > 0 then
            local itemName, _, _, _, _, _, _, _, itemTexture = GetItemInfo(entry)
            icon = itemTexture
            if itemName then name = itemName end
        end
        PartyBotUI_BotBags[cBot].containers[bNum] = {
            name = name,
            slots = numSlots,
            entry = entry,
            link = cLink,
            icon = icon
        }
        return
    end

    -- 3. Bag item entry: [PB_BAG_ITEM] <botName> <bagNum> <slot> <entry> <count> <link>
    local _, _, iBot, iBag, iSlot, iEntry, iCount, iLink = string.find(msg, "^%[PB_BAG_ITEM%]%s+(%S+)%s+(%d+)%s+(%d+)%s+(%d+)%s+(%d+)%s+(.+)")
    if iBot and iBag and PartyBotUI_BotBags[iBot] then
        local b = tonumber(iBag)
        local s = tonumber(iSlot)
        local id = tonumber(iEntry)
        local cnt = tonumber(iCount)

        if not PartyBotUI_BotBags[iBot].items[b] then
            PartyBotUI_BotBags[iBot].items[b] = {}
        end

        local itemName, _, itemQuality, _, _, _, _, _, itemTexture = GetItemInfo(id)
        PartyBotUI_BotBags[iBot].items[b][s] = {
            id = id,
            count = cnt,
            link = iLink,
            icon = itemTexture,
            quality = itemQuality or 1
        }
        return
    end

    -- 4. End of bag listing: [PB_BAGS_END] <botName> <totalCount>
    local _, _, endBot = string.find(msg, "^%[PB_BAGS_END%]%s+(%S+)")
    if endBot then
        if PartyBotMainFrame:IsShown() and PartyBotUI_CurrentTab == 3 then
            PartyBotUI_RenderBags()
        end
        return
    end

    -- 4b. Bot money update: [PB_MONEY] <botName> <copper>
    local _, _, mBot, mCopper = string.find(msg, "^%[PB_MONEY%]%s+(%S+)%s+(%d+)")
    if mBot and mCopper then
        PartyBotUI_BotMoney[mBot] = tonumber(mCopper) or 0
        if PartyBotMainFrame:IsShown() and PartyBotUI_CurrentTab == 3 then
            PartyBotUI_RenderBags()
        end
        return
    end

    -- 5. Start of alts listing: [PB_ALTS_START]
    if string.find(msg, "^%[PB_ALTS_START%]") then
        PartyBotUI_AccountAlts = {}
        return
    end

    -- 6. Alt character entry: [PB_ALT] <name> <level> <race> <class> <gender>
    local _, _, aName, aLevel, aRace, aClass, aGender = string.find(msg, "^%[PB_ALT%]%s+(%S+)%s+(%d+)%s+(%d+)%s+(%d+)%s+(%d+)")
    if aName then
        table.insert(PartyBotUI_AccountAlts, {
            name = aName,
            level = tonumber(aLevel) or 1,
            race = tonumber(aRace) or 1,
            class = tonumber(aClass) or 1,
            gender = tonumber(aGender) or 0
        })
        return
    end

    -- 7. End of alts listing: [PB_ALTS_END] <count>
    if string.find(msg, "^%[PB_ALTS_END%]") then
        PartyBotUIDB = PartyBotUIDB or {}
        PartyBotUIDB.accountAlts = PartyBotUI_AccountAlts
        PartyBotUI_AccountAltsLoaded = true
        if PartyBotMainFrame:IsShown() and PartyBotUI_CurrentTab == 1 then
            PartyBotUI_RenderRoster()
        end
        return
    end
end

-- Hook ChatFrame_OnEvent to suppress raw [PB_ signals from chat
local pb_orig_ChatFrame_OnEvent = ChatFrame_OnEvent
ChatFrame_OnEvent = function(event)
    if event == "CHAT_MSG_SYSTEM" and arg1 then
        PartyBotUI_ConfirmGiveback(arg1)
        PartyBotUI_ConfirmBagUpgrade(arg1)
    end
    if event == "CHAT_MSG_SYSTEM" and arg1 and string.find(arg1, "^%[PB_") then
        PartyBotUI_ProcessPBMessage(arg1)
        return -- Suppress from appearing in user's chat window!
    end
    -- The addon shows its own reward prompt and opens the Quests tab instead.
    if event == "CHAT_MSG_SYSTEM" and arg1 then
        local _, _, promptBot = string.find(arg1, "^(%S+) needs a reward choice for ")
        if promptBot and PartyBotUI_RewardPromptAt[promptBot]
            and GetTime() - PartyBotUI_RewardPromptAt[promptBot] < 3 then
            return
        end
    end
    if event == "CHAT_MSG_SYSTEM" and arg1 and PartyBotUI_LastCommandAt and GetTime() - PartyBotUI_LastCommandAt < 5 then
        if not PartyBotUI_IsCommandError(arg1) then
            return -- Keep successful PartyBot command responses out of chat.
        end
    end
    return pb_orig_ChatFrame_OnEvent(event)
end

-- ============================================================================
-- UI Top Navigation Menu & Tab Switching
-- ============================================================================

local PB_NAV_TITLES = {
    [1] = "Roster",
    [2] = "Character",
    [3] = "Bot Bags",
    [4] = "Notes",
    [5] = "Quests"
}

function PartyBotUI_UpdateNavButtons(activeTabIndex)
    for i = 1, 5 do
        local btn = getglobal("PartyBotMainFrameTab" .. i)
        if btn then
            local text = getglobal(btn:GetName() .. "Text")
            local ind = getglobal(btn:GetName() .. "ActiveIndicator")
            local rawText = PB_NAV_TITLES[i] or "Menu"

            if i == activeTabIndex then
                -- Selected Menu Button: Rich dark gold backdrop with bright golden border
                btn:SetBackdropColor(0.26, 0.20, 0.05, 0.95)
                btn:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0)
                if text then
                    text:SetText("|cffffd200" .. rawText .. "|r")
                end
                if ind then ind:Show() end
            else
                -- Inactive Menu Button: Sleek dark slate with subtle border
                btn:SetBackdropColor(0.10, 0.10, 0.12, 0.85)
                btn:SetBackdropBorderColor(0.35, 0.35, 0.40, 0.75)
                if text then
                    text:SetText("|cffb8b8c0" .. rawText .. "|r")
                end
                if ind then ind:Hide() end
            end

            btn:SetScript("OnEnter", function()
                if this:GetID() ~= PartyBotUI_CurrentTab then
                    this:SetBackdropColor(0.18, 0.18, 0.22, 0.95)
                    this:SetBackdropBorderColor(0.85, 0.85, 0.90, 1.0)
                    local t = getglobal(this:GetName() .. "Text")
                    if t then
                        local label = PB_NAV_TITLES[this:GetID()] or "Menu"
                        t:SetText("|cffffffff" .. label .. "|r")
                    end
                end
            end)

            btn:SetScript("OnLeave", function()
                if this:GetID() ~= PartyBotUI_CurrentTab then
                    this:SetBackdropColor(0.10, 0.10, 0.12, 0.85)
                    this:SetBackdropBorderColor(0.35, 0.35, 0.40, 0.75)
                    local t = getglobal(this:GetName() .. "Text")
                    if t then
                        local label = PB_NAV_TITLES[this:GetID()] or "Menu"
                        t:SetText("|cffb8b8c0" .. label .. "|r")
                    end
                end
            end)
        end
    end
end

function PartyBotUI_SelectTab(tabIndex, focusNotes)
    PartyBotUI_CurrentTab = tabIndex
    PartyBotUI_UpdateNavButtons(tabIndex)
    PartyBotMainFrame:SetWidth(tabIndex == 3 and 700 or 530)
    PartyBotMainFrame:SetHeight(tabIndex == 3 and 710 or 550)
    if tabIndex ~= 3 then PartyBotUI_SetPendingBotBagUpgrade(nil) end

    PartyBotRosterTabFrame:Hide()
    PartyBotSheetTabFrame:Hide()
    PartyBotBagsTabFrame:Hide()
    PartyBotNotesTabFrame:Hide()
    PartyBotQuestsTabFrame:Hide()

    if tabIndex == 1 then
        PartyBotRosterTabFrame:Show()
        if not PartyBotUI_AccountAltsLoaded then
            PartyBotUI_Command("alts")
        end
        PartyBotUI_RenderRoster()
    elseif tabIndex == 2 then
        PartyBotSheetTabFrame:Show()
        PartyBotUI_RenderSheet()
    elseif tabIndex == 3 then
        PartyBotBagsTabFrame:Show()
        local bot = PartyBotUI_ActiveBots[PartyBotUI_SelectedBot]
        if bot then
            TargetUnit(bot.unit)
            if not PartyBotUI_BotBags[bot.name] then
                PartyBotUI_Command("bags " .. bot.name)
            else
                PartyBotUI_Command("money " .. bot.name)
            end
        end
        PartyBotUI_RenderBags()
    elseif tabIndex == 4 then
        PartyBotNotesTabFrame:Show()
        PartyBotUI_RenderNotes()
        if focusNotes then PartyBotNotesTabFrame.edit:SetFocus() end
    elseif tabIndex == 5 then
        PartyBotQuestsTabFrame:Show()
        local bot = PartyBotUI_ActiveBots[PartyBotUI_SelectedBot]
        if bot then PartyBotUI_RequestQuests(bot.name) end
        PartyBotUI_RenderQuests()
    end
end

function PartyBotUI_UpdateAll()
    PartyBotUI_UpdateRoster()
    PartyBotUI_SelectTab(PartyBotUI_CurrentTab)
end

-- ============================================================================
-- TAB 1: Roster & Summoning Manager
-- ============================================================================

function PartyBotUI_RenderRoster()
    local frame = PartyBotRosterTabFrame

    -- Clean old dynamic children
    if not frame.initialized then
        frame.initialized = true

        -- Section 1: Active Bots Header
        local header1 = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        header1:SetPoint("TOPLEFT", frame, "TOPLEFT", 24, -68)
        header1:SetText("Active PartyBots (Max 4):")
        frame.header1 = header1

        local dockBtn = CreateFrame("Button", "PBRosterDockBtn", frame, "UIPanelButtonTemplate")
        dockBtn:SetWidth(105)
        dockBtn:SetHeight(24)
        dockBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -24, -64)
        dockBtn:SetScript("OnClick", PartyBotUI_ToggleDock)
        frame.dockBtn = dockBtn

        frame.activeBotButtons = {}
        for i = 1, 4 do
            local btn = CreateFrame("Button", "PBRosterActiveBtn" .. i, frame, "UIPanelButtonTemplate")
            btn:SetWidth(230)
            btn:SetHeight(24)
            btn:SetPoint("TOPLEFT", header1, "BOTTOMLEFT", 0, - (i - 1) * 28 - 6)
            btn:SetText("Slot " .. i .. ": Empty")

            local remBtn = CreateFrame("Button", "PBRosterDismissBtn" .. i, frame, "UIPanelButtonTemplate")
            remBtn:SetWidth(65)
            remBtn:SetHeight(24)
            remBtn:SetPoint("LEFT", btn, "RIGHT", 6, 0)
            remBtn:SetText("Dismiss")

            frame.activeBotButtons[i] = { btn = btn, remBtn = remBtn }
        end

        -- Section 2: Account Alts
        local header2 = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        header2:SetPoint("TOPLEFT", header1, "BOTTOMLEFT", 0, -150)
        header2:SetText("Your Account Characters:")
        frame.header2 = header2

        local refreshAltsBtn = CreateFrame("Button", "PBRosterRefreshAltsBtn", frame, "UIPanelButtonTemplate")
        refreshAltsBtn:SetWidth(65)
        refreshAltsBtn:SetHeight(20)
        refreshAltsBtn:SetPoint("LEFT", header2, "RIGHT", 10, 0)
        refreshAltsBtn:SetText("Refresh")
        refreshAltsBtn:SetScript("OnClick", function()
            PartyBotUI_Command("alts")
        end)
        frame.refreshAltsBtn = refreshAltsBtn

        local altStatus = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        altStatus:SetPoint("LEFT", refreshAltsBtn, "RIGHT", 8, 0)
        altStatus:SetText("")
        frame.altStatus = altStatus

        frame.altButtons = {}
        for row = 0, 2 do
            for col = 0, 2 do
                local idx = row * 3 + col + 1
                local btn = CreateFrame("Button", "PBAltSummonBtn" .. idx, frame, "UIPanelButtonTemplate")
                btn:SetWidth(152)
                btn:SetHeight(24)
                btn:SetPoint("TOPLEFT", header2, "BOTTOMLEFT", col * 158, - row * 28 - 8)
                frame.altButtons[idx] = btn
            end
        end

        -- Section 3: Generic Fill Bots
        local header3 = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        header3:SetPoint("TOPLEFT", header2, "BOTTOMLEFT", 0, -150)
        header3:SetText("Quick-Add Class Role Bots (.partybot add):")
        frame.header3 = header3

        local genericRoles = { "tank", "healer", "dps", "warrior", "priest", "mage", "rogue", "druid", "hunter" }
        for idx, role in ipairs(genericRoles) do
            local col = math.mod(idx - 1, 3)
            local row = math.floor((idx - 1) / 3)
            local btn = CreateFrame("Button", "PBGenericAddBtn" .. idx, frame, "UIPanelButtonTemplate")
            btn:SetWidth(152)
            btn:SetHeight(24)
            btn:SetPoint("TOPLEFT", header3, "BOTTOMLEFT", col * 158, - row * 28 - 8)
            btn:SetText("+" .. string.upper(string.sub(role, 1, 1)) .. string.sub(role, 2))
            btn.role = role
            btn:SetScript("OnClick", function()
                PartyBotUI_Command("add " .. this.role)
            end)
        end
    end

    frame.dockBtn:SetText(PartyBotDockFrame:IsShown() and "Hide Dock" or "Show Dock")

    -- Update Active Bots List
    for i = 1, 4 do
        local entry = frame.activeBotButtons[i]
        local bot = PartyBotUI_ActiveBots[i]
        if bot then
            entry.btn:SetText(string.format("%s (Lvl %d %s)", bot.name, bot.level, bot.class))
            entry.btn:Enable()
            entry.btn.botIndex = i
            entry.btn:SetScript("OnClick", function()
                PartyBotUI_SelectedBot = this.botIndex
                PartyBotUI_SetPendingBotBagUpgrade(nil)
                PartyBotUI_SelectTab(2) -- Switch to character sheet
            end)
            entry.remBtn:Show()
            entry.remBtn.botName = bot.name
            entry.remBtn:SetScript("OnClick", function()
                PartyBotUI_Command("remove " .. this.botName)
            end)
        else
            entry.btn:SetText(string.format("Slot %d: Empty", i))
            entry.btn:Disable()
            entry.remBtn:Hide()
        end
    end

    -- Update Alt Buttons (ONLY player's account alts, displaying ONLY character name)
    PartyBotUIDB = PartyBotUIDB or {}
    local alts = PartyBotUIDB.accountAlts or {}
    local numAlts = table.getn(alts)

    if numAlts == 0 then
        if not PartyBotUI_AccountAltsLoaded then
            frame.altStatus:SetText("|cffffff00(Loading...)|r")
        else
            frame.altStatus:SetText("|cff888888(No other characters found)|r")
        end
    else
        frame.altStatus:SetText(string.format("|cff888888(%d found)|r", numAlts))
    end

    for idx = 1, PB_ACCOUNT_ALT_LIMIT do
        local btn = frame.altButtons[idx]
        if idx <= numAlts then
            local alt = alts[idx]
            -- Only character name on button!
            btn:SetText(alt.name)
            btn:Show()
            btn.altName = alt.name
            btn.altInfo = alt

            local alreadyInParty = false
            for _, b in ipairs(PartyBotUI_ActiveBots) do
                if b.name == alt.name then
                    alreadyInParty = true
                    break
                end
            end

            if alreadyInParty then
                btn:Disable()
            else
                btn:Enable()
            end

            btn:SetScript("OnEnter", function()
                GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
                GameTooltip:SetText(this.altName, 1, 1, 1)
                if this.altInfo then
                    local raceStr = PB_RACE_NAMES[this.altInfo.race] or "Unknown"
                    local classStr = PB_CLASS_NAMES[this.altInfo.class] or "Unknown"
                    GameTooltip:AddLine(string.format("Level %d %s %s", this.altInfo.level, raceStr, classStr), 1, 0.82, 0)
                end
                if alreadyInParty then
                    GameTooltip:AddLine("|cffff8000Already in party|r", 0.7, 0.7, 0.7)
                else
                    GameTooltip:AddLine("|cff00ff00Click to summon into party|r", 0.7, 0.7, 0.7)
                end
                GameTooltip:Show()
            end)
            btn:SetScript("OnLeave", function()
                GameTooltip:Hide()
            end)
            btn:SetScript("OnClick", function()
                PartyBotUI_Command("load " .. this.altName)
            end)
        else
            btn:Hide()
        end
    end
end

-- ============================================================================
-- TAB 2: Multi-Bot Character Sheet (Paperdoll)
-- ============================================================================

local function PartyBotUI_ProfessionSummary(botName)
    local data = PartyBotUI_BotProfessions[botName]
    if not data or not data.fetchedAt then
        return "Loading..."
    end
    if table.getn(data.entries) == 0 then
        return "None learned"
    end

    local labels = {}
    for _, profession in ipairs(data.entries) do
        local name = PB_PRIMARY_PROFESSION_NAMES[profession.id] or ("Skill " .. profession.id)
        table.insert(labels, string.format("%s %d/%d", name, profession.value, profession.maximum))
    end
    return table.concat(labels, ", ")
end

function PartyBotUI_RenderSheet()
    local frame = PartyBotSheetTabFrame

    if not frame.initialized then
        frame.initialized = true

        -- Sub-tabs for each active bot
        frame.botSubTabs = {}
        for i = 1, 4 do
            local tab = CreateFrame("Button", "PBSheetSubTab" .. i, frame, "UIPanelButtonTemplate")
            tab:SetWidth(110)
            tab:SetHeight(24)
            tab:SetPoint("TOPLEFT", frame, "TOPLEFT", 24 + (i - 1) * 122, -66)
            tab.botIndex = i
            tab:SetScript("OnClick", function()
                PartyBotUI_SelectedBot = this.botIndex
                PartyBotUI_RenderSheet()
            end)
            frame.botSubTabs[i] = tab
        end

        -- Header Information
        frame.classIcon = frame:CreateTexture(nil, "ARTWORK")
        frame.classIcon:SetWidth(20)
        frame.classIcon:SetHeight(20)
        frame.classIcon:SetPoint("TOPLEFT", frame, "TOPLEFT", 30, -96)
        frame.classIcon:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")

        frame.infoText = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightLarge")
        frame.infoText:SetPoint("LEFT", frame.classIcon, "RIGHT", 6, 0)
        frame.infoText:SetWidth(440)
        frame.infoText:SetJustifyH("LEFT")

        frame.statsText = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        frame.statsText:SetPoint("TOPLEFT", frame, "TOPLEFT", 30, -119)
        frame.statsText:SetWidth(470)
        frame.statsText:SetJustifyH("LEFT")

        -- Create Paperdoll Equipment Slots
        frame.slots = {}

        -- Left Column: Head(1), Neck(2), Shoulders(3), Back(15), Chest(5), Shirt(4), Tabard(19), Wrist(9)
        local leftSlots = { 1, 2, 3, 15, 5, 4, 19, 9 }
        for i, slotId in ipairs(leftSlots) do
            local btn = CreateFrame("Button", "PBSlotBtn" .. slotId, frame, "PartyBotSlotTemplate")
            btn:SetPoint("TOPLEFT", frame, "TOPLEFT", 25, -135 - (i - 1) * 40)
            btn.slotId = slotId
            frame.slots[slotId] = btn
        end

        -- Right Column: Hands(10), Waist(6), Legs(7), Feet(8), Ring1(11), Ring2(12), Trinket1(13), Trinket2(14)
        local rightSlots = { 10, 6, 7, 8, 11, 12, 13, 14 }
        for i, slotId in ipairs(rightSlots) do
            local btn = CreateFrame("Button", "PBSlotBtn" .. slotId, frame, "PartyBotSlotTemplate")
            btn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -25, -135 - (i - 1) * 40)
            btn.slotId = slotId
            frame.slots[slotId] = btn
        end

        -- Bottom Row: MainHand(16), OffHand(17), Ranged(18)
        local bottomSlots = { 16, 17, 18 }
        for i, slotId in ipairs(bottomSlots) do
            local btn = CreateFrame("Button", "PBSlotBtn" .. slotId, frame, "PartyBotSlotTemplate")
            btn:SetPoint("BOTTOM", frame, "BOTTOM", (i - 2) * 48, 48)
            btn.slotId = slotId
            frame.slots[slotId] = btn
        end

        -- Trade to Bot Button
        frame.tradeBtn = CreateFrame("Button", "PBSheetTradeBtn", frame, "UIPanelButtonTemplate")
        frame.tradeBtn:SetWidth(110)
        frame.tradeBtn:SetHeight(24)
        frame.tradeBtn:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 25, 14)
        frame.tradeBtn:SetText("Trade to Bot")
        frame.tradeBtn:SetScript("OnClick", function()
            local bot = PartyBotUI_ActiveBots[PartyBotUI_SelectedBot]
            if bot then
                InitiateTrade(bot.unit)
            end
        end)

        -- View Bags Button
        frame.viewBagsBtn = CreateFrame("Button", "PBSheetViewBagsBtn", frame, "UIPanelButtonTemplate")
        frame.viewBagsBtn:SetWidth(110)
frame.viewBagsBtn:SetHeight(24)
        frame.viewBagsBtn:SetPoint("LEFT", frame.tradeBtn, "RIGHT", 8, 0)
        frame.viewBagsBtn:SetText("View Bot Bags")
        frame.viewBagsBtn:SetScript("OnClick", function()
            PartyBotUI_SelectTab(3)
        end)
    end

    -- Update sub-tabs
    for i = 1, 4 do
        local tab = frame.botSubTabs[i]
        local bot = PartyBotUI_ActiveBots[i]
        if bot then
            tab:Show()
            tab:SetText(bot.name)
            if i == PartyBotUI_SelectedBot then
                tab:LockHighlight()
            else
                tab:UnlockHighlight()
            end
        else
            tab:Hide()
        end
    end

    local currentBot = PartyBotUI_ActiveBots[PartyBotUI_SelectedBot]
    if not currentBot then
        frame.classIcon:Hide()
        frame.infoText:SetText("No partybot active in this slot.")
        frame.statsText:SetText("Summon a bot using the Roster tab.")
        for _, btn in pairs(frame.slots) do
            btn:Hide()
        end
        if PartyBotCharacterModel then
            PartyBotCharacterModel:Hide()
        end
        return
    end

    -- Inspect unit and refresh equipment
    PartyBotUI_Inspect(currentBot.unit)
    PartyBotUI_CacheBotEquipment(currentBot.unit)

    -- Update 3D Character Model
    if PartyBotCharacterModel then
        PartyBotCharacterModel:Show()
        PartyBotCharacterModel:SetUnit(currentBot.unit)
        PartyBotCharacterModel.rotation = 0
        PartyBotCharacterModel:SetRotation(0)
    end

    local hp = UnitHealth(currentBot.unit)
    local maxHp = UnitHealthMax(currentBot.unit)
    local professionData = PartyBotUI_BotProfessions[currentBot.name]
    local requestedAt = PartyBotUI_ProfessionRequests[currentBot.name]
    local now = GetTime()
    if (not professionData or not professionData.fetchedAt or now - professionData.fetchedAt > 60)
        and (not requestedAt or now - requestedAt > 5) then
        PartyBotUI_ProfessionRequests[currentBot.name] = now
        PartyBotUI_Command("professions " .. currentBot.name)
    end

    local classCoords = PB_CLASS_ICON_COORDS[currentBot.class]
    if classCoords then
        frame.classIcon:SetTexCoord(classCoords[1], classCoords[2], classCoords[3], classCoords[4])
        frame.classIcon:Show()
    else
        frame.classIcon:Hide()
    end
    local hearthName = professionData and professionData.fetchedAt
        and (professionData.hearth or "Unknown") or "Loading..."
    frame.infoText:SetText(string.format("%s - Level %d - Hearthstone: %s",
        currentBot.name, currentBot.level, hearthName))
    frame.statsText:SetText(string.format("Health: %d/%d  |  %s",
        hp, maxHp, PartyBotUI_ProfessionSummary(currentBot.name)))

    local botEquip = PartyBotUI_BotEquip[currentBot.name] or {}

    -- Render all 19 equipment slots
    for slotId, btn in pairs(frame.slots) do
        btn:Show()
        local slotData = botEquip[slotId]
        local iconTexture = getglobal(btn:GetName() .. "Icon")
        local borderTexture = getglobal(btn:GetName() .. "Border")

        if slotData and slotData.icon then
            iconTexture:SetTexture(slotData.icon)
            iconTexture:Show()

            local color = ITEM_QUALITY_COLORS[slotData.quality or 1]
            if color and slotData.quality > 1 then
                borderTexture:SetVertexColor(color.r, color.g, color.b)
                borderTexture:Show()
            else
                borderTexture:Hide()
            end
            btn.itemLink = slotData.link
        else
            iconTexture:SetTexture(nil)
            iconTexture:Hide()
            borderTexture:Hide()
            btn.itemLink = nil
        end
    end
end

local function PartyBotUI_ShowItemTooltip(tooltip, button, itemLink, fallbackId)
    if not button then return end
    if not itemLink and not fallbackId then return end
    tooltip:SetOwner(button, "ANCHOR_RIGHT")
    local linkToUse = nil
    if itemLink then
        local _, _, clean = string.find(itemLink, "(item:[%-%d:]+)")
        if clean then
            linkToUse = clean
        end
    end
    if not linkToUse and fallbackId then
        linkToUse = "item:" .. fallbackId .. ":0:0:0"
    end
    if linkToUse then
        local ok = pcall(function() tooltip:SetHyperlink(linkToUse) end)
        if not ok then
            tooltip:SetText("Item", 1, 1, 1)
        end
    else
        tooltip:SetText("Item", 1, 1, 1)
    end
end

function PartyBotUI_OnSlotEnter(button)
    if button.itemLink then
        PartyBotUI_ShowItemTooltip(GameTooltip, button, button.itemLink)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("|cffff8000Right-Click to unequip to bot bags|r", 0.8, 0.8, 0.8)
        GameTooltip:AddLine("|cff00ff00Drag item here to replace / equip|r", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    else
        local slotName = PB_SLOT_NAMES[button.slotId] or "Slot"
        GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
        GameTooltip:SetText(slotName .. " (Empty)", 1, 1, 1)
        GameTooltip:AddLine("|cff00ff00Drag item here to equip|r", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end
end

-- Cursor tracking for drag-and-drop equipping
PartyBotUI_CursorItem = nil

local pb_orig_PickupContainerItem = PickupContainerItem
PickupContainerItem = function(bag, slot)
    local link = GetContainerItemLink(bag, slot)
    if CursorHasItem() then
        PartyBotUI_CursorItem = nil
    else
        if link then
            PartyBotUI_CursorItem = {
                type = "container",
                bag = bag,
                slot = slot,
                link = link
            }
        else
            PartyBotUI_CursorItem = nil
        end
    end
    return pb_orig_PickupContainerItem(bag, slot)
end

local pb_orig_PickupInventoryItem = PickupInventoryItem
PickupInventoryItem = function(slot)
    local link = GetInventoryItemLink("player", slot)
    if CursorHasItem() then
        PartyBotUI_CursorItem = nil
    else
        if link then
            PartyBotUI_CursorItem = {
                type = "inventory",
                slot = slot,
                link = link
            }
        else
            PartyBotUI_CursorItem = nil
        end
    end
    return pb_orig_PickupInventoryItem(slot)
end

local pb_orig_ClearCursor = ClearCursor
ClearCursor = function()
    PartyBotUI_CursorItem = nil
    return pb_orig_ClearCursor()
end

function PartyBotUI_OnSlotClick(button, mouseBtn)
    local currentBot = PartyBotUI_ActiveBots[PartyBotUI_SelectedBot]
    if not currentBot then return end

    -- Check if player is holding an item on cursor to equip onto bot
    if CursorHasItem() and PartyBotUI_CursorItem and PartyBotUI_CursorItem.link then
        local itemLink = PartyBotUI_CursorItem.link
        local slotId = button.slotId

        -- Safely restore cursor item to bag to prevent destroy prompts
        if PartyBotUI_CursorItem.type == "container" then
            pb_orig_PickupContainerItem(PartyBotUI_CursorItem.bag, PartyBotUI_CursorItem.slot)
        elseif PartyBotUI_CursorItem.type == "inventory" then
            pb_orig_PickupInventoryItem(PartyBotUI_CursorItem.slot)
        else
            pb_orig_ClearCursor()
        end
        PartyBotUI_CursorItem = nil

        TargetUnit(currentBot.unit)
        PartyBotUI_Command(string.format("equip %s %d %s", currentBot.name, slotId, itemLink))
        PlaySound("ITEM_ARMOR_EQUIP")
        return
    end

    if mouseBtn == "RightButton" and button.itemLink then
        TargetUnit(currentBot.unit)
        PartyBotUI_Command("unequip " .. button.itemLink)
    end
end

-- ============================================================================
-- TAB 3: Bot Bags & Inventory Management
-- ============================================================================

function PartyBotUI_FormatMoneyCoins(copper)
    copper = tonumber(copper) or 0
    local gold = math.floor(copper / 10000)
    local silver = math.floor(math.mod(copper, 10000) / 100)
    local cop = math.mod(copper, 100)

    local str = ""
    if gold > 0 then
        str = str .. string.format("%d|cffffd700g|r ", gold)
    end
    if silver > 0 or gold > 0 then
        str = str .. string.format("%d|cffc7c7cfs|r ", silver)
    end
    str = str .. string.format("%d|cffeda55fc|r", cop)
    return str
end

function PartyBotUI_RenderBags()
    local frame = PartyBotBagsTabFrame

    if not frame.initialized then
        frame.initialized = true

        frame.subTabs = {}
        for i = 1, 4 do
            local tab = CreateFrame("Button", "PBBagSubTab" .. i, frame, "UIPanelButtonTemplate")
            tab:SetWidth(110)
            tab:SetHeight(24)
            tab:SetPoint("TOPLEFT", frame, "TOPLEFT", 24 + (i - 1) * 122, -66)
            tab.botIndex = i
            tab:SetScript("OnClick", function()
                PartyBotUI_SelectedBot = this.botIndex
                PartyBotUI_SetPendingBotBagUpgrade(nil)
                local b = PartyBotUI_ActiveBots[this.botIndex]
                if b then
                    TargetUnit(b.unit)
                    PartyBotUI_Command("bags " .. b.name)
                end
                PartyBotUI_RenderBags()
            end)
            frame.subTabs[i] = tab
        end

        frame.header = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        frame.header:SetPoint("TOPLEFT", frame, "TOPLEFT", 24, -96)
        frame.header:SetText("Bot Bags Inventory:")

        frame.refreshBtn = CreateFrame("Button", "PBBagsRefreshBtn", frame, "UIPanelButtonTemplate")
        frame.refreshBtn:SetWidth(110)
        frame.refreshBtn:SetHeight(24)
        frame.refreshBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -25, -92)
        frame.refreshBtn:SetText("Refresh Bags")
        frame.refreshBtn:SetScript("OnClick", function()
            local bot = PartyBotUI_ActiveBots[PartyBotUI_SelectedBot]
            if bot then
                TargetUnit(bot.unit)
                PartyBotUI_Command("bags " .. bot.name)
            end
        end)

        -- Create up to 88 Bag Slots (11 columns x 8 rows)
        frame.bagSlots = {}
        for row = 0, 7 do
            for col = 0, 10 do
                local slotIndex = row * 11 + col
                local btn = CreateFrame("Button", "PBBagSlotBtn" .. slotIndex, frame, "PartyBotBagSlotTemplate")
                btn:SetPoint("TOPLEFT", frame, "TOPLEFT", 24 + col * 58, -130 - row * 56)
                btn.slotIndex = slotIndex
                frame.bagSlots[slotIndex] = btn
            end
        end

        -- Icon-only bag strip below the shared inventory grid.
        frame.bagIcons = {}
        for bagNum = 0, 4 do
            local bagBtn = CreateFrame("Button", "PBBagIconBtn" .. bagNum, frame, "PartyBotBagSlotTemplate")
            bagBtn:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 24 + bagNum * 58, 72)
            bagBtn.bagNum = bagNum
            bagBtn:SetScript("OnEnter", function()
                GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
                if this.bagNum == 0 then
                    GameTooltip:SetText("Backpack")
                    GameTooltip:AddLine("The backpack cannot be upgraded.", 0.8, 0.8, 0.8, true)
                elseif this.bagEntry and this.bagEntry > 0 then
                    GameTooltip:SetText(this.bagName or "Equipped bag")
                else
                    GameTooltip:SetText("Empty bag slot")
                end
                if this.bagNum > 0 then
                    GameTooltip:AddLine("Drag an empty larger bag from your inventory here to upgrade.", 0.8, 0.8, 0.8, true)
                    GameTooltip:AddLine("Or right-click a bag in the bot's inventory, then click this slot.", 0.8, 0.8, 0.8, true)
                end
                GameTooltip:Show()
            end)
            local function HandleBagIconDropOrClick(bagBtn)
                if bagBtn.bagNum == 0 then return end
                local currentBot = PartyBotUI_ActiveBots[PartyBotUI_SelectedBot]
                if not currentBot then return end
                if PartyBotUI_PendingBotBagUpgrade and not CursorHasItem() then
                    local pending = PartyBotUI_PendingBotBagUpgrade
                    PartyBotUI_SetPendingBotBagUpgrade(nil)
                    if pending.botName ~= currentBot.name then return end
                    TargetUnit(currentBot.unit)
                    PartyBotUI_Command(string.format("bagupgrade %s %d bot %s", currentBot.name, bagBtn.bagNum, pending.link))
                    return
                end
                if not CursorHasItem() or not PartyBotUI_CursorItem or not PartyBotUI_CursorItem.link then return end
                local itemLink = PartyBotUI_CursorItem.link

                -- Return the client cursor item before requesting the server-side move.
                if PartyBotUI_CursorItem.type == "container" then
                    pb_orig_PickupContainerItem(PartyBotUI_CursorItem.bag, PartyBotUI_CursorItem.slot)
                elseif PartyBotUI_CursorItem.type == "inventory" then
                    pb_orig_PickupInventoryItem(PartyBotUI_CursorItem.slot)
                else
                    pb_orig_ClearCursor()
                end
                PartyBotUI_CursorItem = nil

                TargetUnit(currentBot.unit)
                PartyBotUI_Command(string.format("bagupgrade %s %d %s", currentBot.name, bagBtn.bagNum, itemLink))
            end
            bagBtn:SetScript("OnClick", function() HandleBagIconDropOrClick(this) end)
            bagBtn:SetScript("OnReceiveDrag", function() HandleBagIconDropOrClick(this) end)
            frame.bagIcons[bagNum] = bagBtn
        end

        -- Money Action Buttons at Bottom (PartyBotBagsMoneyLabel and PartyBotBagsMoneyFrame defined in XML)

        frame.takeAllMoneyBtn = CreateFrame("Button", "PBBagsTakeAllMoneyBtn", frame, "UIPanelButtonTemplate")
        frame.takeAllMoneyBtn:SetWidth(105)
        frame.takeAllMoneyBtn:SetHeight(22)
        frame.takeAllMoneyBtn:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -24, 42)
        frame.takeAllMoneyBtn:SetText("Take All Gold")
        frame.takeAllMoneyBtn:SetScript("OnClick", function()
            local bot = PartyBotUI_ActiveBots[PartyBotUI_SelectedBot]
            if bot then
                TargetUnit(bot.unit)
                PartyBotUI_Command("money " .. bot.name .. " take all")
            end
        end)

        frame.give5gBtn = CreateFrame("Button", "PBBagsGive5gBtn", frame, "UIPanelButtonTemplate")
        frame.give5gBtn:SetWidth(45)
        frame.give5gBtn:SetHeight(22)
        frame.give5gBtn:SetPoint("RIGHT", frame.takeAllMoneyBtn, "LEFT", -6, 0)
        frame.give5gBtn:SetText("+5g")
        frame.give5gBtn:SetScript("OnClick", function()
            local bot = PartyBotUI_ActiveBots[PartyBotUI_SelectedBot]
            if bot then
                TargetUnit(bot.unit)
                PartyBotUI_Command("money " .. bot.name .. " give 5g")
            end
        end)

        frame.give1gBtn = CreateFrame("Button", "PBBagsGive1gBtn", frame, "UIPanelButtonTemplate")
        frame.give1gBtn:SetWidth(45)
        frame.give1gBtn:SetHeight(22)
        frame.give1gBtn:SetPoint("RIGHT", frame.give5gBtn, "LEFT", -4, 0)
        frame.give1gBtn:SetText("+1g")
        frame.give1gBtn:SetScript("OnClick", function()
            local bot = PartyBotUI_ActiveBots[PartyBotUI_SelectedBot]
            if bot then
                TargetUnit(bot.unit)
                PartyBotUI_Command("money " .. bot.name .. " give 1g")
            end
        end)

        frame.giveLabel = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        frame.giveLabel:SetPoint("RIGHT", frame.give1gBtn, "LEFT", -6, 0)
        frame.giveLabel:SetText("Deposit:")

        -- Compact interaction hint, without slot counts.
        frame.summaryText = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        frame.summaryText:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 24, 18)
        frame.summaryText:SetText("Left-click item: take back  |  Right-click item: equip")
    end

    -- Update sub tabs
    for i = 1, 4 do
        local tab = frame.subTabs[i]
        local bot = PartyBotUI_ActiveBots[i]
        if bot then
            tab:Show()
            tab:SetText(bot.name)
            if i == PartyBotUI_SelectedBot then tab:LockHighlight() else tab:UnlockHighlight() end
        else
            tab:Hide()
        end
    end

    local currentBot = PartyBotUI_ActiveBots[PartyBotUI_SelectedBot]
    if not currentBot then
        frame.header:SetText("No active partybot in this slot.")
        for _, btn in pairs(frame.bagSlots) do btn:Hide() end
        for _, bBtn in pairs(frame.bagIcons) do bBtn:Hide() end
        if PartyBotBagsMoneyFrame then PartyBotBagsMoneyFrame:Hide() end
        if PartyBotBagsMoneyLabel then PartyBotBagsMoneyLabel:Hide() end
        if frame.takeAllMoneyBtn then frame.takeAllMoneyBtn:Hide() end
        if frame.give5gBtn then frame.give5gBtn:Hide() end
        if frame.give1gBtn then frame.give1gBtn:Hide() end
        if frame.giveLabel then frame.giveLabel:Hide() end
        return
    end

    if PartyBotBagsMoneyFrame then PartyBotBagsMoneyFrame:Show() end
    if PartyBotBagsMoneyLabel then PartyBotBagsMoneyLabel:Show() end
    if frame.takeAllMoneyBtn then frame.takeAllMoneyBtn:Show() end
    if frame.give5gBtn then frame.give5gBtn:Show() end
    if frame.give1gBtn then frame.give1gBtn:Show() end
    if frame.giveLabel then frame.giveLabel:Show() end

    for _, bBtn in pairs(frame.bagIcons) do bBtn:Show() end

    frame.header:SetText(string.format("Bags for: |cffffff00%s|r (Level %d %s)", currentBot.name, currentBot.level, currentBot.class))

    local botBagData = PartyBotUI_BotBags[currentBot.name]

    -- Update bag icons; they do not filter the inventory grid.
    local containers = botBagData and botBagData.containers
    for bagNum = 0, 4 do
        local bBtn = frame.bagIcons[bagNum]
        local cInfo = containers and containers[bagNum]
        local icon = cInfo and cInfo.icon
        if not icon and cInfo and cInfo.entry and cInfo.entry > 0 then
            local _, _, _, _, _, _, _, _, itemTexture = GetItemInfo(cInfo.entry)
            icon = itemTexture
            cInfo.icon = icon
        end
        if not icon then
            if bagNum == 0 then
                icon = "Interface\\Icons\\INV_Misc_Bag_08"
            else
                icon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag"
            end
        end
        getglobal(bBtn:GetName() .. "Icon"):SetTexture(icon)
        bBtn.bagEntry = cInfo and cInfo.entry
        bBtn.bagName = nil
        if cInfo and cInfo.entry and cInfo.entry > 0 then
            local itemName = GetItemInfo(cInfo.entry)
            bBtn.bagName = itemName or "Equipped bag"
        end
        getglobal(bBtn:GetName() .. "Border"):Hide()
    end

    -- Build list of displayable slots
    local slotList = {}
    if containers then
        local items = (botBagData and botBagData.items) or {}
        for bNum = 0, 4 do
            local cInfo = containers[bNum]
            local numSlots = (cInfo and cInfo.slots) or (bNum == 0 and 16 or 0)
            local bItems = items[bNum] or {}
            for s = 0, numSlots - 1 do
                local it = bItems[s]
                table.insert(slotList, {
                    bagNum = bNum,
                    slotIndex = s,
                    bagName = (cInfo and cInfo.name) or (bNum == 0 and "Backpack" or ("Bag " .. bNum)),
                    item = it
                })
            end
        end
    else
        -- Default to 16 empty backpack slots if not yet queried
        for s = 0, 15 do
            table.insert(slotList, {
                bagNum = 0,
                slotIndex = s,
                bagName = "Backpack",
                item = nil
            })
        end
    end

    -- Render up to 88 slots
    local numToDisplay = table.getn(slotList)
    for i = 0, 87 do
        local btn = frame.bagSlots[i]
        if i < numToDisplay then
            btn:Show()
            local sData = slotList[i + 1]
            btn.bagNum = sData.bagNum
            btn.slotIndex = sData.slotIndex
            btn.bagName = sData.bagName
            btn.botName = currentBot.name

            local itemData = sData.item
            local icon = getglobal(btn:GetName() .. "Icon")
            local border = getglobal(btn:GetName() .. "Border")
            local countText = getglobal(btn:GetName() .. "Count")

            if itemData and itemData.link then
                btn.itemLink = itemData.link
                btn.itemId = itemData.id
                local itemIcon = itemData.icon
                if not itemIcon and itemData.id then
                    local _, _, _, _, _, _, _, _, queryTex = GetItemInfo(itemData.id)
                    if queryTex then
                        itemData.icon = queryTex
                        itemIcon = queryTex
                    end
                end
                icon:SetTexture(itemIcon or "Interface\\Icons\\INV_Misc_QuestionMark")
                icon:Show()

                local color = ITEM_QUALITY_COLORS[itemData.quality or 1]
                if color and itemData.quality > 1 then
                    border:SetVertexColor(color.r, color.g, color.b)
                    border:Show()
                else
                    border:Hide()
                end

                if itemData.count and itemData.count > 1 then
                    countText:SetText(itemData.count)
                    countText:Show()
                else
                    countText:Hide()
                end
            else
                btn.itemLink = nil
                btn.itemId = nil
                icon:SetTexture(nil)
                icon:Hide()
                border:Hide()
                countText:Hide()
            end
        else
            btn:Hide()
        end
    end

    -- Update Money Display & Action Buttons
    local botMoneyCopper = PartyBotUI_BotMoney[currentBot.name] or 0
    if PartyBotBagsMoneyFrame then
        MoneyFrame_Update("PartyBotBagsMoneyFrame", botMoneyCopper)
        if botMoneyCopper == 0 then
            PartyBotBagsMoneyFrameCopperButton:SetText("0")
            PartyBotBagsMoneyFrameCopperButton:SetWidth(PartyBotBagsMoneyFrameCopperButton:GetTextWidth() + 13)
            PartyBotBagsMoneyFrameCopperButton:Show()
            PartyBotBagsMoneyFrameSilverButton:Hide()
            PartyBotBagsMoneyFrameGoldButton:Hide()
            PartyBotBagsMoneyFrame:SetWidth(PartyBotBagsMoneyFrameCopperButton:GetWidth() + 13)
        end
    end

    if botMoneyCopper > 0 then
        frame.takeAllMoneyBtn:Enable()
    else
        frame.takeAllMoneyBtn:Disable()
    end
end

function PartyBotUI_OnBagSlotEnter(button)
    if button.itemLink or button.itemId then
        PartyBotUI_ShowItemTooltip(GameTooltip, button, button.itemLink, button.itemId)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("|cff00ff00Left-Click: Retrieve into your bags|r", 0.8, 0.8, 0.8)
        GameTooltip:AddLine("|cffffd200Right-Click: Equip on this bot|r", 0.8, 0.8, 0.8)
        GameTooltip:AddLine("|cffffd200Bag: Drag or Right-Click, then drop/click a bag slot below|r", 0.8, 0.8, 0.8)
        GameTooltip:Show()
    else
        GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
        GameTooltip:SetText("Empty slot", 1, 1, 1)
        GameTooltip:Show()
    end
end

local function PartyBotUI_GetDragCursor()
    if PartyBotDragCursor then return PartyBotDragCursor end
    local f = CreateFrame("Frame", "PartyBotDragCursor", UIParent)
    f:SetWidth(34)
    f:SetHeight(34)
    f:SetFrameStrata("TOOLTIP")
    f:EnableMouse(false)
    local tex = f:CreateTexture(nil, "OVERLAY")
    tex:SetAllPoints(f)
    tex:SetAlpha(0.85)
    f.icon = tex
    f.hoverTabTime = 0
    f:SetScript("OnUpdate", function()
        local x, y = GetCursorPosition()
        local scale = UIParent:GetEffectiveScale()
        if scale and scale > 0 then
            this:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
        end
        if PartyBotUI_DraggingBotItem and not PartyBotUI_DraggingBotItem.isBag then
            local focus = GetMouseFocus()
            if focus == PartyBotMainFrameTab2 and PartyBotUI_CurrentTab ~= 2 then
                this.hoverTabTime = (this.hoverTabTime or 0) + arg1
                if this.hoverTabTime >= 0.15 then
                    this.hoverTabTime = 0
                    PartyBotUI_SelectTab(2)
                end
            else
                this.hoverTabTime = 0
            end
        end
    end)
    f:Hide()
    return f
end

function PartyBotUI_OnBagSlotDragStart(button)
    if not button or not button.itemLink then return end
    local currentBot = PartyBotUI_ActiveBots[PartyBotUI_SelectedBot]
    if not currentBot then return end

    local _, _, _, _, _, _, _, equipLoc, iconTex = GetItemInfo(button.itemLink)
    local isBag = (equipLoc == "INVTYPE_BAG" or equipLoc == "INVTYPE_QUIVER")
    PartyBotUI_DraggingBotItem = {
        botName = currentBot.name,
        unit = currentBot.unit,
        link = button.itemLink,
        equipLoc = equipLoc,
        isBag = isBag
    }
    if isBag then
        PartyBotUI_SetPendingBotBagUpgrade({botName = currentBot.name, link = button.itemLink})
    end

    local icon = getglobal(button:GetName() .. "Icon")
    local cursor = PartyBotUI_GetDragCursor()
    cursor.icon:SetTexture((icon and icon:GetTexture()) or iconTex or "Interface\\Icons\\INV_Misc_QuestionMark")
    cursor.hoverTabTime = 0
    cursor:Show()
end

function PartyBotUI_OnBagSlotDragStop(button)
    if PartyBotDragCursor then
        PartyBotDragCursor:Hide()
    end
    local drag = PartyBotUI_DraggingBotItem
    PartyBotUI_DraggingBotItem = nil
    if not drag then return end

    local target = GetMouseFocus()
    if not target then return end

    if target.bagNum and target.bagNum >= 1 and target.bagNum <= 4 then
        PartyBotUI_SetPendingBotBagUpgrade(nil)
        TargetUnit(drag.unit)
        PartyBotUI_Command(string.format("bagupgrade %s %d bot %s", drag.botName, target.bagNum, drag.link))
        return
    end

    if target.slotId then
        TargetUnit(drag.unit)
        PartyBotUI_Command(string.format("equip %s %d %s", drag.botName, target.slotId, drag.link))
        PlaySound("ITEM_ARMOR_EQUIP")
        return
    end

    if target == PartyBotMainFrameTab2 and not drag.isBag then
        TargetUnit(drag.unit)
        PartyBotUI_Command(string.format("equip %s %s", drag.botName, drag.link))
        PlaySound("ITEM_ARMOR_EQUIP")
        return
    end
end

function PartyBotUI_OnBagSlotClick(button, mouseBtn)
    if not button.itemLink then return end
    local currentBot = PartyBotUI_ActiveBots[PartyBotUI_SelectedBot]
    if not currentBot then return end

    if mouseBtn == "RightButton" then
        local _, _, _, _, _, _, _, equipLoc = GetItemInfo(button.itemLink)
        if equipLoc == "INVTYPE_BAG" or equipLoc == "INVTYPE_QUIVER" or IsShiftKeyDown() then
            PartyBotUI_SetPendingBotBagUpgrade({botName = currentBot.name, link = button.itemLink})
            DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00PartyBot:|r Click a bag slot (1-4) below to equip " .. button.itemLink .. ".")
            return
        end
        TargetUnit(currentBot.unit)
        PartyBotUI_Command(string.format("equip %s %s", currentBot.name, button.itemLink))
    else
        TargetUnit(currentBot.unit)
        local _, _, itemId = string.find(button.itemLink, "|Hitem:(%d+):")
        if itemId then
            table.insert(PartyBotUI_PendingGivebacks, {
                botName = currentBot.name,
                itemId = tonumber(itemId),
                sentAt = GetTime()
            })
        end
        PartyBotUI_Command("giveback " .. button.itemLink)
    end
end

-- ============================================================================
-- Two-row Tactical Dock
-- ============================================================================

function PartyBotUI_InitDock()
    local dock = PartyBotDockFrame
    if dock.initialized then return end

    local function MakeButton(name, label, width, x, y, parent, onClick, tip)
        local button = CreateFrame("Button", name, parent, "UIPanelButtonTemplate")
        button:SetWidth(width)
        button:SetHeight(22)
        button:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
        button:SetText(label)
        button:SetScript("OnClick", onClick)
        if tip then
            button:SetScript("OnEnter", function()
                GameTooltip:SetOwner(this, "ANCHOR_BOTTOM")
                GameTooltip:SetText(tip)
                GameTooltip:Show()
            end)
            button:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        return x + width + 4
    end

    -- Header bar: Title, Bot count, Target indicator, Roster & Close buttons
    local title = dock:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    title:SetPoint("TOPLEFT", dock, "TOPLEFT", 12, -8)
    title:SetText("|cffffd200PartyBot Dock|r")

    local countText = dock:CreateFontString("PartyBotDockCountText", "ARTWORK", "GameFontNormalSmall")
    countText:SetPoint("LEFT", title, "RIGHT", 12, 0)
    countText:SetText("Bots: 0/4")

    local targetText = dock:CreateFontString("PartyBotDockTargetText", "ARTWORK", "GameFontNormalSmall")
    targetText:SetPoint("LEFT", countText, "RIGHT", 14, 0)
    targetText:SetText("Target: |cff999999None|r")

    local closeBtn = CreateFrame("Button", "PartyBotDockCloseBtn", dock, "UIPanelButtonTemplate")
    closeBtn:SetWidth(20)
    closeBtn:SetHeight(18)
    closeBtn:SetPoint("TOPRIGHT", dock, "TOPRIGHT", -8, -6)
    closeBtn:SetText("x")
    closeBtn:SetScript("OnClick", PartyBotUI_ToggleDock)
    closeBtn:SetScript("OnEnter", function()
        GameTooltip:SetOwner(this, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Hide Tactical Dock")
        GameTooltip:Show()
    end)
    closeBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local rosterBtn = CreateFrame("Button", "PartyBotDockOpenBtn", dock, "UIPanelButtonTemplate")
    rosterBtn:SetWidth(64)
    rosterBtn:SetHeight(18)
    rosterBtn:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)
    rosterBtn:SetText("Roster")
    rosterBtn:SetScript("OnClick", PartyBotUI_ToggleMain)
    rosterBtn:SetScript("OnEnter", function()
        GameTooltip:SetOwner(this, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Open PartyBot Manager")
        GameTooltip:Show()
    end)
    rosterBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local divider = dock:CreateTexture(nil, "ARTWORK")
    divider:SetHeight(1)
    divider:SetPoint("TOPLEFT", dock, "TOPLEFT", 10, -26)
    divider:SetPoint("TOPRIGHT", dock, "TOPRIGHT", -10, -26)
    divider:SetTexture(0.35, 0.35, 0.45, 0.6)

    -- Styled Raid Mark Picker Popup
    local popup = CreateFrame("Frame", "PartyBotDockMarkPicker", dock)
    popup:SetWidth(354)
    popup:SetHeight(42)
    popup:SetPoint("TOPRIGHT", dock, "BOTTOMRIGHT", -10, -2)
    popup:SetFrameLevel(dock:GetFrameLevel() + 5)
    popup:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 14, edgeSize = 14,
        insets = { left = 3, right = 3, top = 3, bottom = 3 }
    })
    popup:SetBackdropColor(0.05, 0.05, 0.08, 0.94)
    popup:SetBackdropBorderColor(0.45, 0.45, 0.55, 0.9)
    local pickerLabel = popup:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    pickerLabel:SetPoint("LEFT", popup, "LEFT", 8, 0)
    pickerLabel:SetText("CC:")
    popup:Hide()

    local marks = {
        { "Sta", "star", "Star" }, { "Cir", "circle", "Circle" },
        { "Dia", "diamond", "Diamond" }, { "Tri", "triangle", "Triangle" },
        { "Moo", "moon", "Moon" }, { "Squ", "square", "Square" },
        { "Cro", "cross", "Cross" }, { "Sku", "skull", "Skull" }
    }
    for i, mark in ipairs(marks) do
        local markName = mark[2]
        MakeButton("PartyBotDockMark" .. i, mark[1], 34, 48 + (i - 1) * 37, -10,
            popup, function()
                PartyBotUI_Command(popup.mode .. " " .. markName)
                popup:Hide()
            end, mark[3])
    end

    local function TogglePicker(mode)
        if popup:IsShown() and popup.mode == mode then
            popup:Hide()
            return
        end
        popup.mode = mode
        pickerLabel:SetText(mode == "ccmark" and "CC:" or "Focus:")
        popup:Show()
    end

    -- Row 1: Combat | Control | Quests
    local row1Groups = {
        {
            { "Pull", "Pull", 64, "pull", "Tank bot pulls your target" },
            { "Attack", "Attack", 68, "attackstart", "All bots attack your target" },
            { "Stop", "Stop", 60, "attackstop", "Stop all bot attacks" },
            { "Regroup", "Regroup", 76, "cometome", "Call bots to your position" }
        },
        {
            { "Pause", "Pause", 64, "pause", "Pause the targeted bot AI" },
            { "Resume", "Resume", 68, "unpause", "Resume the targeted bot AI" },
            { "AOE", "AOE", 58, "aoe_toggle", "Toggle area damage" }
        },
        {
            { "PickUp", "Pick Up", 72, "pickup_all", "Bots accept your quests from your targeted quest giver\n(or the nearest wanted poster when nothing is targeted)" },
            { "TurnIn", "Turn In", 72, "turnin_all", "Bots turn in finished quests to your target\n(choose rewards in the Quests tab)" }
        }
    }

    local x = 12
    for gIdx, group in ipairs(row1Groups) do
        for _, entry in ipairs(group) do
            local command = entry[4]
            x = MakeButton("PartyBotDock" .. entry[1] .. "Btn", entry[2], entry[3], x, -33,
                dock, function()
                    popup:Hide()
                    if command == "aoe_toggle" then
                        PartyBotUI_ToggleAOE()
                    elseif command == "turnin_all" then
                        PartyBotUI_TurnIn(nil)
                    elseif command == "pickup_all" then
                        PartyBotUI_PickUp(nil)
                    else
                        PartyBotUI_ResyncSelection()
                        PartyBotUI_Command(command)
                    end
                end, entry[5])
        end
        if gIdx < table.getn(row1Groups) then
            x = x + 12
        end
    end

    -- Row 2: Roles | Raid Marks
    local roles = {
        { "Tank", 70, "tank" }, { "Healer", 70, "healer" },
        { "DPS", 64, "dps" }, { "Melee", 74, "meleedps" },
        { "Ranged", 76, "rangedps" }
    }
    x = 12
    for _, role in ipairs(roles) do
        local roleName = role[3]
        x = MakeButton("PartyBotDockRole" .. role[1], role[1], role[2], x, -60,
            dock, function()
                popup:Hide()
                PartyBotUI_ResyncSelection()
                PartyBotUI_Command("setrole " .. roleName)
            end, "Set the targeted PartyBot's role to " .. role[1])
    end

    x = x + 18
    x = MakeButton("PartyBotDockCCBtn", "CC Mark", 78, x, -60, dock,
        function() TogglePicker("ccmark") end, "Choose a crowd-control raid mark")
    x = MakeButton("PartyBotDockFocusBtn", "Focus", 74, x, -60, dock,
        function() TogglePicker("focusmark") end, "Choose a focus-fire raid mark")
    MakeButton("PartyBotDockClearBtn", "Clear", 74, x, -60, dock,
        function()
            popup:Hide()
            PartyBotUI_Command("clearmarks")
        end, "Clear crowd-control and focus marks")

    dock:SetScript("OnHide", function() popup:Hide() end)
    dock.initialized = true
    PartyBotUI_UpdateDockStatus()
end

function PartyBotUI_InitMinimapButton()
    if PartyBotUIMinimapButton then return end

    local button = CreateFrame("Button", "PartyBotUIMinimapButton", Minimap, "UIPanelButtonTemplate")
    button:SetWidth(34)
    button:SetHeight(26)
    button:SetPoint("BOTTOMLEFT", Minimap, "BOTTOMLEFT", -7, -7)
    button:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    button:SetText("PB")
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetScript("OnClick", function()
        if IsShiftKeyDown() then
            PartyBotUI_ToggleDock()
        else
            PartyBotUI_OpenRoster()
        end
    end)
    button:SetScript("OnEnter", function()
        GameTooltip:SetOwner(this, "ANCHOR_LEFT")
        GameTooltip:SetText("PartyBot")
        GameTooltip:AddLine("Click: Open PartyBot Manager", 0.85, 0.85, 0.85)
        GameTooltip:AddLine("Shift-Click: Toggle Tactical Dock", 0.85, 0.85, 0.85)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- ============================================================================
-- Tooltip Gear Upgrade Advisor
-- ============================================================================

local function PartyBotUI_AppendUpgradeTooltip(tooltip, itemLink)
    if not itemLink or table.getn(PartyBotUI_ActiveBots) == 0 then return end

    local itemName, _, itemQuality, itemMinLevel, itemType, itemSubType, _, itemEquipLoc = GetItemInfo(itemLink)
    if not itemEquipLoc or not PB_EQUIPLOC_TO_SLOTS[itemEquipLoc] then return end

    local targetSlots = PB_EQUIPLOC_TO_SLOTS[itemEquipLoc]
    local upgradeSuggestions = {}

    for _, bot in ipairs(PartyBotUI_ActiveBots) do
        local botEquip = PartyBotUI_BotEquip[bot.name] or {}

        for _, slotId in ipairs(targetSlots) do
            local currentItem = botEquip[slotId]
            local slotName = PB_SLOT_NAMES[slotId] or "Slot"

            if not currentItem then
                -- Empty slot is always a huge upgrade!
                table.insert(upgradeSuggestions, string.format("  |cff00ff00%s|r (%s): Empty %s slot!", bot.name, bot.class, slotName))
            else
                local _, _, currQuality, currMinLevel = GetItemInfo(currentItem.link)
                if (currMinLevel and itemMinLevel and itemMinLevel > currMinLevel) or (itemQuality and currQuality and itemQuality > currQuality) then
                    table.insert(upgradeSuggestions, string.format("  |cff00ff00%s|r (%s): Upgrade over %s", bot.name, bot.class, currentItem.link))
                end
            end
        end
    end

    if table.getn(upgradeSuggestions) > 0 then
        tooltip:AddLine(" ")
        tooltip:AddLine("|cffffd200PartyBot Upgrade Advisor:|r")
        for _, line in ipairs(upgradeSuggestions) do
            tooltip:AddLine(line)
        end
        tooltip:Show()
    end
end

-- Hook Bag Tooltips
local pb_orig_SetBagItem = GameTooltip.SetBagItem
GameTooltip.SetBagItem = function(self, bag, slot)
    local val = pb_orig_SetBagItem(self, bag, slot)
    local link = GetContainerItemLink(bag, slot)
    if link then
        pcall(PartyBotUI_AppendUpgradeTooltip, self, link)
    end
    return val
end

-- Hook Inventory Tooltips
local pb_orig_SetInventoryItem = GameTooltip.SetInventoryItem
GameTooltip.SetInventoryItem = function(self, unit, slot)
    local val = pb_orig_SetInventoryItem(self, unit, slot)
    local link = GetInventoryItemLink(unit, slot)
    if link then
        pcall(PartyBotUI_AppendUpgradeTooltip, self, link)
    end
    return val
end

-- ============================================================================
-- TAB 4: Notes
-- ============================================================================

function PartyBotUI_RenderNotes()
    local frame = PartyBotNotesTabFrame
    if not frame.initialized then
        frame.initialized = true

        local title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", frame, "TOPLEFT", 40, -85)
        title:SetText("Party Notes")

        local help = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        help:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
        help:SetText("Plans, reminders, loot goals, or anything your party needs.")

        local panel = CreateFrame("Frame", nil, frame)
        panel:SetPoint("TOPLEFT", frame, "TOPLEFT", 35, -130)
        panel:SetWidth(460)
        panel:SetHeight(335)
        panel:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 14,
            insets = { left = 4, right = 4, top = 4, bottom = 4 }
        })
        panel:SetBackdropColor(0.09, 0.07, 0.04, 0.95)
        panel:SetBackdropBorderColor(0.58, 0.45, 0.25, 1)

        local scroll = CreateFrame("ScrollFrame", "PartyBotNotesScrollFrame", panel, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -12)
        scroll:SetWidth(411)
        scroll:SetHeight(311)

        local edit = CreateFrame("EditBox", "PartyBotNotesEditBox", scroll)
        edit:SetPoint("TOPLEFT", scroll, "TOPLEFT", 0, 0)
        edit:SetWidth(402)
        edit:SetHeight(311)
        edit:SetMultiLine(true)
        edit:SetAutoFocus(false)
        edit:EnableMouse(true)
        edit:SetMaxLetters(20000)
        edit:SetFontObject(GameFontHighlight)
        edit:SetTextColor(1, 0.93, 0.74)
        edit:SetJustifyH("LEFT")
        edit:SetJustifyV("TOP")
        scroll:SetScrollChild(edit)
        scroll:EnableMouse(true)
        scroll:SetScript("OnMouseDown", function() edit:SetFocus() end)
        panel:EnableMouse(true)
        panel:SetScript("OnMouseDown", function() edit:SetFocus() end)
        edit:SetScript("OnMouseDown", function() this:SetFocus() end)

        edit:SetScript("OnTextChanged", function()
            local value = this:GetText() or ""
            if not frame.loadingNotes then
                PartyBotUIDB.notes = value
            end
            ScrollingEdit_OnTextChanged(scroll)
        end)
        edit:SetScript("OnCursorChanged", function()
            ScrollingEdit_OnCursorChanged(arg1, arg2, arg3, arg4)
        end)
        edit:SetScript("OnUpdate", function() ScrollingEdit_OnUpdate(scroll) end)
        edit:SetScript("OnEscapePressed", function() this:ClearFocus() end)
        frame.edit = edit

        local saved = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        saved:SetPoint("TOPLEFT", panel, "BOTTOMLEFT", 5, -12)
        saved:SetText("Auto-saved for this account on logout or UI reload.")
    end

    -- Keep the cursor position if a roster event rerenders the open Notes tab.
    if not frame.notesLoaded then
        frame.loadingNotes = true
        frame.edit:SetText(PartyBotUIDB.notes or "")
        frame.loadingNotes = false
        frame.notesLoaded = true
    end
end

-- ============================================================================
-- TAB 5: Quests (bot quest logs, reward choices, turn-in)
-- ============================================================================

local function PartyBotUI_Print(text)
    DEFAULT_CHAT_FRAME:AddMessage("|cffffd200[PartyBot]|r " .. text)
end

local function PartyBotUI_FindBotIndex(name)
    for i, bot in ipairs(PartyBotUI_ActiveBots) do
        if bot.name == name then return i end
    end
    return nil
end

local function PartyBotUI_QuestsTabShowing(botName)
    if not PartyBotMainFrame:IsShown() or PartyBotUI_CurrentTab ~= 5 then return false end
    if not botName then return true end
    local selected = PartyBotUI_ActiveBots[PartyBotUI_SelectedBot]
    return selected and selected.name == botName
end

-- Ask the server for a bot's quest log and quest-loot setting.
function PartyBotUI_RequestQuests(botName, force)
    if not botName then return end
    local data = PartyBotUI_BotQuests[botName]
    local requested = PartyBotUI_QuestRequests[botName]
    if not force then
        if requested and GetTime() - requested < 3 then return end
        if data and data.fetchedAt and GetTime() - data.fetchedAt < 3 then return end
    end
    PartyBotUI_QuestRequests[botName] = GetTime()
    PartyBotUI_Command("quests " .. botName)
    PartyBotUI_Command("questloot " .. botName)
end

local function PartyBotUI_ScheduleQuestRefresh(botName, delay)
    PartyBotUI_PendingQuestRefresh[botName] = GetTime() + (delay or 1)
end

local questRefreshFrame = CreateFrame("Frame", "PartyBotUIQuestRefreshFrame", UIParent)
questRefreshFrame:SetScript("OnUpdate", function()
    local now = GetTime()
    for botName, at in pairs(PartyBotUI_PendingQuestRefresh) do
        if now >= at then
            PartyBotUI_PendingQuestRefresh[botName] = nil
            PartyBotUI_RequestQuests(botName, true)
        end
    end
end)

-- Parse [PB_Q*] / quest-related lines. Returns true when handled.
function PartyBotUI_ProcessQuestMessage(msg)
    local _, _, qStart = string.find(msg, "^%[PB_Q_START%]%s+(%S+)")
    if qStart then
        PartyBotUI_BotQuests[qStart] = { list = {}, byId = {} }
        return true
    end

    local _, _, qBot, qId, qStatus, qLevel, qTitle = string.find(msg,
        "^%[PB_Q%]%s+(%S+)%s+(%d+)%s+(%S+)%s+(%d+)%s+(.+)$")
    if qBot then
        local data = PartyBotUI_BotQuests[qBot]
        if data then
            local quest = {
                id = tonumber(qId), status = qStatus, level = tonumber(qLevel),
                title = qTitle, objectives = {}, rewards = {}
            }
            table.insert(data.list, quest)
            data.byId[quest.id] = quest
        end
        return true
    end

    local _, _, oBot, oQuest, oIndex, oType, oEntry, oHave, oNeed, oName = string.find(msg,
        "^%[PB_QO%]%s+(%S+)%s+(%d+)%s+(%d+)%s+(%S+)%s+(%d+)%s+(%d+)%s+(%d+)%s*(.*)$")
    if oBot then
        local data = PartyBotUI_BotQuests[oBot]
        local quest = data and data.byId[tonumber(oQuest)]
        if quest then
            local name = oName
            if not name or name == "" then name = oType .. " " .. oEntry end
            table.insert(quest.objectives, {
                kind = oType, entry = tonumber(oEntry),
                have = tonumber(oHave) or 0, need = tonumber(oNeed) or 0, name = name
            })
        end
        return true
    end

    local _, _, rBot, rQuest, rNumber, rItem, rCount, rQuality, rName = string.find(msg,
        "^%[PB_QR%]%s+(%S+)%s+(%d+)%s+(%d+)%s+(%d+)%s+(%d+)%s+(%d+)%s+(.+)$")
    if rBot then
        local data = PartyBotUI_BotQuests[rBot]
        local quest = data and data.byId[tonumber(rQuest)]
        if quest then
            table.insert(quest.rewards, {
                number = tonumber(rNumber), itemId = tonumber(rItem),
                count = tonumber(rCount) or 1, quality = tonumber(rQuality) or 1, name = rName
            })
        end
        return true
    end

    local _, _, sBot, sQuest, sValue = string.find(msg, "^%[PB_QSEL%]%s+(%S+)%s+(%d+)%s+(%S+)")
    if sBot then
        local data = PartyBotUI_BotQuests[sBot]
        local quest = data and data.byId[tonumber(sQuest)]
        if quest then
            if sValue == "none" then
                quest.selected = nil
            elseif sValue == "auto" then
                quest.selected = "auto"
            else
                quest.selected = tonumber(sValue)
            end
            if data.fetchedAt and PartyBotUI_QuestsTabShowing(sBot) then
                PartyBotUI_RenderQuests()
            end
        end
        return true
    end

    local _, _, eBot = string.find(msg, "^%[PB_Q_END%]%s+(%S+)")
    if eBot then
        if PartyBotUI_BotQuests[eBot] then
            PartyBotUI_BotQuests[eBot].fetchedAt = GetTime()
        end
        PartyBotUI_QuestRequests[eBot] = nil
        if PartyBotUI_QuestsTabShowing(eBot) then PartyBotUI_RenderQuests() end
        return true
    end

    local _, _, lBot, lState = string.find(msg, "^%[PB_QLOOT%]%s+(%S+)%s+(%S+)")
    if lBot then
        PartyBotUI_BotQuestLoot[lBot] = (lState == "on")
        if PartyBotUI_QuestsTabShowing(lBot) then PartyBotUI_RenderQuests() end
        return true
    end

    local _, _, aBot, aQuest = string.find(msg, "^%[PB_QABANDON%]%s+(%S+)%s+(%d+)%s+requested")
    if aBot then
        PartyBotUI_ScheduleQuestRefresh(aBot, 1)
        return true
    end

    -- [PB_REWARD_CHOICE] <bot> <questId> <n>:<itemId> ...: open the Quests tab on that bot.
    local _, _, cBot, cQuest = string.find(msg, "^%[PB_REWARD_CHOICE%]%s+(%S+)%s+(%d+)")
    if cBot then
        PartyBotUI_RewardPromptAt[cBot] = GetTime()
        local data = PartyBotUI_BotQuests[cBot]
        local quest = data and data.byId[tonumber(cQuest)]
        local title = quest and quest.title or ("quest " .. cQuest)
        PartyBotUI_Print(cBot .. " needs a reward choice for " .. title .. ". Pick it in the Quests tab, then Turn In again.")
        local index = PartyBotUI_FindBotIndex(cBot)
        if index then
            if not PartyBotMainFrame:IsShown() or PartyBotUI_CurrentTab ~= 5 then
                PartyBotUI_SelectedBot = index
                PartyBotMainFrame:Show()
                PartyBotUI_UpdateRoster()
                PartyBotUI_SelectTab(5)
            end
        end
        return true
    end

    -- [PB_TASK] <bot> <action> <ok|fail> <reason> <count>: refresh after a turn-in or pickup.
    -- The server's own readable line explains the result, so nothing is printed here.
    local _, _, tBot, tAction = string.find(msg, "^%[PB_TASK%]%s+(%S+)%s+(%S+)")
    if tBot then
        if tAction == "turnin" or tAction == "pickup" then
            PartyBotUI_ScheduleQuestRefresh(tBot, 1)
        end
        return true
    end

    if string.find(msg, "^%[PB_TURNIN%]") or string.find(msg, "^%[PB_PICKUP%]") then
        return true
    end

    return false
end

local function PartyBotUI_HasQuestGiverTarget()
    return UnitExists("target") and not UnitIsPlayer("target") and not UnitCanAttack("player", "target")
end

local function PartyBotUI_MissingRewardChoices(botName)
    local data = PartyBotUI_BotQuests[botName]
    local missing = {}
    if not data then return missing end
    for _, quest in ipairs(data.list) do
        if quest.status == "complete" and table.getn(quest.rewards) > 0 and not quest.selected then
            table.insert(missing, quest.title)
        end
    end
    return missing
end

-- Turn in finished quests for one bot (botName) or every bot (nil).
-- questId limits it to one quest. Rewards come from the saved choices.
function PartyBotUI_TurnIn(botName, questId)
    if not PartyBotUI_HasQuestGiverTarget() then
        PartyBotUI_Print("Target the quest giver first, then press Turn In.")
        return
    end

    local bots = {}
    if botName then
        table.insert(bots, botName)
    else
        for _, bot in ipairs(PartyBotUI_ActiveBots) do table.insert(bots, bot.name) end
    end
    for _, name in ipairs(bots) do
        local missing = PartyBotUI_MissingRewardChoices(name)
        if table.getn(missing) > 0 then
            PartyBotUI_Print(name .. " has no reward chosen for: " .. table.concat(missing, ", ") .. ". Those stay in its log.")
        end
    end

    PartyBotUI_ResyncSelection()
    local cmd = "turnin " .. (botName or "all")
    if questId then cmd = cmd .. " " .. questId end
    PartyBotUI_Command(cmd)
end

-- Bots accept quests from your targeted quest giver (or, with nothing targeted,
-- the nearest quest object such as a wanted poster). Without questId they take
-- that giver's quests that are already in your quest log.
function PartyBotUI_PickUp(botName, questId)
    if UnitExists("target") and (UnitIsPlayer("target") or UnitCanAttack("player", "target")) then
        PartyBotUI_Print("Target the quest giver (or clear your target next to a quest object), then press Pick Up.")
        return
    end
    PartyBotUI_ResyncSelection()
    local cmd = "pickup " .. (botName or "all")
    if questId then cmd = cmd .. " " .. questId end
    PartyBotUI_Command(cmd)
end

local function PartyBotUI_SetReward(botName, quest, value)
    if quest.selected == value then value = "clear" end
    PartyBotUI_Command("setreward " .. botName .. " " .. quest.id .. " " .. value)
end

StaticPopupDialogs["PARTYBOTUI_ABANDON_QUEST"] = {
    text = "Have %s abandon \"%s\"?",
    button1 = YES,
    button2 = NO,
    OnAccept = function()
        local pending = PartyBotUI_PendingAbandon
        PartyBotUI_PendingAbandon = nil
        if pending then
            PartyBotUI_Command("abandonquest " .. pending.bot .. " " .. pending.questId)
        end
    end,
    OnCancel = function() PartyBotUI_PendingAbandon = nil end,
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1
}

local PB_QUEST_CARD_WIDTH = 436
local PB_QUEST_REWARD_SIZE = 28

local function PartyBotUI_CreateQuestCard(parent, index)
    local card = CreateFrame("Frame", "PBQuestCard" .. index, parent)
    card:SetWidth(PB_QUEST_CARD_WIDTH)
    card:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 }
    })
    card:SetBackdropColor(0.08, 0.07, 0.05, 0.9)
    card:SetBackdropBorderColor(0.45, 0.38, 0.25, 0.9)

    card.title = card:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    card.title:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -8)
    card.title:SetWidth(260)
    card.title:SetJustifyH("LEFT")

    card.abandonBtn = CreateFrame("Button", "PBQuestCard" .. index .. "Abandon", card, "UIPanelButtonTemplate")
    card.abandonBtn:SetWidth(64)
    card.abandonBtn:SetHeight(20)
    card.abandonBtn:SetPoint("TOPRIGHT", card, "TOPRIGHT", -8, -6)
    card.abandonBtn:SetText("Abandon")

    card.turnInBtn = CreateFrame("Button", "PBQuestCard" .. index .. "TurnIn", card, "UIPanelButtonTemplate")
    card.turnInBtn:SetWidth(64)
    card.turnInBtn:SetHeight(20)
    card.turnInBtn:SetPoint("RIGHT", card.abandonBtn, "LEFT", -4, 0)
    card.turnInBtn:SetText("Turn In")

    card.objectives = card:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    card.objectives:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 6, -5)
    card.objectives:SetWidth(PB_QUEST_CARD_WIDTH - 30)
    card.objectives:SetJustifyH("LEFT")
    card.objectives:SetJustifyV("TOP")

    card.rewardLabel = card:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    card.rewardLabel:SetJustifyH("LEFT")
    card.rewardLabel:SetWidth(PB_QUEST_CARD_WIDTH - 30)

    card.rewardButtons = {}
    for i = 1, 6 do
        local button = CreateFrame("Button", "PBQuestCard" .. index .. "Reward" .. i, card)
        button:SetWidth(PB_QUEST_REWARD_SIZE)
        button:SetHeight(PB_QUEST_REWARD_SIZE)
        button.icon = button:CreateTexture(nil, "ARTWORK")
        button.icon:SetAllPoints(button)
        button.border = button:CreateTexture(nil, "OVERLAY")
        button.border:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        button.border:SetBlendMode("ADD")
        button.border:SetWidth(PB_QUEST_REWARD_SIZE * 1.9)
        button.border:SetHeight(PB_QUEST_REWARD_SIZE * 1.9)
        button.border:SetPoint("CENTER", button, "CENTER", 0, 0)
        button.border:SetVertexColor(1, 0.82, 0)
        button.border:Hide()
        button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
        button:SetScript("OnEnter", function()
            local reward = this.reward
            if not reward then return end
            GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
            if GetItemInfo(reward.itemId) then
                GameTooltip:SetHyperlink("item:" .. reward.itemId .. ":0:0:0")
            else
                GameTooltip:SetText("|cff" .. (PB_QUALITY_COLORS[reward.quality] or "ffffff") .. reward.name .. "|r")
            end
            GameTooltip:AddLine("Click to choose this reward for " .. (this.botName or "the bot") .. ".", 0.6, 0.8, 1)
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", function() GameTooltip:Hide() end)
        button:SetScript("OnClick", function()
            if this.quest and this.reward and this.botName then
                PartyBotUI_SetReward(this.botName, this.quest, this.reward.number)
            end
        end)
        card.rewardButtons[i] = button
    end

    card.autoBtn = CreateFrame("Button", "PBQuestCard" .. index .. "Auto", card, "UIPanelButtonTemplate")
    card.autoBtn:SetWidth(48)
    card.autoBtn:SetHeight(20)
    card.autoBtn:SetText("Auto")
    card.autoBtn:SetScript("OnEnter", function()
        GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
        GameTooltip:SetText("Let the bot pick: gear it can use first,\nthen quality, item level and vendor value.")
        GameTooltip:Show()
    end)
    card.autoBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    return card
end

local function PartyBotUI_FillQuestCard(card, botName, quest)
    local complete = quest.status == "complete"
    local statusText = complete and "|cff20ff20Ready|r" or (quest.status == "failed" and "|cffff4040Failed|r" or "")
    card.title:SetText(string.format("|cffffd200[%d]|r %s  %s", quest.level or 0, quest.title, statusText))

    -- Objectives
    local lines = {}
    for _, objective in ipairs(quest.objectives) do
        local done = objective.have >= objective.need
        local color = done and "|cff20ff20" or "|cffffffff"
        table.insert(lines, string.format("%s- %s: %d/%d|r", color, objective.name, math.min(objective.have, objective.need), objective.need))
    end
    if table.getn(lines) == 0 then
        table.insert(lines, complete and "|cff20ff20- Ready to turn in|r" or "|cffaaaaaa- Talk to the quest giver|r")
    end
    card.objectives:SetText(table.concat(lines, "\n"))
    local objectivesHeight = table.getn(lines) * 13
    card.objectives:SetHeight(objectivesHeight)

    local height = 8 + 16 + 5 + objectivesHeight + 8

    -- Reward choices
    local rewardCount = table.getn(quest.rewards)
    if rewardCount > 0 then
        card.rewardLabel:ClearAllPoints()
        card.rewardLabel:SetPoint("TOPLEFT", card.objectives, "BOTTOMLEFT", 0, -6)
        local selectedText = "|cffff8040choose one|r"
        if quest.selected == "auto" then
            selectedText = "|cff9fd0ffAuto|r"
        else
            for _, reward in ipairs(quest.rewards) do
                if reward.number == quest.selected then
                    selectedText = "|cff" .. (PB_QUALITY_COLORS[reward.quality] or "ffffff") .. reward.name .. "|r"
                end
            end
        end
        card.rewardLabel:SetText("Reward: " .. selectedText)
        card.rewardLabel:Show()

        for i = 1, 6 do
            local button = card.rewardButtons[i]
            local reward = quest.rewards[i]
            if reward then
                local _, _, _, _, _, _, _, _, texture = GetItemInfo(reward.itemId)
                button.icon:SetTexture(texture or "Interface\\Icons\\INV_Misc_QuestionMark")
                button.reward = reward
                button.quest = quest
                button.botName = botName
                button:ClearAllPoints()
                button:SetPoint("TOPLEFT", card.rewardLabel, "BOTTOMLEFT", (i - 1) * (PB_QUEST_REWARD_SIZE + 6), -4)
                if quest.selected == reward.number then button.border:Show() else button.border:Hide() end
                button:Show()
            else
                button:Hide()
            end
        end

        card.autoBtn:ClearAllPoints()
        card.autoBtn:SetPoint("TOPLEFT", card.rewardLabel, "BOTTOMLEFT",
            rewardCount * (PB_QUEST_REWARD_SIZE + 6) + 6, -8)
        if quest.selected == "auto" then card.autoBtn:LockHighlight() else card.autoBtn:UnlockHighlight() end
        card.autoBtn:SetScript("OnClick", function() PartyBotUI_SetReward(botName, quest, "auto") end)
        card.autoBtn:Show()

        height = height + 6 + 14 + 4 + PB_QUEST_REWARD_SIZE + 4
    else
        card.rewardLabel:Hide()
        card.autoBtn:Hide()
        for i = 1, 6 do card.rewardButtons[i]:Hide() end
    end

    if complete then card.turnInBtn:Enable() else card.turnInBtn:Disable() end
    card.turnInBtn:SetScript("OnClick", function()
        if table.getn(quest.rewards) > 0 and not quest.selected then
            PartyBotUI_Print("Choose a reward for " .. quest.title .. " first.")
            return
        end
        PartyBotUI_TurnIn(botName, quest.id)
    end)
    card.abandonBtn:SetScript("OnClick", function()
        PartyBotUI_PendingAbandon = { bot = botName, questId = quest.id }
        StaticPopup_Show("PARTYBOTUI_ABANDON_QUEST", botName, quest.title)
    end)

    card:SetHeight(height)
    return height
end

function PartyBotUI_RenderQuests()
    local frame = PartyBotQuestsTabFrame

    if not frame.initialized then
        frame.initialized = true

        frame.botSubTabs = {}
        for i = 1, 4 do
            local tab = CreateFrame("Button", "PBQuestSubTab" .. i, frame, "UIPanelButtonTemplate")
            tab:SetWidth(110)
            tab:SetHeight(24)
            tab:SetPoint("TOPLEFT", frame, "TOPLEFT", 24 + (i - 1) * 122, -66)
            tab.botIndex = i
            tab:SetScript("OnClick", function()
                PartyBotUI_SelectedBot = this.botIndex
                local bot = PartyBotUI_ActiveBots[this.botIndex]
                if bot then PartyBotUI_RequestQuests(bot.name) end
                PartyBotUI_RenderQuests()
            end)
            frame.botSubTabs[i] = tab
        end

        frame.hint = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        frame.hint:SetPoint("TOPLEFT", frame, "TOPLEFT", 28, -100)
        frame.hint:SetWidth(250)
        frame.hint:SetJustifyH("LEFT")
        frame.hint:SetText("Target a quest giver, then Pick Up or Turn In.")

        frame.lootCheck = CreateFrame("CheckButton", "PBQuestLootCheck", frame, "UICheckButtonTemplate")
        frame.lootCheck:SetWidth(24)
        frame.lootCheck:SetHeight(24)
        frame.lootCheck:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -220, -94)
        getglobal("PBQuestLootCheckText"):SetText("Loot quest items")
        frame.lootCheck:SetScript("OnClick", function()
            local bot = PartyBotUI_ActiveBots[PartyBotUI_SelectedBot]
            if bot then
                local enable = this:GetChecked() and true or false
                PartyBotUI_BotQuestLoot[bot.name] = enable
                PartyBotUI_Command("questloot " .. bot.name .. (enable and " on" or " off"))
            end
        end)
        frame.lootCheck:SetScript("OnEnter", function()
            GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
            GameTooltip:SetText("The bot picks up its own quest items from nearby kills.\nShared drops are left for you until you have enough.")
            GameTooltip:Show()
        end)
        frame.lootCheck:SetScript("OnLeave", function() GameTooltip:Hide() end)

        frame.refreshBtn = CreateFrame("Button", "PBQuestRefreshBtn", frame, "UIPanelButtonTemplate")
        frame.refreshBtn:SetWidth(70)
        frame.refreshBtn:SetHeight(22)
        frame.refreshBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -26, -96)
        frame.refreshBtn:SetText("Refresh")
        frame.refreshBtn:SetScript("OnClick", function()
            local bot = PartyBotUI_ActiveBots[PartyBotUI_SelectedBot]
            if bot then PartyBotUI_RequestQuests(bot.name, true) end
        end)

        local panel = CreateFrame("Frame", nil, frame)
        panel:SetPoint("TOPLEFT", frame, "TOPLEFT", 22, -124)
        panel:SetWidth(484)
        panel:SetHeight(360)
        frame.panel = panel

        local scroll = CreateFrame("ScrollFrame", "PartyBotQuestsScrollFrame", panel, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
        scroll:SetWidth(452)
        scroll:SetHeight(360)
        local content = CreateFrame("Frame", "PartyBotQuestsScrollChild", scroll)
        content:SetWidth(PB_QUEST_CARD_WIDTH + 8)
        content:SetHeight(360)
        scroll:SetScrollChild(content)
        frame.scroll = scroll
        frame.content = content
        frame.cards = {}

        frame.emptyText = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        frame.emptyText:SetPoint("TOP", content, "TOP", 0, -40)
        frame.emptyText:SetWidth(PB_QUEST_CARD_WIDTH)

        frame.turnInBotBtn = CreateFrame("Button", "PBQuestTurnInBotBtn", frame, "UIPanelButtonTemplate")
        frame.turnInBotBtn:SetWidth(150)
        frame.turnInBotBtn:SetHeight(24)
        frame.turnInBotBtn:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 25, 18)
        frame.turnInBotBtn:SetText("Turn In: This Bot")
        frame.turnInBotBtn:SetScript("OnClick", function()
            local bot = PartyBotUI_ActiveBots[PartyBotUI_SelectedBot]
            if bot then PartyBotUI_TurnIn(bot.name) end
        end)

        frame.turnInAllBtn = CreateFrame("Button", "PBQuestTurnInAllBtn", frame, "UIPanelButtonTemplate")
        frame.turnInAllBtn:SetWidth(150)
        frame.turnInAllBtn:SetHeight(24)
        frame.turnInAllBtn:SetPoint("LEFT", frame.turnInBotBtn, "RIGHT", 8, 0)
        frame.turnInAllBtn:SetText("Turn In: All Bots")
        frame.turnInAllBtn:SetScript("OnClick", function() PartyBotUI_TurnIn(nil) end)

        frame.pickUpBtn = CreateFrame("Button", "PBQuestPickUpBtn", frame, "UIPanelButtonTemplate")
        frame.pickUpBtn:SetWidth(150)
        frame.pickUpBtn:SetHeight(24)
        frame.pickUpBtn:SetPoint("LEFT", frame.turnInAllBtn, "RIGHT", 8, 0)
        frame.pickUpBtn:SetText("Pick Up: All Bots")
        frame.pickUpBtn:SetScript("OnClick", function() PartyBotUI_PickUp(nil) end)
        frame.pickUpBtn:SetScript("OnEnter", function()
            GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
            GameTooltip:SetText("Bots walk to your targeted quest giver and accept the\nquests from it that are in your quest log, including\nones you can't share and ones that give a quest item.\nWith nothing targeted, the nearest quest object\n(e.g. a wanted poster) within 10 yards is used.")
            GameTooltip:Show()
        end)
        frame.pickUpBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end

    for i = 1, 4 do
        local tab = frame.botSubTabs[i]
        local bot = PartyBotUI_ActiveBots[i]
        if bot then
            tab:Show()
            tab:SetText(bot.name)
            if i == PartyBotUI_SelectedBot then tab:LockHighlight() else tab:UnlockHighlight() end
        else
            tab:Hide()
        end
    end

    for _, card in ipairs(frame.cards) do card:Hide() end

    local bot = PartyBotUI_ActiveBots[PartyBotUI_SelectedBot]
    if not bot then
        frame.lootCheck:Hide()
        frame.emptyText:SetText("No partybot in this slot. Summon one from the Roster tab.")
        frame.emptyText:Show()
        frame.content:SetHeight(360)
        return
    end

    frame.lootCheck:Show()
    frame.lootCheck:SetChecked(PartyBotUI_BotQuestLoot[bot.name] ~= false)

    local data = PartyBotUI_BotQuests[bot.name]
    if not data or not data.fetchedAt then
        frame.emptyText:SetText("Loading " .. bot.name .. "'s quest log...")
        frame.emptyText:Show()
        frame.content:SetHeight(360)
        return
    end

    if table.getn(data.list) == 0 then
        frame.emptyText:SetText(bot.name .. " has no quests.\nShare one from your quest log, or target its quest giver\nand press Pick Up.")
        frame.emptyText:Show()
        frame.content:SetHeight(360)
        return
    end
    frame.emptyText:Hide()

    -- Ready quests first, then by level.
    local quests = {}
    for _, quest in ipairs(data.list) do table.insert(quests, quest) end
    table.sort(quests, function(a, b)
        local aReady = a.status == "complete"
        local bReady = b.status == "complete"
        if aReady ~= bReady then return aReady end
        return (a.level or 0) < (b.level or 0)
    end)

    local y = 0
    for i, quest in ipairs(quests) do
        local card = frame.cards[i]
        if not card then
            card = PartyBotUI_CreateQuestCard(frame.content, i)
            frame.cards[i] = card
        end
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", frame.content, "TOPLEFT", 0, -y)
        y = y + PartyBotUI_FillQuestCard(card, bot.name, quest) + 6
        card:Show()
    end

    frame.content:SetHeight(math.max(y, 360))
    frame.scroll:UpdateScrollChildRect()
end

-- ============================================================================
-- Event Listener & Initialization
-- ============================================================================

local eventFrame = CreateFrame("Frame", "PartyBotUIEventFrame", UIParent)
eventFrame:RegisterEvent("VARIABLES_LOADED")
eventFrame:RegisterEvent("PARTY_MEMBERS_CHANGED")
eventFrame:RegisterEvent("UNIT_INVENTORY_CHANGED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("PLAYER_TARGET_CHANGED")

eventFrame:SetScript("OnEvent", function()
    if event == "VARIABLES_LOADED" then
        PartyBotUIDB = PartyBotUIDB or {}
        PartyBotUIDB.accountAlts = PartyBotUIDB.accountAlts or {}
        PartyBotUIDB.dockVisible = nil -- Retire the old auto-show setting.
        PartyBotUI_InitDock()
        PartyBotDockFrame:Hide()
        PartyBotUI_InitMinimapButton()
        PartyBotUI_UpdateNavButtons(1)
        PartyBotUI_Command("alts")
    elseif event == "PARTY_MEMBERS_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
        PartyBotUI_UpdateRoster()
        PartyBotUI_Command("alts")
        if PartyBotMainFrame:IsShown() then
            PartyBotUI_SelectTab(PartyBotUI_CurrentTab)
        end
    elseif event == "PLAYER_TARGET_CHANGED" then
        -- A real target change tells the server the new selection.
        PartyBotUI_UpdateDockStatus()
        PartyBotUI_SelectionDirty = false
    elseif event == "UNIT_INVENTORY_CHANGED" then
        if arg1 and string.find(arg1, "^party%d") then
            PartyBotUI_CacheBotEquipment(arg1)
            if PartyBotMainFrame:IsShown() and PartyBotUI_CurrentTab == 2 then
                PartyBotUI_RenderSheet()
            end
        end
    end
end)

-- ============================================================================
-- Slash Commands
-- ============================================================================

SLASH_PARTYBOTUI1 = "/pb"
SLASH_PARTYBOTUI2 = "/partybot"
SlashCmdList["PARTYBOTUI"] = function(msg)
    msg = string.lower(msg or "")
    if msg == "" or msg == "ui" then
        PartyBotUI_ToggleMain()
    elseif msg == "dock" then
        PartyBotUI_ToggleDock()
    elseif msg == "pull" then
        PartyBotUI_Command("pull")
    elseif msg == "attack" or msg == "atk" then
        PartyBotUI_Command("attackstart")
    elseif msg == "stop" then
        PartyBotUI_Command("attackstop")
    elseif msg == "follow" or msg == "regrp" then
        PartyBotUI_Command("cometome")
    elseif msg == "aoe" then
        PartyBotUI_ToggleAOE()
    elseif msg == "quests" or msg == "q" then
        PartyBotMainFrame:Show()
        PartyBotUI_UpdateRoster()
        PartyBotUI_SelectTab(5)
    elseif msg == "turnin" then
        PartyBotUI_TurnIn(nil)
    elseif msg == "pickup" then
        PartyBotUI_PickUp(nil)
    elseif msg == "bags" then
        local name = UnitName("target")
        if name then
            PartyBotUI_Command("bags " .. name)
        else
            DEFAULT_CHAT_FRAME:AddMessage("|cffff0000[PartyBot]|r Please target a bot first.")
        end
    elseif msg == "money" or string.find(msg, "^money") then
        local name = UnitName("target")
        local _, _, mArgs = string.find(msg, "^money%s*(.*)")
        if name then
            PartyBotUI_Command("money " .. name .. (mArgs and mArgs ~= "" and (" " .. mArgs) or ""))
        else
            PartyBotUI_Command("money " .. (mArgs or ""))
        end
    else
        DEFAULT_CHAT_FRAME:AddMessage("|cffff0000[PartyBot]|r Unknown command. Use /pb, /pb dock, /pb pull, /pb atk, /pb stop, /pb follow, /pb aoe, /pb bags, /pb money, /pb quests, /pb pickup, or /pb turnin.")
    end
end
