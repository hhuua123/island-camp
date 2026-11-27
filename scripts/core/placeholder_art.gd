class_name PlaceholderArt
extends Node2D
## 占位视觉：按 asset_id 代码绘制；锚点(0,0)=脚底/地面锚点。
## 若未来正式 PNG 存在（M5），自动改用贴图，不改碰撞与占地。

var asset_id: String = ""
var empty_state: bool = false  # 资源采空后的低饱和外观
var wiggle_t: float = 0.0
var real_sprite: Sprite2D = null
var shadow_node: Node2D = null

static var _rng := RandomNumberGenerator.new()

## 各资产的代码接触阴影尺寸（素材不烘焙投影，按 ART_GUIDE 由代码统一生成）
const SHADOW_SIZES := {
	"hero_down": [16.0, 6.0], "hero_up": [16.0, 6.0], "hero_left": [16.0, 6.0], "hero_right": [16.0, 6.0],
	"node_tree": [24.0, 9.0], "node_stone": [20.0, 7.0], "node_fiber": [16.0, 6.0],
	"node_berry": [18.0, 7.0], "node_coconut": [13.0, 5.0],
	"building_campfire": [50.0, 16.0], "building_hut": [86.0, 20.0],
}


func setup(p_asset_id: String, p_empty := false) -> void:
	asset_id = p_asset_id
	empty_state = p_empty
	_apply_real_or_placeholder()
	queue_redraw()


func _apply_real_or_placeholder() -> void:
	# 正式素材：Sprite2D 由素材包加载器按实际尺寸/等比缩放/图内锚点配置；
	# 碰撞、占地、交互距离全部由父实体节点持有，不经过视觉层。
	if not Data.is_generated_art(asset_id):
		return
	if shadow_node == null:
		shadow_node = Node2D.new()
		shadow_node.name = "CodeShadow"
		shadow_node.draw.connect(_draw_code_shadow)
		add_child(shadow_node)
	if real_sprite == null:
		real_sprite = Sprite2D.new()
		real_sprite.name = "RealArt"
		add_child(real_sprite)
	Data.art_library.apply_world_sprite(real_sprite, asset_id)
	real_sprite.modulate = Color(0.62, 0.62, 0.68, 1.0) if empty_state else Color.WHITE


func _draw_code_shadow() -> void:
	# 素材不烘焙地面投影；接触阴影统一由代码生成（ART_GUIDE 2.1）
	if not Data.is_generated_art(asset_id) or not SHADOW_SIZES.has(asset_id):
		return
	var size: Array = SHADOW_SIZES[asset_id]
	var rx := float(size[0])
	var ry := float(size[1])
	var n := 18
	var pts := PackedVector2Array()
	for i: int in range(n):
		var a := TAU * float(i) / float(n)
		pts.append(Vector2(cos(a) * rx, sin(a) * ry - 1.0))
	shadow_node.draw_colored_polygon(pts, Palette.SHADOW)


func set_wiggle(t: float) -> void:
	wiggle_t = t
	queue_redraw()


func _draw() -> void:
	if has_node("RealArt"):
		return  # 正式素材已渲染，跳过占位绘制
	match asset_id:
		"hero_down", "hero_up", "hero_left", "hero_right":
			_draw_hero(asset_id.substr(5))
		"node_tree":
			_draw_tree()
		"node_stone":
			_draw_stone()
		"node_fiber":
			_draw_fiber()
		"node_berry":
			_draw_berry()
		"node_coconut":
			_draw_coconut()
		"building_campfire":
			_draw_campfire()
		"building_hut":
			_draw_hut()
		"spring":
			_draw_spring()
		_:
			draw_circle(Vector2.ZERO, 10.0, Color.MAGENTA)


# ---------- 人物（三头身，脚底为原点） ----------

