local _, ns = ...

local L = ns.L

local ChatBar = {}

-------------------------------------------------------------------------------
--  Defaults
-------------------------------------------------------------------------------
ChatBar.defaults = {
    enabled = true,
    orientation = "horizontal", -- "horizontal" | "vertical"
    labelStyle = ns.IS_ZH and "zh" or "en", -- "zh" | "en"
    autoHideUnavailable = true,
    showTooltip = true,
    useEUITheme = true,
    showBarBg = true,
    buttonWidth = 28,
    buttonHeight = 22,
    buttonSpacing = 4,
    barPadding = 4,
    fontSize = 12,
    barAlpha = 0.85,
    bgAlpha = 0.65,
    pos = nil, -- { point, relPoint, x, y }
    channels = {
        say = true,
        yell = true,
        party = true,
        raid = true,
        raidWarn = false,
        instance = false,
        guild = true,
        officer = false,
        whisper = false,
        general = true,
        trade = true,
        world = true,
        lfg = true,
        roll = true,
        ready = false,
    },
}

-------------------------------------------------------------------------------
--  Channel Definitions
--  Ordered list; dynamic channels resolve their current /N via GetChannelList()
-------------------------------------------------------------------------------
local CHANNEL_DEFS = {
    {
        key = "say",
        kind = "standard",
        nameKey = "CH_SAY_NAME",
        zh = "说",
        en = "S",
        slash = "/s ",
        chatType = "SAY",
        color = { 1.00, 1.00, 1.00 },
        available = function() return true end,
    },
    {
        key = "yell",
        kind = "standard",
        nameKey = "CH_YELL_NAME",
        zh = "喊",
        en = "Y",
        slash = "/y ",
        chatType = "YELL",
        color = { 1.00, 0.25, 0.25 },
        available = function() return true end,
    },
    {
        key = "party",
        kind = "standard",
        nameKey = "CH_PARTY_NAME",
        zh = "队",
        en = "P",
        slash = "/p ",
        chatType = "PARTY",
        color = { 0.67, 0.67, 1.00 },
        available = function()
            return IsInGroup and IsInGroup() or false
        end,
    },
    {
        key = "raid",
        kind = "standard",
        nameKey = "CH_RAID_NAME",
        zh = "团",
        en = "R",
        slash = "/ra ",
        chatType = "RAID",
        color = { 1.00, 0.50, 0.00 },
        available = function()
            return IsInRaid and IsInRaid() or false
        end,
    },
    {
        key = "raidWarn",
        kind = "standard",
        nameKey = "CH_RAID_WARN_NAME",
        zh = "警",
        en = "RW",
        slash = "/rw ",
        chatType = "RAID_WARNING",
        color = { 1.00, 0.28, 0.00 },
        available = function()
            if not (IsInRaid and IsInRaid()) then
                return false
            end
            return (UnitIsGroupLeader and UnitIsGroupLeader("player"))
                or (UnitIsGroupAssistant and UnitIsGroupAssistant("player"))
                or false
        end,
    },
    {
        key = "instance",
        kind = "standard",
        nameKey = "CH_INSTANCE_NAME",
        zh = "战",
        en = "BG",
        slash = "/bg ",
        chatType = "INSTANCE_CHAT",
        color = { 1.00, 0.55, 0.20 },
        getSlash = function()
            if LE_PARTY_CATEGORY_INSTANCE and IsInGroup and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
                return "/i "
            end
            return "/bg "
        end,
        available = function()
            if LE_PARTY_CATEGORY_INSTANCE and IsInGroup and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
                return true
            end
            if IsInInstance then
                local inInst, instType = IsInInstance()
                if inInst and (instType == "pvp" or instType == "arena") then
                    return true
                end
            end
            return false
        end,
    },
    {
        key = "guild",
        kind = "standard",
        nameKey = "CH_GUILD_NAME",
        zh = "会",
        en = "G",
        slash = "/g ",
        chatType = "GUILD",
        color = { 0.25, 1.00, 0.25 },
        available = function()
            return IsInGuild and IsInGuild() or false
        end,
    },
    {
        key = "officer",
        kind = "standard",
        nameKey = "CH_OFFICER_NAME",
        zh = "官",
        en = "O",
        slash = "/o ",
        chatType = "OFFICER",
        color = { 0.25, 0.78, 0.25 },
        available = function()
            if not (IsInGuild and IsInGuild()) then
                return false
            end
            if C_GuildInfo and C_GuildInfo.IsGuildOfficer then
                return C_GuildInfo.IsGuildOfficer() == true
            end
            return true
        end,
    },
    {
        key = "whisper",
        kind = "standard",
        nameKey = "CH_WHISPER_NAME",
        zh = "密",
        en = "W",
        slash = "/r ",
        chatType = "WHISPER",
        color = { 1.00, 0.50, 1.00 },
        available = function() return true end,
    },
    -- Dynamic numbered channels (resolved via GetChannelList by name keywords)
    {
        key = "general",
        kind = "dynamic",
        nameKey = "CH_GENERAL_NAME",
        zh = "综",
        en = "1",
        patterns = { "综合", "綜合", "General" },
        color = { 1.00, 0.75, 0.75 },
    },
    {
        key = "trade",
        kind = "dynamic",
        nameKey = "CH_TRADE_NAME",
        zh = "交",
        en = "2",
        patterns = { "交易", "Trade" },
        color = { 1.00, 0.82, 0.50 },
    },
    {
        key = "world",
        kind = "dynamic",
        nameKey = "CH_WORLD_NAME",
        zh = "世",
        en = "W",
        patterns = { "大脚世界频道", "大腳世界頻道", "世界频道", "世界頻道", "世界", "World", "world" },
        color = { 0.40, 0.80, 1.00 },
    },
    {
        key = "lfg",
        kind = "dynamic",
        nameKey = "CH_LFG_NAME",
        zh = "组",
        en = "LFG",
        patterns = { "寻求组队", "尋求組隊", "组队", "組隊", "LookingForGroup", "LFG" },
        color = { 1.00, 0.70, 0.30 },
    },
    -- Utility actions
    {
        key = "roll",
        kind = "action",
        nameKey = "CH_ROLL_NAME",
        zh = "掷",
        en = "R!",
        color = { 1.00, 0.84, 0.00 },
        available = function() return true end,
        onAction = function()
            if RandomRoll then
                RandomRoll(1, 100)
            end
        end,
    },
    {
        key = "ready",
        kind = "action",
        nameKey = "CH_READY_NAME",
        zh = "确",
        en = "RC",
        color = { 0.40, 0.93, 0.53 },
        available = function()
            if not ((IsInGroup and IsInGroup()) or (IsInRaid and IsInRaid())) then
                return false
            end
            return (UnitIsGroupLeader and UnitIsGroupLeader("player"))
                or (UnitIsGroupAssistant and UnitIsGroupAssistant("player"))
                or false
        end,
        onAction = function()
            if DoReadyCheck then
                DoReadyCheck()
            end
        end,
    },
}

