# 施工进度（按 AGENTS.md 要求逐阶段更新）

版本口径：**功能占位版**（21张正式素材未生成，按规格以代码占位图施工；正式素材提示词见 docs/ART_PROMPTS.md）。

## 环境记录

- 引擎：Godot 4.6.3.stable.official.7d41c59c4（/Applications/Godot.app，Apple Silicon arm64）
  - 规格核查版本为 4.7.2；按 AGENTS.md 允许使用环境已有稳定小版本并记录差异。
  - 4.6.3 与本项目相关 API（TileMapLayer、gl_compatibility、canvas_items 缩放、JSON、SystemFont）均存在，无需升级工程。实测差异：`Rect2.intersects_segment`/`distance_to`、`DirAccess.remove_recursive` 在 4.6.3 不存在，已用等价实现（Liang-Barsky 线段求交、手写点-矩形距离、手写递归删除），不影响规格行为。
- 系统：macOS 26.3.2，具备可渲染 GUI 环境，满足“无头检查不算视觉验证”的要求。
- 字体：已随工程打包 assets/fonts/NotoSansCJKsc-Regular.otf（16.4MB）与 OFL 许可证 LICENSE.txt，来源 https://github.com/notofonts/noto-cjk。
- 交接 ZIP：island_mvp_handoff_v1.zip 已展开至项目根，含参考图 reference/island_concept.png。
  - 已知限制：本 AI 无图像输入能力，无法直接查看参考图内容；画风比对需用户在最终截图中人工确认，不影响占位版施工。

## M0 环境与空工程 — 已完成

- [x] project.godot：1280×720、canvas_items/keep、gl_compatibility、完整输入映射、Data/State 自动加载。
- [x] scenes/main.tscn + scripts/main.gd：窗口最小尺寸、Noto CJK 字体接入、标题↔游戏切换。
- [x] README 增补实际启动方式。
- 验证：`--headless --editor --quit` 导入/解析通过；无头运行主场景无脚本错误。
- Git 检查点：`29714e4`（字体后已移出版本库，见 assets/fonts/FETCH_INSTRUCTIONS.md）。

## M1 世界、角色、HUD — 已完成（占位素材）并验收

- [x] world.json 椭圆地形 → TileMapLayer（64×48，程序化占位瓦片）。
- [x] 34 个资源节点 + 泉眼 + 营地区 + 保护格；统一 Y 排序遮挡；角色四向、220px/s、对角归一化、镜头平滑限制边界；海水不可走。
- [x] HUD：状态卡/任务卡/顶部资源条/日期+小地图/底部操作条/左下提示（可关闭引导）/建造卡；标题画面三按钮。
- 验证：渲染模式运行截图（见 artifacts/screenshots/）。

## M2 采集、物资与制作 — 已完成

- [x] InventoryService/CraftingService：原子事务、解锁、材料不足提示、不产生负数。
- [x] InteractionController：唯一最近合法目标、稳定ID平局、视线检查（排除自身）、按住进度、取消条件（移动/松开/切目标/开面板/目标消失）、成功后必须松开再结算（B08）。
- [x] 浆果/椰子90有效秒再生（仅 PLAYING 计时）；采空节点保留占用。
- 验证：无头逻辑测试 A01–A09、B06、B07 全部通过。

## M3 建造与拆除 — 已完成

- [x] BuildService：冻结的六步校验顺序与七条错误文案；预览与提交共用同一验证函数；BFS 通道校验；连续双击只建一个；全额拆除按实例ID一次退款。
- [x] 建造选择/放置预览（绿/红+原因）/右下建造卡（鼠标进入UI保留最后预览格）/世界点击与卡片确认单一提交。
- [x] 点燃篝火（E，无额外材料，程序火焰常亮）。
- 验证：无头逻辑测试 C02–C07、A06/A07/A08 通过；384px 精确边界以 fire_distance_ok 注入测试。

## M4 生存、休息、死亡、存档 — 已完成

- [x] SurvivalSystem：仅 PLAYING 推进；饱食12s/饮水8s；单项为0生命-1/s不叠加；死亡冻结。
- [x] 任务派生固定顺序；休息条件逐条列出；3秒淡出不推进计时；固定消耗饱食-10/饮水-15（数值以 data/balance.json 为准；ACCEPTANCE.md E02 文案写“食10水10”，与 JSON/主指南 -10/-15 不一致，按约定优先级以 JSON 为准并在验收报告记录）。
- [x] SaveService：run_id 三档（普通/备份/安全）+ 元数据 ever_completed 单调持久化；原子写入（临时文件→回读校验→替换）；主档损坏回退备份且保留坏档；版本不支持明确报错；跨轮回退隔离。
- 验证：无头逻辑测试 D01–D06、E06/E07/E08/E12/E13 通过；UI 级读档往返由流程驱动器验证。

