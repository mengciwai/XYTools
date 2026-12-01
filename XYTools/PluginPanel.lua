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

    if EllesmereUI and EllesmereUI.RegisterPlugin then
        local moduleSpecs = {}
        for _, key in ipairs(self.moduleOrder) do
            local mod = self.modules[key]
            if mod and mod.GetPluginModuleSpec then
                local spec = mod:GetPluginModuleSpec()
                if spec then
                    moduleSpecs[#moduleSpecs + 1] = spec
                end
            end
        end

        if #moduleSpecs > 0 then
            EllesmereUI.RegisterPlugin(self.ADDON_NAME, {
                label = L.PLUGIN_LABEL,
                position = "bottom",
                modules = moduleSpecs,
            })
        end
    end

    -- Register Unlock Mode movers AFTER RegisterPlugin so GetPluginModuleKey resolves.
    if EllesmereUI and EllesmereUI.MakeUnlockElement and EllesmereUI.RegisterUnlockElements then
        local unlockElements = {}
        for _, key in ipairs(self.moduleOrder) do
            local mod = self.modules[key]
            if mod and mod.GetUnlockElements then
                local list = mod:GetUnlockElements()
                if type(list) == "table" then
                    for _, elem in ipairs(list) do
                        unlockElements[#unlockElements + 1] = EllesmereUI.MakeUnlockElement(elem)
                    end
                end
            end
        end
        if #unlockElements > 0 then
            EllesmereUI:RegisterUnlockElements(unlockElements, self.ADDON_NAME)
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
    local cmd = (msg or ""):match("^%s*(%S*)"):lower()

    if cmd == "help" or cmd == "?" then
        ns:Print(L.SLASH_HELP)
        return
    end

    if cmd == "reset" then
        local chatBar = ns:GetModule("ChatBar")
        if chatBar and chatBar.ResetPosition then
            chatBar:ResetPosition()
            ns:Print(L.MSG_POS_RESET)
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
        else
            EllesmereUI.OpenPlugin(ns.ADDON_NAME)
        end
    else
        ns:Print(L.ERR_NO_EUI)
    end
end
