# 施工进度（按 AGENTS.md 要求逐阶段更新）

版本口径：功能占位版（21张正式素材未生成，按规格以代码占位图施工）。

## 环境记录

- 引擎：Godot 4.6.3.stable.official.7d41c59c4（/Applications/Godot.app，Apple Silicon arm64）
  - 规格核查版本为 4.7.2；按 AGENTS.md 允许使用环境已有稳定小版本并记录差异。
  - 4.6.3 与本项目相关的 API（TileMapLayer、gl_compatibility、canvas_items 缩放、JSON、SystemFont）均存在，无需升级工程。
- 系统：macOS 26.3.2，具备可渲染 GUI 环境，可满足“无头检查不算视觉验证”的要求。
- 字体：已随工程打包 assets/fonts/NotoSansCJKsc-Regular.otf（16.4MB）与 OFL 许可证 LICENSE.txt，来源 https://github.com/notofonts/noto-cjk。
- 交接 ZIP：island_mvp_handoff_v1.zip 已展开至项目根，含参考图 reference/island_concept.png。
  - 已知限制：本 AI 无图像输入能力，无法直接查看参考图内容；画风比对需用户在最终截图中人工确认，不影响占位版施工。

## M0 环境与空工程 — 已完成

- [x] project.godot：1280×720、canvas_items/keep、gl_compatibility、完整输入映射（WASD/方向键、E、1、2、C、B、Tab、右键取消）。
- [x] scenes/main.tscn + scripts/main.gd：空主场景，设置最小窗口 1280×720，自检标签。
- [x] README 增补实际启动方式（macOS 本机二进制路径）。
- 验证证据：`Godot --headless --path . --editor --quit` 导入/解析检查通过；`--headless` 运行主场景日志无脚本错误（详见验收报告）。
- Git 检查点：M0 提交。

## M1 角色、固定地图、UI占位 — 未开始（下一步）

- 计划：Config/GameState 自动加载、world.json 椭圆地形 TileMapLayer、34 个资源节点、泉眼、角色移动与镜头、HUD 占位、小地图、中文字体接入。

## M2 采集、物资与制作 — 未开始

## M3 建造与拆除 — 未开始

## M4 生存、休息、死亡、存档 — 未开始

## M5 美术与声音 — 受环境限制

- 无生图工具；按规格交付占位版 + 21项缺图清单与提示词（docs/ART_PROMPTS.md 已含全部提示词）。

## M6 实际运行、导出与交接 — 未开始
