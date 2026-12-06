local _, ns = ...

local L = ns.L

local PadRing = {}

local MAX_PAGES = 6
local SLOTS_PER_PAGE = 8
local TAN_22_5 = 0.41421356

-------------------------------------------------------------------------------
--  Built-in XYTools Command Presets (usable directly as ring slots)
-------------------------------------------------------------------------------
local COMMAND_PRESETS = {
    hearthstone = {
        labelKey = "PR_CMD_HEARTHSTONE",
        icon = 134414, -- INV_Misc_Rune_01
        kind = "hearthstone",
    },
    random_mount = {
        labelKey = "PR_CMD_RANDOM_MOUNT",
        icon = 132261, -- Ability_Mount_RidingHorse
        macro = "/run if C_MountJournal then C_MountJournal.SummonByID(0) end",
    },
    worldmap = {
        labelKey = "PR_CMD_WORLDMAP",
        icon = 134269, -- INV_Misc_Map_01
        macro = "/run if ToggleWorldMap then ToggleWorldMap() end",
    },
    bags = {
        labelKey = "PR_CMD_BAGS",
        icon = 133633, -- INV_Misc_Bag_08
        macro = "/run if ToggleAllBags then ToggleAllBags() end",
    },
    icd_announce = {
        labelKey = "PR_CMD_ICD_ANNOUNCE",
        icon = 134376, -- INV_Misc_PocketWatch_01
        macro = "/xy cd announce",
    },
    roll = {
        labelKey = "PR_CMD_ROLL",
        icon = 133858, -- INV_Misc_Dice_01
        macro = "/roll",
    },
    readycheck = {
        labelKey = "PR_CMD_READYCHECK",
        icon = 134400, -- UI ready check icon fallback
        macro = "/readycheck",
    },
    reload = {
        labelKey = "PR_CMD_RELOAD",
        icon = 136243, -- Trade_Engineering
        macro = "/reload",
    },
    pad_edit = {
        labelKey = "PR_CMD_PAD_EDIT",
        icon = 134063, -- INV_Misc_Wrench_01
        macro = "/xy pad edit",
    },
}

local HEARTHSTONE_IDS = {
    6948,   -- Hearthstone
    110560, -- Garrison Hearthstone
    140192, -- Dalaran Hearthstone
    172179, -- Eternal Traveler's Hearthstone
    188952, -- Dominated Hearthstone
    190196, -- Enlightened Hearthstone
    193588, -- Timewalker's Hearthstone
    208704, -- Deepdweller's Earthen Hearthstone
    209035, -- Hearthstone of the Flame
    212337, -- Stone of the Hearth
}

-------------------------------------------------------------------------------
--  Defaults
-------------------------------------------------------------------------------
local function CreateDefaultPages()
    return {
        {
            name = L.PR_PAGE_TRAVEL,
            mode = "custom",
            slots = {
                [1] = { kind = "command", id = "hearthstone" },
                [2] = { kind = "command", id = "random_mount" },
                [3] = { kind = "command", id = "worldmap" },
                [4] = { kind = "command", id = "bags" },
            },
        },
        {
            name = L.PR_PAGE_QUEST,
            mode = "auto_quest",
            slots = {},
        },
        {
            name = L.PR_PAGE_CONSUMABLES,
            mode = "auto_consumables",
            slots = {},
        },
        {
            name = L.PR_PAGE_UTILITY,
            mode = "custom",
            slots = {
                [1] = { kind = "command", id = "icd_announce" },
                [2] = { kind = "command", id = "roll" },
                [3] = { kind = "command", id = "readycheck" },
                [4] = { kind = "command", id = "pad_edit" },
                [5] = { kind = "command", id = "reload" },
            },
        },
        {
            name = L.PR_PAGE_CUSTOM_5,
            mode = "custom",
            slots = {},
        },
        {
            name = L.PR_PAGE_CUSTOM_6,
            mode = "custom",
            slots = {},
        },
    }
end

PadRing.defaults = {
    enabled = true,
    triggerKey = "[",            -- Safe default (also ideal for C700 mapped back key; Xbox can pick PADRSTICK)
    triggerMode = "toggle",      -- "toggle" | "hold"
    pageSwitchMode = "bumper",   -- "bumper" (LB/RB pages, D-Pad slots) | "dpad_lr" (D-Pad L/R pages, LB/RB slots)
    stickMode = "right",         -- "right" | "left" | "both" | "none"
    mouseAim = true,
    stickDeadzone = 0.30,
    numPages = 4,
    radius = 108,
    slotSize = 48,
    fontSize = 12,
    bgAlpha = 0.84,
    useEUITheme = true,
    showCenterInfo = true,
    showHintBar = true,
    showSlotLabels = false,
    pos = nil,                   -- { point, relPoint, x, y }
    pages = nil,                 -- Initialized lazily from CreateDefaultPages()
}

-------------------------------------------------------------------------------
--  WoW 12.1 Safe API Wrappers
-------------------------------------------------------------------------------
local function IsSafeNumber(v)
    return type(v) == "number" and not (issecretvalue and issecretvalue(v))
end

local function IsSafeString(v)
    return type(v) == "string" and not (issecretvalue and issecretvalue(v))
end

local function SafeGetSpellInfo(spellID)
    if not spellID then
        return nil, nil
    end
    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(spellID)
        if info then
            return info.name, info.iconID
        end
    end
    if GetSpellInfo then
        local name, _, icon = GetSpellInfo(spellID)
        return name, icon
    end
    return nil, nil
end

local function SafeGetSpellCooldown(spellID)
    if not spellID then
        return 0, 0
    end
    if C_Spell and C_Spell.GetSpellCooldown then
        local info = C_Spell.GetSpellCooldown(spellID)
        if info and IsSafeNumber(info.startTime) and IsSafeNumber(info.duration) then
            return info.startTime, info.duration
        end
        return 0, 0
    end
    if GetSpellCooldown then
        local start, duration = GetSpellCooldown(spellID)
        if IsSafeNumber(start) and IsSafeNumber(duration) then
            return start, duration
        end
    end
    return 0, 0
end

local function SafeGetItemInfo(itemID)
    if not itemID then
        return nil, nil
    end
    local name, icon
    if C_Item and C_Item.GetItemInfo then
        local n, _, _, _, _, _, _, _, _, tex = C_Item.GetItemInfo(itemID)
        name, icon = n, tex
    elseif GetItemInfo then
        local n, _, _, _, _, _, _, _, _, tex = GetItemInfo(itemID)
        name, icon = n, tex
    end
    if not icon then
        if C_Item and C_Item.GetItemIconByID then
            icon = C_Item.GetItemIconByID(itemID)
        elseif GetItemIcon then
            icon = GetItemIcon(itemID)
        end
    end
    return name, icon
end

local function SafeGetItemCount(itemID)
    if not itemID then
        return 0
    end
    local count
    if C_Item and C_Item.GetItemCount then
        count = C_Item.GetItemCount(itemID, false, true)
    elseif GetItemCount then
        count = GetItemCount(itemID, false, true)
    end
    return IsSafeNumber(count) and count or 0
end

local function SafeGetItemCooldown(itemID)
    if not itemID then
        return 0, 0
    end
    local start, duration
    if C_Item and C_Item.GetItemCooldown then
        start, duration = C_Item.GetItemCooldown(itemID)
    elseif C_Container and C_Container.GetItemCooldown then
        start, duration = C_Container.GetItemCooldown(itemID)
    elseif GetItemCooldown then
        start, duration = GetItemCooldown(itemID)
    end
    if IsSafeNumber(start) and IsSafeNumber(duration) then
        return start, duration
    end
    return 0, 0
end

local function SafeGetItemSpell(itemID)
    if not itemID then
        return nil
    end
    if C_Item and C_Item.GetItemSpell then
        return C_Item.GetItemSpell(itemID)
    end
    if GetItemSpell then
        return GetItemSpell(itemID)
    end
    return nil
end

local function FindAvailableHearthstone()
    for _, itemID in ipairs(HEARTHSTONE_IDS) do
        if SafeGetItemCount(itemID) > 0 then
            return itemID, false
        end
    end
    if PlayerHasToy then
        for _, itemID in ipairs(HEARTHSTONE_IDS) do
            if PlayerHasToy(itemID) then
                return itemID, true
            end
        end
    end
    return 6948, false
end

-------------------------------------------------------------------------------
--  Dynamic Scanners: Quest Items & Bag Consumables
-------------------------------------------------------------------------------
local function ExtractItemIDFromLink(link)
    if not IsSafeString(link) then
        return nil
    end
    local idStr = link:match("item:(%d+)")
    return idStr and tonumber(idStr) or nil
end

local function ScanQuestItems(maxSlots)
    local results = {}
    local seen = {}

    local function AddQuestItem(itemID, link, iconHint)
        if #results >= maxSlots then
            return
        end
        if not itemID and link then
            itemID = ExtractItemIDFromLink(link)
        end
        if not itemID or seen[itemID] then
            return
        end
        seen[itemID] = true
        local name, icon = SafeGetItemInfo(itemID)
        results[#results + 1] = {
            kind = "item",
            id = itemID,
            name = name or (L.PR_QUEST_ITEM_FALLBACK .. " #" .. tostring(itemID)),
            icon = iconHint or icon or 134400,
        }
    end

    -- 1) Tracked quests first (12.x C_QuestLog)
    if C_QuestLog and C_QuestLog.GetNumQuestWatches and C_QuestLog.GetQuestIDForQuestWatchIndex
        and C_QuestLog.GetLogIndexForQuestID and GetQuestLogSpecialItemInfo then
        local numWatches = C_QuestLog.GetNumQuestWatches() or 0
        for i = 1, numWatches do
            local questID = C_QuestLog.GetQuestIDForQuestWatchIndex(i)
            local logIndex = questID and C_QuestLog.GetLogIndexForQuestID(questID)
            if logIndex then
                local ok, link, icon = pcall(GetQuestLogSpecialItemInfo, logIndex)
                if ok and link then
                    AddQuestItem(nil, link, icon)
                end
            end
        end
    end

    -- 2) Remaining quest log entries
    if GetQuestLogSpecialItemInfo then
        local numEntries = 0
        if C_QuestLog and C_QuestLog.GetNumQuestLogEntries then
            numEntries = C_QuestLog.GetNumQuestLogEntries() or 0
        elseif GetNumQuestLogEntries then
            numEntries = GetNumQuestLogEntries() or 0
        end
        for i = 1, numEntries do
            if #results >= maxSlots then
                break
            end
            local isHeader = false
            if C_QuestLog and C_QuestLog.GetInfo then
                local info = C_QuestLog.GetInfo(i)
                isHeader = (not info) or (info.isHeader == true)
            end
            if not isHeader then
                local ok, link, icon = pcall(GetQuestLogSpecialItemInfo, i)
                if ok and link then
                    AddQuestItem(nil, link, icon)
                end
            end
        end
    end

    -- 3) Bag scan for usable quest items not surfaced by special-item API
    if C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemID then
        local maxBag = NUM_BAG_SLOTS or 4
        for bag = 0, maxBag do
            if #results >= maxSlots then
                break
            end
            local numSlots = C_Container.GetContainerNumSlots(bag) or 0
            for slot = 1, numSlots do
                if #results >= maxSlots then
                    break
                end
                local itemID = C_Container.GetContainerItemID(bag, slot)
                if itemID and not seen[itemID] then
                    local isQuest = false
                    if C_Container.GetContainerItemQuestInfo then
                        local qInfo = C_Container.GetContainerItemQuestInfo(bag, slot)
                        if type(qInfo) == "table" then
                            isQuest = (qInfo.isQuestItem == true) or (qInfo.questID ~= nil)
                        elseif qInfo == true then
                            isQuest = true
                        end
                    end
                    if isQuest and SafeGetItemSpell(itemID) then
                        AddQuestItem(itemID, nil, nil)
                    end
                end
            end
        end
    end

    return results