## 测试与验收状态

- tests/logic_tests.tscn（无头）：**57 项，0 失败**。
- tests/playthrough.tscn（渲染，正常输入管线驱动）：**50 项，0 失败**（标题→开局→石斧→7树4石3纤维→4绳→篝火→点燃→木屋→饮水→休息通关→回标题→读档恢复，全流程）。
- 截图：artifacts/screenshots/ 共5张（720p×4 + 1080p×1），像素级健康检查通过（非空帧/非纯色）。
- 逐项验收：docs/ACCEPTANCE_REPORT.md（通过/失败/未验证/部分验证如实标注）。

## 用户试玩反馈驱动的调整（2026-11-28）

1. **建造中允许移动**：BUILDING 状态解锁角色移动（BUILD_GUIDE 8.1 原文“人物停在原处”按用户指令覆盖）；世界时间仍冻结；预览合法性随玩家位置实时重算（移动>2px即重校验）。
2. **篝火/木屋占位贴图填满冻结占地**：篝火按2×2（128×128）重绘（石圈外径约110）、木屋按3×3（192×192）重绘、火焰与光晕同步放大。占地/碰撞/校验数值不变（规格要求换图不得改占地）。

## 施工中实测发现并修复的问题（2026-11-27/28）

1. interaction_controller 曾继承 Node 却调用 draw_*（CanvasItem 方法）→ 脚本编译失败 → 世界初始化中断、角色未创建（表现为“有岛无小人”）。已改为 HighlightView(Node2D) 委托绘制。
2. UI 资源条 get_node("HBoxContainer/Count") 依赖引擎自动命名，多实例时名字带 @后缀 → 找不到节点、每帧报错。已显式命名 HBox/Count。
3. 相机 make_current() 在 add_child 之前调用 → “不在树内设为当前相机”错误。已调整顺序。
4. 标题“开始新游戏”无防连点保护 → 人工与驱动同时点击可能叠出双世界。已加启动守卫。
5. 角色 CharacterBody2D 默认 GROUNDED 模式不适合俯视角，已改 FLOATING。
6. 驱动器协程曾因硬取值（如 State.nodes["tree_11"]）在异常状态下中断 → 已全部改为安全取值，并加 600 秒看门狗与点击重试。
7. 4.6.3 API 差异记录：Rect2.intersects_segment / Rect2.distance_to / DirAccess.remove_recursive 不存在，已用等价实现。

## M5 美术与声音 — 美术接入完成（视觉版待用户确认）

- 用户提供素材包 island_mvp_art_assets_v1.zip：21 张 PNG（20张1254×1254，树1024×1536），SHA-256 31/31 校验通过。
- 接入方式：godot/island_art_library.gd（offset=源/2−图内锚点、uniform_scale 等比、线性过滤）；地表整图缩入既有 TileMapLayer 64×64 瓦片；图标 TextureRect 40×40；建筑缩略图直接复用建筑图。
- 视觉只作用于 Sprite2D/TextureRect；碰撞半径、2×2/3×3占地、交互距离、配方材料零改动。
- 采空浆果/椰子以低饱和 modulate 表达；接触阴影/泉眼/火焰/夜幕/UI 保持代码绘制。
- 素材来源与许可证：ASSET_SOURCES.md；提示词与QA：docs/art_pack/。
- 声音已接入（2026-11-28）：代码合成六种操作短音——采集（咔嗒）、制作（叮叮）、建造（闷响）、饮水（泡泡三连）、成功（上行琶音）、失败（低频钝嗡）；AudioStreamWAV 运行时生成，无外部音频文件；Esc暂停菜单含音量滑条，默认 0.6。BGM 仍为可选项未做。
- 验证：真实素材下渲染全流程 50/50 通过；截图色彩密度 502–1462 种颜色（占位版约300），720p×4 + 1080p×1 全部健康；**画风/比例/遮挡观感仍需用户肉眼确认（AI无图像输入）**。

## M6 实际运行、导出与交接 — 进行中

- [x] 当前环境实跑（macOS 渲染模式）。
- [ ] Windows 导出包（本机无 Windows：将区分“已导出”与“未运行验证”）。
- [ ] 验收报告（逐项通过/失败/未验证 + 证据路径）。
