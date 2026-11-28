# v0.2 改动文件清单与目的

依据：island_camp_v02_handoff（AI_START_V02.md / TASKS.md / 世界与UI方案 / ACCEPTANCE_V2.md）
执行环境：Godot 4.6.3.stable.official（macOS 26.3.2，Apple Silicon）

## 批次 0：保护基线与修正验收

| 文件 | 目的 |
|---|---|
| `scripts/systems/save_service.gd` | 新增测试隔离根 `test_root`/`set_test_root()`/`_rooted()`：所有存档路径（主档/备份/安全档/元数据/活动指针）在测试模式下移入 `user://_test_*/`；修正拼接前缀剥离 bug |
| `tests/logic_tests.gd` | 隔离根配置与拒绝清理守卫（未配置即退出码2）；打印实际 user:// 路径；E13 恒真断言替换为真实校验（安全档归属当前轮 + 跨轮安全档拒绝） |
| `tests/playthrough.gd` | 同上隔离；B08 恒真(`or true`)替换为浆果多库存节点长按只结算一次 + 松开再按第二次结算；1080p 截图真实尺寸断言；引擎版本记录 |
| `tests/save_fixtures.gd` `.tscn`（新增） | 在换图前用当前 map_version=1 生成三态真实存档样本（新局/已建营地点燃/已休息完成）于 `user://_test_fixtures/` |

## 批次 1：世界显示与交互问题

| 文件 | 目的 |
|---|---|
| `scripts/world/world.gd` | W02 泉眼由 `z_index=-5` 世界根下移入 YSort 层（地表之上、与人物脚底互排序）；W03 `PlacementOverlayView` 内部类：预览网格/占地框/门口格由覆盖层自身 `_draw()` 绘制（修复 draw 信号指向 World 的归属错误），并新增与成品同 asset_id/锚点的半透明建筑预览（绿/红 tint） |
| `scripts/world/building.gd` | W05 建筑根节点移至占地南侧底边中点（Y排序原点），Art 本地归零，碰撞形状相对上移半足迹（世界碰撞位置不变）；W04 `FlameView` 内部类：火焰由自身节点绘制，基点对齐素材木柴中心（锚点上方24px），不再沿用旧占位图坐标 |

## 批次 2：地图与存档兼容

| 文件 | 目的 |
|---|---|
| `scripts/core/game_state.gd` | 新增 `run_map_version`：新局=Data.map_version(2)，`apply_loaded_snapshot` 读取快照自带版本 |
| `scripts/systems/save_service.gd` | 序列化写入 `State.run_map_version`（不再无条件写模板版本）；`validate_snapshot` 改为显式兼容集合 {1,2}；主档/备份/安全档同一条验证 |
| `data/world.json` | 替换为 world_v2_candidate（map_version=2；仅11处资源坐标变化，ID/类型/产量/总数/地形/出生/泉眼/营地区不变）；旧图保留于 `docs/art_pack/world_map1_reference.json` |
| `scripts/player/player.gd` | 相机 offset=(-96,-128)，zoom 保持 1（首屏可见泉眼与近处资源） |
| `tests/map_compat_tests.gd` `.tscn`（新增） | M01–M08：新局写2、map1样本恢复坐标与版本1、营地样本往返、map2状态往返、交替加载、双版本坏档回退、双版本safe、未知地图版本拒绝 |

## 批次 3：统一界面（ui_layout_v2.json）

| 文件 | 目的 |
|---|---|
| `scripts/ui/ui_kit.gd` | v2 视觉系统（V02_VISUAL_SPEC 配色）；`mk_button` 主/次/禁用样式；32×32 关闭按钮；`StatusRow` 具名状态行；`cost_chip` “已有/需要”芯片（缺项标红+文字缺口） |
| `scripts/ui/ui_controller.gd` | 全量按 v2 矩形重排：状态卡(24,24,264,124)三行、任务卡(24,160,264,128~148)含引导关闭入口、居中材料条(440,24,400,52)、时间+小地图(1076,24,180,168)、左下短帮助(24,648,240,48)、六项工具栏(288,624,704,72)名称/数量/快捷键分离、制作(340,160,600,400)/背包(320,144,640,432)/建造选择(936,208,320,400)带标题栏+关闭按钮、建造确认卡(936,280,320,328)绑定 `build_confirm_btn` 并按合法性同步禁用；食物按钮（工具栏+背包）统一走 `can_consume_food` |
| `scripts/core/game_state.gd` | 提取无副作用 `can_consume_food()`，UI 状态与消费事务共用；事务端校验保留 |

## 批次 4：美术整合与反馈

| 文件 | 目的 |
|---|---|
| `scripts/world/world.gd` | `GroundDecor`：固定种子低对比明暗色块、稀疏草叶、草→沙/沙→水岸线柔化；核心10×8空地装饰大幅减少；无碰撞无新资源 |
| `scripts/ui/title.gd` | 标题背景复用实际营地画面（`camp_view_clean.png`，由流程驱动生成）；有存档突出“继续”、无存档突出“开始新游戏”的主次样式 |
| `tests/playthrough.gd` | 新增截图节点：制作面板、背包面板、合法/非法建造预览、无HUD完成营地（兼作标题背景源）、1080p背包 |

## 不变项复核

- 玩法规则、配方材料、建筑占地/门口/解锁链、交互距离、碰撞半径、六类库存、休息与有效时间规则：未改动。
- 建造模式移动能力（用户确认行为）保留，预览合法性随移动重校验。
- 存档结构字段不变（map_version 语义为“每轮地图版本”，save_version 保持 1）。
