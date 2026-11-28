class_name BuildService
extends Node
## BuildService：占地校验、预览与最终提交共用同一验证函数、放置与拆除。
## 校验顺序冻结于 docs/BUILD_GUIDE.md 8.1；错误文案使用冻结列表。

const ERR_MATERIAL := "材料不足"
const ERR_ZONE := "只能建在营地区"
const ERR_OCCUPIED := "这里被占用了"
const ERR_FAR := "离角色太远"
const ERR_BLOCKED := "这里会堵住通道"
const ERR_NO_FIRE := "请先建造篝火"
const ERR_FIRE_FAR := "木屋需要靠近篝火"
const ERR_DUPLICATE := "已建造过"


func footprint_cells(kind_id: String, origin: Vector2i) -> Array[Vector2i]:
	var def: Data.BuildingDef = Data.buildings[kind_id]
	var out: Array[Vector2i] = []
	for dy: int in range(def.footprint.y):
		for dx: int in range(def.footprint.x):
			out.append(origin + Vector2i(dx, dy))
	return out


func door_cell(kind_id: String, origin: Vector2i) -> Vector2i:
	return Data.building_door_cell(kind_id, origin)


func center_world(kind_id: String, origin: Vector2i) -> Vector2:
	return Data.building_center_world(kind_id, origin)


func solid_cells(buildings_list: Array) -> Dictionary:
	# 逻辑占用表：建筑占地格（门前格不占）。
	var table: Dictionary = {}
	for b in buildings_list:
		for c: Vector2i in footprint_cells(b.kind, b.origin):
			table[c] = b.instance_id
	return table


func node_solid_cell(rt: State.NodeRuntime) -> Vector2i:
	return rt.cell


func is_cell_solid(cell: Vector2i, buildings_list: Array) -> bool:
	for b in buildings_list:
		var def: Data.BuildingDef = Data.buildings[b.kind]
		if cell.x >= b.origin.x and cell.x < b.origin.x + def.footprint.x \
				and cell.y >= b.origin.y and cell.y < b.origin.y + def.footprint.y:
			return true
	for rt: State.NodeRuntime in State.nodes.values():
		if not rt.removed and rt.cell == cell:
			return true
	return false


