class_name WorldGenerator
## 世界生成器 v0.3.1：用连续噪声场替代逐格随机。
## 参数在循环前一次性抽取；逐格只按坐标采样同一个场。
## 连通清理保留主岛；沙滩按海岸距离；湖泊在内陆封闭挖出；
## 岩地用独立噪声形成片区；出生/港湾从真实可达路径选择。

const ISLAND_SIZE := 128
const CHUNK_SIZE := 32
const GRID_PX := 64
const LAKE_MIN := 120
const LAKE_MAX := 300

enum Terrain { GRASS = 0, SAND = 1, SEA = 2, LAKE = 3, ROCK = 4 }
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

const VERSION := "v0.3.1.coherent"

## 生成结果
var terrain: PackedByteArray = PackedByteArray()
var lake_cells: Array[Vector2i] = []
var spawn_cell: Vector2i = Vector2i(-1, -1)
var bay_cell: Vector2i = Vector2i(-1, -1)
var resources: Array[Dictionary] = []
var water_bodies: Array[Dictionary] = []
var island_bbox: Rect2i = Rect2i()
var generator_version := VERSION
var derived_seed: int = 0
var seed_text: String = ""

## 距离场
var coast_distance: PackedInt32Array = PackedInt32Array()
var lake_shore_distance: PackedInt32Array = PackedInt32Array()
## 指标
var metrics: Dictionary = {}


func generate_from_seed(input_seed: String) -> bool:
	seed_text = input_seed.strip_edges()
	if seed_text.is_empty():
		seed_text = "auto_%d" % (int(Time.get_unix_time_from_system()) & 0x7FFFFFFF)
	derived_seed = _hash_text(seed_text)

	terrain.resize(ISLAND_SIZE * ISLAND_SIZE)
	terrain.fill(Terrain.SEA)
	lake_cells.clear()
	spawn_cell = Vector2i(-1, -1)
	bay_cell = Vector2i(-1, -1)
	resources.clear()
	water_bodies.clear()
	metrics.clear()

	_make_island_body()
	_keep_largest_land_component()
	_fill_unintentional_inland_sea()
	coast_distance = _distances(_cells_of(Terrain.SEA), false)
	_paint_beaches()
	if not _carve_inland_lake():
		return false
	lake_shore_distance = _distances(_lake_shores(), true)
	_choose_spawn_and_bay()
	if spawn_cell.x < 0:
		return false
	_paint_rock_patches()
	_generate_resources()
	if not _validate_and_repair():
		return false
	island_bbox = _compute_bbox()
	return true


func get_terrain_at(c: Vector2i) -> int:
	if not _inside(c):
		return Terrain.SEA
	return terrain[_index(c)]


func is_land(c: Vector2i) -> bool:
	if not _inside(c):
		return false
	var t := get_terrain_at(c)
	return t == Terrain.GRASS or t == Terrain.SAND or t == Terrain.ROCK


func is_walkable(c: Vector2i) -> bool:
	return is_land(c)


func is_buildable(c: Vector2i) -> bool:
	if not _inside(c):
		return false
	var t := get_terrain_at(c)
	return t == Terrain.GRASS or t == Terrain.ROCK


func is_lake(c: Vector2i) -> bool:
	return get_terrain_at(c) == Terrain.LAKE


func is_freshwater_shore(c: Vector2i) -> bool:
	if not is_land(c):
		return false
	for d: Vector2i in DIRS:
		if is_lake(c + d):
			return true
	return false


# ============================================================
# 岛体生成：参数一次性抽取，逐格只按坐标采样连续场
# ============================================================

