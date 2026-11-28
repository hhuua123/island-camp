extends Node
## 世界存档服务（v0.3批次1）：新沙盒世界使用独立 world_id 和新格式存档。
## 旧 map1/2 存档走 SaveService 原有路径，两条验证路径分开。
## 存档结构三层：世界目录 + 基础世界 + 玩家增量。

signal world_saved(ok: bool)
signal world_load_feedback(ok: bool, text: String)

const SANDBOX_VERSION := 1


func save_world(world: WorldInstance) -> Dictionary:
	## 完整快照：世界目录 + 基础世界 + 玩家增量，一次原子写入。
	var snap := {
		"sandbox_version": SANDBOX_VERSION,
		"world": world.to_dict(),
		"player": _serialize_player(),
	}
	return snap


func _serialize_player() -> Dictionary:
	## 序列化玩家增量（引用 State 的数据）。
	var nodes_arr: Array[Dictionary] = []
	for rt: State.NodeRuntime in State.nodes.values():
		nodes_arr.append({
			"instance_id": rt.instance_id,
			"kind": rt.kind,
			"cell": [rt.cell.x, rt.cell.y],
			"charges": rt.charges,
			"respawn_remaining": rt.respawn_remaining,
			"removed": rt.removed,
		})
	var buildings_arr: Array[Dictionary] = []
	for b: State.BuildingRuntime in State.buildings:
		buildings_arr.append({
			"instance_id": b.instance_id,
			"kind": b.kind,
			"origin": [b.origin.x, b.origin.y],
			"lit": b.lit,
		})
	var inv: Dictionary = {}
	for item_id: String in State.inventory:
		inv[item_id] = State.inventory[item_id]
	return {
		"player_x": State.player_position.x,
		"player_y": State.player_position.y,
		"health": State.health,
		"hunger": State.hunger,
		"thirst": State.thirst,
		"inventory": inv,
		"has_axe": State.has_axe,
		"nodes": nodes_arr,
		"buildings": buildings_arr,
		"refunded_instance_ids": State.refunded_instance_ids.duplicate(),
		"building_seq": State._building_seq,
		"day": State.day,
		"minute_of_day": State.minute_of_day,
		"effective_seconds": State.effective_seconds,
		"completed": State.completed,
		"total_xp": State.get("total_xp") if State.get("total_xp") != null else 0,
		"level": State.get("level") if State.get("level") != null else 1,
		"learned_blueprints": State.get("learned_blueprints") if State.get("learned_blueprints") != null else [],
		"milestones": State.get("milestones") if State.get("milestones") != null else {},
	}


func save_world_atomic(world: WorldInstance) -> bool:
	## 原子写入到沙盒存档目录。
	if world.world_id.is_empty():
		return false
	var dir := "user://worlds/%s/" % world.world_id
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var snap := save_world(world)
	var tmp := dir + "world_save.tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("写入沙盒存档失败: " + tmp)
		return false
	f.store_string(JSON.stringify(snap, "  "))
	f.close()
	# 回读校验
	var back: Variant = JSON.parse_string(FileAccess.get_file_as_string(tmp))
	if back == null or not (back is Dictionary):
		push_error("沙盒存档校验失败")
		return false
	var err := DirAccess.rename_absolute(tmp, dir + "world_save.json")
	if err != OK:
		push_error("沙盒存档替换失败")
		return false
	# 更新活动世界指针
	var pointer := {"active_world_id": world.world_id, "sandbox_version": SANDBOX_VERSION}
	var pf := FileAccess.open("user://worlds/active_world.json.tmp", FileAccess.WRITE)
	pf.store_string(JSON.stringify(pointer))
	pf.close()
	DirAccess.rename_absolute("user://worlds/active_world.json.tmp", "user://worlds/active_world.json")
	world_saved.emit(true)
	return true


func has_sandbox_world() -> bool:
	return FileAccess.file_exists("user://worlds/active_world.json")


func load_active_world() -> Dictionary:
	## 读取当前活跃的沙盒世界。返回 {ok, error, world, player}。
	if not has_sandbox_world():
		return {"ok": false, "error": "没有沙盒世界"}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://worlds/active_world.json"))
	if parsed == null or not (parsed is Dictionary):
		return {"ok": false, "error": "世界指针损坏"}
	var wid := str((parsed as Dictionary).get("active_world_id", ""))
	if wid.is_empty():
		return {"ok": false, "error": "世界指针缺少world_id"}
	var path := "user://worlds/%s/world_save.json" % wid
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "世界存档文件不存在"}
	var snap_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if snap_parsed == null or not (snap_parsed is Dictionary):
		return {"ok": false, "error": "世界存档解析失败"}
	var snap: Dictionary = snap_parsed
	var sv := int(snap.get("sandbox_version", -1))
	if sv != SANDBOX_VERSION:
		return {"ok": false, "error": "沙盒存档版本不支持(需 v%d，文件为 v%d)" % [SANDBOX_VERSION, sv]}
	var world := WorldInstance.new()
	if not world.from_dict(snap.get("world", {}) as Dictionary):
		return {"ok": false, "error": "世界数据恢复失败"}
	return {
		"ok": true,
		"error": "",
		"world": world,
		"player": snap.get("player", {}) as Dictionary,
		"world_id": wid,
	}


func apply_player_to_state(player: Dictionary) -> bool:
	## 将玩家增量应用到 State。
	var inv: Dictionary = player.get("inventory", {}) as Dictionary
	State.inventory.clear()
	for item_id: String in Data.item_order:
		State.inventory[item_id] = int(inv.get(item_id, 0))
	State.has_axe = bool(player.get("has_axe", false))
	State.health = float(player.get("health", 100.0))
	State.hunger = float(player.get("hunger", 60.0))
	State.thirst = float(player.get("thirst", 50.0))
	State.day = int(player.get("day", 1))
	State.minute_of_day = float(player.get("minute_of_day", 480.0))
	State.effective_seconds = float(player.get("effective_seconds", 0.0))
	State.completed = bool(player.get("completed", false))
	State.player_position = Vector2(float(player.get("player_x", 0.0)), float(player.get("player_y", 0.0)))
	State._building_seq = int(player.get("building_seq", 1))
	State.refunded_instance_ids.clear()
	for rid: String in player.get("refunded_instance_ids", []) as Array:
		State.refunded_instance_ids.append(rid)
	State.nodes.clear()
	for n: Dictionary in player.get("nodes", []) as Array:
		var rt := State.NodeRuntime.new()
		rt.instance_id = str(n.get("instance_id", ""))
		rt.kind = str(n.get("kind", ""))
		rt.cell = Vector2i(int(n["cell"][0]), int(n["cell"][1]))
		rt.charges = int(n.get("charges", 0))
		rt.respawn_remaining = float(n.get("respawn_remaining", 0.0))
		rt.removed = bool(n.get("removed", false))
		State.nodes[rt.instance_id] = rt
	State.buildings.clear()
	for b: Dictionary in player.get("buildings", []) as Array:
		var rt := State.BuildingRuntime.new()
		rt.instance_id = str(b.get("instance_id", ""))
		rt.kind = str(b.get("kind", ""))
		rt.origin = Vector2i(int(b["origin"][0]), int(b["origin"][1]))
		rt.lit = bool(b.get("lit", false))
		State.buildings.append(rt)
	State.inventory_changed.emit()
	State.stats_changed.emit()
	State.clock_changed.emit()
	State.nodes_changed.emit("")
	State.buildings_changed.emit()
	return true
