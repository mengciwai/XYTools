local _, ns = ...

local L = ns.L

local QuestBar = {}

-------------------------------------------------------------------------------
--  Defaults & Constants
-------------------------------------------------------------------------------
QuestBar.defaults = {
    enabled = true,
    barEnabled = true,
    tooltipEnabled = true,
    includeBagUsableQuest = true,
    includeQuestStarters = true,
    hideWhenEmpty = true,
    showTooltipActive = true,
    orientation = "horizontal", -- "horizontal" | "vertical"
    perRow = 6,
    buttonSize = 36,
    buttonSpacing = 4,
    barPadding = 4,
    showBarBg = true,
    useEUITheme = true,
    bgAlpha = 0.68,
    barAlpha = 0.95,
    pos = nil, -- { point, relPoint, x, y }
    ignoredItems = {}, -- { [itemID] = true }
    itemQuestMemory = {}, -- { [charKey] = { [itemID] = { questID, title, seenAt } } }
}

local MAX_BUTTONS = 12
local MAX_MEMORY_PER_CHAR = 80
local QUEST_CLASS_ID = (Enum and Enum.ItemClass and Enum.ItemClass.Questitem) or 12

-- Classic / WoW Forever permanent keys, attunements, and utility items that
-- should never be flagged as "unmatched / safe to destroy" by heuristic fallback.
local KEEPER_ITEM_IDS = {
    [5396] = true,  -- Key to Searing Gorge
    [6893] = true,  -- Workshop Key
    [6948] = true,  -- Hearthstone
    [7146] = true,  -- The Scarlet Key
    [9240] = true,  -- Mallet of Zul'Farrak
    [11000] = true, -- Shadowforge Key
    [11122] = true, -- Carrot on a Stick
    [12344] = true, -- Seal of Ascension
    [12382] = true, -- Key to the City
    [12846] = true, -- Argent Dawn Commission
    [13704] = true, -- Skeleton Key
    [15138] = true, -- Onyxia Scale Cloak
    [16309] = true, -- Drakefire Amulet
    [17191] = true, -- Scepter of Celebras
    [17333] = true, -- Aqual Quintessence
    [18249] = true, -- Crescent Key
    [18266] = true, -- Gordok Courtyard Key
    [18268] = true, -- Gordok Inner Door Key
    [19024] = true, -- Arena Grand Master
    [22754] = true, -- Eternal Quintessence
}

local KEEPER_NAME_PATTERNS = {
    "钥匙", "鑰匙", "节杖", "節杖", "护符", "護符", "印章", "徽章",
    "Key", "Scepter", "Mallet", "Amulet", "Seal of ", "Commission",
}

-------------------------------------------------------------------------------
--  Safe 12.1 / Forever API Wrappers
-------------------------------------------------------------------------------
local function GetCharKey()
    local name = (UnitName and UnitName("player")) or "Unknown"
    local realm = (GetRealmName and GetRealmName()) or ""
    return (realm ~= "") and (name .. "-" .. realm) or name
end

local function IsSecret(v)
    return issecretvalue and issecretvalue(v) or false
end

local function SafeItemSpell(itemID)
    if not itemID then return nil end
    if C_Item and C_Item.GetItemSpell then
        local spellName, spellID = C_Item.GetItemSpell(itemID)
        if spellName or spellID then
            return spellName or true
        end
    end
    if GetItemSpell then
        local spellName, spellID = GetItemSpell(itemID)
        if spellName or spellID then
            return spellName or true
        end
    end
    return nil
end

local function SafeItemName(itemID)
    if not itemID then return nil end
    if C_Item and C_Item.GetItemNameByID then
        local n = C_Item.GetItemNameByID(itemID)
        if type(n) == "string" and n ~= "" and not IsSecret(n) then
            return n
        end
    end
    if GetItemInfo then
        local n = GetItemInfo(itemID)
        if type(n) == "string" and n ~= "" and not IsSecret(n) then
            return n
        end
    end
    return nil
end

local function SafeItemClassID(itemID)
    if not itemID then return nil end
    if GetItemInfoInstant then
        local _, _, _, _, _, classID = GetItemInfoInstant(itemID)
        return classID
    end
    if C_Item and C_Item.GetItemInfoInstant then
        local _, _, _, _, _, classID = C_Item.GetItemInfoInstant(itemID)
        return classID
    end
    return nil
end

local function SafeItemIcon(itemID)
    if not itemID then return nil end
    if C_Item and C_Item.GetItemIconByID then
        return C_Item.GetItemIconByID(itemID)
    end
    if GetItemIcon then
        return GetItemIcon(itemID)
    end
    return nil
end

local function SafeItemCount(itemID)
    if not itemID then return 0 end
    if C_Item and C_Item.GetItemCount then
        return C_Item.GetItemCount(itemID, false, false) or 0
    end
    if GetItemCount then
        return GetItemCount(itemID, false) or 0
    end
    return 0
end

local function SafeItemCooldown(itemID)
    if not itemID then return 0, 0, 0 end
    if C_Container and C_Container.GetItemCooldown then
        local s, d, e = C_Container.GetItemCooldown(itemID)
        return s or 0, d or 0, e or 0
    end
    if GetItemCooldown then
        local s, d, e = GetItemCooldown(itemID)
        return s or 0, d or 0, e or 0
    end
    return 0, 0, 0
end

local function IsQuestCompleted(questID)
    if not questID or questID <= 0 then return false end
    if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
        local ok, done = pcall(C_QuestLog.IsQuestFlaggedCompleted, questID)
        if ok and done == true then return true end
    end
    return false
end

local function IsOnQuest(questID, activeQuestMap)
    if not questID or questID <= 0 then return false end
    if activeQuestMap and activeQuestMap[questID] then
        return true
    end
    if C_QuestLog and C_QuestLog.IsOnQuest then
        local ok, on = pcall(C_QuestLog.IsOnQuest, questID)
        if ok and on == true then return true end
    end
    return false
end

local function ParseItemIDFromLink(link)
    if type(link) ~= "string" or IsSecret(link) then return nil end
    local id = link:match("item:(%d+)")
    return id and tonumber(id) or nil
