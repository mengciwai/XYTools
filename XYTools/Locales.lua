local _, ns = ...

local locale = GetLocale()

local EN = {
    PLUGIN_LABEL = "XY Tools",
    PREFIX = "|cff0cd29f[XYTools]|r ",

    -- Slash commands & notices
    SLASH_HELP = "Commands: /xy (open settings), /xy chat (Chat Bar settings), /xy reset (reset Chat Bar position)",
    ERR_NO_EUI = "EllesmereUI is not loaded; settings panel is unavailable. Chat Bar still works with saved defaults.",
    ERR_COMBAT = "Cannot open settings panel during combat.",
    ERR_LOCKDOWN = "Chat messaging is currently restricted here; please type the channel command manually.",
    ERR_CHANNEL_NOT_JOINED = "Channel '%s' is not joined yet.",
    MSG_POS_RESET = "Chat Bar position has been reset.",
    MSG_MODULE_RESET = "Chat Bar settings have been reset to defaults.",

    -- ChatBar module
    CHATBAR_TITLE = "Chat Bar",
    CHATBAR_DESC = "Quick channel switcher bar with dynamic CN/Forever channel matching and EUI Unlock Mode support.",
    CHATBAR_MOVER_LABEL = "XY Chat Bar",

    -- Pages
    PAGE_GENERAL = "General",
    PAGE_CHANNELS = "Channels",
    PAGE_APPEARANCE = "Appearance",

    -- Section headers
    SEC_GENERAL = "GENERAL",
    SEC_BEHAVIOR = "BEHAVIOR",
    SEC_BASE_CHANNELS = "STANDARD CHANNELS",
    SEC_WORLD_CHANNELS = "DYNAMIC NUMBERED CHANNELS",
    SEC_ACTIONS = "UTILITY ACTIONS",
    SEC_LAYOUT = "LAYOUT & SIZING",
    SEC_STYLE = "VISUAL STYLE",

    -- Options labels & tooltips
    OPT_ENABLE = "Enable Chat Bar",
    OPT_ENABLE_TIP = "Show or hide the quick chat channel switcher bar.",
    OPT_ORIENTATION = "Orientation",
    OPT_ORIENTATION_H = "Horizontal",
    OPT_ORIENTATION_V = "Vertical",
    OPT_LABEL_STYLE = "Button Text Style",
    OPT_LABEL_STYLE_CN = "Short Chinese (说/队/团/会/世)",
    OPT_LABEL_STYLE_EN = "Short English (S/P/R/G/W)",
    OPT_AUTO_HIDE_UNAVAIL = "Hide Unavailable Channels",
    OPT_AUTO_HIDE_UNAVAIL_TIP = "Automatically hide Party, Raid, Guild, or unjoined numbered channels when unavailable instead of dimming them.",
    OPT_SHOW_TOOLTIP = "Show Button Tooltip",
    OPT_SHOW_TOOLTIP_TIP = "Display full channel name and slash command when hovering a button.",
    OPT_USE_EUI_THEME = "Sync with EUI Theme",
    OPT_USE_EUI_THEME_TIP = "Automatically inherit EllesmereUI panel backdrop, font, and accent highlight.",
    OPT_SHOW_BAR_BG = "Show Bar Background",
    OPT_SHOW_BAR_BG_TIP = "Draw a dark panel backdrop behind the channel buttons.",
    OPT_BUTTON_WIDTH = "Button Width",
    OPT_BUTTON_HEIGHT = "Button Height",
    OPT_BUTTON_SPACING = "Button Spacing",
    OPT_FONT_SIZE = "Font Size",
    OPT_BAR_ALPHA = "Idle Opacity",
    OPT_BAR_ALPHA_TIP = "Opacity of the bar when not hovered. Hovering always raises it to 100%.",
    OPT_BG_ALPHA = "Background Opacity",
    OPT_RESET_POS = "Reset Position",
    OPT_OPEN_UNLOCK = "Toggle EUI Unlock Mode",

    -- Channel names & short labels
    CH_SAY_NAME = "Say (/s)",
    CH_YELL_NAME = "Yell (/y)",
    CH_PARTY_NAME = "Party (/p)",
    CH_RAID_NAME = "Raid (/ra)",
    CH_RAID_WARN_NAME = "Raid Warning (/rw)",
    CH_INSTANCE_NAME = "Battleground / Instance (/bg)",
    CH_GUILD_NAME = "Guild (/g)",
    CH_OFFICER_NAME = "Officer (/o)",
    CH_WHISPER_NAME = "Reply Whisper (/r)",
    CH_GENERAL_NAME = "General (Auto-detect)",
    CH_TRADE_NAME = "Trade (Auto-detect)",
    CH_WORLD_NAME = "World / BigFoot World (Auto-detect)",
    CH_LFG_NAME = "LookingForGroup (Auto-detect)",
    CH_ROLL_NAME = "Roll (/roll)",
    CH_READY_NAME = "Ready Check (/readycheck)",

    TIP_CHANNEL_CMD = "Command: %s",
    TIP_UNAVAILABLE = "Currently unavailable",
    TIP_JOINED_NUM = "Matched channel: /%d (%s)",
    TIP_ROLL = "Left-click: /roll 1-100",
    TIP_READY = "Left-click: Start Ready Check (Leader/Assist)",
}