end

local function ScanConsumables(maxSlots)
    local results = {}
    local seen = {}

    if not (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemID) then
        return results
    end

    local maxBag = NUM_BAG_SLOTS or 4
    -- classID 0 = Consumable (Potion=1, Elixir=2, Flask=3, Food&Drink=5, Bandage=7, Other=8)
    local priorityOrder = { [1] = 1, [5] = 2, [3] = 3, [2] = 4, [7] = 5, [8] = 6 }
    local candidates = {}

    for bag = 0, maxBag do
        local numSlots = C_Container.GetContainerNumSlots(bag) or 0
        for slot = 1, numSlots do
            local itemID = C_Container.GetContainerItemID(bag, slot)
            if itemID and not seen[itemID] then
                local name, _, _, _, _, _, _, _, _, icon, _, classID, subClassID
                if C_Item and C_Item.GetItemInfo then
                    name, _, _, _, _, _, _, _, _, icon, _, classID, subClassID = C_Item.GetItemInfo(itemID)
                elseif GetItemInfo then
                    name, _, _, _, _, _, _, _, _, icon, _, classID, subClassID = GetItemInfo(itemID)
                end
                if classID == 0 and SafeGetItemSpell(itemID) then
                    seen[itemID] = true
                    candidates[#candidates + 1] = {
                        kind = "item",
                        id = itemID,
                        name = name or ("#" .. tostring(itemID)),
                        icon = icon or 134400,
                        prio = priorityOrder[subClassID] or 9,
                    }
                end
            end
        end
    end

    table.sort(candidates, function(a, b)
        if a.prio ~= b.prio then
            return a.prio < b.prio
        end
        return (a.id or 0) < (b.id or 0)
    end)

    for i = 1, math.min(#candidates, maxSlots) do
        results[i] = candidates[i]
    end
    return results
end

-------------------------------------------------------------------------------
--  Geometry Helper (Identical 8-Sector Math in Lua & Restricted Env)
-------------------------------------------------------------------------------
local function VectorToSlot(dx, dy, deadzone)
    if (dx * dx + dy * dy) < (deadzone * deadzone) then
        return 0
    end
    local ax = dx < 0 and -dx or dx
    local ay = dy < 0 and -dy or dy
    if ax <= ay * TAN_22_5 then
        return dy >= 0 and 1 or 5
    elseif ay <= ax * TAN_22_5 then
        return dx >= 0 and 3 or 7
    elseif dx >= 0 and dy >= 0 then
        return 2
    elseif dx >= 0 and dy < 0 then
        return 4
    elseif dx < 0 and dy < 0 then
        return 6
    else
        return 8
    end
end

local function ReadGamePadStick(stickMode, deadzone)
    if stickMode == "none" then
        return 0, 0
    end
    if not (C_GamePad and C_GamePad.GetActiveDeviceID and C_GamePad.GetDeviceMappedState) then
        return 0, 0
    end
    local deviceID = C_GamePad.GetActiveDeviceID()
    if not deviceID then
        return 0, 0
    end
    local state = C_GamePad.GetDeviceMappedState(deviceID)
    if not (state and type(state.sticks) == "table") then
        return 0, 0
    end

    local leftStick, rightStick
    for idx, stick in ipairs(state.sticks) do
        local name = stick.name
        if name == "Right" or name == "Camera" then
            rightStick = stick
        elseif name == "Left" or name == "Movement" then
            leftStick = stick
        elseif idx == 1 and not leftStick then
            leftStick = stick
        elseif idx == 2 and not rightStick then
            rightStick = stick
        end
    end

    local function Pick(st)
        if st and type(st.x) == "number" and type(st.y) == "number" then
            if (st.x * st.x + st.y * st.y) >= (deadzone * deadzone) then
                return st.x, st.y
            end
        end
        return nil, nil
    end

    if stickMode == "right" then
        local x, y = Pick(rightStick)
        return x or 0, y or 0
    elseif stickMode == "left" then
        local x, y = Pick(leftStick)
        return x or 0, y or 0
    elseif stickMode == "both" then
        local rx, ry = Pick(rightStick)
        if rx then
            return rx, ry
        end
        local lx, ly = Pick(leftStick)
        return lx or 0, ly or 0
    end
    return 0, 0
end

local function GetEffectivePalette(db)
    if db and db.useEUITheme ~= false then
        return ns:GetThemePalette()
    end
    return {
        panelR = 0.04,
        panelG = 0.055,
        panelB = 0.065,
        panelA = 0.84,
        accentR = 0.05,
        accentG = 0.82,
        accentB = 0.62,
        fontPath = STANDARD_TEXT_FONT,
        fontFlags = "OUTLINE",
    }
end

-------------------------------------------------------------------------------
--  DB Helpers
-------------------------------------------------------------------------------
function PadRing:DB()
    local db = ns:GetModuleDB("PadRing")
    if type(db.pages) ~= "table" or #db.pages < MAX_PAGES then
        local defs = CreateDefaultPages()
        if type(db.pages) ~= "table" then
            db.pages = defs
        else
            for i = 1, MAX_PAGES do
                if type(db.pages[i]) ~= "table" then
                    db.pages[i] = defs[i]
                else
                    db.pages[i].name = db.pages[i].name or defs[i].name
                    db.pages[i].mode = db.pages[i].mode or "custom"
                    if type(db.pages[i].slots) ~= "table" then
                        db.pages[i].slots = {}
                    end
                end
            end
        end
    end
    return db
end

function PadRing:ResolveEntryMeta(entry)
    if type(entry) ~= "table" or not entry.kind then
        return nil
    end

    if entry.kind == "command" then
        local preset = COMMAND_PRESETS[entry.id]
        if not preset then
            return nil
        end
        if preset.kind == "hearthstone" then
            local hsID, isToy = FindAvailableHearthstone()
            local name, icon = SafeGetItemInfo(hsID)
            return {
                label = name or L[preset.labelKey],
                icon = icon or preset.icon,
                secureType = isToy and "toy" or "item",
                secureAttrKey = isToy and "toy" or "item",
                secureAttrVal = isToy and hsID or ("item:" .. tostring(hsID)),
                cooldownKind = "item",
                cooldownID = hsID,
                countID = isToy and nil or hsID,
            }
        end
        return {
            label = L[preset.labelKey] or tostring(entry.id),
            icon = preset.icon or 134400,
            secureType = "macro",
            secureAttrKey = "macrotext",
            secureAttrVal = preset.macro,
        }
    elseif entry.kind == "spell" then
        local name, icon = SafeGetSpellInfo(entry.id)
        local finalName = name or entry.name or ("Spell #" .. tostring(entry.id))
        return {
            label = finalName,
            icon = icon or entry.icon or 134400,
            secureType = "spell",
            secureAttrKey = "spell",
            secureAttrVal = finalName,
            cooldownKind = "spell",
            cooldownID = entry.id,
        }
    elseif entry.kind == "item" then
        local name, icon = SafeGetItemInfo(entry.id)
        return {
            label = name or entry.name or ("Item #" .. tostring(entry.id)),
            icon = icon or entry.icon or 134400,
            secureType = "item",
            secureAttrKey = "item",
            secureAttrVal = "item:" .. tostring(entry.id),
            cooldownKind = "item",
            cooldownID = entry.id,
            countID = entry.id,
        }
    elseif entry.kind == "toy" then
        local name, icon = SafeGetItemInfo(entry.id)
        local hasToy = PlayerHasToy and PlayerHasToy(entry.id)
        return {
            label = name or entry.name or ("Toy #" .. tostring(entry.id)),
            icon = icon or entry.icon or 134400,
            secureType = hasToy and "toy" or "item",
            secureAttrKey = hasToy and "toy" or "item",
            secureAttrVal = hasToy and entry.id or ("item:" .. tostring(entry.id)),
            cooldownKind = "item",
            cooldownID = entry.id,
        }
    elseif entry.kind == "mount" then
        local name, spellID, icon
        if entry.id and entry.id > 0 and C_MountJournal and C_MountJournal.GetMountInfoByID then
            name, spellID, icon = C_MountJournal.GetMountInfoByID(entry.id)
        end
        if spellID then
            local sName, sIcon = SafeGetSpellInfo(spellID)
            return {
                label = name or sName or entry.name or L.PR_CMD_RANDOM_MOUNT,
                icon = icon or sIcon or entry.icon or 132261,
                secureType = "spell",
                secureAttrKey = "spell",
                secureAttrVal = sName or name,
                cooldownKind = "spell",
                cooldownID = spellID,
            }
        end
        return {
            label = entry.name or L.PR_CMD_RANDOM_MOUNT,
            icon = entry.icon or 132261,
            secureType = "macro",
            secureAttrKey = "macrotext",
            secureAttrVal = "/run if C_MountJournal then C_MountJournal.SummonByID(" .. tostring(entry.id or 0) .. ") end",
        }
    elseif entry.kind == "macro" then
        local name, icon, body = entry.name, entry.icon, entry.body
        if entry.macroIndex and GetMacroInfo then
            local mName, mIcon, mBody = GetMacroInfo(entry.macroIndex)
            if mName then
                name, icon, body = mName, mIcon, mBody
            end
        end
        return {
            label = name or L.PR_MACRO_FALLBACK,
            icon = icon or 134400,
            secureType = "macro",
            secureAttrKey = "macrotext",
            secureAttrVal = body or "",
        }
    end

    return nil
end

function PadRing:GetPageEntries(pageIndex)
    local db = self:DB()
    local page = db.pages[pageIndex]
    if not page then
        return {}
    end
    if page.mode == "auto_quest" then
        return ScanQuestItems(SLOTS_PER_PAGE)
    elseif page.mode == "auto_consumables" then
        return ScanConsumables(SLOTS_PER_PAGE)
    end
    return page.slots or {}
end

-------------------------------------------------------------------------------
--  Restricted Environment Snippets (100% Combat-Safe)
-------------------------------------------------------------------------------
-- Helper snippet installed on ringDriver via SecureHandlerExecute:
-- Manages open/close, activePage, selectedSlot, temporary ring bindings,
-- and pure-math 8-sector cursor resolution (no atan2 dependency).
local DRIVER_INIT_SNIPPET = [[
    MAX_PAGES = 6
    SLOTS_PER_PAGE = 8
    TAN_22_5 = 0.41421356

    ResolveMouseSlot = [=[
        local useMouse = self:GetAttribute("mouseAim")
        if not useMouse then
            return 0
        end
        local mx, my = self:GetMousePosition()
        if not mx or not my then
            return 0
        end
        local dx = mx - 0.5
        local dy = my - 0.5
        if (dx * dx + dy * dy) < 0.0081 then
            return 0
        end
        local ax = dx < 0 and -dx or dx
        local ay = dy < 0 and -dy or dy
        if ax <= ay * TAN_22_5 then
            return dy >= 0 and 1 or 5
        elseif ay <= ax * TAN_22_5 then
            return dx >= 0 and 3 or 7
        elseif dx >= 0 and dy >= 0 then
            return 2
        elseif dx >= 0 and dy < 0 then
            return 4
        elseif dx < 0 and dy < 0 then
            return 6
        else
            return 8
        end
    ]=]

    ShowActivePage = [=[
        local numPages = self:GetAttribute("numPages") or 4
        local cur = self:GetAttribute("activePage") or 1
        if cur < 1 then cur = numPages end
        if cur > numPages then cur = 1 end
        self:SetAttribute("activePage", cur)
        for p = 1, MAX_PAGES do
            local pf = self:GetFrameRef("page_" .. p)
            if pf then
                if p == cur then
                    pf:Show()
                else
                    pf:Hide()
                end
            end
        end
    ]=]

    ApplyRingBindings = [=[
        self:ClearBindings()
        local mode = self:GetAttribute("pageSwitchMode") or "bumper"
        if mode == "dpad_lr" then
            self:SetBindingClick(true, "PADDLEFT", "XYToolsPadRingPrevPage", "LeftButton")
            self:SetBindingClick(true, "PADDRIGHT", "XYToolsPadRingNextPage", "LeftButton")
            self:SetBindingClick(true, "PADLSHOULDER", "XYToolsPadRingStepPrev", "LeftButton")
            self:SetBindingClick(true, "PADRSHOULDER", "XYToolsPadRingStepNext", "LeftButton")
            self:SetBindingClick(true, "PADDUP", "XYToolsPadRingStepPrev", "LeftButton")
            self:SetBindingClick(true, "PADDDOWN", "XYToolsPadRingStepNext", "LeftButton")
        else
            self:SetBindingClick(true, "PADLSHOULDER", "XYToolsPadRingPrevPage", "LeftButton")
            self:SetBindingClick(true, "PADRSHOULDER", "XYToolsPadRingNextPage", "LeftButton")
            self:SetBindingClick(true, "PADDLEFT", "XYToolsPadRingStepPrev", "LeftButton")
            self:SetBindingClick(true, "PADDUP", "XYToolsPadRingStepPrev", "LeftButton")
            self:SetBindingClick(true, "PADDRIGHT", "XYToolsPadRingStepNext", "LeftButton")
            self:SetBindingClick(true, "PADDDOWN", "XYToolsPadRingStepNext", "LeftButton")
        end

        self:SetBindingClick(true, "MOUSEWHEELUP", "XYToolsPadRingPrevPage", "LeftButton")
        self:SetBindingClick(true, "MOUSEWHEELDOWN", "XYToolsPadRingNextPage", "LeftButton")
        self:SetBindingClick(true, "LEFT", "XYToolsPadRingPrevPage", "LeftButton")
        self:SetBindingClick(true, "RIGHT", "XYToolsPadRingNextPage", "LeftButton")

        self:SetBindingClick(true, "PAD1", "XYToolsPadRingConfirm", "LeftButton")
        self:SetBindingClick(true, "ENTER", "XYToolsPadRingConfirm", "LeftButton")
        self:SetBindingClick(true, "SPACE", "XYToolsPadRingConfirm", "LeftButton")
        self:SetBindingClick(true, "PAD2", "XYToolsPadRingCancel", "LeftButton")
        self:SetBindingClick(true, "ESCAPE", "XYToolsPadRingCancel", "LeftButton")
    ]=]

    OpenRing = [=[
        if not self:GetAttribute("ringEnabled") then
            return
        end
        self:SetAttribute("isOpen", true)
        self:SetAttribute("selectedSlot", 0)
        self:Run(ShowActivePage)
        self:Show()
        self:Run(ApplyRingBindings)
    ]=]

    CloseRing = [=[
        self:SetAttribute("isOpen", false)
        self:SetAttribute("selectedSlot", 0)
        self:ClearBindings()
        self:Hide()
    ]=]

    StepSlot = [=[
        local delta = ...
        local cur = self:GetAttribute("selectedSlot") or 0
        if cur == 0 then
            cur = delta > 0 and 1 or SLOTS_PER_PAGE
        else
            cur = cur + delta
            if cur > SLOTS_PER_PAGE then cur = 1 end
            if cur < 1 then cur = SLOTS_PER_PAGE end
        end
        self:SetAttribute("selectedSlot", cur)
    ]=]

    SwitchPage = [=[
        local delta = ...
        local numPages = self:GetAttribute("numPages") or 4
        local cur = (self:GetAttribute("activePage") or 1) + delta
        if cur > numPages then cur = 1 end
        if cur < 1 then cur = numPages end
        self:SetAttribute("activePage", cur)
        self:SetAttribute("selectedSlot", 0)
        self:Run(ShowActivePage)
    ]=]

    ResolveTargetButton = [=[
        local page = self:GetAttribute("activePage") or 1
        local slot = self:GetAttribute("selectedSlot") or 0
        local mSlot = self:Run(ResolveMouseSlot)
        if mSlot and mSlot > 0 then
            slot = mSlot
        end
        if slot < 1 or slot > SLOTS_PER_PAGE then
            return nil
        end
        local btn = self:GetFrameRef("slot_" .. page .. "_" .. slot)
        if btn and btn:GetAttribute("hasAction") then
            return btn
        end
        return nil
    ]=]
]]

-------------------------------------------------------------------------------
--  Frame Construction (Independent on UIParent, EUI Unlock Mode Ready)
-------------------------------------------------------------------------------
local function CreateBorder(frame, r, g, b, a)
    local edges = {}
    local top = frame:CreateTexture(nil, "BORDER")
    top:SetPoint("TOPLEFT", 0, 0)
    top:SetPoint("TOPRIGHT", 0, 0)
    top:SetHeight(1)
    edges.top = top

    local bottom = frame:CreateTexture(nil, "BORDER")
    bottom:SetPoint("BOTTOMLEFT", 0, 0)
    bottom:SetPoint("BOTTOMRIGHT", 0, 0)
    bottom:SetHeight(1)
    edges.bottom = bottom

    local left = frame:CreateTexture(nil, "BORDER")
    left:SetPoint("TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMLEFT", 0, 0)
    left:SetWidth(1)
    edges.left = left

    local right = frame:CreateTexture(nil, "BORDER")
    right:SetPoint("TOPRIGHT", 0, 0)
    right:SetPoint("BOTTOMRIGHT", 0, 0)
    right:SetWidth(1)
    edges.right = right

    for _, tex in pairs(edges) do
        tex:SetColorTexture(r, g, b, a)
    end
    return edges
end

local function SetBorderColor(edges, r, g, b, a)
    if not edges then
        return
    end
    for _, tex in pairs(edges) do
        tex:SetColorTexture(r, g, b, a)
    end
end

function PadRing:EnsureFrames()
    if self.driver then
        return
    end

    -- 1) Dedicated non-visible binding owner for global trigger key
    self.bindingOwner = CreateFrame("Frame", "XYToolsPadRingBindOwner", UIParent)

    -- 2) Main Secure Ring Driver Frame (serves as ring canvas & restricted state holder)
    local driver = CreateFrame("Frame", "XYToolsPadRingDriver", UIParent, "SecureHandlerBaseTemplate")
    driver:SetFrameStrata("DIALOG")
    driver:SetFrameLevel(50)
    driver:SetClampedToScreen(true)
    driver:Hide()
    driver:SetAttribute("activePage", 1)
    driver:SetAttribute("numPages", 4)
    driver:SetAttribute("selectedSlot", 0)
    driver:SetAttribute("isOpen", false)
    driver:SetAttribute("ringEnabled", true)
    SecureHandlerExecute(driver, DRIVER_INIT_SNIPPET)
    self.driver = driver

    -- 3) Center Hub Visual Panel (non-protected overlay child of driver)
    local hub = CreateFrame("Frame", nil, driver)
    hub:SetPoint("CENTER", driver, "CENTER", 0, 0)
    hub:SetSize(134, 72)
    hub:SetFrameLevel(driver:GetFrameLevel() + 5)

    local hubBg = hub:CreateTexture(nil, "BACKGROUND")
    hubBg:SetAllPoints()
    hub.bg = hubBg
    hub.border = CreateBorder(hub, 0.05, 0.82, 0.62, 0.75)

    local pageText = hub:CreateFontString(nil, "OVERLAY")
    pageText:SetPoint("TOP", hub, "TOP", 0, -7)
    pageText:SetWidth(124)
    pageText:SetJustifyH("CENTER")
    pageText:SetWordWrap(false)
    hub.pageText = pageText

    local itemText = hub:CreateFontString(nil, "OVERLAY")
    itemText:SetPoint("CENTER", hub, "CENTER", 0, -1)
    itemText:SetWidth(124)
    itemText:SetJustifyH("CENTER")
    itemText:SetWordWrap(false)
    hub.itemText = itemText

    local dotsText = hub:CreateFontString(nil, "OVERLAY")
    dotsText:SetPoint("BOTTOM", hub, "BOTTOM", 0, 6)
    dotsText:SetWidth(124)
    dotsText:SetJustifyH("CENTER")
    hub.dotsText = dotsText

    self.hub = hub

    -- Hint Bar below the ring
    local hintFrame = CreateFrame("Frame", nil, driver)
    hintFrame:SetSize(250, 22)
    hintFrame:SetPoint("TOP", driver, "BOTTOM", 0, -4)
    local hintBg = hintFrame:CreateTexture(nil, "BACKGROUND")
    hintBg:SetAllPoints()
    hintFrame.bg = hintBg
    hintFrame.border = CreateBorder(hintFrame, 1, 1, 1, 0.14)
    local hintText = hintFrame:CreateFontString(nil, "OVERLAY")
    hintText:SetPoint("CENTER", hintFrame, "CENTER", 0, 0)
    hintFrame.text = hintText
    self.hintFrame = hintFrame

    -- 4) Page Containers + 6 x 8 Pre-allocated SecureActionButton Slots
    self.pageFrames = {}
    self.slotButtons = {}

    for p = 1, MAX_PAGES do
        local pf = CreateFrame("Frame", "XYToolsPadRingPage" .. p, driver, "SecureHandlerBaseTemplate")
        pf:SetAllPoints(driver)
        pf:Hide()
        driver:SetFrameRef("page_" .. p, pf)
        self.pageFrames[p] = pf
        self.slotButtons[p] = {}

        for s = 1, SLOTS_PER_PAGE do
            local btnName = "XYToolsPadRingSlot_" .. p .. "_" .. s
            local btn = CreateFrame("Button", btnName, pf, "SecureActionButtonTemplate")
            btn:RegisterForClicks("AnyUp")
            btn:SetAttribute("pressAndHoldAction", true)
            btn:SetAttribute("hasAction", false)
            btn.pageIndex = p
            btn.slotIndex = s

            local bg = btn:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            btn.bg = bg

            local icon = btn:CreateTexture(nil, "ARTWORK")
            icon:SetPoint("TOPLEFT", 2, -2)
            icon:SetPoint("BOTTOMRIGHT", -2, 2)
            icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            btn.icon = icon

            local cd = CreateFrame("Cooldown", btnName .. "Cooldown", btn, "CooldownFrameTemplate")
            cd:SetPoint("TOPLEFT", 2, -2)
            cd:SetPoint("BOTTOMRIGHT", -2, 2)
            btn.cooldown = cd

            local count = btn:CreateFontString(nil, "OVERLAY")
            count:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -3, 3)
            count:SetJustifyH("RIGHT")
            btn.count = count

            local idxLabel = btn:CreateFontString(nil, "OVERLAY")
            idxLabel:SetPoint("TOPLEFT", btn, "TOPLEFT", 3, -2)
            idxLabel:SetJustifyH("LEFT")
            btn.idxLabel = idxLabel

            local slotLabel = btn:CreateFontString(nil, "OVERLAY")
            slotLabel:SetPoint("TOP", btn, "BOTTOM", 0, -2)
            slotLabel:SetWidth(72)
            slotLabel:SetJustifyH("CENTER")
            slotLabel:SetWordWrap(false)
            btn.slotLabel = slotLabel

            local highlight = btn:CreateTexture(nil, "OVERLAY")
            highlight:SetAllPoints()
            highlight:SetColorTexture(1, 1, 1, 0.14)
            highlight:Hide()
            btn.highlight = highlight

            btn.border = CreateBorder(btn, 1, 1, 1, 0.22)

            -- Clicking a slot directly closes the ring after firing (combat-safe).
            -- Note: SecureHandlerWrapScript only runs postBody when preBody returns a non-nil 2nd value.
            SecureHandlerWrapScript(btn, "OnClick", driver, [[
                return nil, "close"
            ]], [[
                owner:Run(CloseRing)
            ]])

            driver:SetFrameRef("slot_" .. p .. "_" .. s, btn)
            self.slotButtons[p][s] = btn
        end
    end

    -- 5) Secure Control Buttons (Trigger, Confirm, Cancel, Prev/Next Page, Step Slot)
    local trigger = CreateFrame("Button", "XYToolsPadRingTrigger", UIParent, "SecureActionButtonTemplate")
    trigger:RegisterForClicks("AnyDown", "AnyUp")
    trigger:SetAttribute("pressAndHoldAction", true)
    SecureHandlerWrapScript(trigger, "OnClick", driver, [[
        local mode = owner:GetAttribute("triggerMode") or "toggle"
        local isOpen = owner:GetAttribute("isOpen")
        self:SetAttribute("typerelease", nil)
        self:SetAttribute("clickbutton", nil)

        if mode == "hold" then
            if down then
                if not isOpen then
                    owner:Run(OpenRing)
                end
                return false
            else
                if not isOpen then
                    return false
                end
                local targetBtn = owner:Run(ResolveTargetButton)
                if targetBtn then
                    self:SetAttribute("typerelease", "click")
                    self:SetAttribute("clickbutton", targetBtn)
                    return nil, "close"
                else
                    owner:Run(CloseRing)
                    return false
                end
            end
        else
            -- Toggle mode: press Down toggles open/close; Up does nothing
            if down then
                if isOpen then
                    owner:Run(CloseRing)
                else
                    owner:Run(OpenRing)
                end
            end
            return false
        end
    ]], [[
        self:SetAttribute("typerelease", nil)
        self:SetAttribute("clickbutton", nil)
        owner:Run(CloseRing)
    ]])
    self.triggerBtn = trigger

    local confirmBtn = CreateFrame("Button", "XYToolsPadRingConfirm", UIParent, "SecureActionButtonTemplate")
    confirmBtn:RegisterForClicks("AnyUp")
    confirmBtn:SetAttribute("pressAndHoldAction", true)
    SecureHandlerWrapScript(confirmBtn, "OnClick", driver, [[
        self:SetAttribute("typerelease", nil)
        self:SetAttribute("clickbutton", nil)
        if not owner:GetAttribute("isOpen") then
            return false
        end
        local targetBtn = owner:Run(ResolveTargetButton)
        if targetBtn then
            self:SetAttribute("typerelease", "click")
            self:SetAttribute("clickbutton", targetBtn)
            return nil, "close"
        else
            owner:Run(CloseRing)
            return false
        end
    ]], [[
        self:SetAttribute("typerelease", nil)
        self:SetAttribute("clickbutton", nil)
        owner:Run(CloseRing)
    ]])
    self.confirmBtn = confirmBtn

    local function MakeControlBtn(name, snippet)
        local b = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
        b:RegisterForClicks("AnyDown")
        SecureHandlerWrapScript(b, "OnClick", driver, snippet)
        return b
    end

    self.cancelBtn = MakeControlBtn("XYToolsPadRingCancel", [[
        owner:Run(CloseRing)
        return false
    ]])
    self.prevPageBtn = MakeControlBtn("XYToolsPadRingPrevPage", [[
        if owner:GetAttribute("isOpen") then
            owner:Run(SwitchPage, -1)
        end
        return false
    ]])
    self.nextPageBtn = MakeControlBtn("XYToolsPadRingNextPage", [[
        if owner:GetAttribute("isOpen") then
            owner:Run(SwitchPage, 1)
        end
        return false
    ]])
    self.stepPrevBtn = MakeControlBtn("XYToolsPadRingStepPrev", [[
        if owner:GetAttribute("isOpen") then
            owner:Run(StepSlot, -1)
        end
        return false
    ]])
    self.stepNextBtn = MakeControlBtn("XYToolsPadRingStepNext", [[
        if owner:GetAttribute("isOpen") then
            owner:Run(StepSlot, 1)
        end
        return false
    ]])

    -- 6) Visual Update Loop (runs ONLY while ring is visible!)
    driver:SetScript("OnShow", function()
        PadRing._lastVisualPage = nil
        PadRing._lastVisualSlot = nil
        PadRing:UpdateCooldowns()
        PadRing:UpdateRingVisuals(true)
    end)

    driver:SetScript("OnHide", function()
        PadRing._lastVisualSlot = nil
    end)

    driver:SetScript("OnUpdate", function(_, elapsed)
        PadRing:OnRingUpdate(elapsed)
    end)