end

local function IsKeeperItem(itemID, itemName)
    if itemID and KEEPER_ITEM_IDS[itemID] then
        return true
    end
    if type(itemName) == "string" and itemName ~= "" then
        for _, pat in ipairs(KEEPER_NAME_PATTERNS) do
            if itemName:find(pat, 1, true) then
                return true
            end
        end
    end
    return false
end

-------------------------------------------------------------------------------
--  Optional QuestieDB Bridge (100% nil-guarded & pcall-isolated)
-------------------------------------------------------------------------------
local cachedQuestieDB
local checkedQuestie = false

local function GetQuestieDB()
    if checkedQuestie then
        return cachedQuestieDB
    end
    if QuestieLoader and QuestieLoader.ImportModule then
        local ok, qdb = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieDB")
        if ok and type(qdb) == "table" and type(qdb.QueryItemSingle) == "function" then
            cachedQuestieDB = qdb
            checkedQuestie = true
            return cachedQuestieDB
        end
    end
    -- Don't latch nil too early before login finishes
    if IsLoggedIn and IsLoggedIn() then
        checkedQuestie = true
    end
    return nil
end

local function QueryQuestieForItem(itemID)
    local qdb = GetQuestieDB()
    if not qdb or not itemID then
        return nil, nil
    end
    local okStart, startQuest = pcall(qdb.QueryItemSingle, itemID, "startQuest")
    local okRel, related = pcall(qdb.QueryItemSingle, itemID, "relatedQuests")
    local startID = (okStart and type(startQuest) == "number" and startQuest > 0) and startQuest or nil
    local relList = (okRel and type(related) == "table" and #related > 0) and related or nil
    return startID, relList
end

local function GetQuestieQuestName(questID)
    local qdb = GetQuestieDB()
    if not (qdb and type(qdb.QueryQuestSingle) == "function" and questID) then
        return nil
    end
    local ok, name = pcall(qdb.QueryQuestSingle, questID, "name")
    if ok and type(name) == "string" and name ~= "" then
        return name
    end
    return nil
end

-------------------------------------------------------------------------------
--  Quest Log & Bag Scanner (Builds live index for BOTH Bar & Tooltip)
-------------------------------------------------------------------------------
function QuestBar:DB()
    return ns:GetModuleDB("QuestBar")
end

function QuestBar:GetCharMemory()
    local db = self:DB()
    if type(db.itemQuestMemory) ~= "table" then
        db.itemQuestMemory = {}
    end
    local charKey = GetCharKey()
    if type(db.itemQuestMemory[charKey]) ~= "table" then
        db.itemQuestMemory[charKey] = {}
    end
    return db.itemQuestMemory[charKey]
end

function QuestBar:PruneMemory(mem)
    local count = 0
    for _ in pairs(mem) do count = count + 1 end
    if count <= MAX_MEMORY_PER_CHAR then return end
    local list = {}
    for id, info in pairs(mem) do
        list[#list + 1] = { id = id, seenAt = (type(info) == "table" and info.seenAt) or 0 }
    end
    table.sort(list, function(a, b) return a.seenAt < b.seenAt end)
    for i = 1, count - MAX_MEMORY_PER_CHAR do
        mem[list[i].id] = nil
    end
end

function QuestBar:ScanAll()
    local db = self:DB()
    local activeQuestMap = {}     -- [questID] = title
    local specialItemMap = {}     -- [itemID] = { questID, title, icon, link, order }
    local specialOrdered = {}     -- ordered list of itemIDs from quest log special items
    local objectiveEntries = {}   -- { { questID, title, text }, ... }
    local bagQuestItems = {}      -- [itemID] = info table
    local bagItemOrder = {}       -- stable bag/slot scan order of itemIDs

    -- 1. Walk quest log entries (C_QuestLog 12.x + Classic fallback)
    local numEntries = 0
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries then
        numEntries = C_QuestLog.GetNumQuestLogEntries() or 0
    elseif GetNumQuestLogEntries then
        numEntries = GetNumQuestLogEntries() or 0
    end

    for i = 1, numEntries do
        local questID, title, isHeader
        if C_QuestLog and C_QuestLog.GetInfo then
            local info = C_QuestLog.GetInfo(i)
            if info then
                questID = info.questID
                title = info.title
                isHeader = info.isHeader
            end
        elseif GetQuestLogTitle then
            local t, _, _, h, _, _, _, qid = GetQuestLogTitle(i)
            title, isHeader, questID = t, h, qid
        end

        if type(questID) == "number" and not IsSecret(questID) and questID > 0 and not isHeader then
            local safeTitle = (type(title) == "string" and not IsSecret(title) and title ~= "") and title or ("Quest #" .. tostring(questID))
            activeQuestMap[questID] = safeTitle

            -- Linked special quest item
            if GetQuestLogSpecialItemInfo then
                local okSp, link, icon = pcall(GetQuestLogSpecialItemInfo, i)
                local itemID = okSp and ParseItemIDFromLink(link) or nil
                if itemID and not specialItemMap[itemID] then
                    specialItemMap[itemID] = {
                        questID = questID,
                        title = activeQuestMap[questID],
                        icon = icon,
                        link = link,
                    }
                    specialOrdered[#specialOrdered + 1] = itemID
                end
            end

            -- Quest objectives for name-matching bag quest items
            if C_QuestLog and C_QuestLog.GetQuestObjectives then
                local ok, objs = pcall(C_QuestLog.GetQuestObjectives, questID)
                if ok and type(objs) == "table" then
                    for _, obj in ipairs(objs) do
                        local txt = obj and obj.text
                        if type(txt) == "string" and txt ~= "" and not IsSecret(txt) then
                            objectiveEntries[#objectiveEntries + 1] = {
                                questID = questID,
                                title = activeQuestMap[questID],
                                text = txt,
                            }
                        end
                    end
                end
            end
        end
    end

    -- 2. Scan bags (0..NUM_BAG_SLOTS) for all quest items
    local maxBag = NUM_BAG_SLOTS or 4
    if C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemInfo then
        for bag = 0, maxBag do
            local numSlots = C_Container.GetContainerNumSlots(bag) or 0
            for slot = 1, numSlots do
                local info = C_Container.GetContainerItemInfo(bag, slot)
                local itemID = info and info.itemID
                if type(itemID) == "number" and not IsSecret(itemID) then
                    local isQuestItem = false
                    local starterQuestID = nil
                    local isStarterActive = false
                    if C_Container.GetContainerItemQuestInfo then
                        local okQ, qi, qidFallback, activeFallback = pcall(C_Container.GetContainerItemQuestInfo, bag, slot)
                        if okQ then
                            if type(qi) == "table" then
                                if qi.isQuestItem then isQuestItem = true end
                                if type(qi.questID) == "number" and not IsSecret(qi.questID) and qi.questID > 0 then
                                    starterQuestID = qi.questID
                                    isStarterActive = qi.isActive == true
                                    isQuestItem = true
                                end
                            elseif qi == true then
                                isQuestItem = true
                                if type(qidFallback) == "number" and not IsSecret(qidFallback) and qidFallback > 0 then
                                    starterQuestID = qidFallback
                                    isStarterActive = activeFallback == true
                                end
                            end
                        end
                    end

                    local classID = SafeItemClassID(itemID)
                    if classID == QUEST_CLASS_ID then
                        isQuestItem = true
                    end

                    local isSpecial = (specialItemMap[itemID] ~= nil)
                    if isQuestItem or isSpecial then
                        local existing = bagQuestItems[itemID]
                        if not existing then
                            local name = SafeItemName(itemID) or (info.itemName and not IsSecret(info.itemName) and info.itemName) or nil
                            local hasSpell = SafeItemSpell(itemID) ~= nil
                            bagQuestItems[itemID] = {
                                itemID = itemID,
                                bag = bag,
                                slot = slot,
                                count = info.stackCount or 1,
                                icon = info.iconFileID or SafeItemIcon(itemID),
                                link = info.hyperlink,
                                name = name,
                                isQuestItem = isQuestItem,
                                isSpecial = isSpecial,
                                starterQuestID = starterQuestID,
                                isStarterActive = isStarterActive,
                                hasSpell = hasSpell,
                                classID = classID,
                            }
                            bagItemOrder[#bagItemOrder + 1] = itemID
                        else
                            existing.count = (existing.count or 0) + (info.stackCount or 1)
                            if starterQuestID and not existing.starterQuestID then
                                existing.starterQuestID = starterQuestID
                                existing.isStarterActive = isStarterActive
                            end
                        end
                    end
                end
            end
        end
    end

    -- 3. Match bag quest items to active quests & update local memory
    local activeMatches = {} -- [itemID] = { questID, title }
    local mem = self:GetCharMemory()
    local now = time()

    for itemID, bInfo in pairs(bagQuestItems) do
        local matchedQID, matchedTitle

        -- Direct match via special quest item
        local sp = specialItemMap[itemID]
        if sp then
            matchedQID, matchedTitle = sp.questID, sp.title
        end

        -- Direct match via active starter questID
        if not matchedQID and bInfo.starterQuestID and IsOnQuest(bInfo.starterQuestID, activeQuestMap) then
            matchedQID = bInfo.starterQuestID
            matchedTitle = activeQuestMap[bInfo.starterQuestID] or ("Quest #" .. tostring(bInfo.starterQuestID))
        end

        -- Match via QuestieDB if installed
        if not matchedQID then
            local qStart, qRel = QueryQuestieForItem(itemID)
            if qStart and IsOnQuest(qStart, activeQuestMap) then
                matchedQID = qStart
                matchedTitle = activeQuestMap[qStart] or GetQuestieQuestName(qStart)
            elseif qRel then
                for _, qid in ipairs(qRel) do
                    if IsOnQuest(qid, activeQuestMap) then
                        matchedQID = qid
                        matchedTitle = activeQuestMap[qid] or GetQuestieQuestName(qid)
                        break
                    end
                end
            end
        end

        -- Match via objective text containing item name (e.g. "收集 狼肉: 2/8")
        if not matchedQID and type(bInfo.name) == "string" and #bInfo.name >= 2 then
            for _, obj in ipairs(objectiveEntries) do
                if obj.text:find(bInfo.name, 1, true) then
                    matchedQID = obj.questID
                    matchedTitle = obj.title
                    break
                end
            end
        end

        if matchedQID then
            activeMatches[itemID] = { questID = matchedQID, title = matchedTitle }
            mem[itemID] = { questID = matchedQID, title = matchedTitle, seenAt = now }
        end
    end

    self:PruneMemory(mem)

    -- 4. Build ordered list of clickable items for the Quick Quest Item Bar
    local barItems = {}
    local addedToBar = {}
    local ignored = db.ignoredItems or {}

    local function TryAddBarItem(itemID, isStarter)
        if not itemID or addedToBar[itemID] or ignored[itemID] then
            return
        end
        if #barItems >= MAX_BUTTONS then
            return
        end
        local bInfo = bagQuestItems[itemID]
        local sp = specialItemMap[itemID]
        local count = (bInfo and bInfo.count) or SafeItemCount(itemID)
        if count <= 0 and not sp then
            return
        end
        addedToBar[itemID] = true
        barItems[#barItems + 1] = {
            itemID = itemID,
            icon = (bInfo and bInfo.icon) or (sp and sp.icon) or SafeItemIcon(itemID) or 134400,
            count = count,
            isStarter = isStarter == true,
            isSpecial = sp ~= nil,
            name = (bInfo and bInfo.name) or SafeItemName(itemID),
            questTitle = (sp and sp.title) or (activeMatches[itemID] and activeMatches[itemID].title),
        }
    end

    -- Priority A: Quest Log linked special items
    for _, itemID in ipairs(specialOrdered) do
        TryAddBarItem(itemID, false)
    end

    -- Priority B: Unaccepted quest starters in bags
    if db.includeQuestStarters ~= false then
        for _, itemID in ipairs(bagItemOrder) do
            local bInfo = bagQuestItems[itemID]
            if bInfo and bInfo.starterQuestID
                and not bInfo.isStarterActive
                and not IsOnQuest(bInfo.starterQuestID, activeQuestMap)
                and not IsQuestCompleted(bInfo.starterQuestID) then
                TryAddBarItem(itemID, true)
            end
        end
    end

    -- Priority C: All usable quest items in bags not linked by Blizzard tracker
    if db.includeBagUsableQuest ~= false then
        for _, itemID in ipairs(bagItemOrder) do
            local bInfo = bagQuestItems[itemID]
            if bInfo and bInfo.hasSpell then
                -- Skip starter items whose quest is already completed
                local skipCompletedStarter = bInfo.starterQuestID and IsQuestCompleted(bInfo.starterQuestID)
                if not skipCompletedStarter then
                    TryAddBarItem(itemID, false)
                end
            end
        end
    end

    self._activeQuestMap = activeQuestMap
    self._bagQuestItems = bagQuestItems
    self._activeMatches = activeMatches
    self._barItems = barItems
end

-------------------------------------------------------------------------------
--  Three-Tier Obsolete Quest Item Classifier (Tooltip Only, Never Auto-Deletes)
-------------------------------------------------------------------------------
function QuestBar:ClassifyBagQuestItem(itemID)
    local bInfo = self._bagQuestItems and self._bagQuestItems[itemID]
    if not bInfo then
        return nil, nil
    end

    local activeQuestMap = self._activeQuestMap or {}
    local activeMatch = self._activeMatches and self._activeMatches[itemID]

    -- Active quest match -> green confirmation
    if activeMatch then
        return "active", activeMatch.title
    end

    -- Tier 1A: Blizzard native starter questID
    if bInfo.starterQuestID then
        if IsQuestCompleted(bInfo.starterQuestID) then
            return "completed", GetQuestieQuestName(bInfo.starterQuestID)
        end
        if not bInfo.isStarterActive and not IsOnQuest(bInfo.starterQuestID, activeQuestMap) then
            return "starter", nil
        end
    end

    -- Tier 1B: QuestieDB exact database lookup (when Questie is installed)
    local qStart, qRel = QueryQuestieForItem(itemID)
    if qStart then
        if IsQuestCompleted(qStart) then
            return "completed", GetQuestieQuestName(qStart)
        end
        if not IsOnQuest(qStart, activeQuestMap) then
            return "starter", nil
        end
    end

    if qRel and #qRel > 0 then
        local allCompleted = true
        local firstName = nil
        for _, qid in ipairs(qRel) do
            if not firstName then
                firstName = GetQuestieQuestName(qid)
            end
            if IsOnQuest(qid, activeQuestMap) then
                return "active", activeQuestMap[qid] or GetQuestieQuestName(qid)
            end
            if not IsQuestCompleted(qid) then
                allCompleted = false
            end
        end
        if allCompleted and not IsKeeperItem(itemID, bInfo.name) then
            return "completed", firstName
        end
    end

    -- Tier 1C: Local memory (previously matched an active quest on this character, now gone)
    local mem = self:GetCharMemory()
    local prev = mem and mem[itemID]
    if type(prev) == "table" and prev.questID and not IsOnQuest(prev.questID, activeQuestMap) then
        if IsQuestCompleted(prev.questID) then
            return "completed", prev.title
        end
        if not IsKeeperItem(itemID, bInfo.name) then
            return "abandoned", prev.title
        end
    end

    -- Tier 3: Conservative fallback hint (skip keys / attunements / permanent keepers)
    if bInfo.isQuestItem and not IsKeeperItem(itemID, bInfo.name) then
        return "orphan", nil
    end

    return nil, nil
end

function QuestBar:RegisterTooltipHook()
    if self._tooltipHooked then
        return
    end
    if not (TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall
        and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item) then
        return
    end
    self._tooltipHooked = true

    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
        local db = QuestBar:DB()
        if not db.enabled or db.tooltipEnabled == false then
            return
        end
        if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then
            return
        end

        local itemID = data and data.id
        if type(itemID) ~= "number" or IsSecret(itemID) then
            if tooltip.GetItem then
                local _, link = tooltip:GetItem()
                itemID = ParseItemIDFromLink(link)
            end
        end
        if not itemID then
            return
        end

        local status, detail = QuestBar:ClassifyBagQuestItem(itemID)
        if not status then
            return
        end

        if status == "active" then
            if db.showTooltipActive ~= false then
                tooltip:AddLine(L.QB_TT_ACTIVE:format(detail or "?"), 0.25, 0.92, 0.55, true)
            end
        elseif status == "starter" then
            tooltip:AddLine(L.QB_TT_STARTER, 0.35, 0.78, 1.00, true)
        elseif status == "completed" then
            if detail and detail ~= "" then
                tooltip:AddLine(L.QB_TT_COMPLETED_NAMED:format(detail), 1.00, 0.35, 0.35, true)
            else
                tooltip:AddLine(L.QB_TT_COMPLETED, 1.00, 0.35, 0.35, true)
            end
        elseif status == "abandoned" then
            tooltip:AddLine(L.QB_TT_ABANDONED:format(detail or "?"), 1.00, 0.55, 0.25, true)
        elseif status == "orphan" then
            tooltip:AddLine(L.QB_TT_ORPHAN, 1.00, 0.84, 0.28, true)
        end
    end)
end

-------------------------------------------------------------------------------
--  Combat-Safe Action Bar Frame & Buttons
-------------------------------------------------------------------------------
local function CreateBorder(frame, r, g, b, a)
    local borders = {}
    local function MakeEdge(p1, p2, w, h)
        local t = frame:CreateTexture(nil, "BORDER")
        t:SetColorTexture(r, g, b, a)
        t:SetPoint(p1)
        t:SetPoint(p2)
        if w then t:SetWidth(w) end
        if h then t:SetHeight(h) end
        return t
    end
    borders.top = MakeEdge("TOPLEFT", "TOPRIGHT", nil, 1)
    borders.bottom = MakeEdge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 1)
    borders.left = MakeEdge("TOPLEFT", "BOTTOMLEFT", 1, nil)
    borders.right = MakeEdge("TOPRIGHT", "BOTTOMRIGHT", 1, nil)

    function borders:SetColor(nr, ng, nb, na)
        self.top:SetColorTexture(nr, ng, nb, na)
        self.bottom:SetColorTexture(nr, ng, nb, na)
        self.left:SetColorTexture(nr, ng, nb, na)
        self.right:SetColorTexture(nr, ng, nb, na)
    end

    function borders:SetShown(shown)
        self.top:SetShown(shown)
        self.bottom:SetShown(shown)
        self.left:SetShown(shown)
        self.right:SetShown(shown)
    end

    return borders
end

function QuestBar:ApplyPosition()
    if not self.frame or (InCombatLockdown and InCombatLockdown()) then
        self._pendingPos = true
        return
    end
    self._pendingPos = nil
    local db = self:DB()
    self.frame:ClearAllPoints()
    if db.pos and db.pos.point then
        self.frame:SetPoint(
            db.pos.point,
            UIParent,
            db.pos.relPoint or db.pos.point,
            db.pos.x or 0,
            db.pos.y or 0
        )
    else
        self.frame:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 190)
    end
end

function QuestBar:SavePosition(point, relPoint, x, y)
    local db = self:DB()
    db.pos = {
        point = point,
        relPoint = relPoint or point,
        x = math.floor((x or 0) + 0.5),
        y = math.floor((y or 0) + 0.5),
    }
    self:ApplyPosition()
end

function QuestBar:ResetPosition()
    local db = self:DB()
    db.pos = nil
    self:ApplyPosition()
end

function QuestBar:UpdateHoverAlpha()
    if not self.frame then
        return
    end
    local db = self:DB()
    if self._isHovered then
        self.frame:SetAlpha(1.0)
    else
        self.frame:SetAlpha(db.barAlpha or 0.95)
    end
end

function QuestBar:CheckMouseLeave()
    if not self.frame then
        return
    end
    if self.frame:IsMouseOver() then
        return
    end
    self._isHovered = false
    self:UpdateHoverAlpha()
end

function QuestBar:CreateBarFrame()
    if self.frame then
        return self.frame
    end

    local bar = CreateFrame("Frame", "XYToolsQuestBarFrame", UIParent)
    bar:SetFrameStrata("MEDIUM")
    bar:SetFrameLevel(12)
    bar:SetClampedToScreen(true)
    bar:EnableMouse(true)
    bar:SetMovable(true)

    bar.bg = bar:CreateTexture(nil, "BACKGROUND")
    bar.bg:SetAllPoints()
    bar.borders = CreateBorder(bar, 1, 1, 1, 0.14)

    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function(f)
        if IsShiftKeyDown() and not (InCombatLockdown and InCombatLockdown()) then
            f:StartMoving()
        end
    end)
    bar:SetScript("OnDragStop", function(f)
        f:StopMovingOrSizing()
        local point, _, relPoint, x, y = f:GetPoint(1)
        if point then
            QuestBar:SavePosition(point, relPoint, x, y)
        end
    end)

    bar:SetScript("OnEnter", function()
        QuestBar._isHovered = true
        QuestBar:UpdateHoverAlpha()
    end)
    bar:SetScript("OnLeave", function()
        if C_Timer and C_Timer.After then
            C_Timer.After(0.05, function() QuestBar:CheckMouseLeave() end)
        else
            QuestBar:CheckMouseLeave()
        end
    end)

    self.frame = bar
    self.buttons = {}

    for i = 1, MAX_BUTTONS do
        local btn = CreateFrame("Button", "XYToolsQuestBarButton" .. i, bar, "SecureActionButtonTemplate")
        btn:RegisterForClicks("AnyUp")
        btn:SetAttribute("type1", "item")
        btn:Hide()

        btn.bg = btn:CreateTexture(nil, "BACKGROUND")
        btn.bg:SetAllPoints()
        btn.bg:SetColorTexture(0.03, 0.04, 0.05, 0.90)

        btn.icon = btn:CreateTexture(nil, "ARTWORK")
        btn.icon:SetPoint("TOPLEFT", btn, "TOPLEFT", 1, -1)
        btn.icon:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
        btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        btn.cooldown = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
        btn.cooldown:SetAllPoints(btn.icon)
        btn.cooldown:SetDrawEdge(false)

        btn.borders = CreateBorder(btn, 1, 1, 1, 0.20)

        btn.count = btn:CreateFontString(nil, "OVERLAY")
        btn.count:SetFont(STANDARD_TEXT_FONT, 11, "OUTLINE")
        btn.count:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
        btn.count:SetJustifyH("RIGHT")

        btn.badge = btn:CreateFontString(nil, "OVERLAY")
        btn.badge:SetFont(STANDARD_TEXT_FONT, 13, "OUTLINE")
        btn.badge:SetPoint("TOPLEFT", btn, "TOPLEFT", 2, -1)
        btn.badge:SetText("!")
        btn.badge:SetTextColor(1.00, 0.85, 0.15, 1.0)
        btn.badge:Hide()

        btn:SetScript("OnEnter", function(b)
            QuestBar._isHovered = true
            QuestBar:UpdateHoverAlpha()
            local pal = QuestBar:GetPalette()
            b.borders:SetColor(pal.accentR, pal.accentG, pal.accentB, 1.0)
            if GameTooltip and b._itemID then
                GameTooltip:SetOwner(b, "ANCHOR_TOP", 0, 6)
                GameTooltip:SetItemByID(b._itemID)
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(L.QB_TIP_HIDE_HINT, 0.65, 0.80, 0.75)
                GameTooltip:Show()
            end
        end)

        btn:SetScript("OnLeave", function(b)
            QuestBar:PaintButtonBorder(b)
            if GameTooltip then
                GameTooltip:Hide()
            end
            if C_Timer and C_Timer.After then
                C_Timer.After(0.05, function() QuestBar:CheckMouseLeave() end)
            else
                QuestBar:CheckMouseLeave()
            end
        end)

        btn:SetScript("PostClick", function(b, mouseBtn)
            if mouseBtn == "RightButton" and IsShiftKeyDown() and b._itemID then
                if InCombatLockdown and InCombatLockdown() then
                    return
                end
                local db = QuestBar:DB()
                if type(db.ignoredItems) ~= "table" then
                    db.ignoredItems = {}
                end
                db.ignoredItems[b._itemID] = true
                ns:Print(L.QB_MSG_IGNORED:format(b._itemName or ("#" .. tostring(b._itemID))))
                QuestBar:Refresh()
            end
        end)

        self.buttons[i] = btn
    end

    self:ApplyPosition()
    return bar
