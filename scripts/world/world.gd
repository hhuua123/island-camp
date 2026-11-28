extends Node2D
## WorldController：根据固定地图创建地面、资源、占用与建筑；恢复世界。
## 放置预览与最终提交共用 BuildService.validate_placement。

const ResourceNodeScene := preload("res://scenes/world/resource_node.tscn")
const BuildingScene := preload("res://scenes/world/building.tscn")
const PlayerScene := preload("res://scenes/player/player.tscn")

var tile_layer: TileMapLayer
var ysort: Node2D
var player: CharacterBody2D
var spring_art: PlaceholderArt
var night_layer: CanvasLayer
var night_rect: ColorRect
var placement_overlay: Node2D
var float_root: Node2D
var interaction: Node

var node_views: Dictionary = {}      # instance_id -> ResourceNode
var building_views: Dictionary = {}  # instance_id -> Building
var preview_kind: String = ""        # 当前放置预览的建筑类型
var preview_cell: Vector2i = Vector2i.MIN   # 记录的世界预览格（鼠标进入UI时保留）
var preview_ok: bool = false
var preview_reason: String = ""
var mouse_over_ui_card: bool = false
var _last_validate_player_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	State.world = self
	z_index = 0
	_determine_mode()
	_build_terrain()
	ysort = Node2D.new()
	ysort = Node2D.new()
	ysort.name = "YSort"
	ysort.y_sort_enabled = true
	add_child(ysort)
	# W06/v0.3.1：地面装饰层——统一查当前地形（不再用旧Data椭圆）
	var decor := GroundDecor.new()
	decor.name = "GroundDecor"
	decor.world = self
	add_child(decor)
	float_root = Node2D.new()
	float_root.name = "FloatRoot"
	float_root.z_index = 50
	add_child(float_root)
	if not is_sandbox:
		# 旧模式泉眼；沙盒模式下湖岸本身就是水源
		spring_art = PlaceholderArt.new()
		spring_art.setup("spring")
		spring_art.position = Data.cell_center(Data.freshwater_cell)
		ysort.add_child(spring_art)
	_build_night_layer()
	# W03：预览覆盖层用自身 _draw() 绘制（此前 draw 信号指向 World 方法，绘制归属错误）
	placement_overlay = PlacementOverlayView.new()
	placement_overlay.name = "PlacementOverlay"
	placement_overlay.world = self
	add_child(placement_overlay)
	interaction = load("res://scripts/systems/interaction_controller.gd").new()
	interaction.name = "InteractionController"
	add_child(interaction)
	player = PlayerScene.instantiate()
	ysort.add_child(player)
	State.nodes_changed.connect(_on_nodes_changed)
	State.buildings_changed.connect(_on_buildings_changed)
	State.world_reload_requested.connect(reload_full)
	State.mode_changed.connect(_on_mode_changed)
	_sync_all_from_state()


func _process(delta: float) -> void:
	# 世界时钟/生存/再生/自动存档：由世界驱动，PLAYING 之外在 State.tick 内冻结
	State.tick(delta)
	_update_night_alpha()
	if State.mode == State.Mode.BUILDING and not preview_kind.is_empty():
		_update_preview_cell()
		placement_overlay.queue_redraw()


func _build_terrain() -> void:
	tile_layer = TileMapLayer.new()
	tile_layer.name = "Terrain"
	var ts := TileSet.new()
	ts.tile_size = Vector2i(Data.grid_px, Data.grid_px)
	var src := TileSetAtlasSource.new()
	src.texture = _make_terrain_atlas()
	src.texture_region_size = Vector2i(Data.grid_px, Data.grid_px)
	# 沙盒额外：淡水湖瓦片（atlas第4列）
	src.create_tile(Vector2i(0, 0))
	src.create_tile(Vector2i(1, 0))
	src.create_tile(Vector2i(2, 0))
	if is_sandbox:
		src.create_tile(Vector2i(3, 0))
	ts.add_source(src, 0)
	tile_layer.tile_set = ts
	add_child(tile_layer)
	for y: int in range(Data.map_cells.y):
		for x: int in range(Data.map_cells.x):
			var cell := Vector2i(x, y)
			var atlas := Vector2i(_terrain_at(cell), 0)
			tile_layer.set_cell(cell, 0, atlas)


