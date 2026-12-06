local _, ns = ...

local L = ns.L

local function RefreshPluginPage(moduleKey, fullRebuild)
    if not (EllesmereUI and EllesmereUI.GetPluginModuleKey and EllesmereUI.GetActiveModule) then
        return
    end
    local fullKey = EllesmereUI.GetPluginModuleKey(ns.ADDON_NAME, moduleKey)
    if fullKey and EllesmereUI:GetActiveModule() == fullKey then
        EllesmereUI:RefreshPage(fullRebuild and true or false)
    elseif fullKey and EllesmereUI.InvalidateModulePageCache then
        EllesmereUI:InvalidateModulePageCache(fullKey)
    end
end

ns.RefreshPluginPage = RefreshPluginPage

function ns:InitPluginPanel()
    if self._pluginPanelInitialized then
        return
    end
    self._pluginPanelInitialized = true

    local diag = self.GetDiag and self:GetDiag() or nil

    if EllesmereUI and EllesmereUI.RegisterPlugin then
        local moduleSpecs = {}
        for _, key in ipairs(self.moduleOrder) do
            local mod = self.modules[key]
            if mod and mod.GetPluginModuleSpec then
                local ok, spec = self:SafeCall("Spec:" .. key, mod.GetPluginModuleSpec, mod)
                if ok and spec then
                    moduleSpecs[#moduleSpecs + 1] = spec
                end
            end
        end

        if #moduleSpecs > 0 then
            local callOk, regOk = self:SafeCall("RegisterPlugin", EllesmereUI.RegisterPlugin, self.ADDON_NAME, {
                label = L.PLUGIN_LABEL,
                position = "bottom",
                modules = moduleSpecs,
            })
            if diag then
                diag.specCount = #moduleSpecs
                diag.pluginRegistered = (callOk and regOk == true) and true or false
                if EllesmereUI.IsPluginRegistered then
                    diag.isPluginRegistered = EllesmereUI.IsPluginRegistered(self.ADDON_NAME) == true
                end
            end
        elseif diag then
            diag.specCount = 0
            diag.pluginRegistered = false
        end
    elseif diag then
        diag.pluginRegistered = false
        diag.missingRegisterPlugin = true
    end

    -- Register Unlock Mode movers AFTER RegisterPlugin so GetPluginModuleKey resolves.
    if EllesmereUI and EllesmereUI.MakeUnlockElement and EllesmereUI.RegisterUnlockElements then
        local unlockElements = {}
        for _, key in ipairs(self.moduleOrder) do
            local mod = self.modules[key]
            if mod and mod.GetUnlockElements then
                local ok, list = self:SafeCall("Unlock:" .. key, mod.GetUnlockElements, mod)
                if ok and type(list) == "table" then
                    for _, elem in ipairs(list) do
                        unlockElements[#unlockElements + 1] = EllesmereUI.MakeUnlockElement(elem)
                    end
                end
            end
        end
        if #unlockElements > 0 then
            self:SafeCall("RegisterUnlockElements", EllesmereUI.RegisterUnlockElements, EllesmereUI, unlockElements, self.ADDON_NAME)
        end
        if diag then
            diag.unlockCount = #unlockElements
        end
    end
end

-------------------------------------------------------------------------------
--  Slash Commands (/xy, /xyt, /xytools)
-------------------------------------------------------------------------------
SLASH_XYTOOLS1 = "/xy"
SLASH_XYTOOLS2 = "/xyt"
SLASH_XYTOOLS3 = "/xytools"

SlashCmdList.XYTOOLS = function(msg)
    local cmd, sub = (msg or ""):match("^%s*(%S*)%s*(%S*)")
    cmd = (cmd or ""):lower()
    sub = (sub or ""):lower()

    if cmd == "help" or cmd == "?" then
        ns:Print(L.SLASH_HELP)
        return
    end

    if cmd == "diag" or cmd == "debug" then
        local db = _G.XYToolsDB
        if sub == "clear" and type(db) == "table" then
            db._errors = {}
            ns:Print("Diagnostics error log cleared.")
            return
        end
        local diag = ns.GetDiag and ns:GetDiag() or {}
        local mods = {}
        for _, key in ipairs(ns.moduleOrder) do
            local st = (diag.moduleStatus and diag.moduleStatus[key]) or "unknown"
            mods[#mods + 1] = key .. "=" .. tostring(st)
        end
        ns:Print(string.format("v%s | EUI=%s(API %s) | Reg=%s | Modules: %s",
            tostring(ns.VERSION),
            tostring(diag.euiLoaded),
            tostring(diag.euiPluginApi),
            tostring(diag.pluginRegistered),
            table.concat(mods, ", ")))
        local errs = type(db) == "table" and type(db._errors) == "table" and db._errors or {}
        ns:Print(string.format("Recorded errors: %d (use /xy diag clear to reset)", #errs))
        for i = math.max(1, #errs - 2), #errs do
            local e = errs[i]
            if e then
                local firstLine = tostring(e.error or ""):match("^([^\n]+)") or ""
                ns:Print(string.format("  [%s] %s: %s", tostring(e.time), tostring(e.stage), firstLine))
            end
        end
        return
    end

    if cmd == "cd" or cmd == "icd" then
        local icd = ns:GetModule("InstanceCD")
        if sub == "start" and icd and icd.ManualStartCD then
            icd:ManualStartCD()
            return
        elseif sub == "clear" and icd and icd.ClearRecords then
            icd:ClearRecords()
            return
        elseif (sub == "announce" or sub == "say" or sub == "report") and icd and icd.AnnounceCD then
            icd:AnnounceCD()
            return
        elseif sub == "reset" and icd and icd.ResetPosition then
            icd:ResetPosition()
            ns:Print(L.ICD_MSG_POS_RESET)
            return
        end
    end

    if cmd == "pad" or cmd == "ring" or cmd == "padring" then
        local padRing = ns:GetModule("PadRing")
        if sub == "edit" and padRing and padRing.OpenEditor then
            padRing:OpenEditor(1)
            return
        elseif (sub == "test" or sub == "open" or sub == "toggle") and padRing and padRing.TogglePreview then
            padRing:TogglePreview()
            return
        elseif sub == "probe" and padRing and padRing.RunHardwareProbe then
            padRing:RunHardwareProbe()
            return
        elseif sub == "key" and padRing and padRing.SetTriggerKey then
            local keyArg = (msg or ""):match("^%s*%S+%s+%S+%s+(%S+)")
            padRing:SetTriggerKey(keyArg or "NONE")
            return
        elseif sub == "reset" and padRing and padRing.ResetPosition then
            padRing:ResetPosition()
            ns:Print(L.PR_MSG_POS_RESET)
            return
        end
    end

    if cmd == "quest" or cmd == "qb" or cmd == "questbar" then
        local qb = ns:GetModule("QuestBar")
        if sub == "clear" and qb and qb.ClearIgnoredItems then
            qb:ClearIgnoredItems()
            return
        elseif sub == "reset" and qb and qb.ResetPosition then
            qb:ResetPosition()
            ns:Print(L.QB_MSG_POS_RESET)
            return
        end
    end

    if cmd == "reset" then
        local chatBar = ns:GetModule("ChatBar")
        if (sub == "" or sub == "chat" or sub == "chatbar") and chatBar and chatBar.ResetPosition then
            chatBar:ResetPosition()
            ns:Print(L.MSG_POS_RESET)
        end
        local icd = ns:GetModule("InstanceCD")
        if (sub == "" or sub == "cd" or sub == "icd") and icd and icd.ResetPosition then
            icd:ResetPosition()
            ns:Print(L.ICD_MSG_POS_RESET)
        end
        local padRing = ns:GetModule("PadRing")
        if (sub == "" or sub == "pad" or sub == "ring" or sub == "padring") and padRing and padRing.ResetPosition then
            padRing:ResetPosition()
            ns:Print(L.PR_MSG_POS_RESET)
        end
        local qb = ns:GetModule("QuestBar")
        if (sub == "" or sub == "quest" or sub == "qb" or sub == "questbar") and qb and qb.ResetPosition then
            qb:ResetPosition()
            ns:Print(L.QB_MSG_POS_RESET)
        end
        return
    end

    if InCombatLockdown and InCombatLockdown() then
        ns:Print(L.ERR_COMBAT)
        return
    end

    if EllesmereUI and EllesmereUI.OpenPlugin then
        if cmd == "chat" or cmd == "chatbar" then
            EllesmereUI.OpenPlugin(ns.ADDON_NAME, "ChatBar")
        elseif cmd == "cd" or cmd == "icd" then
            EllesmereUI.OpenPlugin(ns.ADDON_NAME, "InstanceCD")
        elseif cmd == "pad" or cmd == "ring" or cmd == "padring" then
            EllesmereUI.OpenPlugin(ns.ADDON_NAME, "PadRing")
        elseif cmd == "quest" or cmd == "qb" or cmd == "questbar" then
            EllesmereUI.OpenPlugin(ns.ADDON_NAME, "QuestBar")
        else
            EllesmereUI.OpenPlugin(ns.ADDON_NAME)
        end
    else
        ns:Print(L.ERR_NO_EUI)
    end
end
