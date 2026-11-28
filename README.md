# 荒岛小营地 island-camp

一个**学习项目**：探索如何用 AI 完成一次完整的游戏开发——从施工规格、代码实现、自动验收到美术接入，全程由 AI（OpenCode + GLM）在人类监督下完成，人类负责试玩与方向决策。

成品是一个 Godot 4 俯视角 2D 荒岛生存建造 Demo：制作石斧、采集资源、点燃篝火、搭建木屋、管理饥渴生存值，最后在小屋睡到次日通关；支持完整本地存读档。一局约 5–10 分钟。

## 技术栈

- Godot 4.6.3（gl_compatibility 渲染），静态类型 GDScript，文本场景
- 1280×720 设计分辨率（canvas_items 等比），支持 1920×1080
- 玩法数值全部来自 `data/*.json`（单一数值来源），运行时映射为有类型数据
- 21 张 Q 版 PNG 素材（AI 生成，按资产清单的锚点/缩放接入）
- 六种操作短音为运行时代码合成（AudioStreamWAV），无外部音频文件
- 三档存档体系：普通档 / 备份 / 安全档，run_id 轮次隔离、原子写入
- 自动验收：无头逻辑测试 + 渲染环境正常输入管线全流程驱动

## 快速开始

```bash
# 编辑器打开
/Applications/Godot.app/Contents/MacOS/Godot --path ~/Documents/godot/island-camp

# 直接游玩
/Applications/Godot.app/Contents/MacOS/Godot --path ~/Documents/godot/island-camp scenes/main.tscn
```

操作：WASD 移动 · 按住 E 采集/交互 · C 制作 · B 建造 · Tab 背包 · 1/2 吃浆果/椰子 · Esc 关闭/暂停。建造模式中可移动，预览实时变绿/红。

> 字体获取：`assets/fonts/NotoSansCJKsc-Regular.otf` 因体积不入库，按 `assets/fonts/FETCH_INSTRUCTIONS.md` 一行命令下载；缺失时自动回退系统字体。

## 自动验收

```bash
# 无头逻辑与规则测试（58项）
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . tests/logic_tests.tscn
# map1/map2 存档兼容（M01–M08，22项；需先跑一次 tests/save_fixtures.tscn）
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . tests/map_compat_tests.tscn
# 渲染环境完整流程驱动（50项，请勿操作鼠标键盘）
/Applications/Godot.app/Contents/MacOS/Godot --path . tests/playthrough.tscn
```

所有测试使用独立测试数据目录，不会触碰正常试玩存档。当前结果：逻辑 58/58、地图兼容 22/22、全流程 50/50。

## 目录

| 路径 | 内容 |
|---|---|
| `scripts/core/` | GameState（唯一运行时状态）、GameData、占位/素材视觉、程序音效 |
| `scripts/systems/` | 背包/制作/建造/存档服务，交互控制器 |
| `scenes/` + `scripts/ui/` | 世界、角色、建筑场景与 HUD/面板组件 |
| `data/` | 玩法数值、固定地图、资产清单（单一数值来源） |
| `docs/` | 施工规格、验收标准与报告、改动清单 |
| `tests/` | 三套自动验收 + map1 存档样本生成器 |
| `artifacts/screenshots/` | 实机运行截图（10张） |

## 文档索引

- `docs/BUILD_GUIDE.md`——完整施工规格（玩法规则、UI、里程碑）
- `docs/ACCEPTANCE_V2.md` + `docs/ACCEPTANCE_REPORT.md`——验收清单与逐项结果
- `docs/V02_CHANGELOG.md`——v0.2 改动文件清单与目的
- `PROGRESS.md`——施工进度、已修复问题、用户指令记录
- `ASSET_SOURCES.md`——素材来源与许可证记录

## 开发过程记录

项目按交接包分两个阶段完成：

1. **v0.1**：从冻结规格实现完整玩法闭环（M0–M4）+ 素材接入 + 程序音效，自动验收全绿；
2. **v0.2**：按审查反馈修复渲染层级/交互状态问题，新开局地图布局（旧档兼容 map_version {1,2}），UI 全量重排，完整验收。

过程中所有失败都被追到具体根因（见 PROGRESS.md"施工中发现并修复的问题"），验收以真实运行结果为准。