func _make_terrain_atlas() -> Texture2D:
	## 正式地表+淡水湖：沙盒模式加第4格（淡水蓝）。
	var ids: Array[String] = ["terrain_grass", "terrain_sand", "terrain_water"]
	var atlas_width := 256 if is_sandbox else 192
	var atlas := Image.create(atlas_width, 64, false, Image.FORMAT_RGBA8)
	var any_loaded := false
	for i: int in range(ids.size()):
		if not Data.is_generated_art(ids[i]):
			continue
		var tex: Texture2D = Data.art_library.texture_for(ids[i])
		if tex == null:
			continue
		var img := tex.get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		img.resize(64, 64, Image.INTERPOLATE_LANCZOS)
		atlas.blit_rect(img, Rect2i(0, 0, 64, 64), Vector2i(i * 64, 0))
		any_loaded = true
	# 淡水湖瓦片：用海水色调更清亮
	if is_sandbox:
		var lake_img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y: int in range(64):
			for x: int in range(64):
				var c := Palette.WATER.lightened(0.15)
				lake_img.set_pixel(x, y, c)
		var lake_tex := ImageTexture.create_from_image(lake_img)
		if lake_tex != null:
			atlas.blit_rect(lake_img, Rect2i(0, 0, 64, 64), Vector2i(192, 0))
			any_loaded = true
	if any_loaded:
		return ImageTexture.create_from_image(atlas)
	return PlaceholderArt.make_terrain_texture()


func _build_night_layer() -> void:
	night_layer = CanvasLayer.new()
	night_layer.name = "NightLayer"
	night_layer.layer = 5
	night_rect = ColorRect.new()
	night_rect.color = Color(0.05, 0.08, 0.2, 0.0)
	night_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	# 夜幕只是视觉调色，不参与鼠标路由（否则拦截世界放置点击）
	night_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	night_layer.add_child(night_rect)
	add_child(night_layer)


func _update_night_alpha() -> void:
	var max_alpha: float = float(Data.clock_cfg.get("night_overlay_max_alpha", 0.35))
	var dusk: float = float(Data.clock_cfg.get("dusk_minute", 1080.0))
	var night: float = float(Data.clock_cfg.get("night_minute", 1200.0))
	var dawn: float = float(Data.clock_cfg.get("dawn_minute", 360.0))
	var m := State.minute_of_day
	var a := 0.0
	if m >= dusk and m <= night:
		a = (m - dusk) / (night - dusk)
	elif m > night or m < dawn:
		a = 1.0
	elif m >= dawn and m < dusk:
		a = 0.0 if m - dawn > 60.0 else 1.0 - (m - dawn) / 60.0
	night_rect.color.a = a * max_alpha


# ---- 与 State 同步 ----

func reload_full() -> void:
	_sync_all_from_state()


func _sync_all_from_state() -> void:
	for id: String in node_views.keys():
		var v: Node = node_views[id]
		if is_instance_valid(v):
			v.queue_free()
	node_views.clear()
	for id: String in building_views.keys():
		var v: Node = building_views[id]
		if is_instance_valid(v):
			v.queue_free()
	building_views.clear()
	if player != null:
		player.position = State.player_position
	for rt: State.NodeRuntime in State.nodes.values():
		_spawn_node_view(rt)
	for b: State.BuildingRuntime in State.buildings:
		_spawn_building_view(b)


func _spawn_node_view(rt: State.NodeRuntime) -> void:
	if rt.removed:
		return
	var view := ResourceNodeScene.instantiate()
	ysort.add_child(view)
	view.setup(rt)
	node_views[rt.instance_id] = view


func _spawn_building_view(b: State.BuildingRuntime) -> void:
	var view := BuildingScene.instantiate()
	ysort.add_child(view)
	view.setup(b)
	building_views[b.instance_id] = view


func _on_nodes_changed(instance_id: String) -> void:
	if instance_id.is_empty():
		return
	if not State.nodes.has(instance_id):
		return
	var rt: State.NodeRuntime = State.nodes[instance_id]
	if rt.removed:
		if node_views.has(instance_id):
			var v: Node = node_views[instance_id]
			if is_instance_valid(v):
				v.queue_free()
			node_views.erase(instance_id)
	elif node_views.has(instance_id):
		(node_views[instance_id] as Node).refresh_state(rt)


