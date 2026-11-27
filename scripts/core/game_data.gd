extends Node
## 自动加载 Data：解析 data/*.json 为带类型的只读定义。
## 运行时状态一律放 State；本节点只存冻结定义。

signal data_ready

const DATA_DIR := "res://data"

enum Terrain { GRASS, SAND, WATER }

class ItemDef:
	var id: String
	var name: String
	var category: String
	var asset_id: String
	var effect_hunger: int = 0
	var effect_thirst: int = 0

class RecipeDef:
	var id: String
	var name: String
	var cost: Dictionary[String, int] = {}
	var requires: Array[String] = []
	var sets_flag: String = ""
	var max_times: int = 0  # 0 = 不限
	var output: Dictionary[String, int] = {}

class BuildingDef:
	var id: String
	var name: String
	var asset_id: String
	var cost: Dictionary[String, int] = {}
	var footprint: Vector2i = Vector2i.ONE
	var max_count: int = 1
	var requires: Array[String] = []
	var requires_campfire_within_cells: int = 0
	var rotation_allowed: bool = false
	var lit_initially: bool = false
	var ignite_cost: Dictionary[String, int] = {}
	var dismantle_refund_ratio: float = 1.0

class NodeProfile:
	var kind: String
	var name: String
	var asset_id: String
	var requires_tool: String = ""
	var harvest_seconds: float = 1.0
	var charges: int = 1
	var yield_items: Dictionary[String, int] = {}
	var respawn_seconds: float = -1.0  # -1 = 不可再生
	var solid: bool = true
	var collision_radius_px: int = 20

class AssetSpec:
	var asset_id: String
	var path: String
	var display_px: Vector2i = Vector2i.ONE
	var status: String = "planned_not_generated"

# ---- 冻结数值（balance.json）----
var game_title: String = "荒岛小营地"
var spec_version: String = "1.0.0"
var save_version: int = 1
var map_version: int = 1
var base_size: Vector2i = Vector2i(1280, 720)
var player_speed: float = 220.0
var player_collision_radius: int = 12
var interaction_range_px: float = 96.0
var build_range_px: float = 320.0
var initial: Dictionary = {}
var survival: Dictionary = {}
var clock_cfg: Dictionary = {}
var sleep_cfg: Dictionary = {}
var save_cfg: Dictionary = {}

# ---- 世界定义（world.json）----
var grid_px: int = 64
var map_cells: Vector2i = Vector2i(64, 48)
var terrain_center: Vector2 = Vector2(31.5, 23.5)
var terrain_radii: Vector2 = Vector2(28, 20)
var grass_max_r2: float = 0.72
var land_max_r2: float = 1.0
var spawn_cell: Vector2i = Vector2i(31, 28)
var camp_zone: Rect2i = Rect2i(22, 18, 20, 16)
var freshwater_cell: Vector2i = Vector2i(25, 22)
var freshwater_interaction_cell: Vector2i = Vector2i(25, 23)
var freshwater_drink_seconds: float = 1.0
var protected_cells: Array[Vector2i] = []
var suggested_origins: Dictionary = {}
var profiles: Dictionary[String, NodeProfile] = {}
var world_nodes: Array[Dictionary] = []  # [{instance_id,kind,cell}]

var items: Dictionary[String, ItemDef] = {}
var item_order: Array[String] = []
var permanent_tool_id: String = "axe"
var recipes: Array[RecipeDef] = []
var buildings: Dictionary[String, BuildingDef] = {}
var building_order: Array[String] = []
var assets: Dictionary[String, AssetSpec] = {}
var art_library: RefCounted = null  # 美术包加载器（视觉映射专用，规则数值不经过它）


func _ready() -> void:
	_load_all()
	_init_art_library()
	data_ready.emit()


func _init_art_library() -> void:
	## 接入 island_mvp_art_assets_v1 素材包：加载器读取 data/asset_manifest.json 的
	## 实际尺寸/等比缩放/视觉锚点，仅用于 Sprite2D 与 TextureRect 的视觉配置。
	var lib_script := load("res://godot/island_art_library.gd")
	if lib_script != null:
		art_library = (lib_script as GDScript).new()
	else:
		push_error("未找到美术加载器 godot/island_art_library.gd")


func is_generated_art(asset_id: String) -> bool:
	## 正式素材已生成且接入；spring 等代码绘制对象返回 false 走占位路径。
	if not assets.has(asset_id):
		return false
	return assets[asset_id].status != "planned_not_generated"


func _parse_json(file_name: String) -> Dictionary:
	var path := DATA_DIR + "/" + file_name
	if not FileAccess.file_exists(path):
		push_error("缺少数据文件：" + path)
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if parsed == null or not (parsed is Dictionary):
		push_error("JSON 解析失败：" + path)
		return {}
	return parsed as Dictionary


