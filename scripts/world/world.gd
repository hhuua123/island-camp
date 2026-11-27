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
	_build_terrain()
	ysort = Node2D.new()
	ysort.name = "YSort"
	ysort.y_sort_enabled = true
	add_child(ysort)
	float_root = Node2D.new()
	float_root.name = "FloatRoot"
	float_root.z_index = 50
	add_child(float_root)
	spring_art = PlaceholderArt.new()
	spring_art.setup("spring")
	spring_art.position = Data.cell_center(Data.freshwater_cell)
	spring_art.z_index = -5
	add_child(spring_art)
	_build_night_layer()
	placement_overlay = Node2D.new()
	placement_overlay.name = "PlacementOverlay"
	placement_overlay.z_index = 100
	placement_overlay.draw.connect(_draw_placement)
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
	src.create_tile(Vector2i(0, 0))
	src.create_tile(Vector2i(1, 0))
	src.create_tile(Vector2i(2, 0))
	ts.add_source(src, 0)
	tile_layer.tile_set = ts
	add_child(tile_layer)
	for y: int in range(Data.map_cells.y):
		for x: int in range(Data.map_cells.x):
			var t: Data.Terrain = Data.terrain_at(Vector2i(x, y))
			var atlas := Vector2i(int(t), 0)
			tile_layer.set_cell(Vector2i(x, y), 0, atlas)


func _make_terrain_atlas() -> Texture2D:
	## 正式地表：三张高分辨率整图（1254×1254）各缩为一张 64×64 瓦片。
	## 逻辑格子/碰撞/海岸规则仍按 64×64 设计（素材包 GODOT_INTEGRATION §3）。
	var ids: Array[String] = ["terrain_grass", "terrain_sand", "terrain_water"]
	var atlas := Image.create(192, 64, false, Image.FORMAT_RGBA8)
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
		# 源 PNG 为 RGB8（无alpha通道）；blit_rect 跨格式会静默失败，先统一转 RGBA8
		img.convert(Image.FORMAT_RGBA8)
		img.resize(64, 64, Image.INTERPOLATE_LANCZOS)
		atlas.blit_rect(img, Rect2i(0, 0, 64, 64), Vector2i(i * 64, 0))
		any_loaded = true
	# 健全性：任一瓦片中心全透明则回退占位图集
	var probe_px: Color = atlas.get_pixel(32, 32)
	if not any_loaded or probe_px.a < 0.01:
		return PlaceholderArt.make_terrain_texture()
	return ImageTexture.create_from_image(atlas)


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


func _draw_placement() -> void:
	if State.mode != State.Mode.BUILDING or preview_kind.is_empty():
		return
	var g := float(Data.grid_px)
	# 营地区边界与网格
	var zone := Rect2(Vector2(Data.camp_zone.position) * g, Vector2(Data.camp_zone.size) * g)
	draw_rect(zone, Color(1, 1, 1, 0.35), false, 2.0)
	for x: int in range(Data.camp_zone.position.x, Data.camp_zone.position.x + Data.camp_zone.size.x + 1):
		var px := float(x) * g
		draw_line(Vector2(px, zone.position.y), Vector2(px, zone.position.y + zone.size.y), Color(1, 1, 1, 0.12), 1.0)
	for y: int in range(Data.camp_zone.position.y, Data.camp_zone.position.y + Data.camp_zone.size.y + 1):
		var py := float(y) * g
		draw_line(Vector2(zone.position.x, py), Vector2(zone.position.x + zone.size.x, py), Color(1, 1, 1, 0.12), 1.0)
	# 保护格
	for c: Vector2i in Data.protected_cells:
		draw_rect(Rect2(Vector2(c) * g, Vector2(g, g)), Color(1, 0.4, 0.3, 0.15), false, 1.0)
	# 预览建筑
	if preview_cell != Vector2i.MIN:
		var def: Data.BuildingDef = Data.buildings[preview_kind]
		var rect := Rect2(Vector2(preview_cell) * g, Vector2(def.footprint) * g)
		var color := Palette.BUILD_OK if preview_ok else Palette.BUILD_DENY
		draw_rect(rect, Color(color.r, color.g, color.b, 0.35), true)
		draw_rect(rect, color, false, 2.0)
		# 南侧交互格
		var door: Vector2i = State.build_service.door_cell(preview_kind, preview_cell)
		draw_rect(Rect2(Vector2(door) * g, Vector2(g, g)), Color(1, 1, 1, 0.5), false, 1.0)


# ---- 世界查询（交互、移动） ----

func is_land_pos(pos: Vector2) -> bool:
	return Data.is_land(Data.world_to_cell(pos))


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