func _on_buildings_changed() -> void:
	# 全量对齐：放置、拆除、读档都走这里。
	var keep: Dictionary = {}
	for b: State.BuildingRuntime in State.buildings:
		if building_views.has(b.instance_id):
			var v: Node = building_views[b.instance_id]
			v.refresh_state(b)
			keep[b.instance_id] = v
		else:
			_spawn_building_view(b)
			keep[b.instance_id] = building_views[b.instance_id]
	for id: String in building_views.keys():
		if not keep.has(id):
			var v: Node = building_views[id]
			if is_instance_valid(v):
				v.queue_free()
	building_views = keep


func _on_mode_changed(_new_mode: int) -> void:
	if State.mode != State.Mode.BUILDING:
		preview_kind = ""
	placement_overlay.queue_redraw()


# ---- 放置预览 ----

## W03：预览覆盖层。网格/占地框由本节点自己的 _draw() 绘制；
## 建筑半透明预览用与成品相同的 asset_id 与锚点，仅视觉，不参与碰撞。
class PlacementOverlayView:
	extends Node2D
	var world: Node = null
	var preview_sprite: Sprite2D = null
	var _last_kind := ""
	var _last_cell := Vector2i.MIN

	func _init() -> void:
		z_index = 100

	func _ready() -> void:
		preview_sprite = Sprite2D.new()
		preview_sprite.name = "PreviewArt"
		preview_sprite.visible = false
		add_child(preview_sprite)

	func _process(_delta: float) -> void:
		if State.mode != State.Mode.BUILDING or str(world.get("preview_kind")).is_empty():
			preview_sprite.visible = false
			queue_redraw()
			return
		var kind_id := str(world.get("preview_kind"))
		var cell: Vector2i = world.get("preview_cell")
		var ok: bool = world.get("preview_ok")
		# 与成品一致的建筑图 + 绿/红半透明预览
		if kind_id != _last_kind:
			_last_kind = kind_id
			Data.art_library.apply_world_sprite(preview_sprite, Data.buildings[kind_id].asset_id)
		preview_sprite.visible = true
		var def: Data.BuildingDef = Data.buildings[kind_id]
		preview_sprite.position = Vector2((float(cell.x) + float(def.footprint.x) / 2.0) * float(Data.grid_px),
				(float(cell.y) + float(def.footprint.y)) * float(Data.grid_px))
		var tint: Color = Palette.BUILD_OK if ok else Palette.BUILD_DENY
		preview_sprite.modulate = Color(tint.r, tint.g, tint.b, 0.55)
		if cell != _last_cell:
			_last_cell = cell
		queue_redraw()

	func _draw() -> void:
		if State.mode != State.Mode.BUILDING or world == null:
			return
		var kind_id := str(world.get("preview_kind"))
		if kind_id.is_empty():
			return
		var g := float(Data.grid_px)
		var zone := Rect2(Vector2(Data.camp_zone.position) * g, Vector2(Data.camp_zone.size) * g)
		draw_rect(zone, Color(1, 1, 1, 0.35), false, 2.0)
		for x: int in range(Data.camp_zone.position.x, Data.camp_zone.position.x + Data.camp_zone.size.x + 1):
			var px := float(x) * g
			draw_line(Vector2(px, zone.position.y), Vector2(px, zone.position.y + zone.size.y), Color(1, 1, 1, 0.12), 1.0)
		for y: int in range(Data.camp_zone.position.y, Data.camp_zone.position.y + Data.camp_zone.size.y + 1):
			var py := float(y) * g
			draw_line(Vector2(zone.position.x, py), Vector2(zone.position.x + zone.size.x, py), Color(1, 1, 1, 0.12), 1.0)
		for c: Vector2i in Data.protected_cells:
			draw_rect(Rect2(Vector2(c) * g, Vector2(g, g)), Color(1, 0.4, 0.3, 0.15), false, 1.0)
		var cell: Vector2i = world.get("preview_cell")
		if cell != Vector2i.MIN:
			var def: Data.BuildingDef = Data.buildings[kind_id]
			var rect := Rect2(Vector2(cell) * g, Vector2(def.footprint) * g)
			var ok: bool = world.get("preview_ok")
			var color := Palette.BUILD_OK if ok else Palette.BUILD_DENY
			draw_rect(rect, Color(color.r, color.g, color.b, 0.3), true)
			draw_rect(rect, color, false, 2.0)
			var door: Vector2i = State.build_service.door_cell(kind_id, cell)
			draw_rect(Rect2(Vector2(door) * g, Vector2(g, g)), Color(1, 1, 1, 0.5), false, 1.0)


