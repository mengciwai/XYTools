# XYTools 开发进度与跨 PC 交接记录

> 每次在公司或家里完成一个阶段后更新本文件并推送至 GitHub，方便另一台 PC 新开会话立刻了解现状。

## 当前状态（2026-12-03）

* **版本**：`v0.2.0`
* **仓库**：`https://github.com/mengciwai/XYTools`（Public，`main` 分支）
* **最新验证结果**：
  * 一期 `ChatBar` 模块已在家里 PC 国服《魔兽世界：无限》验证通过；
  * 二期 `InstanceCD`（副本 CD 监控）模块已完成开发与静态检查，待回家 PC `git pull` + `/reload` 实测验证。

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
  - EUI 设置面板 3 页签（常规 / 频道开关 / 外观布局）+ 解锁模式自由拖拽对齐
- [x] 家里 PC 国服无限服实战验证通过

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

---

## 待规划 / 后续迭代池（Phase 2+）

* `ChatBar` 体验增强候选（按实际使用反馈挑着做）：
  * 自定义数字频道关键词（允许用户在面板里手动填自定义频道名）
  * 频道按钮排序 / 自定义按钮文字 / 右键快捷动作
  * 锚定跟随聊天框或自动随聊天框空闲淡出联动
* 新模块候选（待用户提出具体痛点后立项）：
  * 可直接利用 `EllesmereUI.RegisterQuestTrackerRow`（无限服任务追踪增强）或 `EllesmereUI.RegisterMerchantItemCallback`（商人界面物品标记）等官方钩子。