-------------------------------------------------------------------------------
--  Dynamic Channel Resolver & Safe Chat Opener (12.1 Taint-Safe)
-------------------------------------------------------------------------------
local function FindDynamicChannel(patterns)
    if not GetChannelList then
        return nil, nil
    end
    local list = { GetChannelList() }
    -- GetChannelList returns triples: id, name, disabled, ...
    for _, pat in ipairs(patterns) do
        local lowerPat = pat:lower()
        for i = 1, #list, 3 do
            local id = list[i]
            local name = list[i + 1]
            local disabled = list[i + 2]
            if id and type(name) == "string" and not disabled then
                if name:find(pat, 1, true) or name:lower():find(lowerPat, 1, true) then
                    return id, name
                end
            end
        end
    end
    return nil, nil
end

local function GetChannelColor(def, dynamicId)
    if def.kind == "dynamic" and dynamicId and ChatTypeInfo then
        local info = ChatTypeInfo["CHANNEL" .. tostring(dynamicId)]
        if info and info.r then
            return info.r, info.g, info.b
        end
    elseif def.chatType and ChatTypeInfo then
        local info = ChatTypeInfo[def.chatType]
        if info and info.r then
            return info.r, info.g, info.b
        end
    end
    return def.color[1], def.color[2], def.color[3]