end

function QuestBar:GetPalette()
    local db = self:DB()
    if db.useEUITheme ~= false then
        return ns:GetThemePalette()
    end
    return {
        panelR = 0.04, panelG = 0.055, panelB = 0.065, panelA = 0.78,
        accentR = 0.05, accentG = 0.82, accentB = 0.62,
        fontPath = STANDARD_TEXT_FONT, fontFlags = "OUTLINE",
    }
end

function QuestBar:PaintButtonBorder(btn)
    if btn._isStarter then
        btn.borders:SetColor(1.00, 0.82, 0.15, 0.85)
    elseif btn._isSpecial then
        local pal = self:GetPalette()
        btn.borders:SetColor(pal.accentR, pal.accentG, pal.accentB, 0.55)
    else
        btn.borders:SetColor(1, 1, 1, 0.22)
    end
end

function QuestBar:UpdateCooldownsAndCounts()
    if not self.buttons then return end
    for i = 1, MAX_BUTTONS do
        local btn = self.buttons[i]
        if btn and btn:IsShown() and btn._itemID then
            local s, d, e = SafeItemCooldown(btn._itemID)
            if s > 0 and d > 0 and e == 1 then
                btn.cooldown:SetCooldown(s, d)
            else
                btn.cooldown:Clear()
            end
            local cnt = SafeItemCount(btn._itemID)
            if cnt > 1 then
                btn.count:SetText(tostring(cnt))
                btn.count:Show()
            else
                btn.count:SetText("")
                btn.count:Hide()
            end
        end
    end