func _load_all() -> void:
	_load_balance(_parse_json("balance.json"))
	_load_items(_parse_json("items.json"))
	_load_recipes(_parse_json("recipes.json"))
	_load_buildings(_parse_json("buildings.json"))
	_load_world(_parse_json("world.json"))
	_load_assets(_parse_json("asset_manifest.json"))


func _load_balance(d: Dictionary) -> void:
	if d.is_empty():
		return
	spec_version = str(d.get("spec_version", spec_version))
	save_version = int(d.get("save_version", save_version))
	map_version = int(d.get("map_version", map_version))
	game_title = str(d.get("game_title", game_title))
	var disp: Dictionary = d.get("display", {}) as Dictionary
	if disp.has("base_size"):
		base_size = Vector2i(int(disp["base_size"][0]), int(disp["base_size"][1]))
	var player: Dictionary = d.get("player", {}) as Dictionary
	player_speed = float(player.get("speed_px_s", player_speed))
	player_collision_radius = int(player.get("collision_radius_px", player_collision_radius))
	interaction_range_px = float(player.get("interaction_range_px", interaction_range_px))
	build_range_px = float(player.get("build_range_px", build_range_px))
	initial = d.get("initial", {}) as Dictionary
	survival = d.get("survival", {}) as Dictionary
	clock_cfg = d.get("clock", {}) as Dictionary
	sleep_cfg = d.get("sleep", {}) as Dictionary
	save_cfg = d.get("save", {}) as Dictionary


func _load_items(d: Dictionary) -> void:
	for raw: Dictionary in d.get("items", []) as Array:
		var def := ItemDef.new()
		def.id = str(raw.get("id", ""))
		def.name = str(raw.get("name", def.id))
		def.category = str(raw.get("category", "material"))
		def.asset_id = str(raw.get("asset_id", ""))
		var effects: Dictionary = raw.get("effects", {}) as Dictionary
		def.effect_hunger = int(effects.get("hunger", 0))
		def.effect_thirst = int(effects.get("thirst", 0))
		items[def.id] = def
		item_order.append(def.id)
	var tools: Array = d.get("permanent_tools", []) as Array
	if not tools.is_empty():
		var tool: Dictionary = tools[0] as Dictionary
		permanent_tool_id = str(tool.get("id", permanent_tool_id))


func _load_recipes(d: Dictionary) -> void:
	for raw: Dictionary in d.get("recipes", []) as Array:
		var def := RecipeDef.new()
		def.id = str(raw.get("id", ""))
		def.name = str(raw.get("name", def.id))
		var cost: Dictionary = raw.get("cost", {}) as Dictionary
		for k: String in cost:
			def.cost[k] = int(cost[k])
		for r in raw.get("requires", []) as Array:
			def.requires.append(str(r))
		def.sets_flag = str(raw.get("sets_flag", ""))
		def.max_times = int(raw.get("max_times", 0))
		var out: Dictionary = raw.get("output", {}) as Dictionary
		for k: String in out:
			def.output[k] = int(out[k])
		recipes.append(def)


func _load_buildings(d: Dictionary) -> void:
	grid_px = int(d.get("grid_size_px", grid_px))
	for raw: Dictionary in d.get("buildings", []) as Array:
		var def := BuildingDef.new()
		def.id = str(raw.get("id", ""))
		def.name = str(raw.get("name", def.id))
		def.asset_id = str(raw.get("asset_id", ""))
		var cost: Dictionary = raw.get("cost", {}) as Dictionary
		for k: String in cost:
			def.cost[k] = int(cost[k])
		var fp: Array = raw.get("footprint", [1, 1]) as Array
		def.footprint = Vector2i(int(fp[0]), int(fp[1]))
		def.max_count = int(raw.get("max_count", 1))
		for r in raw.get("requires", []) as Array:
			def.requires.append(str(r))
		def.requires_campfire_within_cells = int(raw.get("requires_campfire_within_cells", 0))
		def.rotation_allowed = bool(raw.get("rotation_allowed", false))
		def.lit_initially = bool(raw.get("lit_initially", false))
		def.dismantle_refund_ratio = float(raw.get("dismantle_refund_ratio", 1.0))
		buildings[def.id] = def
		building_order.append(def.id)


