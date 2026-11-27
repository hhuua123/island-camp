# 素材来源记录（ASSET_SOURCES）

更新日期：2026-11-28

## 21 张核心 PNG（已接入）

- 来源：用户提供素材包 `island_mvp_art_assets_v1.zip`（AI_INTEGRATION_TASK.txt 指示接入）。
- 生成方式：原创 AI 生成（清单记录 generation_tool=built-in imagegen；提示词与修订记录见 `docs/art_pack/PRODUCTION_PROMPTS.md`）。
- 校验：`docs/art_pack/checksums.sha256`，接入前 31/31 文件 SHA-256 全部通过。
- 实际尺寸/缩放/锚点：`data/asset_manifest.json`（schema v2，状态 generated_visual_checked；锚点精度 approximate_visual_reviewed）。
- 静态质检：`docs/art_pack/QA_REPORT.md`（透明合成、3×3 平铺、图标可辨性）；Godot 导入实测 `docs/art_pack/godot_validation.json`。
- 许可证：素材包未随附许可证文件；为用户自产原创素材，按"用户提供物"记录，未引入第三方商业素材或既有 IP。

### 接入映射（视觉层专用，规则数值不经此层）

- 世界精灵：`godot/island_art_library.gd` 的 `apply_world_sprite`（offset = 源尺寸/2 − 图内锚点；等比缩放 uniform_scale；线性过滤）。
- 地表：三张 1254×1254 整图各 Lanczos 缩为一张 64×64 瓦片，进入既有 TileMapLayer；逻辑格子/碰撞/海岸规则仍为 64×64 设计。
- 图标：`apply_icon`，TextureRect 40×40 等比居中。
- 建筑缩略图：直接复用建筑图等比缩放（未另生成缩略图）。
- 程序绘制（未使用素材）：角色头像区、泉眼、火焰与光晕、夜幕、接触阴影、建造预览、小地图、UI 文字。
- 采空外观：浆果/椰子采空时对 Sprite2D 施加低饱和 modulate，占用与交互规则不变。

## 字体

- `assets/fonts/NotoSansCJKsc-Regular.otf`：Noto CJK，OFL 1.1，来源 https://github.com/notofonts/noto-cjk，许可证见同目录 LICENSE.txt。

## 占位素材（已被替换）

- 2026-11-27/28 的代码占位图保留为兜底路径（素材缺失时自动回退），不再作为交付外观。
