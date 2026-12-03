# EllesmereUI Developer API Quick Reference

> 整理自 `EllesmereGaming/EllesmereUI` 源码（`PLUGINS_API.md` v7、`SKINNING_API.md` v4、`EllesmereUI_Widgets*.lua`、`EUI_UnlockMode.lua`），供后续开发新模块时直接查阅。

---

## 1. Plugin API (`EllesmereUI.PLUGIN_API_VERSION = 7`)

### 注册插件分区：`EllesmereUI.RegisterPlugin(id, spec) -> boolean`

* `id`：`^%a[%w_%-]*$`（≤ 40 字符），建议与插件目录名一致（本项目为 `"XYTools"`）。
* `spec`：
  * `label`（必填）：侧边栏分区标题，纯文本，≤ 32 UTF-8 字符，**不可**以 `Ellesmere`/`EUI` 开头。
  * `position`（可选）：`"bottom"`（默认）或 `"top"`。
  * `modules`（必填）：1～20 个模块配置表：
    * `key`（必填）：模块 ID（同 `id` 格式，在插件内唯一）。
    * `title`（必填）：侧边栏行名称 & 顶部标题（纯文本，≤ 48 UTF-8 字符）。
    * `description`（可选）：标题下方说明（≤ 300 字符，允许颜色代码）。
    * `pages`（必填）：1～20 个页签名称数组（纯文本，不含 `|` 转义）。
    * `buildPage(pageName, parent, yOffset) -> totalHeight`（必填）：自上而下构建页面，返回 `math.abs(y)`。
    * `getHeaderBuilder(pageName)`（可选）：返回 `function(headerFrame, width) -> height` 渲染固定头部（如实时预览）。
    * `onPageCacheRestore(pageName)`（可选）：从缓存恢复显示时刷新。
    * `onReset()`（可选）：定义后自动启用面板底部 Reset 按钮。
    * `onModuleLeave()`（可选）：切离该模块时触发。
    * `searchPrebuild`（可选，默认 `true`）：设为 `false` 可跳过全局搜索预构建。

### 辅助函数

* `EllesmereUI.OpenPlugin(id [, moduleKey [, pageName]]) -> boolean`（战斗中返回 `false`）
* `EllesmereUI.GetPluginModuleKey(id, moduleKey) -> string | nil`（返回 `"plugin:<id>:<moduleKey>"`）
* `EllesmereUI.IsPluginRegistered(id) -> boolean`
* `EllesmereUI.IsSearchPrebuild() -> boolean`
* `EllesmereUI:GetActiveModule()` / `EllesmereUI:RefreshPage(forceRebuild)` / `EllesmereUI:InvalidateModulePageCache(fullKey)`

---

## 2. Widgets API (`local W = EllesmereUI.Widgets`)

所有方法返回 `frame, rowHeight`，按 `y = y - h` 递减布局：

| 方法 | 签名 | 说明 |
| --- | --- | --- |
| `W:SectionHeader` | `(parent, text, yOffset, tooltip)` | 分组标题 |
| `W:Toggle` | `(parent, text, yOffset, getValue, setValue, tooltip)` | 单行开关 |
| `W:Slider` | `(parent, text, yOffset, minVal, maxVal, step, getValue, setValue, tooltip, pixel)` | 单行滑块 |
| `W:Dropdown` | `(parent, text, yOffset, values, getValue, setValue, order, tooltip)` | 单行下拉框 |
| `W:Checkbox` | `(parent, text, yOffset, getValue, setValue, tooltip)` | 单行复选框 |
| `W:ColorPicker` | `(parent, text, yOffset, getValue, setValue, hasAlpha)` | 单行取色器 |
| `W:Button` / `W:WideButton` | `(parent, text, yOffset, onClick [, btnWidth])` | 单按钮 |
| `W:WideDualButton` | `(parent, text1, text2, yOffset, onClick1, onClick2 [, btnWidth])` | 双按钮行 |
| `W:WideTripleButton` | `(parent, t1, t2, t3, yOffset, fn1, fn2, fn3 [, btnWidth, disabledOpts])` | 三按钮行 |
| `W:DualRow` | `(parent, yOffset, leftCfg, rightCfg)` | 双列混排（最常用） |
| `W:TripleRow` | `(parent, yOffset, leftCfg, midCfg, rightCfg, splits)` | 三列混排 |
| `W:Spacer` | `(parent, yOffset, height)` | 空白间隔 |

`W:DualRow` 单个槽位 `cfg` 支持的 `type`：
* `"toggle"`：`{ type="toggle", text, getValue, setValue, tooltip, disabled, disabledTooltip }`
* `"slider"`：`{ type="slider", text, min, max, step, getValue, setValue, tooltip, disabled, disabledTooltip }`
* `"dropdown"`：`{ type="dropdown", text, values, order, getValue, setValue, tooltip, disabled, disabledTooltip }`
* `"colorpicker"`：`{ type="colorpicker", text, getValue, setValue, hasAlpha, tooltip, disabled, disabledTooltip }`
* `"spacer"`：`{ type="spacer" }`（留空半行）

---

## 3. Unlock Mode API（解锁模式移动框）

```lua
local elem = EllesmereUI.MakeUnlockElement({
    key = "XYTools_MyFrame",
    label = "显示名称",
    group = L.PLUGIN_LABEL,
    order = 1,
    getFrame = function() return myFrame end,
    getSize  = function() return myFrame:GetSize() end,
    isHidden = function() return not db.enabled end,
    savePos  = function(key, point, relPoint, x, y) ... end,
    loadPos  = function(key) return db.pos end,
    clearPos = function(key) ... end,
    applyPos = function(key) ... end,
    elementOptions = {
        module = EllesmereUI.GetPluginModuleKey("XYTools", "MyModule"),
        page = "常规",
    },
})
EllesmereUI:RegisterUnlockElements({ elem }, "XYTools")
```

* 触发解锁模式：`EllesmereUI:ToggleUnlockMode()`（注意是冒号调用）。

---

## 4. Skinning API (`EllesmereUI.RegisterSkin`, `S.apiVersion = 4`)

```lua
EllesmereUI.RegisterSkin("XYTools", function(S)
    -- 容器原语: S.Shell(frame[, opts]), S.Panel(frame[, opts]), S.Inset(inset)
    -- 控件原语: S.Button, S.EditBox, S.Checkbox, S.Dropdown, S.ScrollBar, S.Tab, S.CloseButton, S.ItemButton
    -- 主题查询: S.IsEnabled(), S.GetStyle(), S.GetAccentColor(), S.GetPanelColor(), S.GetFont()
    -- 实时监听: S.OnLooksChanged(fn)
end)
```

---

## 5. 其他可用的 EUI 官方扩展钩子（后续扩展备用）

* **WoW Forever 任务追踪器装饰（v5）**：`EllesmereUI.RegisterQuestTrackerRow(id, fn [, width])` / `EllesmereUI.RefreshQuestTrackerRows()`（仅限无限服 + Custom Quest Tracker 开启时；严禁放 `SecureActionButtonTemplate`）。
* **商人界面物品标记（v6）**：`EllesmereUI.RegisterMerchantItemCallback(id, fn)` / `EllesmereUI.RefreshMerchantItems()`（在 EUI 扩展商人网格/列表视图上叠加标记，如已收集/可学习/垃圾提示）。
* **冷却管理器图标叠加（v2）**：`EllesmereUI.GetCDMIconsForSpell(spellID [, out])`（只读图标，创建自己的子框体叠加显示，禁止往图标写字段）。