func _draw_hero(dir: String) -> void:
	var dim := 1.0 if not empty_state else 0.75
	_draw_contact_shadow(16.0, 6.0)
	var skin := Color(0.95, 0.80, 0.65).darkened(0.0)
	var shirt := Color("#6FA85E").darkened(0.0) if dir != "none" else Color.GRAY
	var pants := Color("#F2E7C9")
	var hat := Color("#D9B96C")
	var hair := Color("#5B4126")
	var shoes := Color("#7A5230")
	var body_shift := 0.0
	if dir == "left":
		body_shift = -4.0
	elif dir == "right":
		body_shift = 4.0
	# 腿与鞋
	draw_rect(Rect2(-12.0 + body_shift, -22.0, 9.0, 16.0), pants.darkened(dim))
	draw_rect(Rect2(3.0 + body_shift, -22.0, 9.0, 16.0), pants.darkened(dim))
	draw_rect(Rect2(-12.0 + body_shift, -8.0, 9.0, 6.0), shoes)
	draw_rect(Rect2(3.0 + body_shift, -8.0, 9.0, 6.0), shoes)
	# 躯干
	draw_rect(Rect2(-15.0 + body_shift, -48.0, 30.0, 27.0), shirt.darkened(dim))
	# 背包（背面/侧面可见）
	if dir == "up":
		draw_rect(Rect2(-11.0, -46.0, 22.0, 18.0), Color("#A9805A"))
	elif dir == "left":
		draw_rect(Rect2(-19.0, -45.0, 8.0, 16.0), Color("#A9805A"))
	elif dir == "right":
		draw_rect(Rect2(11.0, -45.0, 8.0, 16.0), Color("#A9805A"))
	# 头
	draw_circle(Vector2(body_shift, -62.0), 15.0, skin)
	if dir == "up":
		draw_circle(Vector2(body_shift, -63.0), 13.0, hair)
	# 草帽：帽冠+帽檐
	draw_circle(Vector2(body_shift, -70.0), 11.0, hat)
	draw_rect(Rect2(-22.0 + body_shift, -64.0, 44.0, 5.0), hat)
	draw_rect(Rect2(-22.0 + body_shift, -64.0, 44.0, 2.0), Color("#8A6239"))
	# 表情
	if dir == "down":
		draw_circle(Vector2(-5.0 + body_shift, -60.0), 2.0, Color("#3A2A1A"))
		draw_circle(Vector2(5.0 + body_shift, -60.0), 2.0, Color("#3A2A1A"))
		draw_arc(Vector2(body_shift, -55.0), 4.0, 0.3, PI - 0.3, 12, Color("#3A2A1A"), 1.5)
	elif dir == "left":
		draw_circle(Vector2(-8.0, -60.0), 2.0, Color("#3A2A1A"))
	elif dir == "right":
		draw_circle(Vector2(8.0, -60.0), 2.0, Color("#3A2A1A"))


# ---------- 资源 ----------

func _draw_tree() -> void:
	_draw_contact_shadow(22.0, 8.0)
	var dim := 0.55 if empty_state else 1.0
	# 树干
	draw_rect(Rect2(-9.0, -80.0, 18.0, 80.0), Palette.WOOD.darkened(dim))
	draw_rect(Rect2(-9.0, -80.0, 5.0, 80.0), Palette.WOOD.darkened(dim + 0.15))
	# 树冠三层
	draw_circle(Vector2(0.0, -130.0), 40.0, Palette.DEEP_VEGETATION.darkened(dim))
	draw_circle(Vector2(-22.0, -108.0), 26.0, Palette.GRASS.darkened(dim))
	draw_circle(Vector2(22.0, -108.0), 26.0, Palette.GRASS.darkened(dim))
	draw_circle(Vector2(0.0, -98.0), 24.0, Palette.GRASS.lightened(0.05).darkened(dim))


func _draw_stone() -> void:
	_draw_contact_shadow(20.0, 7.0)
	var dim := 0.55 if empty_state else 1.0
	var c := Palette.STONE.darkened(dim)
	draw_circle(Vector2(-12.0, -8.0), 11.0, c)
	draw_circle(Vector2(11.0, -9.0), 13.0, c)
	draw_circle(Vector2(0.0, -20.0), 12.0, c.lightened(0.08))
	draw_circle(Vector2(-4.0, -24.0), 4.0, c.lightened(0.2))