func validate_placement(kind_id: String, origin: Vector2i, ctx: Dictionary = {}) -> Dictionary:
	## 返回 {ok: bool, reason: String}。预览与提交共用。
	## ctx 可注入测试上下文：player_pos / buildings。
	var def: Data.BuildingDef = Data.buildings.get(kind_id)
	if def == null:
		return {"ok": false, "reason": "未知建筑"}
	var buildings_list: Array = ctx.get("buildings", State.buildings)
	var player_pos: Vector2 = ctx.get("player_pos", State.player_position)
	var is_sandbox: bool = _is_sandbox_mode()

	# 1. 解锁 / 材料
	for flag: String in def.requires:
		if flag == "has_axe" and not State.has_axe:
			return {"ok": false, "reason": "需要先制作石斧"}
		if flag == "campfire_exists" and building_count("campfire", buildings_list) == 0:
			return {"ok": false, "reason": ERR_NO_FIRE}
	# v0.3：沙盒模式取消全局数量限制（自由扩建据点）
	if not is_sandbox:
		if building_count(kind_id, buildings_list) >= def.max_count:
			return {"ok": false, "reason": ERR_DUPLICATE + def.name}
	if not State.inventory_service.has_all(def.cost):
		var missing: Array[String] = State.inventory_service.missing_items(def.cost)
		return {"ok": false, "reason": ERR_MATERIAL + "：" + " ".join(missing)}

	# 2. 占地合法性
	for c: Vector2i in footprint_cells(kind_id, origin):
		if is_sandbox:
			# 沙盒：岛上合法陆地即可建
			var world: Node = State.world
			var gen: WorldGenerator = world.get("sandbox_gen") if world != null else null
			if gen == null or not gen.is_buildable(c):
				return {"ok": false, "reason": "只能建在陆地上"}
		else:
			if not Data.is_in_camp_zone(c) or not Data.is_land(c):
				return {"ok": false, "reason": ERR_ZONE}
			if Data.is_protected(c) or c == Data.freshwater_cell or c == Data.freshwater_interaction_cell:
				return {"ok": false, "reason": ERR_OCCUPIED}
		if is_cell_solid(c, buildings_list):
			return {"ok": false, "reason": ERR_OCCUPIED}

	# 3. 不覆盖玩家碰撞体；中心距离玩家 ≤ 320px
	var rect := Rect2(Vector2(origin) * float(Data.grid_px), Vector2(def.footprint) * float(Data.grid_px))
	var clamped := Vector2(clampf(player_pos.x, rect.position.x, rect.position.x + rect.size.x), clampf(player_pos.y, rect.position.y, rect.position.y + rect.size.y))
	var closest := player_pos.distance_to(clamped)
	if closest < float(Data.player_collision_radius):
		return {"ok": false, "reason": ERR_OCCUPIED}
	var center := center_world(kind_id, origin)
	if center.distance_to(player_pos) > Data.build_range_px:
		return {"ok": false, "reason": ERR_FAR}

	# 4. 南侧交互格存在、可走，且未被其他建筑门前格占用
	var door := door_cell(kind_id, origin)
	if not Data.in_map(door) or not Data.is_land(door) or is_cell_solid(door, buildings_list):
		return {"ok": false, "reason": ERR_OCCUPIED}
	if Data.is_protected(door) or door == Data.freshwater_cell or door == Data.freshwater_interaction_cell:
		return {"ok": false, "reason": ERR_OCCUPIED}
	for b in buildings_list:
		if door_cell(b.kind, b.origin) == door:
			return {"ok": false, "reason": ERR_OCCUPIED}

	# 5. 木屋要求已有篝火，且占地中心距离 ≤ 6格（384px）
	if def.requires_campfire_within_cells > 0:
		var has_near_fire := false
		for b in buildings_list:
			if b.kind == "campfire" and fire_distance_ok(center_world(b.kind, b.origin), center, def.id):
				has_near_fire = true
				break
		if not has_near_fire:
			return {"ok": false, "reason": ERR_FIRE_FAR}

	# 6. 临时加入占地后 BFS：沙盒只验当前岛局部通路
	if is_sandbox:
		# 沙盒模式：仅验玩家仍可到达新建筑的门口（不再要求走到出生点/泉眼）
		if not _reachable_after_place_local(kind_id, origin, buildings_list, player_pos):
			return {"ok": false, "reason": ERR_BLOCKED}
	else:
		# 旧模式：全图校验（出生点/泉眼/所有建筑门口）
		if not _reachable_after_place(kind_id, origin, buildings_list, player_pos, ctx):
			return {"ok": false, "reason": ERR_BLOCKED}
	return {"ok": true, "reason": ""}


func _reachable_after_place_local(kind_id: String, origin: Vector2i, buildings_list: Array, player_pos: Vector2) -> bool:
	## 沙盒模式局部通路校验：只确认玩家能走到新建筑门口。
	var start := Data.world_to_cell(player_pos)
	var world: Node = State.world
	var gen: WorldGenerator = world.get("sandbox_gen") if world != null else null
	if gen == null:
		return true  # 无生成器时跳过（不应发生）
	# 获取新建筑门口
	var door := door_cell(kind_id, origin)
	# 局部 BFS（限制在岛范围内）
	var solid := solid_cells(buildings_list)
	for c: Vector2i in footprint_cells(kind_id, origin):
		solid[c] = "new"
	var max_radius := 20  # 局部搜索半径
	var visited: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	var steps := 0
	while not queue.is_empty() and steps < max_radius * max_radius:
		var cur: Vector2i = queue.pop_front()
		steps += 1
		if cur == door:
			return true
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt := cur + dir
			if visited.has(nxt):
				continue
			if not gen.is_walkable(nxt):
				continue
			if solid.has(nxt):
				continue
			# 限制搜索范围
			if (nxt - start).length() > max_radius:
				continue
			visited[nxt] = true
			queue.append(nxt)
	return false


