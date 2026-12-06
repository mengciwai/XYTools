# XYTools 开发进度与跨 PC 交接记录

> 每次在公司或家里完成一个阶段后更新本文件并推送至 GitHub，方便另一台 PC 新开会话立刻了解现状。

## 当前状态（2026-12-06）

* **版本**：`v0.4.1`
* **仓库**：`https://github.com/mengciwai/XYTools`（Public，`main` 分支）
* **最新验证与修复**：
  * 远程诊断家里 PC `XYTools.lua` SavedVariables，定位 `PLAYER_LOGIN` 缺少模块级 `xpcall` 故障隔离，导致 `PadRing`/`QuestBar` 阶段出现异常时直接中断 `ns:InitPluginPanel()`（进而导致 EUI 侧边栏 `XY 工具箱` 消失）；
  * `v0.4.1` 已在 `Core.lua` / `PluginPanel.lua` 引入全链路 `xpcall` 故障隔离、内置错误日志落盘（`XYToolsDB._errors` + `XYToolsDB._diag`，无需 BugGrabber 即可远程查看报错堆栈）及 `/xy diag` 命令，并对 `PadRing.lua`（`pcall` 事件注册、控制按钮模板与任务日志扫描防护）及 `QuestBar.lua`（`pcall` 与 Secret Value 防护）完成加固。
  * 一期 `ChatBar`、二期 `InstanceCD` 已在家里 PC 实际记录进本数据；三期 `PadRing` 与四期 `QuestBar` 待 `/reload` 复验。

---

## 已完成里程碑

### Phase 0 — 工程基础设施
- [x] 调研 `EllesmereGaming/EllesmereUI` 源码（确认 `PLUGINS_API` v7、`SKINNING_API` v4、无限服 `16001` / `camelot`、`EllesmereUIChat` 无快捷频道栏）
- [x] 确定「单插件（`XYTools`）+ 内部多模块」架构
- [x] 初始化 GitHub 公开仓库 `mengciwai/XYTools`
- [x] 配置多 PC 工程环境（`.gitattributes`、`.gitignore`、`.luarc.json`、`.vscode/*`）
- [x] 编写 Windows 一键 Junction 软链接脚本 `scripts/link-addon.ps1`
- [x] 沉淀跨 PC AI 上下文文档（`AGENTS.md`、`docs/ELLESMERE_API.md`、`docs/PROGRESS.md`）

### Phase 1 — 核心框架 + 快捷聊天频道条 (`ChatBar`)
- [x] `XYTools/Core.lua`：模块化注册、SavedVariables 默认值合并/重置、`EllesmereUI.RegisterSkin` 主题实时联动
- [x] `XYTools/PluginPanel.lua`：接入 `EllesmereUI.RegisterPlugin`（侧边栏 `XY 工具箱`）、Unlock Mode 与 `/xy` `/xyt` `/xytools` 命令
- [x] `XYTools/Modules/ChatBar.lua`：
  - 基础频道（说/喊/队/团/警/战/会/官/密）
  - 国服无限服动态数字频道自动匹配（综合/交易/大脚世界频道/寻求组队）
  - 实用按钮（掷点 `/roll`、就位确认 `/readycheck`）
  - 切换频道保留已有草稿 + 12.1 Secret Value 与聊天锁定期防护
  - 默认集成在聊天输入框正下方（12.1 零污染数值坐标对齐，支持等宽铺满、间距/XY 微调、极简底色条/色块风格、常驻/悬停/仅打开输入框显示，并兼容切换回自由 Unlock Mode）
  - EUI 设置面板 3 页签（常规 / 频道开关 / 外观布局）
- [x] 家里 PC 国服无限服实战验证通过（输入框下方吸附升级待复验）

### Phase 2 — 副本 CD 监控 (`InstanceCD`)
- [x] 调研 CurseForge（`Nova Instance Tracker` / `Instance Reset Timer` / `Forever Dungeon Tracker`）与 NGA（`WuxianCD`）机制
- [x] `XYTools/Modules/InstanceCD.lua`：
  - 支持 3 种 CD 规则模式可切换（默认「全局 1 小时 CD」，同时支持「同副本独立 1 小时 CD（含血色/厄运/玛拉顿分组）」与「经典滚动窗口 N 次/小时」）
  - 战网账号共享 `SavedVariables` 持久化、可选「今日首趟豁免」、可调冷却时长（30~120 分钟）
  - 跑尸/修理回同一未重置副本自动防误判，监听 `CHAT_MSG_SYSTEM` 重置提示（12.1 Secret Value 安全校验）
  - 屏幕精简 HUD（状态灯 + 倒计时 + 底部进度条 + 悬停全账号进本明细），接入 EUI Unlock Mode 与主题同步
  - 左键点击 HUD 一键通报 CD 到队伍/团队/副本频道（单人仅本地显示，12.1 聊天锁定期防护），右键直达设置面板
  - 支持快捷斜杠命令：`/xy cd`、`/xy cd start`、`/xy cd clear`、`/xy cd announce`