func _draw_fiber() -> void:
	_draw_contact_shadow(16.0, 6.0)
	var dim := 0.55 if empty_state else 1.0
	var base := Palette.FIBER.darkened(dim)
	for i: int in range(7):
		var x := -18.0 + float(i) * 6.0
		var lean := (float(i) - 3.0) * 3.0
		draw_line(Vector2(x, -2.0), Vector2(x + lean, -30.0 - absf(lean) * 0.4), base, 3.0)
	draw_line(Vector2(0.0, -2.0), Vector2(0.0, -26.0), base.lightened(0.1), 2.0)


func _draw_berry() -> void:
	_draw_contact_shadow(18.0, 7.0)
	var dim := 0.55 if empty_state else 1.0
	draw_circle(Vector2(0.0, -16.0), 20.0, Palette.GRASS.darkened(dim))
	draw_circle(Vector2(-8.0, -24.0), 12.0, Palette.DEEP_VEGETATION.darkened(dim))
	if not empty_state:
		for p: Vector2 in [Vector2(-10.0, -12.0), Vector2(2.0, -18.0), Vector2(9.0, -8.0), Vector2(-2.0, -6.0), Vector2(6.0, -24.0)]:
			draw_circle(p, 3.5, Palette.BERRY_RED)
			draw_circle(p + Vector2(-1.0, -1.0), 1.0, Palette.BERRY_RED.lightened(0.3))


func _draw_coconut() -> void:
	_draw_contact_shadow(12.0, 5.0)
	if empty_state:
		return
	draw_circle(Vector2(-7.0, -7.0), 7.5, Palette.COCONUT)
	draw_circle(Vector2(7.0, -6.0), 6.0, Palette.COCONUT.darkened(0.1))
	for p: Vector2 in [Vector2(-9.0, -8.0), Vector2(-6.0, -9.0), Vector2(-7.5, -6.0)]:
		draw_circle(p, 0.9, Color("#4A3A20"))


func _draw_campfire() -> void:
	# 占位篝火按冻结占地 2×2（128×128）绘制，视觉填满占地（用户反馈：此前过小与占地不符）
	_draw_contact_shadow(54.0, 18.0)
	# 石圈（外径约110，覆盖2×2格视觉）
	for i: int in range(10):
		var ang := TAU * float(i) / 10.0
		var p := Vector2(cos(ang) * 48.0, sin(ang) * 30.0 - 26.0)
		draw_circle(p, 11.5, Palette.STONE)
		draw_circle(p + Vector2(-2.5, -2.5), 3.5, Palette.STONE.lightened(0.15))
	# 内圈小石
	for i: int in range(6):
		var ang := TAU * (float(i) + 0.5) / 6.0
		var p := Vector2(cos(ang) * 26.0, sin(ang) * 16.0 - 26.0)
		draw_circle(p, 6.0, Palette.STONE.darkened(0.08))
	# 交错木柴（无火焰，火焰由代码在点燃时叠加）
	draw_set_transform(Vector2(0.0, -30.0), -0.5, Vector2.ONE)
	draw_rect(Rect2(-30.0, -5.0, 60.0, 10.0), Palette.WOOD)
	draw_set_transform(Vector2(0.0, -30.0), 0.5, Vector2.ONE)
	draw_rect(Rect2(-30.0, -5.0, 60.0, 10.0), Palette.WOOD.darkened(0.1))
	draw_set_transform(Vector2(0.0, -28.0), 0.0, Vector2.ONE)
	draw_circle(Vector2(0.0, 0.0), 9.0, Palette.WOOD.darkened(0.25))
	draw_circle(Vector2(-9.0, 5.0), 5.0, Palette.WOOD.darkened(0.2))
	draw_circle(Vector2(9.0, 5.0), 5.0, Palette.WOOD.darkened(0.3))