end

function QuestBar:UpdateBar()
    if not self.frame then
        self:CreateBarFrame()
    end
    if InCombatLockdown and InCombatLockdown() then
        self._pendingBarUpdate = true
        self:UpdateCooldownsAndCounts()
        return
    end
    self._pendingBarUpdate = nil

    local db = self:DB()
    if not db.enabled or db.barEnabled == false then
        self.frame:Hide()
        return
    end

    local items = self._barItems or {}
    local count = #items
    local size = db.buttonSize or 36
    local spacing = db.buttonSpacing or 4
    local pad = db.showBarBg ~= false and (db.barPadding or 4) or 0
    local perRow = math.max(1, math.min(MAX_BUTTONS, db.perRow or 6))
    local isVertical = (db.orientation == "vertical")
    local pal = self:GetPalette()

    if count == 0 then
        for i = 1, MAX_BUTTONS do
            self.buttons[i]:Hide()
        end
        self.frame:SetSize(size + pad * 2, size + pad * 2)
        if db.hideWhenEmpty ~= false then
            self.frame:Hide()
        else
            if db.showBarBg ~= false then
                self.frame.bg:SetColorTexture(pal.panelR, pal.panelG, pal.panelB, db.bgAlpha or 0.68)
                self.frame.bg:Show()
                self.frame.borders:SetShown(true)
            else
                self.frame.bg:Hide()
                self.frame.borders:SetShown(false)
            end
            self:UpdateHoverAlpha()
            self.frame:Show()
        end
        return
    end

    if db.showBarBg ~= false then
        self.frame.bg:SetColorTexture(pal.panelR, pal.panelG, pal.panelB, db.bgAlpha or 0.68)
        self.frame.bg:Show()
        self.frame.borders:SetColor(1, 1, 1, 0.14)
        self.frame.borders:SetShown(true)
    else
        self.frame.bg:Hide()
        self.frame.borders:SetShown(false)
    end

    local cols, rows
    if isVertical then
        rows = math.min(count, perRow)
        cols = math.ceil(count / perRow)
    else
        cols = math.min(count, perRow)
        rows = math.ceil(count / perRow)
    end

    for i = 1, MAX_BUTTONS do
        local btn = self.buttons[i]
        local item = items[i]
        if item then
            local idx0 = i - 1
            local col, row
            if isVertical then
                row = idx0 % perRow
                col = math.floor(idx0 / perRow)
            else
                col = idx0 % perRow
                row = math.floor(idx0 / perRow)
            end

            local x = pad + col * (size + spacing)
            local y = -(pad + row * (size + spacing))

            btn:SetSize(size, size)
            btn:ClearAllPoints()
            btn:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, y)
            btn:SetAttribute("item1", "item:" .. tostring(item.itemID))

            btn._itemID = item.itemID
            btn._itemName = item.name
            btn._isStarter = item.isStarter
            btn._isSpecial = item.isSpecial

            btn.icon:SetTexture(item.icon)
            btn.count:SetFont(pal.fontPath, math.max(10, math.floor(size * 0.30)), "OUTLINE")
            btn.badge:SetFont(pal.fontPath, math.max(11, math.floor(size * 0.36)), "OUTLINE")
            btn.badge:SetShown(item.isStarter == true)
            self:PaintButtonBorder(btn)
            btn:Show()
        else
            btn._itemID = nil
            btn:SetAttribute("item1", nil)
            btn:Hide()
        end
    end

    local totalW = cols * size + (cols - 1) * spacing + pad * 2
    local totalH = rows * size + (rows - 1) * spacing + pad * 2
    self.frame:SetSize(totalW, totalH)

    self:UpdateCooldownsAndCounts()
    self:UpdateHoverAlpha()
    self.frame:Show()