func begin_preview(kind_id: String) -> void:
	preview_kind = kind_id
	preview_cell = Vector2i.MIN
	preview_ok = false
	preview_reason = ""
	placement_overlay.queue_redraw()


func set_mouse_over_ui(over: bool) -> void:
	mouse_over_ui_card = over


func _update_preview_cell() -> void:
	var player_moved: bool = State.player_position.distance_to(_last_validate_player_pos) > 2.0
	if mouse_over_ui_card and not player_moved:
		return  # 鼠标进入UI卡时保留最后的世界预览格；玩家移动则仍需重算合法性
	var mpos := get_global_mouse_position()
	var cell := Data.world_to_cell(mpos)
	if cell != preview_cell or player_moved:
		if not mouse_over_ui_card:
			preview_cell = cell
		_last_validate_player_pos = State.player_position
		var check: Dictionary = State.build_service.validate_placement(preview_kind, preview_cell)
		preview_ok = bool(check["ok"])
		preview_reason = str(check["reason"])


func confirm_current_preview() -> bool:
	## 卡片确认与世界点击共用；提交前重新完整校验。
	if preview_kind.is_empty() or preview_cell == Vector2i.MIN:
		return false
	var check: Dictionary = State.build_service.validate_placement(preview_kind, preview_cell)
	if not check["ok"]:
		State.message.emit(str(check["reason"]), "warn")
		return false
	return State.build_service.place(preview_kind, preview_cell)


# ---- 世界查询（交互、移动） ----

var is_sandbox := false
var sandbox_gen: WorldGenerator = null


func _determine_mode() -> void:
	## v0.3：检查是否沙盒模式，获取生成器引用。
	var main: Node = get_tree().get_first_node_in_group("main_bridge")
	if main != null and main.get("is_sandbox_mode") == true and main.get("sandbox_world") != null:
		is_sandbox = true
		var world_inst: WorldInstance = main.get("sandbox_world")
		sandbox_gen = world_inst.generator
		Data.map_cells = Vector2i(WorldGenerator.ISLAND_SIZE, WorldGenerator.ISLAND_SIZE)
		print("WORLD sandbox mode: %dx%d cells" % [Data.map_cells.x, Data.map_cells.y])


func _terrain_at(cell: Vector2i) -> int:
	## 统一地形查询：沙盒模式查生成器（岩地4→渲染映射0），旧模式查椭圆。
	if is_sandbox and sandbox_gen != null:
		var t := sandbox_gen.get_terrain_at(cell)
		if t == 4:
			return 0  # 岩地暂用草地瓦片渲染
		return t
	# 旧模式：椭圆判定
	var rx := (float(cell.x) - Data.terrain_center.x) / Data.terrain_radii.x
	var ry := (float(cell.y) - Data.terrain_center.y) / Data.terrain_radii.y
	var r2 := rx * rx + ry * ry
	if r2 <= Data.grass_max_r2:
		return 0  # GRASS
	if r2 <= Data.land_max_r2:
		return 1  # SAND
	return 2  # WATER


func is_land_pos(pos: Vector2) -> bool:
	var cell := Data.world_to_cell(pos)
	if is_sandbox and sandbox_gen != null:
		return sandbox_gen.is_land(cell)
	return Data.is_land(cell)


