local _, ns = ...

local L = ns.L

local InstanceCD = {}

-------------------------------------------------------------------------------
--  Defaults
-------------------------------------------------------------------------------
InstanceCD.defaults = {
    enabled = true,
    ruleMode = "global",        -- "global" | "perDungeon" | "rolling"
    cooldownMinutes = 60,       -- default 60 min (configurable 30..120)
    accountWide = true,         -- true: shared across account; false: per-character
    firstRunExempt = false,     -- global mode: daily 1st run does not trigger 1h global CD
    rollingLimit = 5,           -- rolling mode: max runs within cooldown window
    clickToAnnounce = true,     -- left-click HUD announces CD to party/raid (local if solo)
    showTooltip = true,
    notifyOnReady = true,       -- quiet chat notice when CD expires
    hideWhenReady = false,      -- hide HUD automatically when no active CD
    showProgressBar = true,
    useEUITheme = true,
    hudWidth = 176,
    hudHeight = 28,
    fontSize = 12,
    bgAlpha = 0.72,
    barAlpha = 0.92,
    pos = nil,                  -- { point, relPoint, x, y }
    history = {},               -- recent dungeon entries (newest first)
    activeByChar = {},          -- per-character active instance state for re-entry detection
    exemptDate = nil,           -- "YYYY-MM-DD" when daily first-run exemption was used
}

local MAX_HISTORY = 40
local REENTRY_GRACE_SEC = 1800  -- 30 min window for corpse run / repair back into same un-reset instance

-------------------------------------------------------------------------------
--  Helpers
-------------------------------------------------------------------------------
local function GetCharKey()
    local name = (UnitName and UnitName("player")) or "Unknown"
    local realm = (GetRealmName and GetRealmName()) or ""
    if realm ~= "" then
        return name .. "-" .. realm
    end
    return name
end

local function ShortCharName(charKey)
    if type(charKey) ~= "string" then
        return "?"
    end
    return charKey:match("^([^%-]+)") or charKey
end

local function FormatDuration(seconds)
    seconds = math.max(0, math.floor(seconds + 0.5))
    local h = math.floor(seconds / 3600)
    local m = math.floor((seconds % 3600) / 60)
    local s = seconds % 60
    if h > 0 then
        return string.format("%d:%02d:%02d", h, m, s)
    end
    return string.format("%02d:%02d", m, s)
end

local function FormatDurationCN(seconds)
    seconds = math.max(0, math.floor(seconds + 0.5))
    local h = math.floor(seconds / 3600)
    local m = math.floor((seconds % 3600) / 60)
    local s = seconds % 60
    if ns.IS_ZH then
        if h > 0 then
            return string.format("%d小时%02d分%02d秒", h, m, s)
        elseif m > 0 then
            return string.format("%d分%02d秒", m, s)
        end
        return string.format("%d秒", s)
    end
    return FormatDuration(seconds)
end

local function FormatClock(ts)
    return date("%H:%M", ts)
end

local function TodayString()
    return date("%Y-%m-%d")
end

local function ResolveDungeonGroup(instanceID, name)
    if instanceID == 189 or (type(name) == "string" and (name:find("血色", 1, true) or name:find("Scarlet", 1, true))) then
        return "GROUP_SCARLET"
    end
    if instanceID == 429 or (type(name) == "string" and (name:find("厄运", 1, true) or name:find("Dire Maul", 1, true))) then
        return "GROUP_DIRE_MAUL"
    end
    if instanceID == 349 or (type(name) == "string" and (name:find("玛拉顿", 1, true) or name:find("Maraudon", 1, true))) then
        return "GROUP_MARAUDON"
    end
    return "ID_" .. tostring(instanceID or name or "0")
end

local function BuildResetPattern()
    if type(INSTANCE_RESET_SUCCESS) == "string" and INSTANCE_RESET_SUCCESS ~= "" then
        local escaped = INSTANCE_RESET_SUCCESS:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1")
        return escaped:gsub("%%%%s", ".+")
    end
    return nil
end

local RESET_PATTERN = BuildResetPattern()

local function IsResetSystemMessage(msg)
    if type(msg) ~= "string" then
        return false
    end
    if issecretvalue and issecretvalue(msg) then
        return false
    end
    if RESET_PATTERN and msg:find(RESET_PATTERN) then
        return true
    end
    if msg:find("已被重置", 1, true) or msg:find("has been reset", 1, true) then
        return true
    end
    return false
end

local function IsChatRestricted()
    if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then
        return true
    end
    return false
end

local function SendMessageSafe(text, channel)
    if IsChatRestricted() then
        ns:Print(L.ERR_LOCKDOWN)
        return false
    end
    if C_ChatInfo and C_ChatInfo.SendChatMessage then
        C_ChatInfo.SendChatMessage(text, channel)
        return true
    elseif SendChatMessage then
        SendChatMessage(text, channel)
        return true
    end
    return false