end

-------------------------------------------------------------------------------
--  In-Game Drag-and-Drop Slot Editor (Out-of-Combat Only)
-------------------------------------------------------------------------------
local function ParseCursorIntoEntry()
    if not GetCursorInfo then
        return nil
    end
    local infoType, arg1, arg2, arg3 = GetCursorInfo()
    if infoType == "spell" then
        -- Modern WoW: arg3 is spellID; fallback via C_SpellBook / GetSpellBookItemInfo
        local spellID = arg3
        if not spellID and C_SpellBook and C_SpellBook.GetSpellBookItemInfo and arg1 then
            local sInfo = C_SpellBook.GetSpellBookItemInfo(arg1, arg2 or Enum.SpellBookSpellBank.Player)
            spellID = sInfo and (sInfo.spellID or sInfo.actionID)
        elseif not spellID and GetSpellBookItemInfo and arg1 and arg2 then
            local _, id = GetSpellBookItemInfo(arg1, arg2)
            spellID = id
        end
        if spellID then
            local name, icon = SafeGetSpellInfo(spellID)
            return { kind = "spell", id = spellID, name = name, icon = icon }
        end
    elseif infoType == "item" then
        local itemID = arg1
        if itemID then
            local name, icon = SafeGetItemInfo(itemID)
            if PlayerHasToy and PlayerHasToy(itemID) then
                return { kind = "toy", id = itemID, name = name, icon = icon }
            end
            return { kind = "item", id = itemID, name = name, icon = icon }
        end
    elseif infoType == "mount" then
        local mountID = arg1
        if mountID then
            local name, _, icon
            if C_MountJournal and C_MountJournal.GetMountInfoByID then
                name, _, icon = C_MountJournal.GetMountInfoByID(mountID)
            end
            return { kind = "mount", id = mountID, name = name, icon = icon }
        end
    elseif infoType == "macro" then
        local macroIndex = arg1
        if macroIndex and GetMacroInfo then
            local name, icon, body = GetMacroInfo(macroIndex)
            return { kind = "macro", macroIndex = macroIndex, name = name, icon = icon, body = body }
        end
    end
    return nil