end

function QuestBar:Refresh()
    self:ScanAll()
    self:UpdateBar()
end

function QuestBar:QueueRefresh()
    if self._refreshQueued then
        return
    end
    self._refreshQueued = true
    if C_Timer and C_Timer.After then
        C_Timer.After(0.15, function()
            QuestBar._refreshQueued = false
            QuestBar:Refresh()
        end)
    else
        self._refreshQueued = false
        self:Refresh()
    end
end

function QuestBar:ClearIgnoredItems()
    local db = self:DB()
    local count = 0
    if type(db.ignoredItems) == "table" then
        for _ in pairs(db.ignoredItems) do count = count + 1 end
    end
    db.ignoredItems = {}
    ns:Print(L.QB_MSG_IGNORED_CLEARED:format(count))
    self:Refresh()
end

-------------------------------------------------------------------------------
--  Lifecycle & EUI Hooks
-------------------------------------------------------------------------------
function QuestBar:OnEnable()
    self:CreateBarFrame()
    self:RegisterTooltipHook()
    self:Refresh()

    if C_Timer and C_Timer.After then
        C_Timer.After(0.5, function() QuestBar:Refresh() end)
    end

    if not self.eventFrame then
        local ef = CreateFrame("Frame")
        local events = {
            "BAG_UPDATE_DELAYED",
            "QUEST_LOG_UPDATE",
            "QUEST_WATCH_LIST_CHANGED",
            "QUEST_ACCEPTED",
            "QUEST_REMOVED",
            "PLAYER_ENTERING_WORLD",
            "GET_ITEM_INFO_RECEIVED",
            "BAG_UPDATE_COOLDOWN",
            "SPELL_UPDATE_COOLDOWN",
            "PLAYER_REGEN_ENABLED",
        }
        for _, ev in ipairs(events) do
            pcall(ef.RegisterEvent, ef, ev)
        end
        ef:SetScript("OnEvent", function(_, event)
            if event == "BAG_UPDATE_COOLDOWN" or event == "SPELL_UPDATE_COOLDOWN" then
                QuestBar:UpdateCooldownsAndCounts()
            elseif event == "PLAYER_REGEN_ENABLED" then
                if QuestBar._pendingPos then
                    QuestBar:ApplyPosition()
                end
                if QuestBar._pendingBarUpdate then
                    QuestBar:Refresh()
                end
            else
                QuestBar:QueueRefresh()
            end
        end)
        self.eventFrame = ef
    end