end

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

    return borders
end

-------------------------------------------------------------------------------
--  DB & State Calculation Engine
-------------------------------------------------------------------------------
function InstanceCD:DB()
    return ns:GetModuleDB("InstanceCD")
end

function InstanceCD:PruneHistory(now)
    local db = self:DB()
    if type(db.history) ~= "table" then
        db.history = {}
        return
    end
    local cdSec = (db.cooldownMinutes or 60) * 60
    local keepSec = math.max(cdSec * 2, 86400)
    for i = #db.history, 1, -1 do
        local e = db.history[i]
        if type(e) ~= "table" or type(e.enterTime) ~= "number" or (now - e.enterTime) > keepSec or i > MAX_HISTORY then
            table.remove(db.history, i)
        end
    end
end

function InstanceCD:ComputeState(now)
    now = now or time()
    local db = self:DB()
    local cdSec = math.max(60, (db.cooldownMinutes or 60) * 60)
    local charKey = GetCharKey()
    local accountWide = db.accountWide ~= false
    local mode = db.ruleMode or "global"

    local activeEntries = {}
    if type(db.history) == "table" then
        for _, entry in ipairs(db.history) do
            if type(entry) == "table" and type(entry.enterTime) == "number" then
                local elapsed = now - entry.enterTime
                if elapsed >= 0 and elapsed < cdSec then
                    if accountWide or entry.char == charKey then
                        activeEntries[#activeEntries + 1] = entry
                    end
                end
            end
        end
    end

    table.sort(activeEntries, function(a, b)
        return a.enterTime > b.enterTime
    end)

    local state = {
        mode = mode,
        cdSec = cdSec,
        activeEntries = activeEntries,
        hasActive = false,
        status = "ready",   -- "ready" | "partial" | "cooldown" | "full"
        remaining = 0,
        unlockAt = 0,
        progress = 0,
        latestEntry = nil,
        groupedActive = {},
        rollingCount = 0,
        rollingLimit = db.rollingLimit or 5,
    }

    if mode == "global" then
        for _, entry in ipairs(activeEntries) do
            if not entry.exempt then
                local rem = cdSec - (now - entry.enterTime)
                if rem > 0 then
                    state.hasActive = true
                    state.status = "cooldown"
                    state.remaining = rem
                    state.unlockAt = entry.enterTime + cdSec
                    state.progress = rem / cdSec
                    state.latestEntry = entry
                    break
                end
            end
        end
    elseif mode == "perDungeon" then
        local seen = {}
        local groups = {}
        for _, entry in ipairs(activeEntries) do
            local gk = entry.groupKey or ResolveDungeonGroup(entry.id, entry.name)
            if not seen[gk] then
                seen[gk] = true
                local rem = cdSec - (now - entry.enterTime)
                if rem > 0 then
                    groups[#groups + 1] = {
                        entry = entry,
                        groupKey = gk,
                        remaining = rem,
                        unlockAt = entry.enterTime + cdSec,
                    }
                end
            end
        end
        table.sort(groups, function(a, b)
            return a.remaining < b.remaining
        end)
        state.groupedActive = groups
        if #groups > 0 then
            local soonest = groups[1]
            state.hasActive = true
            state.status = "cooldown"
            state.remaining = soonest.remaining
            state.unlockAt = soonest.unlockAt
            state.progress = soonest.remaining / cdSec
            state.latestEntry = soonest.entry
        end
    elseif mode == "rolling" then
        local count = #activeEntries
        state.rollingCount = count
        if count > 0 then
            local oldest = activeEntries[count]
            local rem = cdSec - (now - oldest.enterTime)
            if rem > 0 then
                state.hasActive = true
                state.remaining = rem
                state.unlockAt = oldest.enterTime + cdSec
                state.progress = rem / cdSec
                state.latestEntry = oldest
                if count >= state.rollingLimit then
                    state.status = "full"
                else
                    state.status = "partial"
                end
            end
        end
    end

    return state
end

-------------------------------------------------------------------------------
--  Recording, Manual Calibration & Announce
-------------------------------------------------------------------------------
function InstanceCD:RecordDungeonEntry(instanceID, name, isManual)
    local now = time()
    local db = self:DB()
    local charKey = GetCharKey()
    local groupKey = ResolveDungeonGroup(instanceID, name)
    local cdMin = db.cooldownMinutes or 60
    local cdSec = cdMin * 60

    local isExempt = false
    if not isManual and (db.ruleMode or "global") == "global" and db.firstRunExempt == true then
        local today = TodayString()
        if db.exemptDate ~= today then
            isExempt = true
            db.exemptDate = today
        end
    end

    local entry = {
        id = instanceID or 0,
        groupKey = groupKey,
        name = name or L.ICD_MANUAL_NAME,
        enterTime = now,
        leaveTime = nil,
        char = charKey,
        exempt = isExempt,
        manual = isManual and true or false,
    }

    if type(db.history) ~= "table" then
        db.history = {}
    end
    table.insert(db.history, 1, entry)
    self:PruneHistory(now)

    if not isManual then
        if type(db.activeByChar) ~= "table" then
            db.activeByChar = {}
        end
        db.activeByChar[charKey] = {
            id = instanceID,
            groupKey = groupKey,
            name = entry.name,
            enterTime = now,
            leaveTime = nil,
            inside = true,
            wasReset = false,
        }
    end

    if isManual then
        ns:Print(L.ICD_MSG_MANUAL_STARTED:format(cdMin, FormatClock(now + cdSec)))
    elseif isExempt then
        ns:Print(L.ICD_MSG_ENTERED_EXEMPT:format(entry.name))
    else
        ns:Print(L.ICD_MSG_ENTERED:format(entry.name, cdMin, FormatClock(now + cdSec)))
    end

    self._wasCoolingDown = not isExempt
    self:Refresh()
end

function InstanceCD:ManualStartCD()
    self:RecordDungeonEntry(0, L.ICD_MANUAL_NAME, true)
end

function InstanceCD:ClearRecords()
    local db = self:DB()
    db.history = {}
    db.activeByChar = {}
    db.exemptDate = nil
    self._wasCoolingDown = false
    ns:Print(L.ICD_MSG_CLEARED)
    self:Refresh()
end

function InstanceCD:BuildAnnounceMessage()
    local state = self:ComputeState(time())
    if state.status == "ready" then
        return L.ICD_ANNOUNCE_READY
    end

    if state.mode == "global" then
        local lastName = state.latestEntry and state.latestEntry.name or L.ICD_MANUAL_NAME
        return L.ICD_ANNOUNCE_GLOBAL:format(
            FormatDurationCN(state.remaining),
            FormatClock(state.unlockAt),
            lastName
        )
    elseif state.mode == "perDungeon" then
        local parts = {}
        for i = 1, math.min(#state.groupedActive, 4) do
            local g = state.groupedActive[i]
            parts[#parts + 1] = string.format("%s %s", g.entry.name or "?", FormatDuration(g.remaining))
        end
        return L.ICD_ANNOUNCE_PER:format(table.concat(parts, " / "))
    else
        if state.status == "full" then
            return L.ICD_ANNOUNCE_ROLLING_FULL:format(
                state.rollingCount,
                state.rollingLimit,
                FormatDurationCN(state.remaining),
                FormatClock(state.unlockAt)
            )
        end
        return L.ICD_ANNOUNCE_ROLLING_OK:format(state.rollingCount, state.rollingLimit)
    end
end

function InstanceCD:AnnounceCD()
    local msg = self:BuildAnnounceMessage()
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
        SendMessageSafe(msg, "INSTANCE_CHAT")
    elseif IsInRaid and IsInRaid() then
        SendMessageSafe(msg, "RAID")
    elseif IsInGroup and IsInGroup() then
        SendMessageSafe(msg, "PARTY")
    else
        ns:Print(msg)
    end
end

-------------------------------------------------------------------------------
--  Zone Transition & System Reset Tracking
-------------------------------------------------------------------------------
function InstanceCD:HandleZoneTransition(isReloadingUi)
    if not GetInstanceInfo then
        return
    end
    local name, instanceType, _, _, _, _, _, instanceID = GetInstanceInfo()
    local db = self:DB()
    local charKey = GetCharKey()
    if type(db.activeByChar) ~= "table" then
        db.activeByChar = {}
    end
    local prev = db.activeByChar[charKey]
    local now = time()

    if instanceType == "party" and instanceID and instanceID > 0 then
        if (not name or name == "") and not self._zoneRetryPending then
            self._zoneRetryPending = true
            if C_Timer and C_Timer.After then
                C_Timer.After(0.5, function()
                    InstanceCD._zoneRetryPending = false
                    InstanceCD:HandleZoneTransition(isReloadingUi)
                end)
            end
            return
        end

        -- Check if this is a reload or corpse-run/repair re-entry into the same un-reset instance
        if prev and prev.id == instanceID then
            if isReloadingUi or prev.inside then
                prev.inside = true
                prev.name = (name and name ~= "") and name or prev.name
                self:Refresh()
                return
            end
            if not prev.wasReset and prev.leaveTime and (now - prev.leaveTime) < REENTRY_GRACE_SEC then
                prev.inside = true
                self:Refresh()
                return
            end
        end

        -- Brand new dungeon entry
        self:RecordDungeonEntry(instanceID, name, false)
    else
        -- Left 5-man dungeon into open world / raid / pvp
        if prev and prev.inside then
            prev.inside = false
            prev.leaveTime = now
            if type(db.history) == "table" then
                for _, entry in ipairs(db.history) do
                    if entry.char == charKey and entry.id == prev.id and entry.enterTime == prev.enterTime then
                        entry.leaveTime = now
                        break
                    end
                end
            end
        end
        self:Refresh()
    end
end

function InstanceCD:HandleSystemMessage(msg)
    if not IsResetSystemMessage(msg) then
        return
    end
    local db = self:DB()
    local charKey = GetCharKey()
    if type(db.activeByChar) == "table" and db.activeByChar[charKey] then
        db.activeByChar[charKey].wasReset = true
    end
end

-------------------------------------------------------------------------------
--  HUD Frame, Visuals & Ticker
-------------------------------------------------------------------------------
function InstanceCD:ApplyPosition()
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
        self.frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 24, 62)
    end
end

function InstanceCD:SavePosition(point, relPoint, x, y)
    local db = self:DB()
    db.pos = {
        point = point,
        relPoint = relPoint or point,
        x = math.floor((x or 0) + 0.5),
        y = math.floor((y or 0) + 0.5),
    }
    self:ApplyPosition()
end

function InstanceCD:ResetPosition()
    local db = self:DB()
    db.pos = nil
    self:ApplyPosition()
end

function InstanceCD:UpdateHoverAlpha()
    if not self.frame then
        return
    end
    local db = self:DB()
    if self._isHovered then
        self.frame:SetAlpha(1.0)
    else
        self.frame:SetAlpha(db.barAlpha or 0.92)
    end
end

function InstanceCD:EnsureTicker(shouldRun)
    if shouldRun then
        if not self.ticker and C_Timer and C_Timer.NewTicker then
            self.ticker = C_Timer.NewTicker(1, function()
                InstanceCD:UpdateHUD()
            end)
        end
    else
        if self.ticker then
            self.ticker:Cancel()
            self.ticker = nil
        end
    end
end

function InstanceCD:ShowTooltip()
    local db = self:DB()
    if not db.showTooltip or not GameTooltip or not self.frame then
        return
    end
    local now = time()
    local state = self:ComputeState(now)

    GameTooltip:SetOwner(self.frame, "ANCHOR_TOP", 0, 6)
    GameTooltip:ClearLines()
    GameTooltip:AddLine(L.ICD_TITLE, 0.05, 0.82, 0.62)

    local modeName = L.ICD_OPT_MODE_GLOBAL
    if state.mode == "perDungeon" then
        modeName = L.ICD_OPT_MODE_PER_DUNGEON
    elseif state.mode == "rolling" then
        modeName = L.ICD_OPT_MODE_ROLLING
    end
    GameTooltip:AddLine(L.ICD_TIP_MODE:format(modeName), 0.78, 0.78, 0.78)

    if state.status == "ready" then
        GameTooltip:AddLine(L.ICD_TIP_STATUS_READY, 0.30, 0.95, 0.45)
    elseif state.status == "full" then
        GameTooltip:AddLine(L.ICD_TIP_STATUS_CD:format(FormatClock(state.unlockAt), FormatDuration(state.remaining)), 1.00, 0.35, 0.35)
    else
        GameTooltip:AddLine(L.ICD_TIP_STATUS_CD:format(FormatClock(state.unlockAt), FormatDuration(state.remaining)), 1.00, 0.78, 0.25)
    end

    if state.mode == "global" and db.firstRunExempt == true then
        if db.exemptDate == TodayString() then
            GameTooltip:AddLine(L.ICD_TIP_EXEMPT_USED, 0.65, 0.65, 0.65)
        else
            GameTooltip:AddLine(L.ICD_TIP_EXEMPT_AVAIL, 0.40, 0.88, 1.00)
        end
    end

    GameTooltip:AddLine(" ")
    if #state.activeEntries > 0 then
        GameTooltip:AddLine(L.ICD_TIP_RECENT_HEADER, 0.95, 0.85, 0.45)
        for i = 1, math.min(#state.activeEntries, 8) do
            local e = state.activeEntries[i]
            local rem = math.max(0, state.cdSec - (now - e.enterTime))
            local charShort = ShortCharName(e.char)
            if e.exempt then
                GameTooltip:AddLine(
                    L.ICD_TIP_ENTRY_EXEMPT:format(charShort, e.name or "?", FormatClock(e.enterTime)),
                    0.55, 0.85, 1.00
                )
            else
                GameTooltip:AddLine(
                    L.ICD_TIP_ENTRY_FMT:format(charShort, e.name or "?", FormatDuration(rem), FormatClock(e.enterTime + state.cdSec)),
                    0.92, 0.92, 0.92
                )
            end
        end
    else
        GameTooltip:AddLine(L.ICD_TIP_NO_RECENT, 0.65, 0.65, 0.65)
    end

    GameTooltip:AddLine(" ")
    if db.clickToAnnounce ~= false then
        GameTooltip:AddLine(L.ICD_TIP_HINT_LEFT, 0.60, 0.85, 0.75)
    end
    GameTooltip:AddLine(L.ICD_TIP_HINT_RIGHT, 0.60, 0.85, 0.75)
    GameTooltip:Show()
end

function InstanceCD:CreateHUDFrame()
    if self.frame then
        return self.frame
    end

    local f = CreateFrame("Button", "XYToolsInstanceCDFrame", UIParent)
    f:SetFrameStrata("MEDIUM")
    f:SetFrameLevel(10)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    f:RegisterForDrag("LeftButton")

    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()

    f.borders = CreateBorder(f, 1, 1, 1, 0.14)

    f.dot = f:CreateTexture(nil, "ARTWORK")
    f.dot:SetSize(7, 7)
    f.dot:SetPoint("LEFT", f, "LEFT", 9, 0)

    f.text = f:CreateFontString(nil, "OVERLAY")
    f.text:SetPoint("LEFT", f.dot, "RIGHT", 7, 0)
    f.text:SetPoint("RIGHT", f, "RIGHT", -8, 0)
    f.text:SetJustifyH("LEFT")
    f.text:SetWordWrap(false)

    f.progBg = f:CreateTexture(nil, "ARTWORK")
    f.progBg:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, 1)
    f.progBg:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
    f.progBg:SetHeight(2)
    f.progBg:SetColorTexture(1, 1, 1, 0.08)

    f.progFill = f:CreateTexture(nil, "OVERLAY")
    f.progFill:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, 1)
    f.progFill:SetHeight(2)

    f:SetScript("OnDragStart", function(frame)
        if IsShiftKeyDown() and not (InCombatLockdown and InCombatLockdown()) then
            frame:StartMoving()
        end
    end)
    f:SetScript("OnDragStop", function(frame)
        frame:StopMovingOrSizing()
        local point, _, relPoint, x, y = frame:GetPoint(1)
        if point then
            InstanceCD:SavePosition(point, relPoint, x, y)
        end
    end)

    f:SetScript("OnEnter", function()
        InstanceCD._isHovered = true
        InstanceCD:UpdateHoverAlpha()
        InstanceCD:UpdateHUD()
        InstanceCD:ShowTooltip()
    end)
    f:SetScript("OnLeave", function()
        InstanceCD._isHovered = false
        InstanceCD:UpdateHoverAlpha()
        InstanceCD:UpdateHUD()
        if GameTooltip then
            GameTooltip:Hide()
        end
    end)

    f:SetScript("OnClick", function(_, button)
        local db = InstanceCD:DB()
        if button == "RightButton" then
            if InCombatLockdown and InCombatLockdown() then
                ns:Print(L.ERR_COMBAT)
                return
            end
            if EllesmereUI and EllesmereUI.OpenPlugin then
                EllesmereUI.OpenPlugin(ns.ADDON_NAME, "InstanceCD")
            else
                ns:Print(L.ERR_NO_EUI)
            end
        elseif button == "LeftButton" then
            if db.clickToAnnounce ~= false then
                InstanceCD:AnnounceCD()
            end
        end
    end)

    self.frame = f
    self:ApplyPosition()
    return f
end

function InstanceCD:UpdateHUD()
    local db = self:DB()
    if not self.frame then
        return
    end
    if not db.enabled then
        self:EnsureTicker(false)
        self.frame:Hide()
        return
    end

    local now = time()
    local state = self:ComputeState(now)

    -- Transition check: cooldown just finished
    local coolingNow = (state.status == "cooldown" or state.status == "full")
    if self._wasCoolingDown and not coolingNow then
        self._wasCoolingDown = false
        if db.notifyOnReady ~= false then
            ns:Print(L.ICD_MSG_READY)
        end
    elseif coolingNow then
        self._wasCoolingDown = true
    end

    self:EnsureTicker(state.hasActive)

    if db.hideWhenReady and state.status == "ready" then
        self.frame:Hide()
        return
    end

    local palette = db.useEUITheme ~= false and ns:GetThemePalette() or {
        panelR = 0.04, panelG = 0.055, panelB = 0.065, panelA = 0.78,
        accentR = 0.05, accentG = 0.82, accentB = 0.62,
        fontPath = STANDARD_TEXT_FONT, fontFlags = "OUTLINE",
    }

    local w = db.hudWidth or 176
    local h = db.hudHeight or 28
    self.frame:SetSize(w, h)
    self.frame.bg:SetColorTexture(palette.panelR, palette.panelG, palette.panelB, db.bgAlpha or 0.72)
    self.frame.text:SetFont(palette.fontPath, db.fontSize or 12, palette.fontFlags or "OUTLINE")

    -- Determine color & display text
    local dr, dg, dbCol
    local labelText

    if state.status == "ready" then
        dr, dg, dbCol = 0.18, 0.86, 0.54
        if state.mode == "global" and db.firstRunExempt == true and db.exemptDate ~= TodayString() then
            labelText = L.ICD_HUD_READY_EXEMPT
        elseif state.mode == "rolling" then
            labelText = L.ICD_HUD_ROLLING_OK:format(0, state.rollingLimit)
        else
            labelText = L.ICD_HUD_READY
        end
    elseif state.status == "full" then
        dr, dg, dbCol = 0.96, 0.28, 0.28
        labelText = L.ICD_HUD_ROLLING_FULL:format(state.rollingCount, state.rollingLimit, FormatDuration(state.remaining))
    elseif state.status == "partial" then
        dr, dg, dbCol = 0.98, 0.76, 0.24
        labelText = L.ICD_HUD_ROLLING_CD:format(state.rollingCount, state.rollingLimit, FormatDuration(state.remaining))
    else
        -- cooldown (global or perDungeon)
        dr, dg, dbCol = 1.00, 0.66, 0.18
        if state.mode == "perDungeon" then
            if #state.groupedActive == 1 then
                local dName = state.groupedActive[1].entry.name or "?"
                labelText = string.format("%s  %s", dName, FormatDuration(state.remaining))
            else
                labelText = L.ICD_HUD_MULTI_CD:format(#state.groupedActive, FormatDuration(state.remaining))
            end
        else
            labelText = L.ICD_HUD_GLOBAL_CD:format(FormatDuration(state.remaining))
        end
    end

    self.frame.dot:SetColorTexture(dr, dg, dbCol, 1.0)
    self.frame.text:SetText(labelText)
    if state.status == "ready" then
        self.frame.text:SetTextColor(0.86, 0.96, 0.90, 0.95)
    elseif state.status == "full" then
        self.frame.text:SetTextColor(1.00, 0.45, 0.45, 1.0)
    else
        self.frame.text:SetTextColor(1.00, 0.92, 0.72, 1.0)
    end

    if self._isHovered then
        self.frame.borders:SetColor(palette.accentR, palette.accentG, palette.accentB, 0.95)
    elseif state.status == "full" then
        self.frame.borders:SetColor(0.96, 0.28, 0.28, 0.65)
    elseif state.status == "cooldown" then
        self.frame.borders:SetColor(1.00, 0.66, 0.18, 0.45)
    else
        self.frame.borders:SetColor(1, 1, 1, 0.14)
    end

    local showProg = (db.showProgressBar ~= false) and state.hasActive and state.progress > 0
    self.frame.progBg:SetShown(showProg)
    self.frame.progFill:SetShown(showProg)
    if showProg then
        local innerW = math.max(1, w - 2)
        self.frame.progFill:SetWidth(math.max(1, innerW * math.min(1, state.progress)))
        self.frame.progFill:SetColorTexture(dr, dg, dbCol, 0.90)
    end

    self:UpdateHoverAlpha()
    self.frame:Show()

    if self._isHovered and GameTooltip and GameTooltip:IsOwned(self.frame) then
        self:ShowTooltip()
    end
end

function InstanceCD:Refresh()
    if not self.frame then
        self:CreateHUDFrame()
    end
    self:UpdateHUD()
end

-------------------------------------------------------------------------------
--  Lifecycle & EUI Hooks
-------------------------------------------------------------------------------
function InstanceCD:OnEnable()
    self:PruneHistory(time())
    self:CreateHUDFrame()

    -- Seed initial cooldown latch so login doesn't emit a spurious "ready" notice
    local initState = self:ComputeState(time())
    self._wasCoolingDown = (initState.status == "cooldown" or initState.status == "full")
    self:Refresh()

    if not self.eventFrame then
        local ef = CreateFrame("Frame")
        ef:RegisterEvent("PLAYER_ENTERING_WORLD")
        ef:RegisterEvent("ZONE_CHANGED_NEW_AREA")
        ef:RegisterEvent("CHAT_MSG_SYSTEM")
        ef:SetScript("OnEvent", function(_, event, arg1, arg2)
            if event == "PLAYER_ENTERING_WORLD" then
                InstanceCD:HandleZoneTransition(arg2 == true)
            elseif event == "ZONE_CHANGED_NEW_AREA" then
                InstanceCD:HandleZoneTransition(false)
            elseif event == "CHAT_MSG_SYSTEM" then
                InstanceCD:HandleSystemMessage(arg1)
            end
        end)
        self.eventFrame = ef
    end
end

function InstanceCD:OnSkinUpdate()
    if self.frame then
        self:Refresh()
    end
end

function InstanceCD:OnReset()
    self._wasCoolingDown = false
    self:ApplyPosition()
    self:Refresh()
    ns:Print(L.ICD_MSG_MODULE_RESET)
end

-------------------------------------------------------------------------------
--  EllesmereUI Unlock Mode Descriptor
-------------------------------------------------------------------------------
function InstanceCD:GetUnlockElements()
    local moduleKey = EllesmereUI and EllesmereUI.GetPluginModuleKey
        and EllesmereUI.GetPluginModuleKey(ns.ADDON_NAME, "InstanceCD")

    return {
        {
            key = "XYTools_InstanceCD",
            label = L.ICD_MOVER_LABEL,
            group = L.PLUGIN_LABEL,
            order = 2,
            getFrame = function() return InstanceCD.frame end,
            getSize = function()
                if InstanceCD.frame then
                    return InstanceCD.frame:GetSize()
                end
                return 176, 28
            end,
            isHidden = function()
                return not InstanceCD:DB().enabled
            end,
            savePos = function(_, point, relPoint, x, y)
                InstanceCD:SavePosition(point, relPoint, x, y)
            end,
            loadPos = function()
                return InstanceCD:DB().pos
            end,
            clearPos = function()
                InstanceCD:ResetPosition()
            end,
            applyPos = function()
                InstanceCD:ApplyPosition()
            end,
            elementOptions = moduleKey and {
                module = moduleKey,
                page = L.ICD_PAGE_GENERAL,
            } or nil,
        },
    }
end

-------------------------------------------------------------------------------
--  EllesmereUI Settings Panel Pages (Search-Prebuild Safe)
-------------------------------------------------------------------------------
local function BuildGeneralPage(W, parent, y)
    local db = InstanceCD:DB()
    local _, h

    _, h = W:SectionHeader(parent, L.ICD_SEC_RULES, y); y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "toggle",
            text = L.ICD_OPT_ENABLE,
            tooltip = L.ICD_OPT_ENABLE_TIP,
            getValue = function() return db.enabled == true end,
            setValue = function(v)
                db.enabled = v
                InstanceCD:Refresh()
            end,
        },
        {
            type = "dropdown",
            text = L.ICD_OPT_MODE,
            tooltip = L.ICD_OPT_MODE_TIP,
            values = {
                global = L.ICD_OPT_MODE_GLOBAL,
                perDungeon = L.ICD_OPT_MODE_PER_DUNGEON,
                rolling = L.ICD_OPT_MODE_ROLLING,
            },
            order = { "global", "perDungeon", "rolling" },
            getValue = function() return db.ruleMode or "global" end,
            setValue = function(v)
                db.ruleMode = v
                InstanceCD:Refresh()
                ns.RefreshPluginPage("InstanceCD", false)
            end,
        })
    y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "slider",
            text = L.ICD_OPT_CD_MIN,
            tooltip = L.ICD_OPT_CD_MIN_TIP,
            min = 30,
            max = 120,
            step = 5,
            getValue = function() return db.cooldownMinutes or 60 end,
            setValue = function(v)
                db.cooldownMinutes = v
                InstanceCD:Refresh()
            end,
        },
        {
            type = "toggle",
            text = L.ICD_OPT_ACCOUNT_WIDE,
            tooltip = L.ICD_OPT_ACCOUNT_WIDE_TIP,
            getValue = function() return db.accountWide ~= false end,
            setValue = function(v)
                db.accountWide = v
                InstanceCD:Refresh()
            end,
        })
    y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "toggle",
            text = L.ICD_OPT_FIRST_EXEMPT,
            tooltip = L.ICD_OPT_FIRST_EXEMPT_TIP,
            disabled = function() return (db.ruleMode or "global") ~= "global" end,
            disabledTooltip = L.ICD_OPT_MODE_GLOBAL,
            getValue = function() return db.firstRunExempt == true end,
            setValue = function(v)
                db.firstRunExempt = v
                InstanceCD:Refresh()
            end,
        },
        {
            type = "slider",
            text = L.ICD_OPT_ROLLING_LIMIT,
            tooltip = L.ICD_OPT_ROLLING_LIMIT_TIP,
            min = 1,
            max = 10,
            step = 1,
            disabled = function() return (db.ruleMode or "global") ~= "rolling" end,
            disabledTooltip = L.ICD_OPT_MODE_ROLLING,
            getValue = function() return db.rollingLimit or 5 end,
            setValue = function(v)
                db.rollingLimit = v
                InstanceCD:Refresh()
            end,
        })
    y = y - h

    _, h = W:SectionHeader(parent, L.ICD_SEC_ACTIONS, y); y = y - h

    _, h = W:WideTripleButton(parent,
        L.OPT_OPEN_UNLOCK,
        L.ICD_OPT_MANUAL_START,
        L.ICD_OPT_CLEAR_CD,
        y,
        function()
            if EllesmereUI and EllesmereUI.ToggleUnlockMode then
                EllesmereUI:ToggleUnlockMode()
            end
        end,
        function()
            InstanceCD:ManualStartCD()
        end,
        function()
            InstanceCD:ClearRecords()
        end)
    y = y - h

    return math.abs(y)