func _load_world(d: Dictionary) -> void:
	map_version = int(d.get("map_version", map_version))
	map_cells = Vector2i(int(d["size_cells"][0]), int(d["size_cells"][1]))
	var rule: Dictionary = d.get("terrain_rule", {}) as Dictionary
	terrain_center = Vector2(float(rule["center_cell"][0]), float(rule["center_cell"][1]))
	terrain_radii = Vector2(float(rule["radii_cells"][0]), float(rule["radii_cells"][1]))
	grass_max_r2 = float(rule.get("grass_max_r2", grass_max_r2))
	land_max_r2 = float(rule.get("land_max_r2", land_max_r2))
	spawn_cell = Vector2i(int(d["spawn_cell"][0]), int(d["spawn_cell"][1]))
	var zone: Dictionary = d.get("camp_zone", {}) as Dictionary
	camp_zone = Rect2i(int(zone["x"]), int(zone["y"]), int(zone["w"]), int(zone["h"]))
	var fw: Dictionary = d.get("freshwater", {}) as Dictionary
	freshwater_cell = Vector2i(int(fw["cell"][0]), int(fw["cell"][1]))
	freshwater_interaction_cell = Vector2i(int(fw["interaction_cell"][0]), int(fw["interaction_cell"][1]))
	freshwater_drink_seconds = float(fw.get("drink_seconds", 1.0))
	for c: Array in d.get("protected_cells", []) as Array:
		protected_cells.append(Vector2i(int(c[0]), int(c[1])))
	var sug: Dictionary = d.get("suggested_build_origins", {}) as Dictionary
	for k: String in sug:
		suggested_origins[k] = Vector2i(int(sug[k][0]), int(sug[k][1]))
	var profs: Dictionary = d.get("profiles", {}) as Dictionary
	for kind: String in profs:
		var p: Dictionary = profs[kind] as Dictionary
		var np := NodeProfile.new()
		np.kind = kind
		np.name = str(p.get("name", kind))
		np.asset_id = str(p.get("asset_id", ""))
		np.requires_tool = str(p.get("requires_tool", ""))
		np.harvest_seconds = float(p.get("harvest_seconds", 1.0))
		np.charges = int(p.get("charges", 1))
		var y: Dictionary = p.get("yield", {}) as Dictionary
		for k2: String in y:
			np.yield_items[k2] = int(y[k2])
		var rs: Variant = p.get("respawn_seconds")
		np.respawn_seconds = -1.0 if rs == null else float(rs)
		np.solid = bool(p.get("solid", true))
		np.collision_radius_px = int(p.get("collision_radius_px", 20))
		profiles[kind] = np
	for n: Dictionary in d.get("nodes", []) as Array:
		world_nodes.append({
			"instance_id": str(n.get("instance_id", "")),
			"kind": str(n.get("kind", "")),
			"cell": Vector2i(int(n["cell"][0]), int(n["cell"][1])),
		})


func _load_assets(d: Dictionary) -> void:
	for raw: Dictionary in d.get("assets", []) as Array:
		var spec := AssetSpec.new()
		spec.asset_id = str(raw.get("asset_id", ""))
		spec.path = str(raw.get("path", ""))
		var src: Array = raw.get("source_canvas_px", [0, 0]) as Array
		var disp: Array = raw.get("display_canvas_px", src) as Array
		spec.display_px = Vector2i(int(disp[0]), int(disp[1]))
		spec.status = str(raw.get("status", "planned_not_generated"))
		assets[spec.asset_id] = spec


func asset_display_size(asset_id: String) -> Vector2i:
	if assets.has(asset_id):
		return assets[asset_id].display_px
	return Vector2i.ONE


func item_name(item_id: String) -> String:
	return items[item_id].name if items.has(item_id) else item_id


# ---- 地形与格子 ----

func terrain_at(cell: Vector2i) -> Terrain:
	var rx := (float(cell.x) - terrain_center.x) / terrain_radii.x
	var ry := (float(cell.y) - terrain_center.y) / terrain_radii.y
	var r2 := rx * rx + ry * ry
	if r2 <= grass_max_r2:
		return Terrain.GRASS
	if r2 <= land_max_r2:
		return Terrain.SAND
	return Terrain.WATER


func is_land(cell: Vector2i) -> bool:
	return terrain_at(cell) != Terrain.WATER


func in_map(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < map_cells.x and cell.y < map_cells.y


func world_to_cell(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / float(grid_px)), floori(pos.y / float(grid_px)))


func cell_center(cell: Vector2i) -> Vector2:
	return Vector2((float(cell.x) + 0.5) * float(grid_px), (float(cell.y) + 0.5) * float(grid_px))


func building_door_cell(kind_id: String, origin: Vector2i) -> Vector2i:
	var def: BuildingDef = buildings[kind_id]
	return origin + Vector2i(def.footprint.x / 2, def.footprint.y)


func building_center_world(kind_id: String, origin: Vector2i) -> Vector2:
	var def: BuildingDef = buildings[kind_id]
	return Vector2((float(origin.x) + float(def.footprint.x) / 2.0) * float(grid_px),
			(float(origin.y) + float(def.footprint.y) / 2.0) * float(grid_px))


func is_protected(cell: Vector2i) -> bool:
	return protected_cells.has(cell)


func is_in_camp_zone(cell: Vector2i) -> bool:
	return camp_zone.has_point(cell)