end

local function IsChatRestricted()
    if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then
        return true
    end
    return false
end

local function ReadSafeDraftText()
    local eb
    if ChatFrameUtil and ChatFrameUtil.GetActiveWindow then
        eb = ChatFrameUtil.GetActiveWindow()
    end
    if not eb and DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.editBox then
        local defEB = DEFAULT_CHAT_FRAME.editBox
        if defEB:IsShown() and defEB:HasFocus() then
            eb = defEB
        end
    end
    if not eb then
        return ""
    end
    local text = eb:GetText()
    -- Guard against 12.x secret strings (e.g., BN whisper replies)
    if type(text) ~= "string" then
        return ""
    end
    if issecretvalue and issecretvalue(text) then
        return ""
    end
    -- Strip an existing leading slash command so switching channels keeps the user's draft
    local stripped = text:gsub("^/%S+%s*", "")
    return stripped
end

local function OpenChatPrefix(prefix)
    if IsChatRestricted() then
        ns:Print(L.ERR_LOCKDOWN)
        return
    end
    local draft = ReadSafeDraftText()
    local fullText = prefix .. draft
    if ChatFrameUtil and ChatFrameUtil.OpenChat then
        ChatFrameUtil.OpenChat(fullText, DEFAULT_CHAT_FRAME)
    elseif ChatFrame_OpenChat then
        ChatFrame_OpenChat(fullText, DEFAULT_CHAT_FRAME)
    end
end

-------------------------------------------------------------------------------
--  Frame & Button Construction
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

function ChatBar:DB()
    return ns:GetModuleDB("ChatBar")
end

function ChatBar:ApplyPosition()
    if not self.frame then
        return
    end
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
        self.frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 24, 26)
    end
end

function ChatBar:SavePosition(point, relPoint, x, y)
    local db = self:DB()
    db.pos = {
        point = point,
        relPoint = relPoint or point,
        x = math.floor((x or 0) + 0.5),
        y = math.floor((y or 0) + 0.5),
    }
    self:ApplyPosition()
end

function ChatBar:ResetPosition()
    local db = self:DB()
    db.pos = nil
    self:ApplyPosition()
end

function ChatBar:UpdateHoverAlpha()
    if not self.frame then
        return
    end
    local db = self:DB()
    if self._isHovered then
        self.frame:SetAlpha(1.0)
    else
        self.frame:SetAlpha(db.barAlpha or 0.85)
    end
end

function ChatBar:CheckMouseLeave()
    if not self.frame then
        return
    end
    if self.frame:IsMouseOver() then
        return
    end
    self._isHovered = false
    self:UpdateHoverAlpha()
end