end

local function BuildBehaviorPage(W, parent, y)
    local db = InstanceCD:DB()
    local _, h

    _, h = W:SectionHeader(parent, L.ICD_SEC_INTERACTION, y); y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "toggle",
            text = L.ICD_OPT_CLICK_ANNOUNCE,
            tooltip = L.ICD_OPT_CLICK_ANNOUNCE_TIP,
            getValue = function() return db.clickToAnnounce ~= false end,
            setValue = function(v)
                db.clickToAnnounce = v
            end,
        },
        {
            type = "toggle",
            text = L.ICD_OPT_SHOW_TOOLTIP,
            tooltip = L.ICD_OPT_SHOW_TOOLTIP_TIP,
            getValue = function() return db.showTooltip ~= false end,
            setValue = function(v)
                db.showTooltip = v
            end,
        })
    y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "toggle",
            text = L.ICD_OPT_NOTIFY_READY,
            tooltip = L.ICD_OPT_NOTIFY_READY_TIP,
            getValue = function() return db.notifyOnReady ~= false end,
            setValue = function(v)
                db.notifyOnReady = v
            end,
        },
        {
            type = "toggle",
            text = L.ICD_OPT_HIDE_READY,
            tooltip = L.ICD_OPT_HIDE_READY_TIP,
            getValue = function() return db.hideWhenReady == true end,
            setValue = function(v)
                db.hideWhenReady = v
                InstanceCD:Refresh()
            end,
        })
    y = y - h

    _, h = W:WideButton(parent, L.ICD_OPT_RESET_POS, y, function()
        InstanceCD:ResetPosition()
        ns:Print(L.ICD_MSG_POS_RESET)
    end)
    y = y - h

    return math.abs(y)