end

function PadRing:EnsureEditorFrame()
    if self.editorFrame then
        return self.editorFrame
    end

    local ef = CreateFrame("Frame", "XYToolsPadRingEditor", UIParent)
    ef:SetFrameStrata("DIALOG")
    ef:SetFrameLevel(80)
    ef:SetSize(340, 392)
    ef:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    ef:SetMovable(true)
    ef:EnableMouse(true)
    ef:RegisterForDrag("LeftButton")
    ef:SetScript("OnDragStart", ef.StartMoving)
    ef:SetScript("OnDragStop", ef.StopMovingOrSizing)
    ef:SetClampedToScreen(true)
    ef:Hide()

    ef.bg = ef:CreateTexture(nil, "BACKGROUND")
    ef.bg:SetAllPoints()
    ef.border = CreateBorder(ef, 0.05, 0.82, 0.62, 0.85)

    -- Header bar
    local title = ef:CreateFontString(nil, "OVERLAY")
    title:SetFont(STANDARD_TEXT_FONT, 13, "OUTLINE")
    title:SetPoint("TOPLEFT", ef, "TOPLEFT", 12, -10)
    ef.title = title

    local closeBtn = CreateFrame("Button", nil, ef)
    closeBtn:SetSize(56, 22)
    closeBtn:SetPoint("TOPRIGHT", ef, "TOPRIGHT", -10, -8)
    closeBtn.bg = closeBtn:CreateTexture(nil, "BACKGROUND")
    closeBtn.bg:SetAllPoints()
    closeBtn.border = CreateBorder(closeBtn, 1, 1, 1, 0.25)
    closeBtn.label = closeBtn:CreateFontString(nil, "OVERLAY")
    closeBtn.label:SetFont(STANDARD_TEXT_FONT, 12, "OUTLINE")
    closeBtn.label:SetPoint("CENTER")
    closeBtn.label:SetText(L.PR_EDIT_DONE)
    closeBtn:SetScript("OnClick", function()
        PadRing:CloseEditor()
    end)
    ef.closeBtn = closeBtn

    -- Page switcher row
    local prevBtn = CreateFrame("Button", nil, ef)
    prevBtn:SetSize(30, 24)
    prevBtn:SetPoint("TOPLEFT", ef, "TOPLEFT", 12, -38)
    prevBtn.bg = prevBtn:CreateTexture(nil, "BACKGROUND")
    prevBtn.bg:SetAllPoints()
    prevBtn.border = CreateBorder(prevBtn, 1, 1, 1, 0.22)
    prevBtn.label = prevBtn:CreateFontString(nil, "OVERLAY")
    prevBtn.label:SetFont(STANDARD_TEXT_FONT, 12, "OUTLINE")
    prevBtn.label:SetPoint("CENTER")
    prevBtn.label:SetText("<")
    prevBtn:SetScript("OnClick", function()
        local db = PadRing:DB()
        local maxP = math.max(1, math.min(MAX_PAGES, db.numPages or 4))
        ef.editPage = (ef.editPage or 1) - 1
        if ef.editPage < 1 then ef.editPage = maxP end
        PadRing:RefreshEditor()
    end)
    ef.prevBtn = prevBtn

    local nextBtn = CreateFrame("Button", nil, ef)
    nextBtn:SetSize(30, 24)
    nextBtn:SetPoint("TOPRIGHT", ef, "TOPRIGHT", -12, -38)
    nextBtn.bg = nextBtn:CreateTexture(nil, "BACKGROUND")
    nextBtn.bg:SetAllPoints()
    nextBtn.border = CreateBorder(nextBtn, 1, 1, 1, 0.22)
    nextBtn.label = nextBtn:CreateFontString(nil, "OVERLAY")
    nextBtn.label:SetFont(STANDARD_TEXT_FONT, 12, "OUTLINE")
    nextBtn.label:SetPoint("CENTER")
    nextBtn.label:SetText(">")
    nextBtn:SetScript("OnClick", function()
        local db = PadRing:DB()
        local maxP = math.max(1, math.min(MAX_PAGES, db.numPages or 4))
        ef.editPage = (ef.editPage or 1) + 1
        if ef.editPage > maxP then ef.editPage = 1 end
        PadRing:RefreshEditor()
    end)
    ef.nextBtn = nextBtn

    local pageHeader = ef:CreateFontString(nil, "OVERLAY")
    pageHeader:SetFont(STANDARD_TEXT_FONT, 13, "OUTLINE")
    pageHeader:SetPoint("LEFT", prevBtn, "RIGHT", 8, 0)
    pageHeader:SetPoint("RIGHT", nextBtn, "LEFT", -8, 0)
    pageHeader:SetJustifyH("CENTER")
    ef.pageHeader = pageHeader

    local modeHint = ef:CreateFontString(nil, "OVERLAY")
    modeHint:SetFont(STANDARD_TEXT_FONT, 11, "OUTLINE")
    modeHint:SetPoint("TOP", ef, "TOP", 0, -68)
    modeHint:SetWidth(316)
    modeHint:SetJustifyH("CENTER")
    ef.modeHint = modeHint

    -- 8 drop slots arranged in a ring inside editor
    ef.slots = {}
    local centerY = -20
    local editRadius = 104
    for s = 1, SLOTS_PER_PAGE do
        local sb = CreateFrame("Button", nil, ef)
        sb:SetSize(48, 48)
        local angle = math.rad(90 - (s - 1) * 45)
        sb:SetPoint("CENTER", ef, "CENTER", math.cos(angle) * editRadius, centerY + math.sin(angle) * editRadius)
        sb:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        sb.bg = sb:CreateTexture(nil, "BACKGROUND")
        sb.bg:SetAllPoints()
        sb.icon = sb:CreateTexture(nil, "ARTWORK")
        sb.icon:SetPoint("TOPLEFT", 2, -2)
        sb.icon:SetPoint("BOTTOMRIGHT", -2, 2)
        sb.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        sb.border = CreateBorder(sb, 1, 1, 1, 0.25)

        sb.idx = sb:CreateFontString(nil, "OVERLAY")
        sb.idx:SetFont(STANDARD_TEXT_FONT, 10, "OUTLINE")
        sb.idx:SetPoint("TOPLEFT", 3, -2)
        sb.idx:SetText(tostring(s))

        sb.nameText = sb:CreateFontString(nil, "OVERLAY")
        sb.nameText:SetFont(STANDARD_TEXT_FONT, 10, "OUTLINE")
        sb.nameText:SetPoint("TOP", sb, "BOTTOM", 0, -2)
        sb.nameText:SetWidth(76)
        sb.nameText:SetJustifyH("CENTER")
        sb.nameText:SetWordWrap(false)

        local function HandleDrop()
            local db = PadRing:DB()
            local p = ef.editPage or 1
            local page = db.pages[p]
            if not page or page.mode ~= "custom" then
                ns:Print(L.PR_EDIT_AUTO_WARN)
                return
            end
            local entry = ParseCursorIntoEntry()
            if entry then
                page.slots[s] = entry
                if ClearCursor then
                    ClearCursor()
                end
                PadRing:RebuildAll()
                PadRing:RefreshEditor()
            end
        end

        sb:SetScript("OnReceiveDrag", HandleDrop)
        sb:SetScript("OnClick", function(_, mouseBtn)
            local db = PadRing:DB()
            local p = ef.editPage or 1
            local page = db.pages[p]
            if mouseBtn == "RightButton" then
                if page and page.mode == "custom" then
                    page.slots[s] = nil
                    PadRing:RebuildAll()
                    PadRing:RefreshEditor()
                else
                    ns:Print(L.PR_EDIT_AUTO_WARN)
                end
            else
                if GetCursorInfo and GetCursorInfo() then
                    HandleDrop()
                end
            end
        end)

        sb:SetScript("OnEnter", function(selfBtn)
            if not GameTooltip then
                return
            end
            GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(string.format(L.PR_EDIT_SLOT_TITLE, s), 0.05, 0.82, 0.62)
            local entries = PadRing:GetPageEntries(ef.editPage or 1)
            local meta = PadRing:ResolveEntryMeta(entries[s])
            if meta then
                GameTooltip:AddLine(meta.label, 1, 1, 1)
            else
                GameTooltip:AddLine(L.PR_SLOT_EMPTY, 0.65, 0.65, 0.65)
            end
            GameTooltip:AddLine(L.PR_EDIT_SLOT_TIP, 0.75, 0.82, 0.86, true)
            GameTooltip:Show()
        end)
        sb:SetScript("OnLeave", function()
            if GameTooltip then
                GameTooltip:Hide()
            end
        end)

        ef.slots[s] = sb
    end

    -- Footer instructions
    local footer = ef:CreateFontString(nil, "OVERLAY")
    footer:SetFont(STANDARD_TEXT_FONT, 11, "OUTLINE")
    footer:SetPoint("BOTTOM", ef, "BOTTOM", 0, 12)
    footer:SetWidth(316)
    footer:SetJustifyH("CENTER")
    footer:SetText(L.PR_EDIT_FOOTER)
    ef.footer = footer

    ef.editPage = 1
    self.editorFrame = ef
    return ef
