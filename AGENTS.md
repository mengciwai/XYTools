# XYTools — Agent Context & Development Guidelines

> 本文件供任意 PC 上新开的 AI 会话自动加载，确保多台设备（公司 / 家里）无需依赖历史聊天即可无缝接续开发。

## 1. 项目定位与目标环境

* **项目仓库**：`https://github.com/mengciwai/XYTools`（公开个人仓库，分支 `main`）
* **插件名称 / 目录**：`XYTools`（目录名、`.toc` 文件名与 EUI Plugin ID 保持一致）
* **目标游戏环境**：**《魔兽世界：无限》（国服 / WoW Forever）**
  * Blizzard 游戏类型：`camelot`
  * 底层引擎：**12.1 引擎** + 经典/无限内容
  * `.toc` Interface 版本号：**`16001`**（同时在 `.toc` 中保留 `120000..120105` 兼容正式服）
  * 运行时客户端判断：`EllesmereUI.IS_FOREVER == true`（或 `ns:IsForeverClient()`）
* **宿主框架**：[EllesmereUI](https://ellesmereui.com/)（官方源码：`https://github.com/EllesmereGaming/EllesmereUI`）
* **语言风格**：面向国服玩家，优先保证 `zhCN` 体验与国服频道/习惯适配，同时维护 `enUS` 兜底。

## 2. 架构设计（单插件 + 内部多模块）

`XYTools` 采用单一 WoW AddOn 容器，通过内部模块注册中心持续扩展多个独立能力：

```text
XYTools/
├── XYTools.toc          # 加载顺序：Locales -> Core -> Modules\* -> PluginPanel
├── Locales.lua          # zhCN / zhTW / enUS 双语表 (ns.L)
├── Core.lua             # SavedVariables (XYToolsDB)、模块注册、EUI RegisterSkin 联动
├── Modules/
│   ├── ChatBar.lua      # 一期模块：快捷聊天频道条（已在家中 PC 游戏内验证通过，已升级输入框下方吸附）
│   ├── InstanceCD.lua   # 二期模块：五人本 1 小时 CD 监控 HUD 与小队一键通报（待回家验证）
│   ├── PadRing.lua      # 三期模块：无限服原生手柄多页自定义功能环与硬件探针（待回家验证）
│   └── QuestBar.lua     # 四期模块：战斗安全快捷任务物品栏 + 废弃任务物品 Tooltip 提示（待验证）
└── PluginPanel.lua      # 汇总所有模块调用 EllesmereUI.RegisterPlugin / Unlock Mode / 斜杠命令
```

**新增模块的标准步骤**：
1. 在 `XYTools/Modules/` 新建 `<ModuleName>.lua`，定义 `defaults`、`OnEnable`、`GetPluginModuleSpec`（可选 `OnInitialize`、`OnSkinUpdate`、`OnReset`、`GetUnlockElements`），末尾调用 `ns:RegisterModule("<ModuleKey>", Mod)`。
2. 在 `XYTools/XYTools.toc` 中将新文件加入 `PluginPanel.lua` **之前**。
3. 更新 `Locales.lua` 中英文词条与 `docs/PROGRESS.md`。

## 3. EllesmereUI 集成与 12.1 引擎红线（严禁违反）

详细 API 签名见 `docs/ELLESMERE_API.md`，以下为必须遵守的硬约束：

1. **命名与分区限制**：
   * `RegisterPlugin(id, spec)` 的 `id` 和模块 `key` 必须满足 ASCII 正则 `^%a[%w_%-]*$`（≤ 40 字符）。
   * `label`（侧边栏分区名）和 `title` 均为纯文本，**禁止以 `Ellesmere` 或 `EUI` 开头**，也不可与 EUI 内置分区名冲突。
   * 只能在自己的插件分区下注册模块与页签，**严禁**尝试往 EUI 原生分区（如 `Chat`）插页签或 Hook `EllesmereUI:RegisterModule`。
2. **禁止碰私有字段**：
   * 严禁读写 `EllesmereUI._*` 等下划线开头的内部字段。
3. **全局搜索预构建安全（`IsSearchPrebuild`）**：
   * EUI 全局搜索会以 stub widget factory 预执行 `buildPage`。`buildPage` 内只调用 `EllesmereUI.Widgets` 构建控件，不要产生注册事件、改实时框体或启动计时器等副作用；若必须创建自定义框体，先判断 `if not EllesmereUI.IsSearchPrebuild() then ... end`。
4. **Unlock Mode 注册时序与调用方式**：
   * `EllesmereUI:RegisterUnlockElements` 必须在 `EllesmereUI.RegisterPlugin` **之后**调用，否则 `EllesmereUI.GetPluginModuleKey` 返回 `nil`。
   * 切换解锁模式是冒号方法：`EllesmereUI:ToggleUnlockMode()`。
5. **12.1 引擎防污染（Taint）与 Secret Values 红线**：
   * **严禁**对暴雪 `ChatFrame*EditBox` 使用 `HookScript`（如 `OnShow` / `OnEditFocusGained` / `OnTextChanged`），否则会污染 `chatType` 导致副本/PvP 聊天锁定期吞消息。
   * **严禁**将自定义框体锚定到受 Edit Mode 保护的 `ChatFrame1` 并解析其几何尺寸；自定义框体应独立挂在 `UIParent` 上，交由 EUI Unlock Mode 定位。
   * 读取输入框文本或战斗相关返回值前，必须检查 `type(v) == "string"` 且 `not (issecretvalue and issecretvalue(v))`。
   * 发送/打开聊天前检查 `C_ChatInfo.InChatMessagingLockdown()`。
6. **Windows 脚本编码安全**：
   * `scripts/*.ps1` 保持纯 ASCII 英文提示与注释，避免 Windows PowerShell 5.1 在无 BOM UTF-8 下乱码或语法报错。

## 4. 多 PC 协作与调试约定

* **软链接开发**：每台 Windows PC 克隆后运行 `.\scripts\link-addon.ps1` 创建 Junction 指向 `<WoW目录>\Interface\AddOns\XYTools`，改代码后进游戏 `/reload` 即刻生效。
* **游戏内调试排障**：
  * 报错排查优先让用户贴 `BugSack` 堆栈，或 `/reload` 后读取 `WTF\Account\<账号>\SavedVariables\!BugGrabber.lua`；
  * 状态排查可 `/reload` 后读取 `WTF\Account\<账号>\SavedVariables\XYTools.lua`；
  * 视觉排版排查直接让用户贴游戏截图。
* **跨 PC 交接习惯**：每次完成一个功能里程碑或修复重要问题后，顺手更新 `docs/PROGRESS.md` 并提交推送到 `origin/main`。
