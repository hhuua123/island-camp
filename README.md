# 荒岛小营地 Demo 开发交接包

版本：1.0.0｜规格日期：2026-11-26｜目标：把本目录交给 AI 编程助手，做出一个可运行、可通关、可存读档的 Q 版 2D 荒岛生存建造 Demo。

本包交付的是施工规格、冻结数据、素材生产规范与验收标准。它不是已完成的游戏工程，也没有包含21张正式游戏素材。`reference/island_concept.png` 是本次设计的风格参考图。

## 使用方法

1. 解压整个目录，在 AI 编程工具中打开这个目录；已有项目则将本包放入独立子目录并明确项目根路径。
2. 给 AI 发送 `AI_START.md` 中的启动指令。
3. AI 按 `docs/BUILD_GUIDE.md` 的顺序实现，先交可玩的占位版，再替换美术。
4. 验收依据为 `docs/ACCEPTANCE.md`。若AI没有生图能力，应交付完整功能版与缺失素材报告，不把美术阻塞变成整个工程停工。

## 文件入口

| 文件 | 用途 |
|---|---|
| AI_START.md | 可直接发送给 AI 的启动指令 |
| AGENTS.md | 本项目执行约定与阶段交付要求 |
| docs/BUILD_GUIDE.md | 完整施工指南，规则、UI、架构、阶段与美术接入 |
| docs/ACCEPTANCE.md | 功能、视觉、存档和交付验收 |
| docs/ART_GUIDE.md | 画风、镜头、色板、尺寸、锚点和资产生产方法 |
| docs/ART_PROMPTS.md | 统一提示词和21张核心素材的主题要求 |
| data/*.json | 可直接读取的玩法数值、固定地图和资源清单 |
| reference/island_concept.png | 风格与构图参考；不是运行时地图 |
| docs/SOURCES.md | 官方技术资料与适用边界 |
| docs/HANDOFF_CHECK.md | 本交接包的数据一致性审查；不是游戏运行测试 |

## 约定优先级

用户后续明确指令优先。包内文字规则以 `docs/BUILD_GUIDE.md` 为准；数值以 `data/*.json` 为准；资产参数以 `data/asset_manifest.json` 为准。参考图只约束视觉方向，不能覆盖规则。若发现冲突，记录并修复文档一致性，不自行扩大玩法。更高层的开发环境与权限规则继续生效。

## 最小完成目标

采集、制作石斧、编织绳索、建造并点燃篝火、建造木屋、在木屋休息到次日。生命、饱食、饮水影响过程。退出再进入能恢复同一世界。无须等到夜晚才能通关。

---

## 运行方式（实际环境记录，2026-11-27）

- 引擎：Godot 4.6.3.stable.official.7d41c59c4，macOS（Apple Silicon）。
- 二进制：`/Applications/Godot.app/Contents/MacOS/Godot`
- 打开工程（编辑器）：`/Applications/Godot.app/Contents/MacOS/Godot --path ~/Documents/godot/island-camp`
- 直接运行：`/Applications/Godot.app/Contents/MacOS/Godot --path ~/Documents/godot/island-camp scenes/main.tscn`
- 导入/解析检查（无头，不作为视觉验证）：`/Applications/Godot.app/Contents/MacOS/Godot --headless --path ~/Documents/godot/island-camp --editor --quit`
- 版本差异说明：规格核查版本 4.7.2；本机为 4.6.3 稳定小版本。按 AGENTS.md 允许沿用并记录：本项目用到的 TileMapLayer、gl_compatibility 渲染、canvas_items 缩放在 4.6.3 均受支持，未升级工程。
- 字体：工程内 `assets/fonts/NotoSansCJKsc-Regular.otf`（Noto CJK，OFL 1.1，许可证见同目录 LICENSE.txt）。

## 验收与测试入口

- 无头逻辑验收（57 项，规则/存档/数值）：`/Applications/Godot.app/Contents/MacOS/Godot --headless --path ~/Documents/godot/island-camp tests/logic_tests.tscn`
- 渲染完整流程验收（50 项，正常输入管线驱动从新开局到通关读档；运行时请勿操作鼠标键盘）：`/Applications/Godot.app/Contents/MacOS/Godot --path ~/Documents/godot/island-camp tests/playthrough.tscn`
- 逐项验收结果与受限项：`docs/ACCEPTANCE_REPORT.md`
- 当前进度与修复记录：`PROGRESS.md`