function ChatBar:CreateBarFrame()
    if self.frame then
        return self.frame
    end

    local bar = CreateFrame("Frame", "XYToolsChatBarFrame", UIParent)
    bar:SetFrameStrata("MEDIUM")
    bar:SetFrameLevel(10)
    bar:SetClampedToScreen(true)
    bar:EnableMouse(true)
    bar:SetMovable(true)

    bar.bg = bar:CreateTexture(nil, "BACKGROUND")
    bar.bg:SetAllPoints()
    bar.borders = CreateBorder(bar, 1, 1, 1, 0.14)

    -- Standalone Shift+Drag fallback when EllesmereUI Unlock Mode is not present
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
            ChatBar:SavePosition(point, relPoint, x, y)
        end
    end)

    bar:SetScript("OnEnter", function()
        ChatBar._isHovered = true
        ChatBar:UpdateHoverAlpha()
    end)
    bar:SetScript("OnLeave", function()
        C_Timer.After(0.05, function()
            ChatBar:CheckMouseLeave()
        end)
    end)

    self.frame = bar
    self.buttons = {}

    for _, def in ipairs(CHANNEL_DEFS) do
        local btn = CreateFrame("Button", nil, bar)
        btn.def = def
        btn:RegisterForClicks("LeftButtonUp")

        btn.bg = btn:CreateTexture(nil, "BACKGROUND")
        btn.bg:SetAllPoints()

        btn.accentBar = btn:CreateTexture(nil, "ARTWORK")
        btn.accentBar:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 1, 1)
        btn.accentBar:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
        btn.accentBar:SetHeight(2)

        btn.borders = CreateBorder(btn, 1, 1, 1, 0.12)

        btn.label = btn:CreateFontString(nil, "OVERLAY")
        btn.label:SetPoint("CENTER", btn, "CENTER", 0, 1)
        btn.label:SetJustifyH("CENTER")

        btn:SetScript("OnEnter", function(b)
            ChatBar._isHovered = true
            ChatBar:UpdateHoverAlpha()
            ChatBar:PaintButtonState(b, true)
            ChatBar:ShowButtonTooltip(b)
        end)

        btn:SetScript("OnLeave", function(b)
            ChatBar:PaintButtonState(b, false)
            if GameTooltip then
                GameTooltip:Hide()
            end
            C_Timer.After(0.05, function()
                ChatBar:CheckMouseLeave()
            end)
        end)

        btn:SetScript("OnClick", function(b)
            ChatBar:OnButtonClick(b)
        end)

        self.buttons[def.key] = btn
    end

    self:ApplyPosition()
    return bar
end

function ChatBar:ShowButtonTooltip(btn)
    local db = self:DB()
    if not db.showTooltip or not GameTooltip then
        return
    end
    local def = btn.def
    local r, g, b = GetChannelColor(def, btn._dynamicId)
    GameTooltip:SetOwner(btn, "ANCHOR_TOP", 0, 4)
    GameTooltip:ClearLines()
    GameTooltip:AddLine(L[def.nameKey] or def.key, r, g, b)

    if def.kind == "action" then
        if def.key == "roll" then
            GameTooltip:AddLine(L.TIP_ROLL, 0.85, 0.85, 0.85)
        elseif def.key == "ready" then
            GameTooltip:AddLine(L.TIP_READY, 0.85, 0.85, 0.85)
        end
    elseif def.kind == "dynamic" then
        if btn._dynamicId then
            GameTooltip:AddLine(L.TIP_JOINED_NUM:format(btn._dynamicId, btn._dynamicName or ""), 0.85, 0.85, 0.85)
        else
            GameTooltip:AddLine(L.TIP_UNAVAILABLE, 0.7, 0.4, 0.4)
        end
    else
        local slash = def.getSlash and def.getSlash() or def.slash
        GameTooltip:AddLine(L.TIP_CHANNEL_CMD:format(slash:gsub("%s+$", "")), 0.85, 0.85, 0.85)
        if not btn._available then
            GameTooltip:AddLine(L.TIP_UNAVAILABLE, 0.7, 0.4, 0.4)
        end
    end

    GameTooltip:Show()
end

function ChatBar:OnButtonClick(btn)
    local def = btn.def
    if def.kind == "action" then
        if btn._available and def.onAction then
            def.onAction()
        end
        return
    end

    if def.kind == "dynamic" then
        local id, name = FindDynamicChannel(def.patterns)
        btn._dynamicId = id
        btn._dynamicName = name
        if id then
            OpenChatPrefix("/" .. tostring(id) .. " ")
        else
            ns:Print(L.ERR_CHANNEL_NOT_JOINED:format(L[def.nameKey] or def.key))
        end
        return
    end

    local slash = def.getSlash and def.getSlash() or def.slash
    OpenChatPrefix(slash)