end

function PadRing:RefreshEditor()
    local ef = self.editorFrame
    if not ef then
        return
    end
    local db = self:DB()
    local pal = GetEffectivePalette(db)
    local p = ef.editPage or 1
    local maxP = math.max(1, math.min(MAX_PAGES, db.numPages or 4))
    if p > maxP then
        p = 1
        ef.editPage = 1
    end
    local page = db.pages[p]

    ef.bg:SetColorTexture(pal.panelR, pal.panelG, pal.panelB, 0.94)
    SetBorderColor(ef.border, pal.accentR, pal.accentG, pal.accentB, 0.85)

    ef.title:SetFont(pal.fontPath, 13, pal.fontFlags)
    ef.title:SetTextColor(pal.accentR, pal.accentG, pal.accentB, 1)
    ef.title:SetText(L.PR_EDIT_TITLE)

    for _, btn in ipairs({ ef.closeBtn, ef.prevBtn, ef.nextBtn }) do
        btn.bg:SetColorTexture(0.12, 0.14, 0.16, 0.9)
        btn.label:SetFont(pal.fontPath, 12, pal.fontFlags)
        btn.label:SetTextColor(0.95, 0.95, 0.95, 1)
    end

    ef.pageHeader:SetFont(pal.fontPath, 13, pal.fontFlags)
    ef.pageHeader:SetTextColor(1, 1, 1, 1)
    ef.pageHeader:SetText(string.format("%d / %d · %s", p, maxP, (page and page.name) or ("Page " .. p)))

    ef.modeHint:SetFont(pal.fontPath, 11, pal.fontFlags)
    if page and page.mode == "auto_quest" then
        ef.modeHint:SetTextColor(0.95, 0.80, 0.30, 1)
        ef.modeHint:SetText(L.PR_EDIT_MODE_QUEST)
    elseif page and page.mode == "auto_consumables" then
        ef.modeHint:SetTextColor(0.45, 0.85, 0.95, 1)
        ef.modeHint:SetText(L.PR_EDIT_MODE_CONSUMABLES)
    else
        ef.modeHint:SetTextColor(0.75, 0.82, 0.86, 1)
        ef.modeHint:SetText(L.PR_EDIT_MODE_CUSTOM)
    end

    ef.footer:SetFont(pal.fontPath, 11, pal.fontFlags)
    ef.footer:SetTextColor(0.65, 0.72, 0.76, 1)

    local entries = self:GetPageEntries(p)
    for s = 1, SLOTS_PER_PAGE do
        local sb = ef.slots[s]
        local meta = self:ResolveEntryMeta(entries[s])
        sb.bg:SetColorTexture(0.07, 0.09, 0.11, 0.92)
        sb.idx:SetFont(pal.fontPath, 10, "OUTLINE")
        sb.idx:SetTextColor(0.75, 0.75, 0.75, 0.85)
        sb.nameText:SetFont(pal.fontPath, 10, "OUTLINE")
        if meta then
            sb.icon:SetTexture(meta.icon)
            sb.icon:Show()
            sb.nameText:SetTextColor(0.95, 0.95, 0.95, 1)
            sb.nameText:SetText(meta.label)
            SetBorderColor(sb.border, pal.accentR, pal.accentG, pal.accentB, 0.75)
        else
            sb.icon:SetTexture(nil)
            sb.icon:Hide()
            sb.nameText:SetTextColor(0.50, 0.54, 0.58, 0.9)
            sb.nameText:SetText(L.PR_SLOT_EMPTY)
            SetBorderColor(sb.border, 1, 1, 1, 0.18)
        end
    end
end

function PadRing:OpenEditor(pageIndex)
    if InCombatLockdown and InCombatLockdown() then
        ns:Print(L.ERR_COMBAT)
        return
    end
    local ef = self:EnsureEditorFrame()
    if pageIndex then
        ef.editPage = pageIndex
    end
    self:RefreshEditor()
    ef:Show()