func _is_sandbox_mode() -> bool:
	var main: Node = get_tree().get_first_node_in_group("main_bridge")
	if main != null:
		return main.get("is_sandbox_mode") == true
	return false


func fire_distance_ok(campfire_center: Vector2, other_center: Vector2, kind_id: String = "hut") -> bool:
	## 精确边界可测：≤ 6格（384px）视为满足。
	var cells: int = Data.buildings[kind_id].requires_campfire_within_cells
	if cells <= 0:
		return true
	return campfire_center.distance_to(other_center) <= float(cells * Data.grid_px)


func building_count(kind_id: String, buildings_list: Array) -> int:
	var n := 0
	for b in buildings_list:
		if b.kind == kind_id:
			n += 1
	return n


func _reachable_after_place(kind_id: String, origin: Vector2i, buildings_list: Array, player_pos: Vector2, ctx: Dictionary = {}) -> bool:
	# 简单四邻接 BFS。玩家所在格为起点。ctx.extra_solid_cells 仅用于无头路径测试。
	var extra_solid: Array = ctx.get("extra_solid_cells", []) as Array
	var start := Data.world_to_cell(player_pos)
	if not Data.is_land(start) or is_cell_solid(start, buildings_list) or extra_solid.has(start):
		# 玩家格被临时占地覆盖时，从相邻可走格起算
		var found := false
		for around: Vector2i in [start + Vector2i(1, 0), start + Vector2i(-1, 0), start + Vector2i(0, 1), start + Vector2i(0, -1)]:
			if Data.is_land(around) and not is_cell_solid(around, buildings_list) and not extra_solid.has(around):
				start = around
				found = true
				break
		if not found:
			return false
	var solid := solid_cells(buildings_list)
	for c: Vector2i in footprint_cells(kind_id, origin):
		solid[c] = "new"
	for c: Vector2i in extra_solid:
		solid[c] = "test_extra"
	var targets: Array[Vector2i] = [Data.freshwater_interaction_cell, Data.spawn_cell]
	for b in buildings_list:
		targets.append(door_cell(b.kind, b.origin))
	targets.append(door_cell(kind_id, origin))
	var visited: Dictionary = {}
	var queue: Array[Vector2i] = [start]
	visited[start] = true
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		for cell: Vector2i in targets:
			if cur == cell:
				targets.erase(cell)
		if targets.is_empty():
			return true
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt := cur + dir
			if not visited.has(nxt) and Data.in_map(nxt) and Data.is_land(nxt) and not solid.has(nxt):
				visited[nxt] = true
				queue.append(nxt)
	return targets.is_empty()


func place(kind_id: String, origin: Vector2i) -> bool:
	var check := validate_placement(kind_id, origin)
	if not check["ok"]:
		State.message.emit(str(check["reason"]), "warn")
		return false
	var def: Data.BuildingDef = Data.buildings[kind_id]
	if not State.inventory_service.spend(def.cost):
		return false
	var rt := State.BuildingRuntime.new()
	rt.instance_id = State.next_building_id(kind_id)
	rt.kind = kind_id
	rt.origin = origin
	rt.lit = def.lit_initially
	State.register_building(rt)
	State.message.emit("已建造：" + def.name, "success")
	State.sfx.play("build")
	State.notify_transaction("place")
	return true


func dismantle(instance_id: String) -> bool:
	# 全额返还，退款按实例ID只执行一次。
	var b: State.BuildingRuntime = State.building_by_id(instance_id)
	if b == null:
		return false
	if State.refunded_instance_ids.has(instance_id):
		return false
	var def: Data.BuildingDef = Data.buildings[b.kind]
	var refund: Dictionary[String, int] = {}
	for item_id: String in def.cost:
		var amount := int(ceil(float(def.cost[item_id]) * def.dismantle_refund_ratio))
		if amount > 0:
			refund[item_id] = amount
	State.refunded_instance_ids.append(instance_id)
	State.inventory_service.grant(refund)
	State.remove_building(instance_id)
	State.message.emit("已拆除并返还材料：" + def.name, "success")
	State.sfx.play("success")
	State.notify_transaction("dismantle")
	return true