func segment_blocked_by_solids(from: Vector2, to: Vector2, exclude: String) -> bool:
	## 视线检查：中途先命中其他阻挡实体才拒绝；目标自身由 exclude 排除。
	for rt: State.NodeRuntime in State.nodes.values():
		if rt.removed or rt.instance_id == exclude:
			continue
		if _segment_hits_circle(from, to, Data.cell_center(rt.cell), float(Data.profiles[rt.kind].collision_radius_px)):
			return true
	for b: State.BuildingRuntime in State.buildings:
		if b.instance_id == exclude:
			continue
		var def: Data.BuildingDef = Data.buildings[b.kind]
		var rect := Rect2(Vector2(b.origin) * float(Data.grid_px), Vector2(def.footprint) * float(Data.grid_px))
		if _segment_hits_rect(from, to, rect):
			return true
	return false


func _segment_hits_circle(a: Vector2, b: Vector2, center: Vector2, radius: float) -> bool:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq < 0.0001:
		return a.distance_to(center) < radius
	var t := clampf((center - a).dot(ab) / len_sq, 0.0, 1.0)
	var closest := a + ab * t
	return closest.distance_to(center) < radius


func _segment_hits_rect(a: Vector2, b: Vector2, rect: Rect2) -> bool:
	## Liang-Barsky 线段与轴对齐矩形相交（含端点在矩形内）。
	if rect.has_point(a) or rect.has_point(b):
		return true
	var lo := rect.position
	var hi := rect.position + rect.size
	var dx := b.x - a.x
	var dy := b.y - a.y
	var t0 := 0.0
	var t1 := 1.0
	for p_n: Array in [[-dx, a.x - lo.x], [dx, hi.x - a.x], [-dy, a.y - lo.y], [dy, hi.y - a.y]]:
		var p := float(p_n[0])
		var q := float(p_n[1])
		if absf(p) < 0.000001:
			if q < 0.0:
				return false
			continue
		var r := q / p
		if p < 0.0:
			if r > t1:
				return false
			if r > t0:
				t0 = r
		else:
			if r < t0:
				return false
			if r < t1:
				t1 = r
	return true


# ---- 反馈 ----

func spawn_float_text(text: String, world_pos: Vector2, color: Color = Color.WHITE) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	label.add_theme_constant_override("outline_size", 4)
	label.z_index = 60
	label.position = world_pos + Vector2(-30.0, -60.0)
	float_root.add_child(label)
	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 34.0, 0.9)
	tween.tween_property(label, "modulate:a", 0.0, 0.9).set_delay(0.35)
	tween.chain().tween_callback(label.queue_free)


func wiggle_node(instance_id: String) -> void:
	if node_views.has(instance_id):
		(node_views[instance_id] as Node).wiggle()