func _draw_hut() -> void:
	# 占位木屋按冻结占地 3×3（192×192）绘制，视觉填满占地
	_draw_contact_shadow(84.0, 20.0)
	# 墙体（占地3×3=192px，墙宽约170）
	var wall := Rect2(-85.0, -132.0, 170.0, 102.0)
	draw_rect(wall, Palette.WOOD)
	for i: int in range(7):
		var y := -132.0 + float(i) * 15.0
		draw_line(Vector2(-85.0, y), Vector2(85.0, y), Palette.WOOD.darkened(0.2), 2.0)
	draw_rect(Rect2(-85.0, -132.0, 170.0, 4.0), Palette.WOOD.darkened(0.25))
	# 门（朝屏幕下方）
	draw_rect(Rect2(-24.0, -76.0, 48.0, 46.0), Color("#5E3F22"))
	draw_rect(Rect2(-19.0, -71.0, 38.0, 41.0), Color("#71502E"))
	draw_circle(Vector2(12.0, -52.0), 3.0, Palette.UI_SELECT)
	# 茅草屋顶（外缘约192，接近满格）
	var roof := PackedVector2Array([Vector2(-96.0, -132.0), Vector2(0.0, -196.0), Vector2(96.0, -132.0), Vector2(84.0, -122.0), Vector2(0.0, -178.0), Vector2(-84.0, -122.0)])
	draw_colored_polygon(roof, Color("#C9A36A"))
	var roof2 := PackedVector2Array([Vector2(-96.0, -132.0), Vector2(0.0, -196.0), Vector2(96.0, -132.0)])
	draw_polyline(roof2, Color("#8A6239"), 5.0)
	# 顶饰
	draw_circle(Vector2(0.0, -196.0), 7.0, Palette.DEEP_VEGETATION)


func _draw_spring() -> void:
	# 泉眼：易认的小水潭 + 蓝色水滴标记
	draw_circle(Vector2.ZERO, 22.0, Palette.WATER_DEEP)
	draw_circle(Vector2.ZERO, 16.0, Palette.WATER)
	draw_circle(Vector2(-4.0, -3.0), 4.0, Color.WHITE * Color(1, 1, 1, 0.4))
	# 水滴
	var drop := PackedVector2Array([Vector2(0.0, -52.0), Vector2(9.0, -38.0), Vector2(-9.0, -38.0)])
	draw_colored_polygon(drop, Color("#3AA6DD"))
	draw_circle(Vector2(0.0, -38.0), 9.0, Color("#3AA6DD"))
	draw_circle(Vector2(-3.0, -40.0), 2.5, Color(1, 1, 1, 0.5))


func _draw_contact_shadow(rx: float, ry: float) -> void:
	var n := 18
	var pts := PackedVector2Array()
	for i: int in range(n):
		var a := TAU * float(i) / float(n)
		pts.append(Vector2(cos(a) * rx, sin(a) * ry - 1.0))
	draw_colored_polygon(pts, Palette.SHADOW)


# ---------- 地表瓦片（程序化，供 TileMapLayer） ----------

static func make_terrain_texture() -> ImageTexture:
	## 192×64：三格 64×64（草地/沙地/海水），低对比噪声，占位用。
	_rng.seed = 20261126
	var img := Image.create(192, 64, false, Image.FORMAT_RGBA8)
	var grass := Palette.GRASS
	var sand := Palette.SAND
	var water := Palette.WATER
	var deep := Palette.WATER_DEEP
	for y: int in range(64):
		for x: int in range(192):
			var c := grass
			if x >= 64 and x < 128:
				c = sand
			elif x >= 128:
				c = water
			var n := _rng.randf_range(-0.035, 0.035)
			var col := Color(c.r + n, c.g + n, c.b + n, 1.0)
			if x >= 128 and _rng.randf() < 0.06:
				col = deep
			if x < 64 and _rng.randf() < 0.05:
				col = grass.darkened(0.08)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)
