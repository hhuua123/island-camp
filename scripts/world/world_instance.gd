class_name WorldInstance
## 世界实例：管理世界身份、种子、九岛槽位、基础数据和玩家增量。
## v0.3批次1：本轮只实现出生岛；其余8个槽位预留身份和范围。
## 新世界使用独立的 world_id 和新格式存档，不覆盖旧档。

signal world_loaded

const GENERATOR_VERSION := "v0.3.starter"
const CONTENT_VERSION := "1"
const ISLAND_SLOTS := 9

var world_id: String = ""
var seed_text: String = ""
var seed_normalized: int = 0
var world_schema_version := 1
var generator_version := GENERATOR_VERSION
var content_version := CONTENT_VERSION
var generator: WorldGenerator = null
var islands: Array[Dictionary] = []  # 九个稳定岛槽

## 玩家增量（运行时由 State 持有并保存）
# 建筑由 State.buildings 管理
# 资源状态由 State.nodes 管理
# 玩家位置/等级/蓝图由 State 管理


func create_new_world(input_seed: String) -> bool:
	## 创建新世界：生成出生岛，记录九个稳定岛槽。
	seed_text = input_seed.strip_edges()
	world_id = "world_%d_%06d" % [Time.get_unix_time_from_system(), randi() % 1000000]
	generator = WorldGenerator.new()
	if not generator.generate_from_seed(seed_text):
		push_error("世界生成失败，所有修复尝试均未成功")
		return false
	seed_normalized = generator.derived_seed
	_init_island_slots()
	return true


func _init_island_slots() -> void:
	## 九个稳定岛槽：第一个是出生岛，其余预留。后续开发只填充预留槽，不重排。
	islands.clear()
	# 槽0：出生岛（已激活）
	islands.append({
		"slot_index": 0,
		"role": "starter_woodland",
		"island_id": "isl_00_starter",
		"activated": true,
		"generator_version": generator_version,
		"content_version": content_version,
		"bbox": [0, 0, WorldGenerator.ISLAND_SIZE, WorldGenerator.ISLAND_SIZE],
		"world_origin": [0, 0],  # 在全海域中的原点
	})
	# 槽1-8：预留，不激活
	var roles := ["mineral_ridge_0", "fertile_0", "wetland_0", "coral_0", "ruins_0", "mineral_ridge_1", "fertile_1", "ruins_1"]
	for i: int in range(roles.size()):
		islands.append({
			"slot_index": i + 1,
			"role": roles[i],
			"island_id": "isl_%02d_%s" % [i + 1, roles[i]],
			"activated": false,
			"generator_version": "",
			"content_version": "",
			"bbox": [0, 0, 0, 0],
			"world_origin": [0, 0],
		})


func get_spawn_cell() -> Vector2i:
	if generator == null:
		return Vector2i(64, 64)
	return generator.spawn_cell


func get_terrain_at(world_cell: Vector2i) -> int:
	## 世界查询接口：替代旧的椭圆判定。
	## 坐标为出生岛局部格（本轮世界只有一座岛）。
	if generator == null:
		return 0
	return generator.get_terrain_at(world_cell)


func is_land(cell: Vector2i) -> bool:
	if generator == null or not generator._inside(cell):
		return false
	return generator.is_land(cell)


func is_buildable(cell: Vector2i) -> bool:
	if generator == null:
		return false
	return generator.is_buildable(cell)


func is_lake_shore(cell: Vector2i) -> bool:
	if generator == null:
		return false
	return generator.is_freshwater_shore(cell)


func get_island_for_cell(cell: Vector2i) -> int:
	## 返回格所在的岛槽编号；本轮只有0号岛。
	return 0


func is_same_island(a: Vector2i, b: Vector2i) -> bool:
	## 本轮所有陆地都在同一岛上
	return true


func to_dict() -> Dictionary:
	## 保存世界目录和基础数据。
	var base := {
		"world_id": world_id,
		"seed_text": seed_text,
		"seed_normalized": seed_normalized,
		"world_schema_version": world_schema_version,
		"generator_version": generator_version,
		"content_version": content_version,
		"islands": [],
	}
	for isl: Dictionary in islands:
		base["islands"].append(isl.duplicate())
	if generator != null:
		base["base_world"] = generator.to_dict()
	return base


func from_dict(d: Dictionary) -> bool:
	## 从存档恢复世界。
	world_id = str(d.get("world_id", ""))
	seed_text = str(d.get("seed_text", ""))
	seed_normalized = int(d.get("seed_normalized", 0))
	world_schema_version = int(d.get("world_schema_version", 1))
	generator_version = str(d.get("generator_version", GENERATOR_VERSION))
	content_version = str(d.get("content_version", CONTENT_VERSION))
	islands.clear()
	for isl: Dictionary in d.get("islands", []) as Array:
		islands.append(isl)
	var base_world: Dictionary = d.get("base_world", {}) as Dictionary
	if not base_world.is_empty():
		generator = WorldGenerator.from_dict(base_world)
		if generator == null:
			push_error("无法恢复世界基础数据")
			return false
	else:
		push_error("存档缺少世界基础数据")
		return false
	return true