func _make_island_body() -> void:
	var rng := _rng("island.parameters")
	var angle := rng.randf_range(0.0, TAU)
	var radius_x := rng.randf_range(36.0, 43.0)
	var radius_y := rng.randf_range(29.0, 39.0)
	var phase1 := rng.randf_range(0.0, TAU)
	var phase2 := rng.randf_range(0.0, TAU)
	var phase3 := rng.randf_range(0.0, TAU)
	var center := Vector2(63.5, 63.5) + Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-3.0, 3.0))
	var warp_x := _noise("island.warp_x", 0.025)
	var warp_y := _noise("island.warp_y", 0.025)
	var coast := _noise("island.coast", 0.045)
	for y: int in range(ISLAND_SIZE):
		for x: int in range(ISLAND_SIZE):
			var p := Vector2(x, y)
			var warp := Vector2(warp_x.get_noise_2d(x, y), warp_y.get_noise_2d(x, y)) * 3.0
			var local := (p + warp - center).rotated(-angle)
			var q := Vector2(local.x / radius_x, local.y / radius_y)
			var a := q.angle()
			var outline := 1.0 + 0.13 * sin(2.0 * a + phase1) + 0.075 * sin(3.0 * a + phase2) + 0.035 * sin(5.0 * a + phase3)
			var field := 1.0 - q.length() / outline + 0.055 * coast.get_noise_2d(x, y)
			if field > 0.0 and x >= 5 and y >= 5 and x < ISLAND_SIZE - 5 and y < ISLAND_SIZE - 5:
				terrain[y * ISLAND_SIZE + x] = Terrain.GRASS


# ============================================================
# 连通清理与水体识别
# ============================================================

func _keep_largest_land_component() -> void:
	var groups := _components(_land_mask())
	if groups.is_empty():
		return
	var largest: Array = groups[0]
	for group: Array in groups:
		if group.size() > largest.size():
			largest = group
	var keep := PackedByteArray()
	keep.resize(ISLAND_SIZE * ISLAND_SIZE)
	for idx: int in largest:
		keep[idx] = 1
	for i: int in range(terrain.size()):
		if keep[i] == 0 and (terrain[i] == Terrain.GRASS or terrain[i] == Terrain.SAND or terrain[i] == Terrain.ROCK):
			terrain[i] = Terrain.SEA


func _fill_unintentional_inland_sea() -> void:
	var seen := PackedByteArray()
	seen.resize(ISLAND_SIZE * ISLAND_SIZE)
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	seen[0] = 1
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for d: Vector2i in DIRS:
			var n := c + d
			if _inside(n) and seen[_index(n)] == 0 and get_terrain_at(n) == Terrain.SEA:
				seen[_index(n)] = 1
				queue.append(n)
	for i: int in range(terrain.size()):
		if terrain[i] == Terrain.SEA and seen[i] == 0:
			terrain[i] = Terrain.GRASS


# ============================================================
# 沙滩：按到外海的距离
# ============================================================

func _paint_beaches() -> void:
	var width_noise := _noise("beach.width", 0.035)
	for y: int in range(ISLAND_SIZE):
		for x: int in range(ISLAND_SIZE):
			var idx := y * ISLAND_SIZE + x
			if terrain[idx] == Terrain.GRASS:
				var width: int = 3 if width_noise.get_noise_2d(x, y) > 0.1 else 2
				if coast_distance[idx] <= width:
					terrain[idx] = Terrain.SAND


# ============================================================
# 湖泊：内陆独立选址，封闭且不切断主岛
# ============================================================

func _carve_inland_lake() -> bool:
	var rng := _rng("lake.parameters")
	var n := _noise("lake.outline", 0.12)
	var candidates: Array[Vector2i] = []
	for y: int in range(ISLAND_SIZE):
		for x: int in range(ISLAND_SIZE):
			if coast_distance[y * ISLAND_SIZE + x] >= 17 and get_terrain_at(Vector2i(x, y)) == Terrain.GRASS:
				candidates.append(Vector2i(x, y))
	if candidates.is_empty():
		return false
	for attempt: int in range(16):
		var center := candidates[rng.randi_range(0, candidates.size() - 1)]
		var rx := rng.randf_range(8.0, 9.8)
		var ry := rng.randf_range(6.5, 8.5)
		var angle := rng.randf_range(0.0, TAU)
		var chosen: Array[Vector2i] = []
		var safe := true
		for y: int in range(center.y - 12, center.y + 13):
			for x: int in range(center.x - 12, center.x + 13):
				var local := (Vector2(x, y) - Vector2(center)).rotated(-angle)
				var radius := Vector2(local.x / rx, local.y / ry).length()
				if radius < 1.0 + 0.09 * n.get_noise_2d(x, y):
					var c := Vector2i(x, y)
					if not _inside(c) or not is_land(c) or coast_distance[_index(c)] < 6:
						safe = false
					else:
						chosen.append(c)
		if not safe or chosen.size() < LAKE_MIN or chosen.size() > LAKE_MAX:
			continue
		var remaining := _land_mask()
		var lake_mask := PackedByteArray()
		lake_mask.resize(ISLAND_SIZE * ISLAND_SIZE)
		for c: Vector2i in chosen:
			remaining[_index(c)] = 0
			lake_mask[_index(c)] = 1
		if _components(remaining).size() != 1 or _components(lake_mask).size() != 1:
			continue
		for c: Vector2i in chosen:
			terrain[_index(c)] = Terrain.LAKE
		lake_cells = chosen
		water_bodies.append({
			"id": "lake_01",
			"type": "lake",
			"salt": "fresh",
			"turbid": "clear",
			"cell_count": chosen.size(),
		})
		return true
	return false