- [ ] 家里 PC 国服无限服进本/重置/通报实战验证

### Phase 3 — 多页手柄功能环 (`PadRing`) 与原生手柄拓展专题
- [x] 调研无限服原生 Gamepad UI、EllesmereUI（`PadGamepadUI` / `PadNative`）、ConsolePort 及双设备（Xbox 标准手柄 + 联想拯救者 C700 掌机额外 4 键）方案，沉淀规划文档 `docs/GAMEPAD_PLAN.md`
- [x] `XYTools/Modules/PadRing.lua`：
  - 单键呼出多页 8 槽功能环（支持「点按开关 A 确认 / B 取消」与「按住呼出松手释放」双手感，兼容 C700 映射键 `[`/`F13` 与 Xbox `PADRSTICK` 等任意按键）
  - 平级左右切环（默认 `LB / RB` 切页、十字键选槽，可选切换为十字键左右切页；同时支持右/左摇杆 360° 指向与鼠标/虚拟光标选向）
  - 默认内置 4 页（可扩展 1~6 页）：`出行/常用`、`自动任务物品页`（动态扫描任务日志与背包可用任务物品）、`自动药水/食物页`、`技能/工具页`（原生集成副本 CD 一键通报、掷点、就位确认、快捷编辑与重载）
  - 12.1 战斗安全设计：脱战预构建 `SecureActionButtonTemplate` + `pressAndHoldAction`/`typerelease` + `SecureHandlerWrapScript` 受保护分页与纯数学 8 扇区判定，战斗中可安全呼出、切页与吃药/放技能，无 taint 且兼容 `ActionButtonUseKeyDown` 任意值
  - 内置独立拖拽槽位编辑器（`/xy pad edit`）直接从法术书/背包/坐骑/玩具/宏拖入，右键清空
  - 内置 Phase 0 手柄硬件探针（`/xy pad probe` 或 EUI 设置面板一键触发），方便回家直接检测 C700 背键透传状态与 EUI 手柄状态
  - 完整接入 `EllesmereUI.RegisterPlugin`（常规按键 / 环页配置 / 外观手感三页签）、`Unlock Mode` 与实时主题同步
- [ ] 家里 PC 国服无限服实机验证 `PadRing`（含 Xbox & 拯救者 C700 串流、战斗内外施法/切页）
- [ ] 家里 PC 完成 `docs/GAMEPAD_PLAN.md` Phase 0 摸底（`/fstack` 原生手柄按键/施法条框体名、`LB+RB+上` 任务追踪器焦点、`EllesmereUI SteamDeck d-pad helper` 背包试水），随后评估实施 Phase 2（`PadSkin` 原生手柄 EUI 换肤）

### Phase 4 — 任务物品助手 (`QuestBar`)
- [x] `XYTools/Modules/QuestBar.lua`：
  - 四重来源抓取可用任务物品（任务追踪器特殊物品 + 全背包可用任务道具 + 触发新任务道具），支持横向/纵向网格、无物品自动隐藏、Shift+右键屏蔽与恢复
  - 12.1 战斗安全 `SecureActionButtonTemplate`（战斗中可直接点击使用，布局变动自动脱战排队）、冷却转圈与堆叠数量显示
  - 三层废弃任务物品 Tooltip 提示（`TooltipDataProcessor.AddTooltipPostCall`）：原生 `questID` / `QuestieDB` 自动联动 / 本地曾关联任务记忆 / 保守未匹配提示，内置经典钥匙/节杖/护符防误删白名单，绝不自动删除
  - 完整接入 `EllesmereUI.RegisterPlugin`（常规功能 / 外观布局两页签）、`Unlock Mode`、主题同步与 `/xy quest` 斜杠命令
- [ ] 游戏内实战验证快捷栏点击、战斗中使用及废弃物品 Tooltip 判定

---

## 待规划 / 后续迭代池（Phase 2+）

* `ChatBar` 体验增强候选（按实际使用反馈挑着做）：
  * 自定义数字频道关键词（允许用户在面板里手动填自定义频道名）
  * 频道按钮排序 / 自定义按钮文字 / 右键快捷动作
  * 锚定跟随聊天框或自动随聊天框空闲淡出联动
* 新模块候选（待用户提出具体痛点后立项）：
  * 可直接利用 `EllesmereUI.RegisterQuestTrackerRow`（无限服任务追踪增强）或 `EllesmereUI.RegisterMerchantItemCallback`（商人界面物品标记）等官方钩子。
