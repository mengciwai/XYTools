local addonName, ns = ...

ns.ADDON_NAME = addonName
ns.VERSION = "0.4.3"
ns.modules = {}
ns.moduleOrder = {}
ns.skin = nil

local L = ns.L
local MAX_ERROR_LOG = 12

-------------------------------------------------------------------------------
--  Utility helpers
-------------------------------------------------------------------------------
local function DeepCopy(src)
    if type(src) ~= "table" then
        return src
    end
    local dst = {}
    for k, v in pairs(src) do
        dst[k] = DeepCopy(v)
    end
    return dst
end

local function MergeDefaults(dst, defaults)
    if type(dst) ~= "table" then
        dst = {}
    end
    for k, v in pairs(defaults) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then
                dst[k] = DeepCopy(v)
            else
                MergeDefaults(dst[k], v)
            end
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
    return dst
end

ns.DeepCopy = DeepCopy
ns.MergeDefaults = MergeDefaults

function ns:Print(msg)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage(L.PREFIX .. tostring(msg))
    end
end

function ns:GetDiag()
    local db = self.db or (type(_G.XYToolsDB) == "table" and _G.XYToolsDB)
    if type(db) ~= "table" then
        return nil
    end
    if type(db._diag) ~= "table" then
        db._diag = {}
    end
    if type(db._diag.moduleStatus) ~= "table" then
        db._diag.moduleStatus = {}
    end
    return db._diag
end

function ns:RecordError(stage, errMsg)
    local msg = tostring(errMsg or "unknown error")
    if #msg > 1200 then
        msg = msg:sub(1, 1200) .. "...(truncated)"
    end

    local db = self.db or (type(_G.XYToolsDB) == "table" and _G.XYToolsDB)
    if type(db) == "table" then
        if type(db._errors) ~= "table" then
            db._errors = {}
        end
        db._errors[#db._errors + 1] = {
            time = date("%Y-%m-%d %H:%M:%S"),
            stage = tostring(stage or "unknown"),
            error = msg,
        }
        while #db._errors > MAX_ERROR_LOG do
            table.remove(db._errors, 1)
        end
    end

    if geterrorhandler then
        local handler = geterrorhandler()
        if type(handler) == "function" then
            pcall(handler, "[XYTools:" .. tostring(stage or "unknown") .. "] " .. msg)
        end
    end
end

function ns:SafeCall(stage, fn, ...)
    if type(fn) ~= "function" then
        return false, "not a function"
    end
    local args = { ... }
    local argc = select("#", ...)
    local ok, res1, res2, res3 = xpcall(function()
        return fn(unpack(args, 1, argc))
    end, function(err)
        local stack = debugstack and debugstack(2, 8, 4) or ""
        return tostring(err) .. (stack ~= "" and ("\n" .. stack) or "")
    end)
    if not ok then
        self:RecordError(stage, res1)
        return false, res1
    end
    return true, res1, res2, res3
end

function ns:IsForeverClient()
    if EllesmereUI and EllesmereUI.IS_FOREVER ~= nil then
        return EllesmereUI.IS_FOREVER == true
    end
    local iface = select(4, GetBuildInfo())
    return type(iface) == "number" and iface >= 16000 and iface < 20000
end

-------------------------------------------------------------------------------
--  Theme & Skin helpers (syncs live with EllesmereUI.RegisterSkin when active)
-------------------------------------------------------------------------------
function ns:GetThemePalette()
    local S = self.skin
    local pr, pg, pb, pa = 0.04, 0.055, 0.065, 0.78
    local ar, ag, ab = 0.05, 0.82, 0.62
    local fontPath, fontFlags = STANDARD_TEXT_FONT, "OUTLINE"

    if S and S.IsEnabled and S.IsEnabled() then
        if S.GetPanelColor then
            local r, g, b, a = S.GetPanelColor()
            if r and g and b then
                pr, pg, pb, pa = r, g, b, a or pa
            end
        end
        if S.GetAccentColor then
            local r, g, b = S.GetAccentColor()
            if r and g and b then
                ar, ag, ab = r, g, b
            end
        end
        if S.GetFont then
            local fp, ff = S.GetFont()
            if fp then
                fontPath = fp
                fontFlags = ff or ""
            end
        end
    elseif EllesmereUI and EllesmereUI.GetAccentColor then
        local r, g, b = EllesmereUI.GetAccentColor()
        if r and g and b then
            ar, ag, ab = r, g, b
        end
    end

    return {
        panelR = pr,
        panelG = pg,
        panelB = pb,
        panelA = pa,
        accentR = ar,
        accentG = ag,
        accentB = ab,
        fontPath = fontPath,
        fontFlags = fontFlags,
    }
