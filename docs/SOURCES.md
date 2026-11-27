# 官方资料与适用边界

以下资料用于核对引擎能力和资源导入方法，检索日期为2026-11-26。玩法数值、UI尺寸、21项资源预算与阶段划分是本项目设计决定，不是文档中的官方推荐。稳定版链接内容可能随引擎更新，施工时以实际锁定版本文档为准。

| 资料 | 支持本包中的内容 |
|---|---|
| [Godot macOS下载](https://godotengine.org/download/macos/) | 设计时核查标准稳定版4.7.2；实际工程须记录版本 |
| [Godot文本场景](https://docs.godotengine.org/en/stable/engine_details/file_formats/tscn.html) | 场景可以文本形式维护，便于AI编辑 |
| [GDScript静态类型](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/static_typing.html) | 类型标注及提前发现部分错误 |
| [命令行教程](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html) | 启动、无头检查和导出能力 |
| [TileMaps](https://docs.godotengine.org/en/stable/tutorials/2d/using_tilemaps.html) | 瓦片与地形组织 |
| [Resources](https://docs.godotengine.org/en/stable/tutorials/scripting/resources.html) | 静态数据容器；区别于对象运行时状态 |
| [存读档](https://docs.godotengine.org/en/stable/tutorials/io/saving_games.html) | JSON序列化与本地存读档基础；安全档和事务规则由本包补充 |
| [图片导入](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_images.html) | PNG、纹理导入、2D无损设置、过滤与重复模式 |
| [2D动画](https://docs.godotengine.org/en/stable/tutorials/2d/2d_sprite_animation.html) | AnimatedSprite2D与AnimationPlayer；本版先用简化动作 |
| [多分辨率](https://docs.godotengine.org/en/stable/tutorials/rendering/multiple_resolutions.html) | 基准视口、Canvas Items与Keep等缩放选项 |
| [Noto CJK官方仓库](https://github.com/notofonts/noto-cjk) | 中文字体取得入口；随所选字体保留实际许可证 |

本包没有推荐或接入付费生图API，没有附带第三方角色或商业素材。参考图是本对话中生成的设计参考。若未来添加外部资产，在ASSET_SOURCES.md逐项记录原始URL、作者/生成方式、许可和修改说明。
