# 荒岛小营地｜21 件游戏美术资源包

版本 1.0.0 · 2026-11-28

## 已交付

21 张独立 PNG 已全部生成并按原施工清单命名：角色四方向 4 张、地表 3 张、可采集资源 5 张、建筑 2 张、背包图标 7 张。18 张使用真实 Alpha 透明背景，3 张地表为不透明纹理。统一为暖色 Q 版手绘风格。

解压后先打开 preview.html 查看整套素材。它是离线素材目录，支持底色切换和 3×3 地表平铺；不需要联网。预览页是资源展示，不是可玩的游戏。

## 包内内容

- assets/characters/：hero_down、hero_up、hero_left、hero_right。
- assets/terrain/：terrain_grass、terrain_sand、terrain_water。
- assets/nodes/：node_tree、node_stone、node_fiber、node_berry、node_coconut。
- assets/buildings/：building_campfire、building_hut。
- assets/icons/：icon_axe、icon_wood、icon_stone、icon_fiber、icon_rope、icon_berry、icon_coconut。
- data/asset_manifest.json：实际尺寸、透明通道、显示尺寸、锚点、缩放、SHA-256。
- godot/island_art_library.gd：Godot 4 资源加载与视觉映射示例。
- docs/GODOT_INTEGRATION.md：具体接入步骤、尺寸与锚点表。
- docs/PRODUCTION_PROMPTS.md：实际生成提示词与树的修订记录。
- docs/QA_REPORT.md：已完成的检查及验收范围。
- AI_INTEGRATION_TASK.txt：可直接交给开发 AI 的接入任务。

## 使用要点

PNG 保留生成时的原始高分辨率像素：20 张是 1254×1254，树是 1024×1536。游戏显示尺寸仍为角色96×96、树128×192、其他资源96×96、篝火128×128、木屋256×256、图标40×40、地表64×64。使用清单中的实际映射，不要按旧的目标制作尺寸计算缩放。

树干、脚底与建筑南侧底边锚点已经做了视觉校准，属于近似视觉值。建筑逻辑占地继续为篝火2×2、木屋3×3。角色为4张静态站姿；火焰、水波、地面阴影、界面与文字沿用代码绘制方案。

## 给开发 AI

打开 AI_INTEGRATION_TASK.txt，把其中内容连同本包交给负责 Demo 的 AI。它包含需要读取的文件、视觉映射规则和接入后的验收事项。

## 检查范围

全部 PNG 的数量、路径、格式、真实透明、主体未触碰画布边缘已检查；以游戏尺寸完成了深色和草绿色背景合成检查，图标可辨认，地表3×3平铺未见明显硬接缝。Godot 4.7.2 隔离导入实测21/21通过，视觉锚点映射与7个图标控件配置通过。完整结果见 docs/QA_REPORT.md。

当前包是美术资产交付。实际工程中的玩法、碰撞、遮挡、存档和通关需要开发 AI 在接入后运行验收。中文字体使用项目已有字体，本包没有附带字体文件。
