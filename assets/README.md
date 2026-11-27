# 待生产游戏素材

此目录当前没有正式游戏PNG和字体。规划清单是data/asset_manifest.json，所有21项状态均为planned_not_generated。

AI施工时创建characters、terrain、nodes、buildings、icons、fonts子目录；按照清单路径接入。先通过原生绘制或临时占位图完成玩法，不把缺图当作停止开发的理由。原始生成图另存source目录，验收后的游戏图放在清单路径。

生成工具若不能输出指定尺寸，保留原始图，在资源导入阶段规范化画布与锚点；不要拉伸角色或建筑。运行时不把图片透明边界自动用作建筑占格。