end

function QuestBar:OnSkinUpdate()
    if self.frame then
        self:UpdateBar()
    end
end

function QuestBar:OnReset()
    self:ApplyPosition()
    self:Refresh()
    ns:Print(L.QB_MSG_MODULE_RESET)
end

-------------------------------------------------------------------------------
--  EllesmereUI Unlock Mode Descriptor
-------------------------------------------------------------------------------
function QuestBar:GetUnlockElements()
    local moduleKey = EllesmereUI and EllesmereUI.GetPluginModuleKey
        and EllesmereUI.GetPluginModuleKey(ns.ADDON_NAME, "QuestBar")

    return {
        {
            key = "XYTools_QuestBar",
            label = L.QB_MOVER_LABEL,
            group = L.PLUGIN_LABEL,
            order = 4,
            getFrame = function() return QuestBar.frame end,
            getSize = function()
                if QuestBar.frame then
                    local w, h = QuestBar.frame:GetSize()
                    if w and h and w > 0 and h > 0 then
                        return w, h
                    end
                end
                return 160, 44
            end,
            isHidden = function()
                local d = QuestBar:DB()
                return (not d.enabled) or (d.barEnabled == false)
            end,
            savePos = function(_, point, relPoint, x, y)
                QuestBar:SavePosition(point, relPoint, x, y)
            end,
            loadPos = function()
                return QuestBar:DB().pos
            end,
            clearPos = function()
                QuestBar:ResetPosition()
            end,
            applyPos = function()
                QuestBar:ApplyPosition()
            end,
            elementOptions = moduleKey and {
                module = moduleKey,
                page = L.QB_PAGE_GENERAL,
            } or nil,
        },
    }