end

local function BuildAppearancePage(W, parent, y)
    local db = InstanceCD:DB()
    local _, h

    _, h = W:SectionHeader(parent, L.ICD_SEC_LAYOUT, y); y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "slider",
            text = L.ICD_OPT_HUD_WIDTH,
            min = 120,
            max = 280,
            step = 4,
            getValue = function() return db.hudWidth or 176 end,
            setValue = function(v)
                db.hudWidth = v
                InstanceCD:Refresh()
            end,
        },
        {
            type = "slider",
            text = L.ICD_OPT_HUD_HEIGHT,
            min = 22,
            max = 44,
            step = 1,
            getValue = function() return db.hudHeight or 28 end,
            setValue = function(v)
                db.hudHeight = v
                InstanceCD:Refresh()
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
                InstanceCD:Refresh()
            end,
        },
        {
            type = "toggle",
            text = L.ICD_OPT_SHOW_PROGRESS,
            tooltip = L.ICD_OPT_SHOW_PROGRESS_TIP,
            getValue = function() return db.showProgressBar ~= false end,
            setValue = function(v)
                db.showProgressBar = v
                InstanceCD:Refresh()
            end,
        })
    y = y - h

    _, h = W:SectionHeader(parent, L.ICD_SEC_STYLE, y); y = y - h

    _, h = W:DualRow(parent, y,
        {
            type = "toggle",
            text = L.OPT_USE_EUI_THEME,
            tooltip = L.OPT_USE_EUI_THEME_TIP,
            getValue = function() return db.useEUITheme ~= false end,
            setValue = function(v)
                db.useEUITheme = v
                InstanceCD:Refresh()
            end,
        },
        {
            type = "slider",
            text = L.OPT_BG_ALPHA,
            min = 0,
            max = 1,
            step = 0.05,
            getValue = function() return db.bgAlpha or 0.72 end,
            setValue = function(v)
                db.bgAlpha = v
                InstanceCD:Refresh()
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
            getValue = function() return db.barAlpha or 0.92 end,
            setValue = function(v)
                db.barAlpha = v
                InstanceCD:UpdateHoverAlpha()
            end,
        },
        { type = "spacer" })
    y = y - h

    return math.abs(y)
end

function InstanceCD:GetPluginModuleSpec()
    return {
        key = "InstanceCD",
        title = L.ICD_TITLE,
        description = L.ICD_DESC,
        pages = { L.ICD_PAGE_GENERAL, L.ICD_PAGE_BEHAVIOR, L.ICD_PAGE_APPEARANCE },
        buildPage = function(pageName, parent, yOffset)
            local W = EllesmereUI.Widgets
            if pageName == L.ICD_PAGE_GENERAL then
                return BuildGeneralPage(W, parent, yOffset)
            elseif pageName == L.ICD_PAGE_BEHAVIOR then
                return BuildBehaviorPage(W, parent, yOffset)
            elseif pageName == L.ICD_PAGE_APPEARANCE then
                return BuildAppearancePage(W, parent, yOffset)
            end
            return 0
        end,
        onReset = function()
            ns:ResetModuleDB("InstanceCD")
            ns.RefreshPluginPage("InstanceCD", true)
        end,
    }
end

ns:RegisterModule("InstanceCD", InstanceCD)
