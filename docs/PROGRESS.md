# XYTools 开发进度与跨 PC 交接记录

> 每次在公司或家里完成一个阶段后更新本文件并推送至 GitHub，方便另一台 PC 新开会话立刻了解现状。

## 当前状态（2026-12-03）

* **版本**：`v0.1.0`
* **仓库**：`https://github.com/mengciwai/XYTools`（Public，`main` 分支）
* **最新验证结果**：**一期骨架与 `ChatBar` 模块已在家里 PC 的国服《魔兽世界：无限》客户端验证通过。**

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

---

## 待规划 / 后续迭代池（Phase 2+）

* `ChatBar` 体验增强候选（按实际使用反馈挑着做）：
  * 自定义数字频道关键词（允许用户在面板里手动填自定义频道名）
  * 频道按钮排序 / 自定义按钮文字 / 右键快捷动作
  * 锚定跟随聊天框或自动随聊天框空闲淡出联动
* 新模块候选（待用户提出具体痛点后立项）：
  * 可直接利用 `EllesmereUI.RegisterQuestTrackerRow`（无限服任务追踪增强）或 `EllesmereUI.RegisterMerchantItemCallback`（商人界面物品标记）等官方钩子。