end

function PadRing:CloseEditor()
    if self.editorFrame then
        self.editorFrame:Hide()
    end
end

-------------------------------------------------------------------------------
--  Layout, Attributes, Bindings & Skinning (Out-of-Combat Guarded)
-------------------------------------------------------------------------------
function PadRing:ApplyPosition()
    if not self.driver then
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        self._pendingRebuild = true
        return
    end
    local db = self:DB()
    self.driver:ClearAllPoints()
    if type(db.pos) == "table" and db.pos.point then
        self.driver:SetPoint(db.pos.point, UIParent, db.pos.relPoint or db.pos.point, db.pos.x or 0, db.pos.y or 0)
    else
        self.driver:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    end
end

function PadRing:SavePosition(point, relPoint, x, y)
    local db = self:DB()
    db.pos = { point = point, relPoint = relPoint or point, x = x or 0, y = y or 0 }
    self:ApplyPosition()
end

function PadRing:ResetPosition()
    local db = self:DB()
    db.pos = nil
    self:ApplyPosition()
end

function PadRing:ApplyBindings()
    if not self.bindingOwner then
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        self._pendingRebuild = true
        return
    end
    ClearOverrideBindings(self.bindingOwner)
    local db = self:DB()
    if db.enabled and type(db.triggerKey) == "string" and db.triggerKey ~= "" and db.triggerKey ~= "NONE" then
        SetOverrideBindingClick(self.bindingOwner, false, db.triggerKey, "XYToolsPadRingTrigger", "LeftButton")
    end
end

function PadRing:ApplySlotAttributes()
    if not self.driver then
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        self._pendingRebuild = true
        return
    end

    local db = self:DB()
    local pal = GetEffectivePalette(db)
    local radius = db.radius or 108
    local slotSize = db.slotSize or 48
    local fontSize = db.fontSize or 12
    local bgAlpha = db.bgAlpha or 0.84
    local canvasSize = (radius + slotSize) * 2 + 24

    self.driver:SetSize(canvasSize, canvasSize)
    self.driver:SetAttribute("ringEnabled", db.enabled == true)
    self.driver:SetAttribute("numPages", math.max(1, math.min(MAX_PAGES, db.numPages or 4)))
    self.driver:SetAttribute("triggerMode", db.triggerMode or "toggle")
    self.driver:SetAttribute("pageSwitchMode", db.pageSwitchMode or "bumper")
    self.driver:SetAttribute("mouseAim", db.mouseAim ~= false)

    -- Center hub style
    self.hub:SetShown(db.showCenterInfo ~= false)
    self.hub.bg:SetColorTexture(pal.panelR, pal.panelG, pal.panelB, bgAlpha)
    SetBorderColor(self.hub.border, pal.accentR, pal.accentG, pal.accentB, 0.72)
    self.hub.pageText:SetFont(pal.fontPath, fontSize, pal.fontFlags)
    self.hub.pageText:SetTextColor(pal.accentR, pal.accentG, pal.accentB, 1)
    self.hub.itemText:SetFont(pal.fontPath, fontSize, pal.fontFlags)
    self.hub.itemText:SetTextColor(1, 1, 1, 1)
    self.hub.dotsText:SetFont(pal.fontPath, math.max(10, fontSize - 1), pal.fontFlags)

    -- Hint bar style
    self.hintFrame:SetShown(db.showHintBar ~= false)
    self.hintFrame.bg:SetColorTexture(pal.panelR, pal.panelG, pal.panelB, bgAlpha * 0.9)
    SetBorderColor(self.hintFrame.border, 1, 1, 1, 0.14)
    self.hintFrame.text:SetFont(pal.fontPath, math.max(10, fontSize - 1), pal.fontFlags)
    self.hintFrame.text:SetTextColor(0.80, 0.85, 0.88, 0.95)
    local pageHint = (db.pageSwitchMode == "dpad_lr") and L.PR_HINT_DPAD or L.PR_HINT_BUMPER
    local actHint = (db.triggerMode == "hold") and L.PR_HINT_HOLD or L.PR_HINT_TOGGLE
    self.hintFrame.text:SetText(pageHint .. "   ·   " .. actHint)
    local hintW = self.hintFrame.text:GetStringWidth()
    self.hintFrame:SetWidth(math.max(220, (IsSafeNumber(hintW) and hintW or 200) + 24))

    self._resolvedMeta = self._resolvedMeta or {}

    for p = 1, MAX_PAGES do
        local entries = self:GetPageEntries(p)
        self._resolvedMeta[p] = {}
        for s = 1, SLOTS_PER_PAGE do
            local btn = self.slotButtons[p][s]
            btn:SetSize(slotSize, slotSize)
            local angle = math.rad(90 - (s - 1) * 45)
            btn:ClearAllPoints()
            btn:SetPoint("CENTER", self.driver, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)

            -- Clear previous secure attributes
            btn:SetAttribute("type", nil)
            btn:SetAttribute("typerelease", nil)
            btn:SetAttribute("spell", nil)
            btn:SetAttribute("item", nil)
            btn:SetAttribute("toy", nil)
            btn:SetAttribute("macrotext", nil)
            btn:SetAttribute("hasAction", false)

            local meta = self:ResolveEntryMeta(entries[s])
            self._resolvedMeta[p][s] = meta

            btn.bg:SetColorTexture(pal.panelR, pal.panelG, pal.panelB, bgAlpha)
            btn.count:SetFont(pal.fontPath, math.max(9, fontSize - 2), "OUTLINE")
            btn.idxLabel:SetFont(pal.fontPath, math.max(9, fontSize - 3), "OUTLINE")
            btn.idxLabel:SetTextColor(0.75, 0.78, 0.82, 0.65)
            btn.idxLabel:SetText(tostring(s))
            btn.slotLabel:SetFont(pal.fontPath, math.max(9, fontSize - 2), "OUTLINE")
            btn.slotLabel:SetTextColor(0.92, 0.94, 0.96, 0.95)

            if meta then
                btn:SetAttribute("typerelease", meta.secureType)
                btn:SetAttribute(meta.secureAttrKey, meta.secureAttrVal)
                btn:SetAttribute("hasAction", true)
                btn.icon:SetTexture(meta.icon)
                btn.icon:Show()
                btn.icon:SetDesaturated(false)
                btn:SetAlpha(1.0)
                if meta.countID then
                    local c = SafeGetItemCount(meta.countID)
                    btn.count:SetText(c > 1 and tostring(c) or "")
                    if c == 0 then
                        btn.icon:SetDesaturated(true)
                        btn:SetAlpha(0.55)
                    end
                else
                    btn.count:SetText("")
                end
                if db.showSlotLabels then
                    btn.slotLabel:SetText(meta.label)
                    btn.slotLabel:Show()
                else
                    btn.slotLabel:Hide()
                end
                SetBorderColor(btn.border, 1, 1, 1, 0.24)
            else
                btn.icon:SetTexture(nil)
                btn.icon:Hide()
                btn.count:SetText("")
                btn.slotLabel:Hide()
                btn:SetAlpha(0.32)
                SetBorderColor(btn.border, 1, 1, 1, 0.10)
            end
        end
    end

    self._pendingRebuild = false
end

function PadRing:RebuildAll()
    if not self.driver then
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        self._pendingRebuild = true
        return
    end
    self:ApplyPosition()
    self:ApplySlotAttributes()
    self:ApplyBindings()
    if self.driver:IsShown() then
        self:UpdateCooldowns()
        self:UpdateRingVisuals(true)
    end
end

-------------------------------------------------------------------------------
--  Runtime Ring Visuals, Analog Stick Aiming & Cooldowns
-------------------------------------------------------------------------------
function PadRing:UpdateCooldowns()
    if not (self.driver and self._resolvedMeta) then
        return
    end
    local p = self.driver:GetAttribute("activePage") or 1
    local pageMeta = self._resolvedMeta[p]
    if not pageMeta then
        return
    end
    for s = 1, SLOTS_PER_PAGE do
        local btn = self.slotButtons[p][s]
        local meta = pageMeta[s]
        if btn and btn.cooldown then
            local start, duration = 0, 0
            if meta and meta.cooldownKind == "spell" then
                start, duration = SafeGetSpellCooldown(meta.cooldownID)
            elseif meta and meta.cooldownKind == "item" then
                start, duration = SafeGetItemCooldown(meta.cooldownID)
            end
            if start > 0 and duration > 1.5 then
                btn.cooldown:SetCooldown(start, duration)
            else
                btn.cooldown:Clear()
            end
        end
    end
end

function PadRing:UpdateRingVisuals(force)
    if not (self.driver and self.driver:IsShown()) then
        return
    end
    local db = self:DB()
    local pal = GetEffectivePalette(db)
    local p = self.driver:GetAttribute("activePage") or 1
    local numPages = math.max(1, math.min(MAX_PAGES, db.numPages or 4))
    local slot = self._visualSlot or self.driver:GetAttribute("selectedSlot") or 0

    if not force and p == self._lastVisualPage and slot == self._lastVisualSlot then
        return
    end
    self._lastVisualPage = p
    self._lastVisualSlot = slot

    -- Update slot borders & highlights
    local pageMeta = self._resolvedMeta and self._resolvedMeta[p] or {}
    for s = 1, SLOTS_PER_PAGE do
        local btn = self.slotButtons[p][s]
        local isSel = (s == slot)
        local hasMeta = (pageMeta[s] ~= nil)
        if btn then
            btn.highlight:SetShown(isSel)
            if isSel then
                SetBorderColor(btn.border, pal.accentR, pal.accentG, pal.accentB, 1.0)
                btn:SetScale(1.08)
            elseif hasMeta then
                SetBorderColor(btn.border, 1, 1, 1, 0.24)
                btn:SetScale(1.0)
            else
                SetBorderColor(btn.border, 1, 1, 1, 0.10)
                btn:SetScale(1.0)
            end
        end
    end

    -- Update center hub texts
    local page = db.pages[p]
    local pageName = (page and page.name) or ("Page " .. tostring(p))
    self.hub.pageText:SetText(string.format("< %s >", pageName))

    local meta = slot > 0 and pageMeta[slot] or nil
    if meta then
        self.hub.itemText:SetTextColor(1, 1, 1, 1)
        self.hub.itemText:SetText(meta.label)
    elseif slot > 0 then
        self.hub.itemText:SetTextColor(0.55, 0.60, 0.65, 1)
        self.hub.itemText:SetText(L.PR_SLOT_EMPTY)
    else
        self.hub.itemText:SetTextColor(0.70, 0.76, 0.80, 0.95)
        self.hub.itemText:SetText(L.PR_HUB_SELECT)
    end

    -- Page indicator dots
    local dots = {}
    local accentHex = string.format("|cff%02x%02x%02x",
        math.floor(pal.accentR * 255 + 0.5),
        math.floor(pal.accentG * 255 + 0.5),
        math.floor(pal.accentB * 255 + 0.5))
    for i = 1, numPages do
        if i == p then
            dots[#dots + 1] = accentHex .. "●|r"
        else
            dots[#dots + 1] = "|cff5a646e○|r"
        end
    end
    self.hub.dotsText:SetText(table.concat(dots, "  "))
end

function PadRing:OnRingUpdate(elapsed)
    self._cdElapsed = (self._cdElapsed or 0) + elapsed
    if self._cdElapsed >= 0.25 then
        self._cdElapsed = 0
        self:UpdateCooldowns()
    end

    local db = self:DB()
    local deadzone = db.stickDeadzone or 0.30
    local inCombat = InCombatLockdown and InCombatLockdown()

    -- 1) Analog Stick Selection (Right / Left / Both)
    local sx, sy = ReadGamePadStick(db.stickMode or "right", deadzone)
    local aimedSlot = VectorToSlot(sx, sy, deadzone)

    -- 2) Mouse / Virtual Cursor Selection (when cursor is over the ring outside center)
    if aimedSlot == 0 and db.mouseAim ~= false and GetCursorPosition then
        local cx, cy = GetCursorPosition()
        local scale = self.driver:GetEffectiveScale() or 1
        local centerX, centerY = self.driver:GetCenter()
        if cx and cy and centerX and centerY then
            local dx = (cx / scale) - centerX
            local dy = (cy / scale) - centerY
            local minR = 26
            local maxR = (db.radius or 108) + (db.slotSize or 48) + 28
            local distSq = dx * dx + dy * dy
            if distSq >= (minR * minR) and distSq <= (maxR * maxR) then
                aimedSlot = VectorToSlot(dx, dy, 1)
            end
        end
    end

    if aimedSlot > 0 then
        self._visualSlot = aimedSlot
        if not inCombat then
            self.driver:SetAttribute("selectedSlot", aimedSlot)
        end
    else
        -- Keep D-Pad / Restricted Env selection if user isn't deflecting stick or hovering ring
        self._visualSlot = self.driver:GetAttribute("selectedSlot") or 0
    end

    self:UpdateRingVisuals(false)