end

-------------------------------------------------------------------------------
--  EllesmereUI Settings Panel Pages (Search-Prebuild Safe)
-------------------------------------------------------------------------------
local function BuildGeneralPage(W, parent, y)
    local db = QuestBar:DB()
    local _, h

    _, h = W:SectionHeader(parent, L.QB_SEC_GENERAL, y); y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "toggle",
            text = L.QB_OPT_ENABLE,
            tooltip = L.QB_OPT_ENABLE_TIP,
            getValue = function() return db.enabled == true end,
            setValue = function(v)
                db.enabled = v
                QuestBar:Refresh()
                ns.RefreshPluginPage("QuestBar", false)
            end,
        },
        {
            type = "toggle",
            text = L.QB_OPT_BAR_ENABLE,
            tooltip = L.QB_OPT_BAR_ENABLE_TIP,
            disabled = function() return db.enabled ~= true end,
            disabledTooltip = L.QB_OPT_ENABLE,
            getValue = function() return db.barEnabled ~= false end,
            setValue = function(v)
                db.barEnabled = v
                QuestBar:Refresh()
            end,
        })
    y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "toggle",
            text = L.QB_OPT_BAG_SCAN,
            tooltip = L.QB_OPT_BAG_SCAN_TIP,
            disabled = function() return db.enabled ~= true or db.barEnabled == false end,
            disabledTooltip = L.QB_OPT_BAR_ENABLE,
            getValue = function() return db.includeBagUsableQuest ~= false end,
            setValue = function(v)
                db.includeBagUsableQuest = v
                QuestBar:Refresh()
            end,
        },
        {
            type = "toggle",
            text = L.QB_OPT_STARTERS,
            tooltip = L.QB_OPT_STARTERS_TIP,
            disabled = function() return db.enabled ~= true or db.barEnabled == false end,
            disabledTooltip = L.QB_OPT_BAR_ENABLE,
            getValue = function() return db.includeQuestStarters ~= false end,
            setValue = function(v)
                db.includeQuestStarters = v
                QuestBar:Refresh()
            end,
        })
    y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "toggle",
            text = L.QB_OPT_HIDE_EMPTY,
            tooltip = L.QB_OPT_HIDE_EMPTY_TIP,
            disabled = function() return db.enabled ~= true or db.barEnabled == false end,
            disabledTooltip = L.QB_OPT_BAR_ENABLE,
            getValue = function() return db.hideWhenEmpty ~= false end,
            setValue = function(v)
                db.hideWhenEmpty = v
                QuestBar:Refresh()
            end,
        },
        {
            type = "toggle",
            text = L.OPT_USE_EUI_THEME,
            tooltip = L.OPT_USE_EUI_THEME_TIP,
            getValue = function() return db.useEUITheme ~= false end,
            setValue = function(v)
                db.useEUITheme = v
                QuestBar:UpdateBar()
            end,
        })
    y = y - h

    _, h = W:SectionHeader(parent, L.QB_SEC_TOOLTIP, y); y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "toggle",
            text = L.QB_OPT_TT_ENABLE,
            tooltip = L.QB_OPT_TT_ENABLE_TIP,
            disabled = function() return db.enabled ~= true end,
            disabledTooltip = L.QB_OPT_ENABLE,
            getValue = function() return db.tooltipEnabled ~= false end,
            setValue = function(v)
                db.tooltipEnabled = v
                ns.RefreshPluginPage("QuestBar", false)
            end,
        },
        {
            type = "toggle",
            text = L.QB_OPT_TT_ACTIVE,
            tooltip = L.QB_OPT_TT_ACTIVE_TIP,
            disabled = function() return db.enabled ~= true or db.tooltipEnabled == false end,
            disabledTooltip = L.QB_OPT_TT_ENABLE,
            getValue = function() return db.showTooltipActive ~= false end,
            setValue = function(v)
                db.showTooltipActive = v
            end,
        })
    y = y - h

    _, h = W:SectionHeader(parent, L.QB_SEC_ACTIONS, y); y = y - h

    _, h = W:WideTripleButton(parent,
        L.OPT_OPEN_UNLOCK,
        L.QB_BTN_CLEAR_IGNORED,
        L.QB_BTN_RESET_POS,
        y,
        function()
            if EllesmereUI and EllesmereUI.ToggleUnlockMode then
                EllesmereUI:ToggleUnlockMode()
            end
        end,
        function()
            QuestBar:ClearIgnoredItems()
        end,
        function()
            QuestBar:ResetPosition()
            ns:Print(L.QB_MSG_POS_RESET)
        end)
    y = y - h

    return math.abs(y)