end

function ChatBar:PaintButtonState(btn, hovered)
    local db = self:DB()
    local palette = db.useEUITheme and ns:GetThemePalette() or {
        panelR = 0.04, panelG = 0.055, panelB = 0.065, panelA = 0.8,
        accentR = 0.05, accentG = 0.82, accentB = 0.62,
        fontPath = STANDARD_TEXT_FONT, fontFlags = "OUTLINE",
    }

    local r, g, b = GetChannelColor(btn.def, btn._dynamicId)
    local avail = btn._available == true

    if hovered and avail then
        btn.bg:SetColorTexture(palette.panelR + 0.08, palette.panelG + 0.09, palette.panelB + 0.10, 0.95)
        btn.borders:SetColor(palette.accentR, palette.accentG, palette.accentB, 0.95)
        btn.accentBar:SetColorTexture(r, g, b, 1.0)
        btn.label:SetTextColor(r, g, b, 1.0)
    elseif avail then
        btn.bg:SetColorTexture(palette.panelR + 0.02, palette.panelG + 0.025, palette.panelB + 0.03, 0.88)
        btn.borders:SetColor(1, 1, 1, 0.10)
        btn.accentBar:SetColorTexture(r, g, b, 0.78)
        btn.label:SetTextColor(r, g, b, 0.95)
    else
        btn.bg:SetColorTexture(palette.panelR, palette.panelG, palette.panelB, 0.45)
        btn.borders:SetColor(1, 1, 1, 0.05)
        btn.accentBar:SetColorTexture(r, g, b, 0.22)
        btn.label:SetTextColor(0.55, 0.55, 0.55, 0.55)
    end
end