## 地面装饰（v0.2 W06）：确定性随机、低对比色块、稀疏草叶、岸线柔化。
## v0.3.1修复：所有地形查询统一走 _terrain_at（沙盒/旧Demo双路径）。
## 不参与碰撞、不新增资源；固定种子保证读档后画面一致。
class GroundDecor:
	extends Node2D
	var patches: Array[Dictionary] = []
	var tufts: Array[Dictionary] = []
	var coast_edges: Array[Dictionary] = []
	var foam_edges: Array[Dictionary] = []
	var world: Node = null  # 引用 world.gd 以调用 _terrain_at

	func _init() -> void:
		z_index = 0

	func _ready() -> void:
		_generate()

	func _terrain_at(cell: Vector2i) -> int:
		## 统一查询：沙盒走生成器，旧Demo走椭圆
		if world != null:
			return world.call("_terrain_at", cell)
		return 2  # 无引用时视为水

	func _is_land(cell: Vector2i) -> bool:
		var t := _terrain_at(cell)
		return t == 0 or t == 1 or t == 4  # 草/沙/岩

	func _generate() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 20261128
		var clear := Rect2i(27, 23, 10, 8)
		for y: int in range(Data.map_cells.y):
			for x: int in range(Data.map_cells.x):
				var cell := Vector2i(x, y)
				if not _is_land(cell):
					continue
				var center := Data.cell_center(cell)
				var in_clear := clear.has_point(cell)
				if rng.randf() < (0.05 if in_clear else 0.45):
					var shade := rng.randf_range(0.045, 0.10) * (1.0 if rng.randf() < 0.5 else -1.0)
					patches.append({"pos": center + Vector2(rng.randf_range(-18, 18), rng.randf_range(-18, 18)),
						"rx": rng.randf_range(22.0, 52.0), "ry": rng.randf_range(14.0, 34.0), "shade": shade})
				if rng.randf() < (0.02 if in_clear else 0.22):
					var n_blades := rng.randi_range(3, 5)
					var blades: Array = []
					for i: int in range(n_blades):
						blades.append(Vector2(rng.randf_range(-9, 9), rng.randf_range(2, 8)))
					tufts.append({"pos": center + Vector2(rng.randf_range(-22, 22), rng.randf_range(-22, 22)), "blades": blades})
		# 岸线柔化：基于当前地形查询（不再用旧Data.terrain_at）
		for y: int in range(Data.map_cells.y):
			for x: int in range(Data.map_cells.x):
				var cell := Vector2i(x, y)
				var t := _terrain_at(cell)
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nb := cell + d
					if nb.x < 0 or nb.y < 0 or nb.x >= Data.map_cells.x or nb.y >= Data.map_cells.y:
						continue
					var nt := _terrain_at(nb)
					if t == 0 and nt == 1:  # 草邻沙 → 软过渡
						coast_edges.append({"cell": cell, "dir": d})
					elif t == 1 and nt == 2:  # 沙邻海 → 泡沫线
						foam_edges.append({"cell": cell, "dir": d})

	func _draw() -> void:
		var g := float(Data.grid_px)
		for p: Dictionary in patches:
			var c: Color = Palette.GRASS if float(p["shade"]) < 0.0 else Palette.SAND
			var col := Color(c.r, c.g, c.b, 1.0).darkened(absf(float(p["shade"])))
			var n := 14
			var pts := PackedVector2Array()
			var pos: Vector2 = p["pos"]
			for i: int in range(n):
				var a := TAU * float(i) / float(n)
				pts.append(pos + Vector2(cos(a) * float(p["rx"]), sin(a) * float(p["ry"])))
			draw_colored_polygon(pts, Color(col.r, col.g, col.b, 0.35))
		var blade_color := Palette.GRASS.darkened(0.16)
		for t: Dictionary in tufts:
			var pos: Vector2 = t["pos"]
			for b: Vector2 in t["blades"]:
				draw_line(pos, pos - b, blade_color, 1.6)
		for e: Dictionary in coast_edges:
			var cell: Vector2i = e["cell"]
			var dir: Vector2i = e["dir"]
			var rect := Rect2(Vector2(cell) * g, Vector2(g, g))
			var band: Rect2 = rect
			if dir == Vector2i(1, 0):
				band = Rect2(rect.position + Vector2(g - 14.0, 0.0), Vector2(14.0, g))
			elif dir == Vector2i(-1, 0):
				band = Rect2(rect.position, Vector2(14.0, g))
			elif dir == Vector2i(0, 1):
				band = Rect2(rect.position + Vector2(0.0, g - 14.0), Vector2(g, 14.0))
			elif dir == Vector2i(0, -1):
				band = Rect2(rect.position, Vector2(g, 14.0))
			draw_rect(band, Color(Palette.SAND.r, Palette.SAND.g, Palette.SAND.b, 0.55))
		for f: Dictionary in foam_edges:
			var cell: Vector2i = f["cell"]
			var dir: Vector2i = f["dir"]
			var rect := Rect2(Vector2(cell) * g, Vector2(g, g))
			var line_a := rect.position
			var line_b := rect.position
			if dir == Vector2i(1, 0):
				line_a = rect.position + Vector2(g, 2.0)
				line_b = rect.position + Vector2(g, g - 2.0)
			elif dir == Vector2i(-1, 0):
				line_a = rect.position + Vector2(0.0, 2.0)
				line_b = rect.position + Vector2(0.0, g - 2.0)
			elif dir == Vector2i(0, 1):
				line_a = rect.position + Vector2(2.0, g)
				line_b = rect.position + Vector2(g - 2.0, g)
			elif dir == Vector2i(0, -1):
				line_a = rect.position + Vector2(2.0, 0.0)
				line_b = rect.position + Vector2(g - 2.0, 0.0)
			draw_line(line_a, line_b, Color(1.0, 1.0, 1.0, 0.5), 3.0)
			draw_line(line_a, line_b, Color(Palette.WATER.r, Palette.WATER.g, Palette.WATER.b, 0.6), 1.5)
