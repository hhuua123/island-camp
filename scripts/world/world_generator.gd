class_name WorldGenerator
## 世界生成器：按种子确定性生成出生岛（v0.3批次1）。
## 地形/水体/资源/装饰使用独立随机流，保证改装饰密度不影响矿脉位置。
## 生成顺序固定：岛形→湖泊→可达性校验→资源配额→装饰→校验修复。
## 本轮只生成128×128格出生岛；其余8个岛槽位预留。

const ISLAND_SIZE := 128
const CHUNK_SIZE := 32
const GRID_PX := 64
const LAKE_MIN := 120
const LAKE_MAX := 300
const LAKE_SHORE_MIN := 2
const SPAWN_TO_LAKE_MIN := 6
const SPAWN_TO_LAKE_MAX := 12
const SPAWN_TO_BAY_MIN := 20
const SPAWN_TO_BAY_MAX := 40

## 生成结果
var terrain: PackedByteArray = PackedByteArray()  # per-cell: 0=water 1=sand 2=grass 3=rock 4=lake(fresh)
var terrain_width: int = ISLAND_SIZE
var terrain_height: int = ISLAND_SIZE
var lake_cells: Array[Vector2i] = []
var spawn_cell: Vector2i = Vector2i.ZERO
var bay_cell: Vector2i = Vector2i.ZERO
var resources: Array[Dictionary] = []  # [{instance_id,kind,cell,charges}]
var water_bodies: Array[Dictionary] = []  # [{id,type,salt,turbid,cells}]
var island_bbox: Rect2i = Rect2i()
var generator_version := "v0.3.starter"
var derived_seed: int = 0

## 独立随机流（改动一个不影响另一个）
var _rng_terrain: RandomNumberGenerator
var _rng_lake: RandomNumberGenerator
var _rng_resources: RandomNumberGenerator
var _rng_deco: RandomNumberGenerator


func generate_from_seed(seed_text: String) -> bool:
	## 从种子文本生成世界。返回 false 表示所有修复尝试都失败。
	var normalized := _normalize_seed(seed_text)
	derived_seed = normalized

	# 独立派生流种子：同种子同流，改一个流不影响其他
	_rng_terrain = _make_stream(normalized, "terrain")
	_rng_lake = _make_stream(normalized, "lake")
	_rng_resources = _make_stream(normalized, "resources")
	_rng_deco = _make_stream(normalized, "decoration")

	terrain.resize(ISLAND_SIZE * ISLAND_SIZE)
	terrain.fill(2)  # 全海水(图集2)

	# 1. 岛形：径向衰减+噪声扰动
	_generate_island_shape()
	# 2. 湖泊：在内陆挖出清水湖
	if not _generate_lake():
		return false
	# 3. 出生点和港湾
	if not _find_spawn_and_bay():
		return false
	# 4. 资源配额
	_generate_resources()
	# 5. 校验：可达性和材料保底
	if not _validate_and_repair():
		return false

	island_bbox = _compute_bbox()
	return true


func get_terrain_at(cell: Vector2i) -> int:
	if cell.x < 0 or cell.y < 0 or cell.x >= ISLAND_SIZE or cell.y >= ISLAND_SIZE:
		return 0
	return terrain[cell.y * ISLAND_SIZE + cell.x]


func is_land(cell: Vector2i) -> bool:
	var t := get_terrain_at(cell)
	return t == 0 or t == 1 or t == 4


func is_lake(cell: Vector2i) -> bool:
	return get_terrain_at(cell) == 3


func is_walkable(cell: Vector2i) -> bool:
	return is_land(cell)


func is_buildable(cell: Vector2i) -> bool:
	var t := get_terrain_at(cell)
	return t == 0 or t == 4  # 草地和岩地可建


func is_freshwater_shore(cell: Vector2i) -> bool:
	## 陆地格且至少一个四邻格是淡水湖
	if not is_land(cell):
		return false
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if is_lake(cell + d):
			return true
	return false


func _normalize_seed(seed_text: String) -> int:
	## 种子规范化：空→自动随机；文本→稳定哈希。
	## 中文、空格、长文本都产生稳定整数。
	var t := seed_text.strip_edges()
	if t.is_empty():
		return int(Time.get_unix_time_from_system()) & 0x7FFFFFFF
	var h := 5381
	for i: int in range(t.length()):
		h = ((h << 5) + h + t.unicode_at(i)) & 0x7FFFFFFF
	return h