function ChatBar:Refresh()
    local db = self:DB()
    if not self.frame then
        self:CreateBarFrame()
    end

    if not db.enabled then
        self.frame:Hide()
        return
    end

    local palette = db.useEUITheme and ns:GetThemePalette() or {
        panelR = 0.04, panelG = 0.055, panelB = 0.065, panelA = 0.8,
        accentR = 0.05, accentG = 0.82, accentB = 0.62,
        fontPath = STANDARD_TEXT_FONT, fontFlags = "OUTLINE",
    }

    local bgAlpha = db.bgAlpha or 0.65
    if db.showBarBg then
        self.frame.bg:SetColorTexture(palette.panelR, palette.panelG, palette.panelB, bgAlpha)
        self.frame.bg:Show()
        self.frame.borders:SetColor(1, 1, 1, 0.14)
        self.frame.borders:SetShown(true)
    else
        self.frame.bg:Hide()
        self.frame.borders:SetShown(false)
    end

    local btnW = db.buttonWidth or 28
    local btnH = db.buttonHeight or 22
    local spacing = db.buttonSpacing or 4
    local pad = db.showBarBg and (db.barPadding or 4) or 0
    local fontSize = db.fontSize or 12
    local isVertical = (db.orientation == "vertical")
    local useZh = (db.labelStyle == "zh")

    local visibleButtons = {}

    for _, def in ipairs(CHANNEL_DEFS) do
        local btn = self.buttons[def.key]
        local enabled = db.channels and db.channels[def.key] == true
        local available = false
        local dynId, dynName = nil, nil

        if enabled then
            if def.kind == "dynamic" then
                dynId, dynName = FindDynamicChannel(def.patterns)
                available = (dynId ~= nil)
            else
                available = def.available and def.available() or false
            end
        end

        btn._available = available
        btn._dynamicId = dynId
        btn._dynamicName = dynName

        local shouldShow = enabled and (available or not db.autoHideUnavailable)
        if shouldShow then
            btn:SetSize(btnW, btnH)
            btn.label:SetFont(palette.fontPath, fontSize, palette.fontFlags or "OUTLINE")
            btn.label:SetText(useZh and def.zh or def.en)
            self:PaintButtonState(btn, btn:IsMouseOver())
            btn:Show()
            visibleButtons[#visibleButtons + 1] = btn
        else
            btn:Hide()
        end
    end

    local count = #visibleButtons
    if count == 0 then
        self.frame:SetSize(btnW + pad * 2, btnH + pad * 2)
        self.frame:Hide()
        return
    end

    for i, btn in ipairs(visibleButtons) do
        btn:ClearAllPoints()
        if i == 1 then
            btn:SetPoint("TOPLEFT", self.frame, "TOPLEFT", pad, -pad)
        elseif isVertical then
            btn:SetPoint("TOPLEFT", visibleButtons[i - 1], "BOTTOMLEFT", 0, -spacing)
        else
            btn:SetPoint("TOPLEFT", visibleButtons[i - 1], "TOPRIGHT", spacing, 0)
        end
    end

    local totalW, totalH
    if isVertical then
        totalW = btnW + pad * 2
        totalH = count * btnH + (count - 1) * spacing + pad * 2
    else
        totalW = count * btnW + (count - 1) * spacing + pad * 2
        totalH = btnH + pad * 2
    end

    self.frame:SetSize(totalW, totalH)
    self:UpdateHoverAlpha()
    self.frame:Show()
end

function ChatBar:QueueRefresh()
    if self._refreshQueued then
        return
    end
    self._refreshQueued = true
    if C_Timer and C_Timer.After then
        C_Timer.After(0.1, function()
            ChatBar._refreshQueued = false
            ChatBar:Refresh()
        end)
    else
        self._refreshQueued = false
        self:Refresh()
    end
end

-------------------------------------------------------------------------------
--  Lifecycle & EUI Hooks
-------------------------------------------------------------------------------
function ChatBar:OnEnable()
    self:CreateBarFrame()
    self:Refresh()

    if not self.eventFrame then
        local ef = CreateFrame("Frame")
        local events = {
            "GROUP_ROSTER_UPDATE",
            "PLAYER_GUILD_UPDATE",
            "CHANNEL_UI_UPDATE",
            "CHAT_MSG_CHANNEL_NOTICE",
            "ZONE_CHANGED_NEW_AREA",
            "PLAYER_ENTERING_WORLD",
            "UPDATE_CHAT_COLOR",
        }
        for _, ev in ipairs(events) do
            ef:RegisterEvent(ev)
        end
        ef:SetScript("OnEvent", function()
            ChatBar:QueueRefresh()
        end)
        self.eventFrame = ef
    end
end

function ChatBar:OnSkinUpdate()
    if self.frame then
        self:Refresh()
    end
end

function ChatBar:OnReset()
    self:ApplyPosition()
    self:Refresh()
    ns:Print(L.MSG_MODULE_RESET)
end

-------------------------------------------------------------------------------
--  EllesmereUI Unlock Mode Descriptor
-------------------------------------------------------------------------------
function ChatBar:GetUnlockElements()
    local moduleKey = EllesmereUI and EllesmereUI.GetPluginModuleKey
        and EllesmereUI.GetPluginModuleKey(ns.ADDON_NAME, "ChatBar")

    return {
        {
            key = "XYTools_ChatBar",
            label = L.CHATBAR_MOVER_LABEL,
            group = L.PLUGIN_LABEL,
            order = 1,
            getFrame = function() return ChatBar.frame end,
            getSize = function()
                if ChatBar.frame then
                    return ChatBar.frame:GetSize()
                end
                return 260, 30
            end,
            isHidden = function()
                return not ChatBar:DB().enabled
            end,
            savePos = function(_, point, relPoint, x, y)
                ChatBar:SavePosition(point, relPoint, x, y)
            end,
            loadPos = function()
                return ChatBar:DB().pos
            end,
            clearPos = function()
                ChatBar:ResetPosition()
            end,
            applyPos = function()
                ChatBar:ApplyPosition()
            end,
            elementOptions = moduleKey and {
                module = moduleKey,
                page = L.PAGE_GENERAL,
            } or nil,
        },
    }
end

-------------------------------------------------------------------------------
--  EllesmereUI Settings Panel Pages (Search-Prebuild Safe)
-------------------------------------------------------------------------------
local function BuildGeneralPage(W, parent, y)
    local db = ChatBar:DB()
    local _, h

    _, h = W:SectionHeader(parent, L.SEC_GENERAL, y); y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "toggle",
            text = L.OPT_ENABLE,
            tooltip = L.OPT_ENABLE_TIP,
            getValue = function() return db.enabled == true end,
            setValue = function(v)
                db.enabled = v
                ChatBar:Refresh()
            end,
        },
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
                ChatBar:Refresh()
            end,
        })
    y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "dropdown",
            text = L.OPT_LABEL_STYLE,
            values = {
                zh = L.OPT_LABEL_STYLE_CN,
                en = L.OPT_LABEL_STYLE_EN,
            },
            order = { "zh", "en" },
            getValue = function() return db.labelStyle or "zh" end,
            setValue = function(v)
                db.labelStyle = v
                ChatBar:Refresh()
            end,
        },
        {
            type = "toggle",
            text = L.OPT_AUTO_HIDE_UNAVAIL,
            tooltip = L.OPT_AUTO_HIDE_UNAVAIL_TIP,
            getValue = function() return db.autoHideUnavailable == true end,
            setValue = function(v)
                db.autoHideUnavailable = v
                ChatBar:Refresh()
            end,
        })
    y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "toggle",
            text = L.OPT_SHOW_TOOLTIP,
            tooltip = L.OPT_SHOW_TOOLTIP_TIP,
            getValue = function() return db.showTooltip ~= false end,
            setValue = function(v)
                db.showTooltip = v
            end,
        },
        {
            type = "toggle",
            text = L.OPT_USE_EUI_THEME,
            tooltip = L.OPT_USE_EUI_THEME_TIP,
            getValue = function() return db.useEUITheme ~= false end,
            setValue = function(v)
                db.useEUITheme = v
                ChatBar:Refresh()
            end,
        })
    y = y - h

    _, h = W:SectionHeader(parent, L.SEC_BEHAVIOR, y); y = y - h

    _, h = W:WideDualButton(parent,
        L.OPT_OPEN_UNLOCK,
        L.OPT_RESET_POS,
        y,
        function()
            if EllesmereUI and EllesmereUI.ToggleUnlockMode then
                EllesmereUI:ToggleUnlockMode()
            end
        end,
        function()
            ChatBar:ResetPosition()
            ns:Print(L.MSG_POS_RESET)
        end)
    y = y - h

    return math.abs(y)