local ZH_CN = {
    PLUGIN_LABEL = "XY 工具箱",
    PREFIX = "|cff0cd29f[XYTools]|r ",

    SLASH_HELP = "命令: /xy (打开设置), /xy chat (快捷聊天条设置), /xy reset (重置聊天条位置)",
    ERR_NO_EUI = "未检测到 EllesmereUI，设置面板暂不可用；快捷聊天条仍按已保存配置运行。",
    ERR_COMBAT = "战斗中无法打开设置面板。",
    ERR_LOCKDOWN = "当前处于副本/PvP 聊天限制状态，请手动输入频道指令。",
    ERR_CHANNEL_NOT_JOINED = "尚未加入频道「%s」。",
    MSG_POS_RESET = "快捷聊天条位置已重置。",
    MSG_MODULE_RESET = "快捷聊天条配置已恢复默认值。",

    CHATBAR_TITLE = "快捷聊天条",
    CHATBAR_DESC = "一键切换常用聊天频道，自动匹配国服无限服数字频道编号，支持 EUI 解锁模式拖动对齐。",
    CHATBAR_MOVER_LABEL = "XY 快捷聊天条",

    PAGE_GENERAL = "常规",
    PAGE_CHANNELS = "频道开关",
    PAGE_APPEARANCE = "外观布局",

    SEC_GENERAL = "基础设置",
    SEC_BEHAVIOR = "交互行为",
    SEC_BASE_CHANNELS = "常用基础频道",
    SEC_WORLD_CHANNELS = "动态数字频道（按名称自动匹配编号）",
    SEC_ACTIONS = "实用快捷按钮",
    SEC_LAYOUT = "布局与尺寸",
    SEC_STYLE = "主题与透明度",

    OPT_ENABLE = "启用快捷聊天条",
    OPT_ENABLE_TIP = "开启或关闭快捷聊天频道切换条。",
    OPT_ORIENTATION = "排列方向",
    OPT_ORIENTATION_H = "横向排列",
    OPT_ORIENTATION_V = "纵向排列",
    OPT_LABEL_STYLE = "按钮文字风格",
    OPT_LABEL_STYLE_CN = "中文简称（说/队/团/会/世）",
    OPT_LABEL_STYLE_EN = "英文简称（S/P/R/G/W）",
    OPT_AUTO_HIDE_UNAVAIL = "自动隐藏不可用频道",
    OPT_AUTO_HIDE_UNAVAIL_TIP = "未组队、未进团、无公会或未加入数字频道时自动隐藏按钮；关闭则保留并置灰显示。",
    OPT_SHOW_TOOLTIP = "悬停显示提示",
    OPT_SHOW_TOOLTIP_TIP = "鼠标悬停在频道按钮上时显示完整频道名与对应指令。",
    OPT_USE_EUI_THEME = "跟随 EUI 主题风格",
    OPT_USE_EUI_THEME_TIP = "自动同步 EllesmereUI 的面板底色、字体与强调色高亮。",
    OPT_SHOW_BAR_BG = "显示背景底条",
    OPT_SHOW_BAR_BG_TIP = "在频道按钮后方绘制半透明深色底条与细边框。",
    OPT_BUTTON_WIDTH = "按钮宽度",
    OPT_BUTTON_HEIGHT = "按钮高度",
    OPT_BUTTON_SPACING = "按钮间距",
    OPT_FONT_SIZE = "字体大小",
    OPT_BAR_ALPHA = "平时透明度",
    OPT_BAR_ALPHA_TIP = "鼠标未悬停时的整体透明度，悬停时自动恢复 100%。",
    OPT_BG_ALPHA = "背景底条透明度",
    OPT_RESET_POS = "重置聊天条位置",
    OPT_OPEN_UNLOCK = "切换 EUI 解锁模式",

    CH_SAY_NAME = "说 (/s)",
    CH_YELL_NAME = "大喊 (/y)",
    CH_PARTY_NAME = "队伍 (/p)",
    CH_RAID_NAME = "团队 (/ra)",
    CH_RAID_WARN_NAME = "团队通知 (/rw)",
    CH_INSTANCE_NAME = "战场 / 副本 (/bg)",
    CH_GUILD_NAME = "公会 (/g)",
    CH_OFFICER_NAME = "官员 (/o)",
    CH_WHISPER_NAME = "回复密语 (/r)",
    CH_GENERAL_NAME = "综合频道（自动匹配）",
    CH_TRADE_NAME = "交易频道（自动匹配）",
    CH_WORLD_NAME = "世界 / 大脚世界频道（自动匹配）",
    CH_LFG_NAME = "寻求组队（自动匹配）",
    CH_ROLL_NAME = "掷点 (/roll)",
    CH_READY_NAME = "就位确认 (/readycheck)",

    TIP_CHANNEL_CMD = "指令: %s",
    TIP_UNAVAILABLE = "当前不可用",
    TIP_JOINED_NUM = "已匹配频道: /%d (%s)",
    TIP_ROLL = "左键点击: /roll 1-100",
    TIP_READY = "左键点击: 发起就位确认（需团长或助理权限）",
}

local L = {}
for k, v in pairs(EN) do
    L[k] = v
end
if locale == "zhCN" or locale == "zhTW" then
    for k, v in pairs(ZH_CN) do
        L[k] = v
    end
end

ns.L = L
ns.IS_ZH = (locale == "zhCN" or locale == "zhTW")