end

-------------------------------------------------------------------------------
--  Test Open & Phase 0 Gamepad Hardware Probe
-------------------------------------------------------------------------------
function PadRing:TogglePreview()
    if InCombatLockdown and InCombatLockdown() then
        ns:Print(L.ERR_COMBAT)
        return
    end
    if not self.driver then
        return
    end
    if self.driver:IsShown() then
        SecureHandlerExecute(self.driver, "self:Run(CloseRing)")
    else
        SecureHandlerExecute(self.driver, "self:Run(OpenRing)")
    end
end

function PadRing:SetTriggerKey(key)
    if InCombatLockdown and InCombatLockdown() then
        ns:Print(L.ERR_COMBAT)
        return
    end
    key = type(key) == "string" and key:upper():gsub("%s+", "") or ""
    if key == "" then
        key = "NONE"
    end
    local db = self:DB()
    db.triggerKey = key
    self:ApplyBindings()
    ns:Print(string.format(L.PR_MSG_KEY_SET, key))
    ns.RefreshPluginPage("PadRing", false)
end

function PadRing:RunHardwareProbe()
    ns:Print(L.PR_PROBE_HEADER)

    local euiPadUI = EllesmereUI and EllesmereUI.PadGamepadUI and EllesmereUI.PadGamepadUI()
    local euiPadNative = EllesmereUI and EllesmereUI.PadNative and EllesmereUI.PadNative()
    local gpEnable = GetCVar and GetCVar("GamePadEnable") or "n/a"
    ns:Print(string.format("GamePadEnable=%s | EUI.PadGamepadUI=%s | EUI.PadNative=%s",
        tostring(gpEnable), tostring(euiPadUI), tostring(euiPadNative)))

    if not (C_GamePad and C_GamePad.GetActiveDeviceID) then
        ns:Print(L.PR_PROBE_NO_API)
        return
    end

    local devID = C_GamePad.GetActiveDeviceID()
    if not devID then
        ns:Print(L.PR_PROBE_NO_DEVICE)
        return
    end

    local raw = C_GamePad.GetDeviceRawState and C_GamePad.GetDeviceRawState(devID)
    if raw then
        local pressed = {}
        if type(raw.buttons) == "table" then
            for i, v in ipairs(raw.buttons) do
                if type(v) == "number" and v > 0.5 then
                    pressed[#pressed + 1] = "#" .. tostring(i)
                end
            end
        end
        ns:Print(string.format("Device #%s: %s | RawButtons=%d | Axes=%d | Pressed=[%s]",
            tostring(devID),
            tostring(raw.name or "Unknown"),
            type(raw.buttons) == "table" and #raw.buttons or 0,
            type(raw.axes) == "table" and #raw.axes or 0,
            #pressed > 0 and table.concat(pressed, ",") or "none"))
    end

    local mapped = C_GamePad.GetDeviceMappedState and C_GamePad.GetDeviceMappedState(devID)
    if mapped and type(mapped.sticks) == "table" then
        local stickSummary = {}
        for i, st in ipairs(mapped.sticks) do
            stickSummary[#stickSummary + 1] = string.format("%s(%.2f,%.2f)",
                tostring(st.name or ("S" .. i)), tonumber(st.x) or 0, tonumber(st.y) or 0)
        end
        ns:Print("Sticks: " .. table.concat(stickSummary, " | "))
    end
end

-------------------------------------------------------------------------------
--  Lifecycle Hooks
-------------------------------------------------------------------------------
function PadRing:OnEnable()
    self:EnsureFrames()
    self:RebuildAll()

    if not self.eventFrame then
        local ef = CreateFrame("Frame")
        local events = {
            "PLAYER_REGEN_ENABLED",
            "BAG_UPDATE_DELAYED",
            "QUEST_LOG_UPDATE",
            "QUEST_WATCH_LIST_CHANGED",
            "SPELLS_CHANGED",
            "PLAYER_ENTERING_WORLD",
            "UPDATE_BINDINGS",
        }
        for _, ev in ipairs(events) do
            pcall(ef.RegisterEvent, ef, ev)
        end

        ef:SetScript("OnEvent", function(_, event)
            if event == "PLAYER_REGEN_ENABLED" then
                if PadRing._pendingRebuild then
                    PadRing:RebuildAll()
                end
            elseif event == "UPDATE_BINDINGS" then
                PadRing:ApplyBindings()
            else
                if InCombatLockdown and InCombatLockdown() then
                    PadRing._pendingRebuild = true
                else
                    PadRing:ApplySlotAttributes()
                    if PadRing.editorFrame and PadRing.editorFrame:IsShown() then
                        PadRing:RefreshEditor()
                    end
                end
            end
        end)
        self.eventFrame = ef
    end
end

function PadRing:OnSkinUpdate()
    if self.driver then
        if InCombatLockdown and InCombatLockdown() then
            self._pendingRebuild = true
        else
            self:ApplySlotAttributes()
            if self.editorFrame and self.editorFrame:IsShown() then
                self:RefreshEditor()
            end
        end
    end
end

function PadRing:OnReset()
    local db = self:DB()
    db.pages = CreateDefaultPages()
    self:RebuildAll()
    if self.editorFrame and self.editorFrame:IsShown() then
        self:RefreshEditor()
    end
    ns:Print(L.PR_MSG_MODULE_RESET)
end

-------------------------------------------------------------------------------
--  EllesmereUI Unlock Mode Descriptor
-------------------------------------------------------------------------------
function PadRing:GetUnlockElements()
    local moduleKey = EllesmereUI and EllesmereUI.GetPluginModuleKey
        and EllesmereUI.GetPluginModuleKey(ns.ADDON_NAME, "PadRing")

    return {
        {
            key = "XYTools_PadRing",
            label = L.PR_MOVER_LABEL,
            group = L.PLUGIN_LABEL,
            order = 3,
            getFrame = function() return PadRing.driver end,
            getSize = function()
                local db = PadRing:DB()
                local sz = ((db.radius or 108) + (db.slotSize or 48)) * 2 + 24
                return sz, sz
            end,
            isHidden = function()
                return not PadRing:DB().enabled
            end,
            savePos = function(_, point, relPoint, x, y)
                PadRing:SavePosition(point, relPoint, x, y)
            end,
            loadPos = function()
                return PadRing:DB().pos
            end,
            clearPos = function()
                PadRing:ResetPosition()
            end,
            applyPos = function()
                PadRing:ApplyPosition()
            end,
            elementOptions = moduleKey and {
                module = moduleKey,
                page = L.PR_PAGE_GENERAL,
            } or nil,
        },
    }
end

-------------------------------------------------------------------------------
--  EllesmereUI Settings Panel Pages (Search-Prebuild Safe)
-------------------------------------------------------------------------------
local TRIGGER_KEY_ORDER = {
    "[", "]", "F13", "F14",
    "PADRSTICK", "PADLSTICK",
    "PADPADDLE1", "PADPADDLE2", "PADPADDLE3", "PADPADDLE4",
    "SHIFT-PADRSTICK", "ALT-R", "NONE",
}

local function GetTriggerKeyValues(currentKey)
    local vals = {
        ["["] = "[  (" .. L.PR_KEY_C700_TIP .. ")",
        ["]"] = "]",
        ["F13"] = "F13",
        ["F14"] = "F14",
        ["PADRSTICK"] = "PADRSTICK (" .. L.PR_KEY_R3 .. ")",
        ["PADLSTICK"] = "PADLSTICK (" .. L.PR_KEY_L3 .. ")",
        ["PADPADDLE1"] = "PADPADDLE1",
        ["PADPADDLE2"] = "PADPADDLE2",
        ["PADPADDLE3"] = "PADPADDLE3",
        ["PADPADDLE4"] = "PADPADDLE4",
        ["SHIFT-PADRSTICK"] = "SHIFT-PADRSTICK",
        ["ALT-R"] = "ALT-R",
        ["NONE"] = L.PR_KEY_NONE,
    }
    local order = {}
    for _, k in ipairs(TRIGGER_KEY_ORDER) do
        order[#order + 1] = k
    end
    if type(currentKey) == "string" and currentKey ~= "" and not vals[currentKey] then
        vals[currentKey] = currentKey .. " (" .. L.PR_KEY_CUSTOM .. ")"
        table.insert(order, 1, currentKey)
    end
    return vals, order
end

local function BuildGeneralPage(W, parent, y)
    local db = PadRing:DB()
    local _, h

    _, h = W:SectionHeader(parent, L.PR_SEC_GENERAL, y); y = y - h

    local keyVals, keyOrder = GetTriggerKeyValues(db.triggerKey)
    _, h = W:DualRow(parent, y,
        {
            type = "toggle",
            text = L.PR_OPT_ENABLE,
            tooltip = L.PR_OPT_ENABLE_TIP,
            getValue = function() return db.enabled == true end,
            setValue = function(v)
                db.enabled = v
                PadRing:RebuildAll()
            end,
        },
        {
            type = "dropdown",
            text = L.PR_OPT_TRIGGER_KEY,
            tooltip = L.PR_OPT_TRIGGER_KEY_TIP,
            values = keyVals,
            order = keyOrder,
            getValue = function() return db.triggerKey or "[" end,
            setValue = function(v)
                db.triggerKey = v
                PadRing:ApplyBindings()
            end,
        })
    y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "dropdown",
            text = L.PR_OPT_TRIGGER_MODE,
            tooltip = L.PR_OPT_TRIGGER_MODE_TIP,
            values = {
                toggle = L.PR_OPT_MODE_TOGGLE,
                hold = L.PR_OPT_MODE_HOLD,
            },
            order = { "toggle", "hold" },
            getValue = function() return db.triggerMode or "toggle" end,
            setValue = function(v)
                db.triggerMode = v
                PadRing:RebuildAll()
            end,
        },
        {
            type = "dropdown",
            text = L.PR_OPT_PAGE_SWITCH,
            tooltip = L.PR_OPT_PAGE_SWITCH_TIP,
            values = {
                bumper = L.PR_OPT_SWITCH_BUMPER,
                dpad_lr = L.PR_OPT_SWITCH_DPAD,
            },
            order = { "bumper", "dpad_lr" },
            getValue = function() return db.pageSwitchMode or "bumper" end,
            setValue = function(v)
                db.pageSwitchMode = v
                PadRing:RebuildAll()
            end,
        })
    y = y - h

    _, h = W:SectionHeader(parent, L.PR_SEC_AIM, y); y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "dropdown",
            text = L.PR_OPT_STICK_MODE,
            tooltip = L.PR_OPT_STICK_MODE_TIP,
            values = {
                right = L.PR_OPT_STICK_RIGHT,
                left = L.PR_OPT_STICK_LEFT,
                both = L.PR_OPT_STICK_BOTH,
                none = L.PR_OPT_STICK_NONE,
            },
            order = { "right", "left", "both", "none" },
            getValue = function() return db.stickMode or "right" end,
            setValue = function(v)
                db.stickMode = v
            end,
        },
        {
            type = "toggle",
            text = L.PR_OPT_MOUSE_AIM,
            tooltip = L.PR_OPT_MOUSE_AIM_TIP,
            getValue = function() return db.mouseAim ~= false end,
            setValue = function(v)
                db.mouseAim = v
                PadRing:RebuildAll()
            end,
        })
    y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "slider",
            text = L.PR_OPT_DEADZONE,
            tooltip = L.PR_OPT_DEADZONE_TIP,
            min = 0.15,
            max = 0.60,
            step = 0.05,
            getValue = function() return db.stickDeadzone or 0.30 end,
            setValue = function(v)
                db.stickDeadzone = v
            end,
        },
        { type = "spacer" })
    y = y - h

    _, h = W:SectionHeader(parent, L.PR_SEC_ACTIONS, y); y = y - h

    _, h = W:WideTripleButton(parent,
        L.PR_BTN_OPEN_EDITOR,
        L.PR_BTN_TEST_RING,
        L.PR_BTN_PROBE,
        y,
        function()
            PadRing:OpenEditor(1)
        end,
        function()
            PadRing:TogglePreview()
        end,
        function()
            PadRing:RunHardwareProbe()
        end)
    y = y - h

    _, h = W:WideDualButton(parent,
        L.OPT_OPEN_UNLOCK,
        L.PR_BTN_RESET_POS,
        y,
        function()
            if EllesmereUI and EllesmereUI.ToggleUnlockMode then
                EllesmereUI:ToggleUnlockMode()
            end
        end,
        function()
            PadRing:ResetPosition()
            ns:Print(L.PR_MSG_POS_RESET)
        end)
    y = y - h

    return math.abs(y)