end

local function MakeChannelToggleCfg(db, def)
    return {
        type = "toggle",
        text = L[def.nameKey] or def.key,
        getValue = function() return db.channels[def.key] == true end,
        setValue = function(v)
            db.channels[def.key] = v
            ChatBar:Refresh()
        end,
    }
end

local function BuildChannelGroupRows(W, parent, y, db, kind)
    local list = {}
    for _, def in ipairs(CHANNEL_DEFS) do
        if def.kind == kind then
            list[#list + 1] = def
        end
    end
    for i = 1, #list, 2 do
        local leftCfg = MakeChannelToggleCfg(db, list[i])
        local rightCfg = list[i + 1] and MakeChannelToggleCfg(db, list[i + 1]) or { type = "spacer" }
        local _, h = W:DualRow(parent, y, leftCfg, rightCfg)
        y = y - h
    end
    return y
end

local function BuildChannelsPage(W, parent, y)
    local db = ChatBar:DB()
    local _, h

    _, h = W:SectionHeader(parent, L.SEC_BASE_CHANNELS, y); y = y - h
    y = BuildChannelGroupRows(W, parent, y, db, "standard")

    _, h = W:SectionHeader(parent, L.SEC_WORLD_CHANNELS, y); y = y - h
    y = BuildChannelGroupRows(W, parent, y, db, "dynamic")

    _, h = W:SectionHeader(parent, L.SEC_ACTIONS, y); y = y - h
    y = BuildChannelGroupRows(W, parent, y, db, "action")

    return math.abs(y)
end

local function BuildAppearancePage(W, parent, y)
    local db = ChatBar:DB()
    local _, h

    _, h = W:SectionHeader(parent, L.SEC_LAYOUT, y); y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "slider",
            text = L.OPT_BUTTON_WIDTH,
            min = 20,
            max = 56,
            step = 1,
            getValue = function() return db.buttonWidth or 28 end,
            setValue = function(v)
                db.buttonWidth = v
                ChatBar:Refresh()
            end,
        },
        {
            type = "slider",
            text = L.OPT_BUTTON_HEIGHT,
            min = 18,
            max = 40,
            step = 1,
            getValue = function() return db.buttonHeight or 22 end,
            setValue = function(v)
                db.buttonHeight = v
                ChatBar:Refresh()
            end,
        })
    y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "slider",
            text = L.OPT_BUTTON_SPACING,
            min = 0,
            max = 12,
            step = 1,
            getValue = function() return db.buttonSpacing or 4 end,
            setValue = function(v)
                db.buttonSpacing = v
                ChatBar:Refresh()
            end,
        },
        {
            type = "slider",
            text = L.OPT_FONT_SIZE,
            min = 9,
            max = 18,
            step = 1,
            getValue = function() return db.fontSize or 12 end,
            setValue = function(v)
                db.fontSize = v
                ChatBar:Refresh()
            end,
        })
    y = y - h

    _, h = W:SectionHeader(parent, L.SEC_STYLE, y); y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "toggle",
            text = L.OPT_SHOW_BAR_BG,
            tooltip = L.OPT_SHOW_BAR_BG_TIP,
            getValue = function() return db.showBarBg ~= false end,
            setValue = function(v)
                db.showBarBg = v
                ChatBar:Refresh()
                ns.RefreshPluginPage("ChatBar", false)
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
            getValue = function() return db.bgAlpha or 0.65 end,
            setValue = function(v)
                db.bgAlpha = v
                ChatBar:Refresh()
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
            getValue = function() return db.barAlpha or 0.85 end,
            setValue = function(v)
                db.barAlpha = v
                ChatBar:UpdateHoverAlpha()
            end,
        },
        { type = "spacer" })
    y = y - h

    return math.abs(y)
end

function ChatBar:GetPluginModuleSpec()
    return {
        key = "ChatBar",
        title = L.CHATBAR_TITLE,
        description = L.CHATBAR_DESC,
        pages = { L.PAGE_GENERAL, L.PAGE_CHANNELS, L.PAGE_APPEARANCE },
        buildPage = function(pageName, parent, yOffset)
            local W = EllesmereUI.Widgets
            if pageName == L.PAGE_GENERAL then
                return BuildGeneralPage(W, parent, yOffset)
            elseif pageName == L.PAGE_CHANNELS then
                return BuildChannelsPage(W, parent, yOffset)
            elseif pageName == L.PAGE_APPEARANCE then
                return BuildAppearancePage(W, parent, yOffset)
            end
            return 0
        end,
        onReset = function()
            ns:ResetModuleDB("ChatBar")
            ns.RefreshPluginPage("ChatBar", true)
        end,
    }
end

ns:RegisterModule("ChatBar", ChatBar)