# ============================================================
# 出生与港湾
# ============================================================

func _choose_spawn_and_bay() -> void:
	var rng := _rng("spawn.parameters")
	var preferred := Vector2(63.5, 63.5) + Vector2.from_angle(rng.randf_range(0.0, TAU)) * 15.0
	var best_score := INF
	for y: int in range(ISLAND_SIZE):
		for x: int in range(ISLAND_SIZE):
			var c := Vector2i(x, y)
			var idx := _index(c)
			if get_terrain_at(c) != Terrain.GRASS:
				continue
			if lake_shore_distance[idx] < 6 or lake_shore_distance[idx] > 12:
				continue
			if coast_distance[idx] < 8:
				continue
			var score := absf(float(lake_shore_distance[idx]) - 8.0) * 4.0 + absf(float(coast_distance[idx]) - 20.0) * 0.5 + Vector2(c).distance_to(preferred) * 0.2
			if score < best_score:
				best_score = score
				spawn_cell = c
	if spawn_cell.x < 0:
		return
	var from_spawn := _distances([spawn_cell], true)
	best_score = INF
	for y: int in range(ISLAND_SIZE):
		for x: int in range(ISLAND_SIZE):
			var c := Vector2i(x, y)
			if get_terrain_at(c) != Terrain.SAND or coast_distance[_index(c)] != 1:
				continue
			var steps: int = from_spawn[_index(c)]
			if steps < 0:
				continue
			var score := absf(float(steps) - 28.0)
			if score < best_score:
				best_score = score
				bay_cell = c


# ============================================================
# 岩地区域
# ============================================================

func _paint_rock_patches() -> void:
	var n := _noise("rock.patches", 0.045)
	var mask := PackedByteArray()
	mask.resize(ISLAND_SIZE * ISLAND_SIZE)
	for y: int in range(ISLAND_SIZE):
		for x: int in range(ISLAND_SIZE):
			var c := Vector2i(x, y)
			var idx := _index(c)
			if get_terrain_at(c) == Terrain.GRASS and coast_distance[idx] >= 8 and lake_shore_distance[idx] >= 4 and c.distance_to(spawn_cell) > 8.0 and n.get_noise_2d(x, y) > 0.35:
				mask[idx] = 1
	var groups := _components(mask)
	groups.sort_custom(func(a: Array, b: Array) -> bool: return a.size() > b.size())
	for i: int in range(mini(2, groups.size())):
		var group: Array = groups[i]
		if group.size() >= 12:
			for idx: int in group:
				terrain[idx] = Terrain.ROCK


# ============================================================
# 资源放置
# ============================================================

