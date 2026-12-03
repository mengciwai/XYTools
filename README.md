# XYTools

面向 **《魔兽世界：无限》（国服 / WoW Forever）** 的模块化 [EllesmereUI](https://ellesmereui.com/) 扩展插件集。

通过 EllesmereUI 官方 `PLUGINS_API`（v7）与 `SKINNING_API`（v4）构建，原生集成至 EllesmereUI 设置面板、全局搜索、主题换肤与解锁模式（Unlock Mode）。

---

## 目录结构

```text
ell-ext/
├── .gitattributes              # 统一 LF 换行符，便于多台 PC 协作
├── .gitignore
├── .luarc.json                 # Lua 5.1 + WoW/EUI 全局符号提示
├── .vscode/                    # 推荐扩展 (sumneko.lua / ketho.wow-api)
├── scripts/
│   └── link-addon.ps1          # Windows 一键创建 Junction 软链接到 WoW AddOns
└── XYTools/                    # 插件本体（目录名与 .toc 一致）
    ├── XYTools.toc             # Interface: 16001 (WoW Forever) + 12.x 兼容
    ├── Locales.lua             # 简体中文 / 英文双语
    ├── Core.lua                # SavedVariables、模块注册中心、EUI 主题同步
    ├── PluginPanel.lua         # EllesmereUI.RegisterPlugin / Unlock Mode / 斜杠命令
    └── Modules/
        ├── ChatBar.lua         # 一期模块：快捷聊天频道条
        ├── InstanceCD.lua      # 二期模块：副本 CD 监控 HUD 与小队通报
        └── PadRing.lua         # 三期模块：多页自定义手柄功能环与硬件探针
```

---

## 已内置模块

### 1. 快捷聊天频道条（ChatBar）

弥补 EllesmereUI Chat 模块缺少快捷频道切换入口的空白：

* **一键切换常用频道**：默认展示 `说 / 喊 / 队 / 团 / 会 / 综 / 交 / 世 / 组 / 掷`，并可在设置中按需开启 `团队通知 / 战场 / 官员 / 密语回复 / 就位确认`。
* **国服动态数字频道匹配**：通过 `GetChannelList()` 按名称关键词自动识别当前角色的**综合 / 交易 / 大脚世界频道 / 寻求组队**编号，无需死记 `/1` `/2` `/4` `/5`。
* **切换频道保留已输入草稿**：输入框已有未发送文字时点击其他频道按钮，自动切换频道前缀且保留草稿（已针对 12.x Secret Strings 做安全隔离）。
* **12.1 引擎防污染设计**：不 Hook 暴雪 `ChatFrameEditBox` 焦点/显示事件，并在副本/PvP 聊天锁定期（`C_ChatInfo.InChatMessagingLockdown()`）安全防护。
* **EllesmereUI 深度集成**：
  * 设置面板独立分区：`XY 工具箱 -> 快捷聊天条`（常规 / 频道开关 / 外观布局三页签），支持 EUI 全局搜索。
  * 解锁模式（Unlock Mode）：打开 EUI 解锁模式即可自由拖拽与吸附对齐，点击移动框小齿轮直达设置页。
  * 主题同步：通过 `EllesmereUI.RegisterSkin` 实时跟随 EUI 底色、字体与强调色。

### 2. 副本 CD 监控（InstanceCD）

针对国服《魔兽世界：无限》1 小时五人本 CD 规则设计，底层支持三种模式随时切换：

* **三种规则模式**：
  * **全局 1 小时 CD（默认）**：所有五人本共享 1 小时 CD，战网账号共享、进本即计时，可选开启「今日首趟豁免」。
  * **同副本独立 1 小时 CD**：按副本独立计时，自动合并血色修道院 / 厄运之槌 / 玛拉顿等关联分组。
  * **经典滚动窗口**：每小时最多 N 次（默认 5 次/小时），达上限自动红字预警。
* **智能防误判**：区分跑尸释放灵魂、出本修装备或 `/reload` 重进同一未重置副本，不重复计 CD；自动监听系统副本重置消息。
* **精简倒计时 HUD**：
  * 接入 EUI 解锁模式拖动对齐与主题换肤，底部细进度条直观显示剩余时间；
  * 鼠标悬停展示预计解禁时刻与窗口内各角色进本明细；
  * **左键点击**：一键通报剩余 CD 到队伍/团队/副本频道（单人时仅本地显示，不刷主城白字）；**右键点击**：直达设置页。
* **快捷命令**：`/xy cd`（打开设置）、`/xy cd start`（手动补记 1h 倒计时）、`/xy cd clear`（清空记录）、`/xy cd announce`（手动通报）。

### 3. 手柄多页功能环（PadRing）

面向《魔兽世界：无限》原生 Gamepad UI + EllesmereUI，不依赖 ConsolePort，补齐官方功能环不可定制与任务物品翻找繁琐的短板：

* **单键呼出 + 左右切页**：支持「点按开关（A 确认 / B 取消）」与「按住呼出（松手释放）」双模式，默认 `LB / RB` 平级左右切页（可切换为十字键左右切页），兼容 Xbox 14 键标准手柄（如 `PADRSTICK`）与联想拯救者 C700 额外 4 键映射（如 `[` / `F13`）。
* **多页自由组合（1~6 页）**：默认内置 `出行/常用`、`自动任务物品`（动态扫描任务日志与背包可用任务物品）、`自动药水/食物`、`技能/工具`（集成副本 CD 通报 / 掷点 / 就位确认）。
* **所见即所得拖拽编辑器**：支持 `/xy pad edit` 打开圆环编辑器，直接从法术书、背包、坐骑、玩具或宏界面拖入任意槽位，右键清空。
* **12.1 战斗安全架构**：脱战预构建 `SecureActionButtonTemplate` + `SecureHandler` 受保护分页与纯数学 8 扇区判定，战斗中可安全呼出、切页、喝药或放技能。
* **快捷命令**：`/xy pad`（打开设置）、`/xy pad edit`（拖拽编辑槽位）、`/xy pad test`（测试呼出）、`/xy pad probe`（手柄硬件/EUI 状态探针）、`/xy pad key <键名>`（自定义呼出按键）。

---

## 多 PC 快速部署与游戏内验证

### 1. 在家里电脑克隆仓库并建立软链接

```powershell
git clone https://github.com/mengciwai/XYTools.git
cd XYTools

# 方式 A：自动扫描本机 WoW 客户端并交互选择 AddOns 目录
.\scripts\link-addon.ps1

# 方式 B：直接指定你的魔兽世界无限客户端 AddOns 目录
.\scripts\link-addon.ps1 -AddOnsPath "D:\World of Warcraft\<你的无限服目录>\Interface\AddOns"
```

如需解除链接（不会删除源码）：

```powershell
.\scripts\link-addon.ps1 -AddOnsPath "D:\World of Warcraft\<你的无限服目录>\Interface\AddOns" -Unlink
```

> 建议游戏内同时安装 `BugGrabber` + `BugSack`，方便第一时间捕获任何 Lua 报错。

### 2. 回家进游戏验证清单

1. **角色选择界面 -> 插件**：确认列表中出现 `XYTools`（且未标红过期；若客户端小版本号更新导致标红，可先勾选“加载过期插件”并用 `/dump select(4, GetBuildInfo())` 查看当前版本号后更新 `XYTools.toc`）。
2. **默认界面检查**：进入游戏后左下角应出现快捷聊天条（默认 `说 喊 队 团 会 综 交 世 组 掷`，未组队/无公会/未加入的频道默认自动隐藏）。
3. **频道切换测试**：
   * 点击 `说`、`会`、`世`、`组` 等按钮，确认输入框激活并切到对应频道；
   * 先输入一段文字不发送，再点另一个频道按钮，确认草稿保留且频道前缀正确切换；
   * 点击 `掷`，确认执行 `/roll 1-100`。
4. **EUI 设置面板测试**：
   * 输入 `/xy` 或 `/xyt`，确认直接打开 EllesmereUI 面板并定位到侧边栏底部的 `XY 工具箱 -> 快捷聊天条`；
   * 确认没有出现 EUI 的违规弹窗提示；
   * 依次测试「常规 / 频道开关 / 外观布局」三页控件实时生效，并在 EUI 侧边栏搜索框搜「快捷聊天条」或「按钮宽度」确认全局搜索可命中。
5. **EUI 解锁模式测试**：
   * 点击设置页的「切换 EUI 解锁模式」（或直接打开 EUI 解锁模式），拖动 `XY 快捷聊天条` 到聊天框下方/上方对齐，退出解锁模式后 `/reload` 确认位置持久化。

---

## 后续扩展新模块规范

得益于单插件多模块架构，后续新增第二个能力只需两步：

1. 在 `XYTools/Modules/` 下新建 `NewFeature.lua`，定义 `defaults`、`OnEnable`、`GetPluginModuleSpec`（以及可选的 `GetUnlockElements` / `OnSkinUpdate` / `OnReset`），末尾调用 `ns:RegisterModule("NewFeature", Mod)`。
2. 将 `Modules\NewFeature.lua` 添加到 `XYTools/XYTools.toc`（放在 `PluginPanel.lua` 之前）。