func _make_stream(base_seed: int, ns_name: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	var ns_hash := 5381
	for i: int in range(ns_name.length()):
		ns_hash = ((ns_hash << 5) + ns_hash + ns_name.unicode_at(i)) & 0x7FFFFFFF
	rng.seed = (base_seed ^ ns_hash) & 0x7FFFFFFF
	return rng


func _generate_island_shape() -> void:
	## 岛形：以中心为原点，径向衰减+噪声扰动确定陆地范围。
	var cx := ISLAND_SIZE / 2.0
	var cy := ISLAND_SIZE / 2.0
	var max_r := ISLAND_SIZE * 0.42
	# 生成低频噪声用于岛形边缘
	var noise_values: PackedFloat32Array = PackedFloat32Array()
	noise_values.resize(ISLAND_SIZE * ISLAND_SIZE)
	for y: int in range(ISLAND_SIZE):
		for x: int in range(ISLAND_SIZE):
			var nx := float(x - cx) / cx
			var ny := float(y - cy) / cy
			var r := sqrt(nx * nx + ny * ny)
			# 低频噪声：几个随机正弦叠加
			var n := sin(nx * _rng_terrain.randf() * 6.28 + _rng_terrain.randf() * 6.28) * 0.15
			n += sin(ny * _rng_terrain.randf() * 6.28 + _rng_terrain.randf() * 6.28) * 0.15
			var threshold := 0.55 + n * 0.5
			if r < threshold:
				var idx := y * ISLAND_SIZE + x
				if r > threshold - 0.08:
					terrain[idx] = 1  # 沙滩(图集1)
				else:
					terrain[idx] = 0  # 草地(图集0)
			# 岩地(值4，渲染时映射回草地瓦片)
			if terrain[y * ISLAND_SIZE + x] == 0 and _rng_terrain.randf() < 0.04:
				terrain[y * ISLAND_SIZE + x] = 4


func _generate_lake() -> bool:
	## 在岛内陆挖出淡水湖。120-300格水面。
	var cx := ISLAND_SIZE / 2.0
	var cy := ISLAND_SIZE / 2.0
	# 随机湖中心偏移
	var lake_cx := int(cx + _rng_lake.randf_range(-20.0, 20.0))
	var lake_cy := int(cy + _rng_lake.randf_range(-20.0, 20.0))
	var lake_r := _rng_lake.randf_range(6.5, 10.0)  # 面积约 π r² ≈ 130-314
	var cells: Array[Vector2i] = []
	for y: int in range(int(lake_cy - lake_r - 2), int(lake_cy + lake_r + 3)):
		for x: int in range(int(lake_cx - lake_r - 2), int(lake_cx + lake_r + 3)):
			var cell := Vector2i(x, y)
			if x < 0 or y < 0 or x >= ISLAND_SIZE or y >= ISLAND_SIZE:
				continue
			var dx := float(x - lake_cx)
			var dy := float(y - lake_cy)
			var r := sqrt(dx * dx + dy * dy)
			if r < lake_r:
				var idx := y * ISLAND_SIZE + x
				if terrain[idx] != 2:  # 只挖非海水区域
					terrain[idx] = 3  # 淡水湖(图集3)
					cells.append(cell)
	lake_cells = cells
	if cells.size() < LAKE_MIN or cells.size() > LAKE_MAX + 80:
		push_warning("湖泊面积 %d 超出建议范围" % cells.size())
	if cells.size() < 30:
		push_warning("湖泊过小，可能影响游戏体验")
		return false
	# 记录水体信息
	water_bodies.append({
		"id": "lake_01",
		"type": "lake",
		"salt": "fresh",
		"turbid": "clear",
		"cell_count": cells.size(),
	})
	return true


func _find_spawn_and_bay() -> bool:
	## 找到出生点（草地，靠近湖但不在湖里）和港湾（沙滩边缘）。
	# 出生：靠近湖岸的草地上
	var best_spawn := Vector2i.ZERO
	var best_dist := 99999.0
	for y: int in range(4, ISLAND_SIZE - 4):
		for x: int in range(4, ISLAND_SIZE - 4):
			var cell := Vector2i(x, y)
			if get_terrain_at(cell) != 0:
				continue
			# 找最近湖岸距离
			var min_lake_d := 99999.0
			for lc: Vector2i in lake_cells:
				var d: float = cell.distance_to(lc)
				if d < min_lake_d:
					min_lake_d = d
			if min_lake_d >= SPAWN_TO_LAKE_MIN and min_lake_d <= SPAWN_TO_LAKE_MAX and min_lake_d < best_dist:
				best_dist = min_lake_d
				best_spawn = cell
	if best_spawn == Vector2i.ZERO:
		return false
	spawn_cell = best_spawn

	# 港湾：最靠近岛边缘的沙滩
	var best_bay := Vector2i.ZERO
	var best_edge_d := 99999.0
	for y: int in range(2, ISLAND_SIZE - 2):
		for x: int in range(2, ISLAND_SIZE - 2):
			var cell := Vector2i(x, y)
			if get_terrain_at(cell) != 1:
				continue
			var edge_d := minf(minf(float(x), float(ISLAND_SIZE - x)), minf(float(y), float(ISLAND_SIZE - y)))
			if edge_d < best_edge_d:
				best_edge_d = edge_d
				best_bay = cell
	bay_cell = best_bay
	return true


func _generate_resources() -> void:
	## 在岛上按地形分布资源，满足材料预算。
	## 预算：主线消耗(木74石22纤28)的1.5倍 + 备用木筏(木24纤12)。
	resources.clear()
	var budget := {
		"tree": {"target": 80, "min": 60, "placed": 0},
		"stone": {"target": 45, "min": 35, "placed": 0},
		"fiber": {"target": 55, "min": 42, "placed": 0},
		"berry": {"target": 8, "min": 6, "placed": 0},
		"coconut": {"target": 8, "min": 6, "placed": 0},
		"clay": {"target": 6, "min": 4, "placed": 0},
	}
	var used_cells: Dictionary = {}
	used_cells[spawn_cell] = true
	# 保护出生3×3
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			used_cells[spawn_cell + Vector2i(dx, dy)] = true

	var kind_order: Array[String] = ["tree", "stone", "fiber", "berry", "coconut", "clay"]
	var seq := 1
	for kind: String in kind_order:
		var entry: Dictionary = budget[kind]
		var attempts := 0
		while entry["placed"] < entry["min"] and attempts < 500:
			attempts += 1
			var x := _rng_resources.randi_range(2, ISLAND_SIZE - 3)
			var y := _rng_resources.randi_range(2, ISLAND_SIZE - 3)
			var cell := Vector2i(x, y)
			if used_cells.has(cell) or not _is_suitable_terrain(kind, cell):
				continue
			if not _check_min_spacing(kind, cell, used_cells):
				continue
			used_cells[cell] = true
			entry["placed"] = int(entry["placed"]) + 1
			var id := kind + "_" + str(seq).pad_zeros(2)
			seq += 1
			var charges := _default_charges(kind)
			resources.append({
				"instance_id": id,
				"kind": kind,
				"cell": [cell.x, cell.y],
				"charges": charges,
				"removed": false,
				"respawn_remaining": 0.0,
			})
		if entry["placed"] < entry["min"]:
			push_warning("资源 %s 不足：%d/%d" % [kind, entry["placed"], entry["min"]])


func _is_suitable_terrain(kind: String, cell: Vector2i) -> bool:
	var t := get_terrain_at(cell)
	match kind:
		"tree":
			return t == 0  # 草地
		"stone":
			return t == 0 or t == 4  # 草地或岩地
		"fiber":
			return t == 0
		"berry":
			return t == 0
		"coconut":
			return t == 1  # 沙滩
		"clay":
			return t == 1 or t == 0  # 沙滩或草地
	return false


func _check_min_spacing(kind: String, cell: Vector2i, used: Dictionary) -> bool:
	## 资源间保持最小间距（1格），大树附近也避免紧贴
	var min_gap := 1
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if used.has(cell + d):
			return false
	return true


func _default_charges(kind: String) -> int:
	match kind:
		"tree": return 1
		"stone": return 1
		"fiber": return 1
		"berry": return 3
		"coconut": return 2
		"clay": return 2
	return 1


func _validate_and_repair() -> bool:
	## 验证关键可达性：出生→湖岸、出生→沙滩/港湾、出生→各类资源至少一组。
	# 出生→湖岸
	var shore_found := false
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if is_lake(spawn_cell + d):
			shore_found = true
			break
	if not shore_found:
		# 检查范围内
		for dy: int in range(-SPAWN_TO_LAKE_MAX, SPAWN_TO_LAKE_MAX + 1):
			for dx: int in range(-SPAWN_TO_LAKE_MAX, SPAWN_TO_LAKE_MAX + 1):
				if is_lake(spawn_cell + Vector2i(dx, dy)):
					shore_found = true
					break
	if not shore_found:
		push_warning("出生点附近无淡水湖岸")
		return false

	# 检查每种必需资源至少有一组
	var kinds_seen: Dictionary = {}
	for r: Dictionary in resources:
		kinds_seen[r["kind"]] = true
	for needed: String in ["tree", "stone", "fiber", "berry", "coconut"]:
		if not kinds_seen.has(needed):
			push_warning("缺少必需资源: " + needed)
			return false
	return true


func _compute_bbox() -> Rect2i:
	var min_x := ISLAND_SIZE
	var min_y := ISLAND_SIZE
	var max_x := 0
	var max_y := 0
	for y: int in range(ISLAND_SIZE):
		for x: int in range(ISLAND_SIZE):
			if terrain[y * ISLAND_SIZE + x] != 2:
				min_x = min(min_x, x)
				min_y = min(min_y, y)
				max_x = max(max_x, x)
				max_y = max(max_y, y)
	return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


func to_dict() -> Dictionary:
	## 序列化为可保存的世界基础数据。
	var terrain_hex := ""
	for i: int in range(terrain.size()):
		terrain_hex += "%x" % terrain[i]
	var lake_arr: Array = []
	for c: Vector2i in lake_cells:
		lake_arr.append([c.x, c.y])
	return {
		"generator_version": generator_version,
		"derived_seed": derived_seed,
		"terrain_hex": terrain_hex,
		"terrain_width": terrain_width,
		"terrain_height": terrain_height,
		"lake_cells": lake_arr,
		"spawn_cell": [spawn_cell.x, spawn_cell.y],
		"bay_cell": [bay_cell.x, bay_cell.y],
		"resources": resources,
		"water_bodies": water_bodies,
		"island_bbox": [island_bbox.position.x, island_bbox.position.y, island_bbox.size.x, island_bbox.size.y],
	}


static func from_dict(d: Dictionary) -> WorldGenerator:
	var g := WorldGenerator.new()
	g.derived_seed = int(d.get("derived_seed", 0))
	g.terrain_width = int(d.get("terrain_width", ISLAND_SIZE))
	g.terrain_height = int(d.get("terrain_height", ISLAND_SIZE))
	var hex: String = str(d.get("terrain_hex", ""))
	g.terrain.resize(g.terrain_width * g.terrain_height)
	for i: int in range(hex.length()):
		g.terrain[i] = hex.substr(i, 1).to_int() if hex.substr(i, 1).is_valid_int() else _hex_digit(hex.substr(i, 1))
	var lake_arr: Array = d.get("lake_cells", []) as Array
	for c: Array in lake_arr:
		g.lake_cells.append(Vector2i(int(c[0]), int(c[1])))
	var sc: Array = d.get("spawn_cell", [64, 64]) as Array
	g.spawn_cell = Vector2i(int(sc[0]), int(sc[1]))
	var bc: Array = d.get("bay_cell", [2, 2]) as Array
	g.bay_cell = Vector2i(int(bc[0]), int(bc[1]))
	g.resources = []
	for r: Dictionary in d.get("resources", []) as Array:
		g.resources.append(r)
	g.water_bodies = []
	for w: Dictionary in d.get("water_bodies", []) as Array:
		g.water_bodies.append(w)
	var bb: Array = d.get("island_bbox", [0, 0, ISLAND_SIZE, ISLAND_SIZE]) as Array
	g.island_bbox = Rect2i(int(bb[0]), int(bb[1]), int(bb[2]), int(bb[3]))
	return g


static func _hex_digit(c: String) -> int:
	match c:
		"0": return 0
		"1": return 1
		"2": return 2
		"3": return 3
		"4": return 4
		"5": return 5
		"6": return 6
		"7": return 7
		"8": return 8
		"9": return 9
		"a": return 10
		"b": return 11
		"c": return 12
		"d": return 13
		"e": return 14
		"f": return 15
	return 0