func _generate_resources() -> void:
	resources.clear()
	var budget := {
		"tree": {"target": 80, "min": 50, "placed": 0},
		"stone": {"target": 45, "min": 30, "placed": 0},
		"fiber": {"target": 55, "min": 35, "placed": 0},
		"berry": {"target": 8, "min": 5, "placed": 0},
		"coconut": {"target": 8, "min": 5, "placed": 0},
		"clay": {"target": 6, "min": 4, "placed": 0},
	}
	var used_cells: Dictionary = {}
	used_cells[spawn_cell] = true
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			used_cells[spawn_cell + Vector2i(dx, dy)] = true

	var rng := _rng("resources.placement")
	var kind_order: Array[String] = ["tree", "stone", "fiber", "berry", "coconut", "clay"]
	var seq := 1
	for kind: String in kind_order:
		var entry: Dictionary = budget[kind]
		var attempts := 0
		while entry["placed"] < entry["min"] and attempts < 800:
			attempts += 1
			var x := rng.randi_range(2, ISLAND_SIZE - 3)
			var y := rng.randi_range(2, ISLAND_SIZE - 3)
			var cell := Vector2i(x, y)
			if used_cells.has(cell) or not _is_suitable_terrain(kind, cell):
				continue
			if not _check_min_spacing(kind, cell, used_cells):
				continue
			# 可达性检查：确认从出生点能走到
			var from_spawn := _distances([spawn_cell], true)
			if from_spawn[_index(cell)] < 0:
				continue
			used_cells[cell] = true
			entry["placed"] = int(entry["placed"]) + 1
			var id := kind + "_" + str(seq).pad_zeros(2)
			seq += 1
			resources.append({
				"instance_id": id,
				"kind": kind,
				"cell": [cell.x, cell.y],
				"charges": _default_charges(kind),
				"removed": false,
				"respawn_remaining": 0.0,
			})
		if entry["placed"] < entry["min"]:
			push_warning("资源 %s 不足：%d/%d" % [kind, entry["placed"], entry["min"]])


func _is_suitable_terrain(kind: String, cell: Vector2i) -> bool:
	var t := get_terrain_at(cell)
	match kind:
		"tree":
			return t == Terrain.GRASS
		"stone":
			return t == Terrain.GRASS or t == Terrain.ROCK
		"fiber":
			return t == Terrain.GRASS
		"berry":
			return t == Terrain.GRASS
		"coconut":
			return t == Terrain.SAND
		"clay":
			return t == Terrain.SAND or t == Terrain.GRASS
	return false


func _check_min_spacing(kind: String, cell: Vector2i, used: Dictionary) -> bool:
	for d: Vector2i in DIRS:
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


# ============================================================
# 校验
# ============================================================

func _validate_and_repair() -> bool:
	if spawn_cell.x < 0:
		push_warning("出生点未找到")
		return false
	if not is_land(spawn_cell):
		push_warning("出生点不在陆地上")
		return false
	if lake_cells.is_empty():
		push_warning("无淡水湖")
		return false
	# 检查出生→湖岸路径
	if lake_shore_distance[_index(spawn_cell)] < 0:
		push_warning("出生点到湖岸无路")
		return false
	# 检查必需资源
	var kinds_seen: Dictionary = {}
	for r: Dictionary in resources:
		kinds_seen[r["kind"]] = true
	for needed: String in ["tree", "stone", "fiber", "berry", "coconut"]:
		if not kinds_seen.has(needed):
			push_warning("缺少必需资源: " + needed)
			return false
	return true


# ============================================================
# 工具函数
# ============================================================

func _hash_text(s: String) -> int:
	var h: int = 5381
	for i: int in range(s.length()):
		h = ((h << 5) + h + s.unicode_at(i)) & 0x7FFFFFFF
	return h


func _rng(stream_name: String) -> RandomNumberGenerator:
	var result := RandomNumberGenerator.new()
	result.seed = derived_seed ^ _hash_text(stream_name)
	return result


func _noise(stream_name: String, frequency: float) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = derived_seed ^ _hash_text(stream_name)
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = frequency
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 2
	n.fractal_gain = 0.45
	n.fractal_lacunarity = 2.0
	return n


func _inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < ISLAND_SIZE and c.y < ISLAND_SIZE


func _index(c: Vector2i) -> int:
	return c.y * ISLAND_SIZE + c.x


func _land_mask() -> PackedByteArray:
	var mask := PackedByteArray()
	mask.resize(ISLAND_SIZE * ISLAND_SIZE)
	for i: int in range(terrain.size()):
		mask[i] = 1 if terrain[i] == Terrain.GRASS or terrain[i] == Terrain.SAND or terrain[i] == Terrain.ROCK else 0
	return mask


func _type_mask(t: int) -> PackedByteArray:
	var mask := PackedByteArray()
	mask.resize(ISLAND_SIZE * ISLAND_SIZE)
	for i: int in range(terrain.size()):
		mask[i] = 1 if terrain[i] == t else 0
	return mask