end

local function NotifySkinUpdated()
    for _, key in ipairs(ns.moduleOrder) do
        local mod = ns.modules[key]
        if mod and mod.OnSkinUpdate then
            ns:SafeCall("Skin:" .. key, mod.OnSkinUpdate, mod, ns.skin)
        end
    end
end

-------------------------------------------------------------------------------
--  Module Registry & SavedVariables
-------------------------------------------------------------------------------
function ns:RegisterModule(key, mod)
    if self.modules[key] then
        return self.modules[key]
    end
    mod.key = key
    self.modules[key] = mod
    self.moduleOrder[#self.moduleOrder + 1] = key
    return mod
end

function ns:GetModule(key)
    return self.modules[key]
end

function ns:GetModuleDB(key)
    if not self.db then
        self:EnsureDB()
    end
    local mod = self.modules[key]
    if not self.db.modules[key] then
        self.db.modules[key] = mod and mod.defaults and DeepCopy(mod.defaults) or {}
    end
    return self.db.modules[key]
end

function ns:ResetModuleDB(key)
    if not self.db then
        self:EnsureDB()
    end
    local mod = self.modules[key]
    self.db.modules[key] = mod and mod.defaults and DeepCopy(mod.defaults) or {}
    if mod and mod.OnReset then
        mod:OnReset(self.db.modules[key])
    end
    return self.db.modules[key]
end

function ns:EnsureDB()
    if type(_G.XYToolsDB) ~= "table" then
        _G.XYToolsDB = {}
    end
    local db = _G.XYToolsDB
    db.version = db.version or 1
    if type(db.modules) ~= "table" then
        db.modules = {}
    end
    for _, key in ipairs(self.moduleOrder) do
        local mod = self.modules[key]
        if mod and mod.defaults then
            db.modules[key] = MergeDefaults(db.modules[key], mod.defaults)
        elseif type(db.modules[key]) ~= "table" then
            db.modules[key] = {}
        end
    end
    self.db = db
    return db
end

-------------------------------------------------------------------------------
--  Lifecycle Event Frame
-------------------------------------------------------------------------------
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")

eventFrame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == addonName then
        ns:EnsureDB()
        for _, key in ipairs(ns.moduleOrder) do
            local mod = ns.modules[key]
            if mod and mod.OnInitialize then
                ns:SafeCall("Init:" .. key, mod.OnInitialize, mod, ns:GetModuleDB(key))
            end
        end

        -- Register with EllesmereUI Skinning API (optional, zero-cost if disabled)
        if EllesmereUI and EllesmereUI.RegisterSkin then
            ns:SafeCall("RegisterSkin", EllesmereUI.RegisterSkin, addonName, function(S)
                ns.skin = S
                if S.OnLooksChanged then
                    S.OnLooksChanged(NotifySkinUpdated)
                end
                NotifySkinUpdated()
            end)
        end
    elseif event == "PLAYER_LOGIN" then
        ns:EnsureDB()
        local diag = ns:GetDiag()
        if diag then
            diag.version = ns.VERSION
            diag.lastLogin = date("%Y-%m-%d %H:%M:%S")
            diag.clientInterface = select(4, GetBuildInfo())
            diag.isForever = ns:IsForeverClient()
            diag.euiLoaded = (EllesmereUI ~= nil)
            diag.euiPluginApi = EllesmereUI and EllesmereUI.PLUGIN_API_VERSION or nil
            diag.moduleStatus = {}
        end

        for _, key in ipairs(ns.moduleOrder) do
            local mod = ns.modules[key]
            if mod and mod.OnEnable then
                local ok = ns:SafeCall("Enable:" .. key, mod.OnEnable, mod, ns:GetModuleDB(key))
                if diag then
                    diag.moduleStatus[key] = ok and "ok" or "error"
                end
            elseif diag then
                diag.moduleStatus[key] = "no_onenable"
            end
        end

        if ns.InitPluginPanel then
            local ok = ns:SafeCall("InitPluginPanel", ns.InitPluginPanel, ns)
            if diag then
                diag.panelInit = ok and "ok" or "error"
            end
        end
    end
end)
