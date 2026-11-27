# 荒岛小营地 功能占位版 验收报告

- 报告日期：2026-11-28（美术接入后更新）
- 版本口径：**美术接入版**（21 张正式 PNG 已按素材包清单接入并全流程验证；画风观感需用户最终确认）
- 环境：Godot 4.6.3.stable.official.7d41c59c4（macOS 26.3.2，Apple Silicon，可渲染 GUI）
- 证据目录：`artifacts/screenshots/`、`tests/`、`docs/art_pack/`
- 结论总览：规则层 57/57 + 全流程 50/50 在真实素材下复验通过；受限项在文末如实列出。

## 执行方式说明

1. `tests/logic_tests.tscn`（无头）：57 项规则级断言，覆盖材料事务、建造校验、生存数值、存档往返。运行：`Godot --headless --path . tests/logic_tests.tscn`
2. `tests/playthrough.tscn`（渲染）：50 项检查，自标题画面起以**引擎输入管线**（Input.parse_input_event / action_press，即正常输入通道）驱动完整通关：新开局→石斧→7树4石3纤维→4绳→篝火→点燃→木屋→泉眼饮水→休息通关→回标题→继续游戏恢复世界。运行：`Godot --path . tests/playthrough.tscn`
3. 与正常开局明确分离：上述为专用测试场景，不属于游戏内容；游戏本体入口为 `scenes/main.tscn`。

## A 规则与材料

| ID | 结果 | 执行 | 证据 |
|---|---|---|---|
| A01 | 通过 | 无头+驱动 | A01-initial/inventory/clock；P01-initial |
| A02 | 通过 | 无头+驱动 | A02-craft-axe/no-repeat；P02-axe |
| A03 | 通过 | 无头 | A03-rope-locked/build-locked（石斧前锁定无扣料） |
| A04 | 通过 | 无头 | A04-missing-material |
| A05 | 通过 | 驱动 | P03 逐点采集，终值木28 石12 纤维9 |
| A06 | 通过 | 驱动 | P04-ropes、P05、P07：余木2 纤维1 石0 绳0，两建筑各一 |
| A07 | 通过 | 无头 | A07-dismantle（返木20石8绳4，纤维不增） |
| A08 | 通过 | 无头 | A08-no-double-refund |
| A09 | 通过 | 无头+驱动 | A09-craft-once/no-negative；B08-no-repeat |

## B 采集与移动

| ID | 结果 | 执行 | 证据 |
|---|---|---|---|
| B01 | 通过 | 驱动 | B01-speed（2秒窗口直线/斜向位移同量级） |
| B02 | 通过（间接） | 代码+驱动 | 海水格回退实现于 player.gd；驱动全程行走未穿水。**树冠遮挡视觉需人工复核** |
| B03 | 通过（间接） | 代码+驱动 | 唯一最近目标+稳定ID平局；驱动13次选位验证 target_id |
| B04 | 部分验证 | 代码 | 松E/移动/切目标/开面板取消均已实现；专项逐条驱动未做 |
| B05 | 通过 | 无头+驱动 | A05-tree-removed；B08-node-drained |
| B06 | 通过 | 无头 | B06-empty/respawn（90有效秒补满） |
| B07 | 通过 | 无头 | B07-timer（再生剩余秒入档） |
| B08 | 通过 | 驱动 | B08（长按不重复结算） |

## C 建造与交互

| ID | 结果 | 执行 | 证据 |
|---|---|---|---|
| C01 | 通过 | 驱动 | P05-campfire（占2×2 扣木6石4） |
| C02 | 通过 | 无头 | C02-zone/protected/spring（含具体原因） |
| C03 | 通过 | 无头 | C03-far（>320px 拒绝） |
| C04 | 通过 | 无头 | C04-no-fire |
| C05 | 通过 | 无头 | C05-exact-ok/over（fire_distance_ok 注入 384.0/384.1 精确边界） |
| C06 | 通过 | 无头 | C06-blocked/open（BFS 注入封路拒绝） |
| C07 | 通过 | 无头 | C07-duplicate；驱动放置均为单次提交 |
| C08 | 部分验证 | 代码 | Esc/右键退出预览已实现；未专项驱动（驱动放置全部一次成功） |
| C09 | 通过（间接） | 结构+驱动 | 模态 Control MOUSE_STOP 隔离；驱动卡片点击未发生世界穿透 |
| C10 | 通过 | 驱动 | P06-ignited；P09-reload-state（读档后 lit 保持） |
| C11 | 部分验证 | 代码 | 拆火留屋逻辑存在（A07 同路径）；休息缺火提示未专项驱动 |

## D 生存与状态

| ID | 结果 | 执行 | 证据 |
|---|---|---|---|
| D01 | 通过 | 无头 | D01-decay（120秒 饱食-10 饮水-15，浮点容差内） |
| D02 | 通过 | 无头 | D02-frozen（MODAL 60秒无变化） |
| D03 | 通过 | 无头 | D03-berry/full-reject |
| D04 | 通过 | 无头 | D04-coconut/full-reject |
| D05 | 通过 | 驱动 | D05-spring（thirst 41→99.9，泉眼按E补满） |
| D06 | 通过 | 无头 | D06-single-drain（双空只扣一份生命） |
| D07 | 部分验证 | 代码+待人工 | 夜幕≤0.35实现于 world.gd；画面效果需人工复核 |

## E 睡眠、失败与存档