end

local function BuildAppearancePage(W, parent, y)
    local db = QuestBar:DB()
    local _, h

    _, h = W:SectionHeader(parent, L.QB_SEC_LAYOUT, y); y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "dropdown",
            text = L.OPT_ORIENTATION,
            values = {
                horizontal = L.OPT_ORIENTATION_H,
                vertical = L.OPT_ORIENTATION_V,
            },
            order = { "horizontal", "vertical" },
            getValue = function() return db.orientation or "horizontal" end,
            setValue = function(v)
                db.orientation = v
                QuestBar:UpdateBar()
            end,
        },
        {
            type = "slider",
            text = L.QB_OPT_PER_ROW,
            min = 1,
            max = MAX_BUTTONS,
            step = 1,
            getValue = function() return db.perRow or 6 end,
            setValue = function(v)
                db.perRow = v
                QuestBar:UpdateBar()
            end,
        })
    y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "slider",
            text = L.QB_OPT_BTN_SIZE,
            min = 24,
            max = 56,
            step = 2,
            getValue = function() return db.buttonSize or 36 end,
            setValue = function(v)
                db.buttonSize = v
                QuestBar:UpdateBar()
            end,
        },
        {
            type = "slider",
            text = L.OPT_BUTTON_SPACING,
            min = 0,
            max = 12,
            step = 1,
            getValue = function() return db.buttonSpacing or 4 end,
            setValue = function(v)
                db.buttonSpacing = v
                QuestBar:UpdateBar()
            end,
        })
    y = y - h

    _, h = W:SectionHeader(parent, L.QB_SEC_STYLE, y); y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "toggle",
            text = L.OPT_SHOW_BAR_BG,
            tooltip = L.OPT_SHOW_BAR_BG_TIP,
            getValue = function() return db.showBarBg ~= false end,
            setValue = function(v)
                db.showBarBg = v
                QuestBar:UpdateBar()
                ns.RefreshPluginPage("QuestBar", false)
            end,
        },
        {
            type = "slider",
            text = L.OPT_BG_ALPHA,
            min = 0,
            max = 1,
            step = 0.05,
            disabled = function() return db.showBarBg == false end,
            disabledTooltip = L.OPT_SHOW_BAR_BG,
            getValue = function() return db.bgAlpha or 0.68 end,
            setValue = function(v)
                db.bgAlpha = v
                QuestBar:UpdateBar()
            end,
        })
    y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "slider",
            text = L.OPT_BAR_ALPHA,
            tooltip = L.OPT_BAR_ALPHA_TIP,
            min = 0.1,
            max = 1.0,
            step = 0.05,
            getValue = function() return db.barAlpha or 0.95 end,
            setValue = function(v)
                db.barAlpha = v
                QuestBar:UpdateHoverAlpha()
            end,
        },
        { type = "spacer" })
    y = y - h

    return math.abs(y)
end

function QuestBar:GetPluginModuleSpec()
    return {
        key = "QuestBar",
        title = L.QB_TITLE,
        description = L.QB_DESC,
        pages = { L.QB_PAGE_GENERAL, L.QB_PAGE_APPEARANCE },
        buildPage = function(pageName, parent, yOffset)
            local W = EllesmereUI.Widgets
            if pageName == L.QB_PAGE_GENERAL then
                return BuildGeneralPage(W, parent, yOffset)
            elseif pageName == L.QB_PAGE_APPEARANCE then
                return BuildAppearancePage(W, parent, yOffset)
            end
            return 0
        end,
        onReset = function()
            ns:ResetModuleDB("QuestBar")
            ns.RefreshPluginPage("QuestBar", true)
        end,
    }
end

ns:RegisterModule("QuestBar", QuestBar)