end

local function BuildPagesConfigPage(W, parent, y)
    local db = PadRing:DB()
    local _, h

    _, h = W:SectionHeader(parent, L.PR_SEC_PAGES, y); y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "slider",
            text = L.PR_OPT_NUM_PAGES,
            tooltip = L.PR_OPT_NUM_PAGES_TIP,
            min = 1,
            max = MAX_PAGES,
            step = 1,
            getValue = function() return db.numPages or 4 end,
            setValue = function(v)
                db.numPages = v
                PadRing:RebuildAll()
                ns.RefreshPluginPage("PadRing", true)
            end,
        },
        { type = "spacer" })
    y = y - h

    _, h = W:WideButton(parent, L.PR_BTN_OPEN_EDITOR, y, function()
        PadRing:OpenEditor(1)
    end)
    y = y - h

    local numPages = math.max(1, math.min(MAX_PAGES, db.numPages or 4))
    for i = 1, numPages do
        local page = db.pages[i]
        local pageIdx = i
        _, h = W:DualRow(parent, y,
            {
                type = "dropdown",
                text = string.format(L.PR_OPT_PAGE_MODE, pageIdx, (page and page.name) or ("Page " .. pageIdx)),
                tooltip = L.PR_OPT_PAGE_MODE_TIP,
                values = {
                    custom = L.PR_MODE_CUSTOM,
                    auto_quest = L.PR_MODE_AUTO_QUEST,
                    auto_consumables = L.PR_MODE_AUTO_CONSUMABLES,
                },
                order = { "custom", "auto_quest", "auto_consumables" },
                getValue = function() return (db.pages[pageIdx] and db.pages[pageIdx].mode) or "custom" end,
                setValue = function(v)
                    if db.pages[pageIdx] then
                        db.pages[pageIdx].mode = v
                        PadRing:RebuildAll()
                        if PadRing.editorFrame and PadRing.editorFrame:IsShown() then
                            PadRing:RefreshEditor()
                        end
                    end
                end,
            },
            {
                type = "dropdown",
                text = L.PR_OPT_PAGE_PRESET,
                tooltip = L.PR_OPT_PAGE_PRESET_TIP,
                values = {
                    none = L.PR_PRESET_KEEP,
                    travel = L.PR_PRESET_TRAVEL,
                    utility = L.PR_PRESET_UTILITY,
                    clear = L.PR_PRESET_CLEAR,
                },
                order = { "none", "travel", "utility", "clear" },
                getValue = function() return "none" end,
                setValue = function(v)
                    local p = db.pages[pageIdx]
                    if not p or v == "none" then
                        return
                    end
                    if v == "travel" then
                        p.mode = "custom"
                        p.slots = {
                            [1] = { kind = "command", id = "hearthstone" },
                            [2] = { kind = "command", id = "random_mount" },
                            [3] = { kind = "command", id = "worldmap" },
                            [4] = { kind = "command", id = "bags" },
                        }
                    elseif v == "utility" then
                        p.mode = "custom"
                        p.slots = {
                            [1] = { kind = "command", id = "icd_announce" },
                            [2] = { kind = "command", id = "roll" },
                            [3] = { kind = "command", id = "readycheck" },
                            [4] = { kind = "command", id = "pad_edit" },
                            [5] = { kind = "command", id = "reload" },
                        }
                    elseif v == "clear" then
                        p.mode = "custom"
                        p.slots = {}
                    end
                    PadRing:RebuildAll()
                    if PadRing.editorFrame and PadRing.editorFrame:IsShown() then
                        PadRing:RefreshEditor()
                    end
                    ns.RefreshPluginPage("PadRing", false)
                end,
            })
        y = y - h
    end

    return math.abs(y)
end

local function BuildAppearancePage(W, parent, y)
    local db = PadRing:DB()
    local _, h

    _, h = W:SectionHeader(parent, L.PR_SEC_LAYOUT, y); y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "slider",
            text = L.PR_OPT_RADIUS,
            min = 76,
            max = 160,
            step = 4,
            getValue = function() return db.radius or 108 end,
            setValue = function(v)
                db.radius = v
                PadRing:RebuildAll()
            end,
        },
        {
            type = "slider",
            text = L.PR_OPT_SLOT_SIZE,
            min = 36,
            max = 68,
            step = 2,
            getValue = function() return db.slotSize or 48 end,
            setValue = function(v)
                db.slotSize = v
                PadRing:RebuildAll()
            end,
        })
    y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "slider",
            text = L.OPT_FONT_SIZE,
            min = 9,
            max = 18,
            step = 1,
            getValue = function() return db.fontSize or 12 end,
            setValue = function(v)
                db.fontSize = v
                PadRing:RebuildAll()
            end,
        },
        {
            type = "slider",
            text = L.OPT_BG_ALPHA,
            min = 0.20,
            max = 1.00,
            step = 0.05,
            getValue = function() return db.bgAlpha or 0.84 end,
            setValue = function(v)
                db.bgAlpha = v
                PadRing:RebuildAll()
            end,
        })
    y = y - h

    _, h = W:SectionHeader(parent, L.PR_SEC_STYLE, y); y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "toggle",
            text = L.OPT_USE_EUI_THEME,
            tooltip = L.OPT_USE_EUI_THEME_TIP,
            getValue = function() return db.useEUITheme ~= false end,
            setValue = function(v)
                db.useEUITheme = v
                PadRing:RebuildAll()
            end,
        },
        {
            type = "toggle",
            text = L.PR_OPT_CENTER_INFO,
            tooltip = L.PR_OPT_CENTER_INFO_TIP,
            getValue = function() return db.showCenterInfo ~= false end,
            setValue = function(v)
                db.showCenterInfo = v
                PadRing:RebuildAll()
            end,
        })
    y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "toggle",
            text = L.PR_OPT_HINT_BAR,
            tooltip = L.PR_OPT_HINT_BAR_TIP,
            getValue = function() return db.showHintBar ~= false end,
            setValue = function(v)
                db.showHintBar = v
                PadRing:RebuildAll()
            end,
        },
        {
            type = "toggle",
            text = L.PR_OPT_SLOT_LABELS,
            tooltip = L.PR_OPT_SLOT_LABELS_TIP,
            getValue = function() return db.showSlotLabels == true end,
            setValue = function(v)
                db.showSlotLabels = v
                PadRing:RebuildAll()
            end,
        })
    y = y - h

    return math.abs(y)
end

function PadRing:GetPluginModuleSpec()
    return {
        key = "PadRing",
        title = L.PR_TITLE,
        description = L.PR_DESC,
        pages = { L.PR_PAGE_GENERAL, L.PR_PAGE_PAGES, L.PR_PAGE_APPEARANCE },
        buildPage = function(pageName, parent, yOffset)
            local W = EllesmereUI.Widgets
            if pageName == L.PR_PAGE_GENERAL then
                return BuildGeneralPage(W, parent, yOffset)
            elseif pageName == L.PR_PAGE_PAGES then
                return BuildPagesConfigPage(W, parent, yOffset)
            elseif pageName == L.PR_PAGE_APPEARANCE then
                return BuildAppearancePage(W, parent, yOffset)
            end
            return 0
        end,
        onReset = function()
            ns:ResetModuleDB("PadRing")
            ns.RefreshPluginPage("PadRing", true)
        end,
    }
end

ns:RegisterModule("PadRing", PadRing)