| ID | 结果 | 执行 | 证据 |
|---|---|---|---|
| E01 | 部分验证 | 代码 | 条件缺项逐条列出已实现；驱动全程满足条件未触发缺项路径 |
| E02 | 通过 | 驱动 | P08-sleep/E02-costs（次日06:00；饱食-10 饮水-15） |
| E03 | 通过（间接） | 驱动 | 驱动于日间（约14:00）完成休息 |
| E04 | 通过 | 驱动 | 3秒过渡期间 State.tick 冻结，次日时刻精确 06:00 |
| E05 | 部分验证 | 代码 | 完成后不再重复弹首次通关卡已实现；驱动仅休息一次 |
| E06 | 通过 | 驱动 | P09-reload-state（run_id/建筑/点燃/物资一致恢复） |
| E07 | 通过 | 无头 | E07-backup-recover/bad-kept（坏档保留） |
| E08 | 通过 | 无头 | E08-version（版本不支持明确报错） |
| E09 | 部分验证 | 无头 | safe-low-no（条件不满足不更新安全档）；死亡路径未完整驱动 |
| E10 | 通过（设计核实） | 代码 | 全部计时基于有效秒累加，无墙钟依赖，离线自然不推进 |
| E11 | 部分验证 | 代码 | 确认框实现；取消路径未专项驱动 |
| E12 | 通过 | 无头 | E12-merge（ever_completed 单调合并） |
| E13 | 通过 | 无头 | E13-isolated（新轮回退不跨轮） |
| E14 | 通过（间接） | 驱动 | P09 全量重建世界并回 PLAYING |
| E15 | 通过（间接） | 驱动+代码 | 木屋建成后任务直接进入休息阶段，无绳索补缴 |

## F 美术、UI与交付

- [x] 1280×720 与 1920×1080 实际截图各一（artifacts/screenshots/01…05；真实素材后色彩密度502–1462种颜色）。
- [x] 中文字体随工程：Noto Sans CJK SC（OFL 1.1，许可证在 assets/fonts/LICENSE.txt）。
- [x] 21 项正式 PNG 已按清单接入：实际尺寸/uniform_scale/图内锚点由 godot/island_art_library.gd 应用；SHA-256 校验 31/31；来源记录见 ASSET_SOURCES.md。
- [x] 树/资源/人物/建筑均为独立可交互对象；未把参考图铺成背景。
- [x] 角色四方向为独立图片（hero_left/right 不用翻转）；转向时由加载器按各自锚点重映射，脚底pivot同一水平线（y≈1166/1167）。
- [x] 采空浆果/椰子低饱和 modulate；占用与交互不变。
- [x] 预览与最终建筑视觉位置、实际占地一致（2×2/3×3）；木屋固定朝向。
- [x] 主线通过正常输入从新开局走完（真实素材下复验 50/50）。
- [x] 源码可打开，启动命令见 README；Godot 版本与平台已记录。
- [x] 保存路径 user://runs/<run_id>/，损坏回退已验证；无 API 密钥、账号、远端依赖。
- [ ] **画风/比例/遮挡观感需用户肉眼最终确认（AI 无图像输入能力；数据层已验证渲染健康）**。
- [ ] **声音未实现**：规格允许不阻塞，列入 M5 缺项。
- [ ] **Windows 导出未验证**：本机无 Windows；导出模板未安装（受限项）。

## 数值与规格差异记录

1. ACCEPTANCE.md E02 行文写“食10水10”，与 data/balance.json（cost_hunger 10 / cost_thirst 15）及 BUILD_GUIDE 第9节（饱食-10 饮水-15）不一致。按 README 约定优先级（数值以 JSON 为准）实现为 **-10/-15**。
2. Godot 4.6.3 与规格核查版 4.7.2 的 API 差异已在实现中等价处理（Rect2.intersects_segment/distance_to、DirAccess.remove_recursive 不存在）。

## 施工中发现并修复的问题

1. interaction_controller 误继承 Node 却调用 CanvasItem 绘制 → 脚本编译失败 → 世界初始化中断（表现为无角色）。
2. sleep_dim 全屏遮罩创建后未隐藏（alpha=0 不可见但拦截所有 UI 点击）。
3. night_rect 全屏 ColorRect 默认 STOP 拦截世界点击 → 改 IGNORE。
4. State.tick 无调用者（生存/时钟/再生/自动存档未运转）→ 由世界 _process 驱动。
5. UI 资源条依赖引擎自动节点名（多实例带 @后缀）→ 显式命名。
6. 相机 make_current 在 add_child 之前调用。
7. 标题"开始新游戏"无防连点守卫。
8. 角色运动模式 GROUNDED→FLOATING（俯视角标准）。
9. 世界放置确认改为以点击事件坐标为准（相机平滑未就位也点不错）。

## 启动方法

```
# 编辑器打开
/Applications/Godot.app/Contents/MacOS/Godot --path ~/Documents/godot/island-camp
# 直接游玩
/Applications/Godot.app/Contents/MacOS/Godot --path ~/Documents/godot/island-camp scenes/main.tscn
# 无头逻辑验收（57项）
/Applications/Godot.app/Contents/MacOS/Godot --headless --path ~/Documents/godot/island-camp tests/logic_tests.tscn
# 渲染完整流程验收（50项，需可渲染环境，勿操作鼠标键盘）
/Applications/Godot.app/Contents/MacOS/Godot --path ~/Documents/godot/island-camp tests/playthrough.tscn
```