func _cells_of(t: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y: int in range(ISLAND_SIZE):
		for x: int in range(ISLAND_SIZE):
			if terrain[y * ISLAND_SIZE + x] == t:
				cells.append(Vector2i(x, y))
	return cells


func _lake_shores() -> Array[Vector2i]:
	var seen: Dictionary = {}
	var shores: Array[Vector2i] = []
	for c: Vector2i in lake_cells:
		for d: Vector2i in DIRS:
			var n := c + d
			if is_land(n) and not seen.has(n):
				seen[n] = true
				shores.append(n)
	return shores


func _distances(starts: Array, land_only: bool) -> PackedInt32Array:
	var distance := PackedInt32Array()
	distance.resize(ISLAND_SIZE * ISLAND_SIZE)
	distance.fill(-1)
	var queue: Array[Vector2i] = []
	for c: Vector2i in starts:
		if _inside(c):
			distance[_index(c)] = 0
			queue.append(c)
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for d: Vector2i in DIRS:
			var n := c + d
			if not _inside(n) or distance[_index(n)] >= 0:
				continue
			if land_only and not is_land(n):
				continue
			distance[_index(n)] = distance[_index(c)] + 1
			queue.append(n)
	return distance


func _components(mask: PackedByteArray) -> Array:
	var seen := PackedByteArray()
	seen.resize(ISLAND_SIZE * ISLAND_SIZE)
	var groups: Array = []
	for start: int in range(mask.size()):
		if mask[start] == 0 or seen[start] == 1:
			continue
		var queue: Array[int] = [start]
		seen[start] = 1
		var head := 0
		var indices: Array[int] = []
		while head < queue.size():
			var idx: int = queue[head]
			head += 1
			indices.append(idx)
			var cx := idx % ISLAND_SIZE
			var cy := idx / ISLAND_SIZE
			for d: Vector2i in DIRS:
				var nx := cx + d.x
				var ny := cy + d.y
				if nx < 0 or ny < 0 or nx >= ISLAND_SIZE or ny >= ISLAND_SIZE:
					continue
				var nidx := ny * ISLAND_SIZE + nx
				if mask[nidx] == 1 and seen[nidx] == 0:
					seen[nidx] = 1
					queue.append(nidx)
		groups.append(indices)
	return groups


func _compute_bbox() -> Rect2i:
	var min_x := ISLAND_SIZE
	var min_y := ISLAND_SIZE
	var max_x := 0
	var max_y := 0
	for y: int in range(ISLAND_SIZE):
		for x: int in range(ISLAND_SIZE):
			if terrain[y * ISLAND_SIZE + x] != Terrain.SEA:
				min_x = min(min_x, x)
				min_y = min(min_y, y)
				max_x = max(max_x, x)
				max_y = max(max_y, y)
	if min_x > max_x:
		return Rect2i(0, 0, 0, 0)
	return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


# ============================================================
# 序列化
# ============================================================

func to_dict() -> Dictionary:
	var lake_arr: Array = []
	for c: Vector2i in lake_cells:
		lake_arr.append([c.x, c.y])
	var terrain_hex := ""
	for i: int in range(terrain.size()):
		terrain_hex += "%x" % terrain[i]
	return {
		"generator_version": generator_version,
		"derived_seed": derived_seed,
		"seed_text": seed_text,
		"terrain_hex": terrain_hex,
		"terrain_width": ISLAND_SIZE,
		"terrain_height": ISLAND_SIZE,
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
	g.seed_text = str(d.get("seed_text", ""))
	g.generator_version = str(d.get("generator_version", VERSION))
	g.terrain_width = int(d.get("terrain_width", ISLAND_SIZE))
	g.terrain_height = int(d.get("terrain_height", ISLAND_SIZE))
	var hex: String = str(d.get("terrain_hex", ""))
	if hex.length() != g.terrain_width * g.terrain_height:
		push_error("terrain_hex 长度不匹配: %d != %d" % [hex.length(), g.terrain_width * g.terrain_height])
		return null
	g.terrain.resize(g.terrain_width * g.terrain_height)
	for i: int in range(hex.length()):
		g.terrain[i] = _hex_digit(hex.substr(i, 1))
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
