extends Node
## SaveService：完整世界快照、三份存档（普通/备份/安全）、run_id 隔离、原子写入。
## 写入顺序：序列化 → 临时文件 → 重新解析校验 → 保留上一份普通档 → 替换正式档。

signal load_feedback(ok: bool, text: String)

## 测试隔离根（v0.2 T01）：非空时所有存档路径移入该子目录，
## 正常试玩的 user://runs 与活动指针不受任何测试影响。
var test_root: String = ""


func set_test_root(path: String) -> void:
	test_root = path
	if not test_root.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(test_root))


func _rooted(path: String) -> String:
	if test_root.is_empty():
		return path
	# path 均以 user:// 开头；测试根已含自身前缀，拼接时剥离路径的 user://
	return test_root + path.substr("user://".length())


func active_pointer_path() -> String:
	return _rooted("user://active_run_v1.json")


func _paths(run_id: String) -> Dictionary:
	var files: Dictionary = Data.save_cfg.get("files", {}) as Dictionary
	return {
		"active": active_pointer_path(),
		"main": _rooted("user://runs/%s/save_v1.json" % run_id),
		"backup": _rooted("user://runs/%s/save_v1.bak.json" % run_id),
		"safe": _rooted("user://runs/%s/safe_v1.json" % run_id),
		"meta": _rooted("user://runs/%s/run_meta_v1.json" % run_id),
	}


func new_run_id() -> String:
	return "run_%d_%06d" % [Time.get_unix_time_from_system(), randi() % 1000000]


# ---- 快照 ----

func serialize(include_player: bool = true) -> Dictionary:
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
		"save_version": Data.save_version,
		"map_version": State.run_map_version,
		"run_id": State.run_id,
		"player_x": State.player_position.x,
		"player_y": State.player_position.y,
		"facing": State.player_facing,
		"health": State.health,
		"hunger": State.hunger,
		"thirst": State.thirst,
		"inventory": inv,
		"has_axe": State.has_axe,
		"nodes": nodes_arr,
		"buildings": buildings_arr,
		"refunded_instance_ids": State.refunded_instance_ids.duplicate(),
		"day": State.day,
		"minute_of_day": State.minute_of_day,
		"effective_seconds": State.effective_seconds,
		"completed": State.completed,
		"building_seq": State._building_seq,
		"mode_playback": "PLAYING",
	}


func validate_snapshot(s: Dictionary) -> Dictionary:
	## 返回 {ok: bool, error: String}
	if s.is_empty():
		return {"ok": false, "error": "空存档"}
	if int(s.get("save_version", -1)) != Data.save_version:
		return {"ok": false, "error": "存档版本不支持（文件为 v%s，本工程需要 v%d），已保留原文件" % [str(s.get("save_version", "?")), Data.save_version]}
	# v0.2 兼容集合：仅接受本轮改版涉及的地图版本 {1, 2}；不支持热切换或隐式升级
	var map_v := int(s.get("map_version", -1))
	if map_v != 1 and map_v != 2:
		return {"ok": false, "error": "地图版本不支持（文件为 v%s），已保留原文件" % str(s.get("map_version", "?"))}
	var rid := str(s.get("run_id", ""))
	if rid.is_empty():
		return {"ok": false, "error": "存档缺少 run_id"}
	var inv: Dictionary = s.get("inventory", {}) as Dictionary
	for item_id: String in inv:
		if not Data.items.has(item_id):
			return {"ok": false, "error": "存档包含未知物品ID：" + item_id}
	var nodes_arr: Array = s.get("nodes", []) as Array
	if nodes_arr.size() != Data.world_nodes.size():
		return {"ok": false, "error": "存档节点数量与地图定义不一致"}
	var known_ids: Dictionary = {}
	for n: Dictionary in Data.world_nodes:
		known_ids[str(n["instance_id"])] = true
	for n: Dictionary in nodes_arr:
		if not known_ids.has(str(n.get("instance_id", ""))):
			return {"ok": false, "error": "存档包含未知节点ID：" + str(n.get("instance_id", ""))}
		if not Data.profiles.has(str(n.get("kind", ""))):
			return {"ok": false, "error": "存档节点类型未知：" + str(n.get("kind", ""))}
	var buildings_arr: Array = s.get("buildings", []) as Array
	for b: Dictionary in buildings_arr:
		if not Data.buildings.has(str(b.get("kind", ""))):
			return {"ok": false, "error": "存档包含未知建筑类型：" + str(b.get("kind", ""))}
	return {"ok": true, "error": ""}


# ---- 原子写入 ----

func _atomic_write_json(path: String, data: Dictionary) -> bool:
	var dir := path.get_base_dir()
	DirAccess.make_dir_recursive_absolute(dir)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		State.message.emit("保存失败：无法写入 " + tmp, "error")
		return false
	f.store_string(JSON.stringify(data, "  ", false))
	f.close()
	# 重新解析校验
	var back: Variant = JSON.parse_string(FileAccess.get_file_as_string(tmp))
	if back == null or not (back is Dictionary):
		return false
	if data.has("save_version"):
		var check := validate_snapshot(back as Dictionary)
		if not check["ok"] and not (back as Dictionary).get("meta_only", false):
			push_error("临时存档校验失败：" + str(check["error"]))
			return false
	var err := DirAccess.rename_absolute(tmp, path)
	return err == OK


func _rotate_backup(run_id: String) -> void:
	var p := _paths(run_id)
	if FileAccess.file_exists(p["main"]):
		DirAccess.copy_absolute(p["main"], p["backup"])


func save_main(quiet: bool) -> bool:
	if State.run_id.is_empty():
		return false
	_rotate_backup(State.run_id)
	var ok := _atomic_write_json(_paths(State.run_id)["main"], serialize())
	if ok and not quiet:
		State.toast.emit("已保存")
	if ok:
		save_safe(false)
	return ok


func save_safe(quiet: bool) -> bool:
	# 安全档：生命>0、饱食≥20、饮水≥25 才更新；死亡不覆盖。
	var cfg: Dictionary = Data.save_cfg
	if State.health <= float(cfg.get("safe_min_health_exclusive", 0.0)):
		return false
	if State.hunger < float(cfg.get("safe_min_hunger", 20.0)):
		return false
	if State.thirst < float(cfg.get("safe_min_thirst", 25.0)):
		return false
	return _atomic_write_json(_paths(State.run_id)["safe"], serialize())


func persist_ever_completed() -> void:
	# 通关标记单调持久化；只在 false→true 时写入。
	if not State.ever_completed or State.run_id.is_empty():
		return
	var p := _paths(State.run_id)
	var meta := {"run_id": State.run_id, "ever_completed": true, "updated_at": Time.get_unix_time_from_system()}
	_atomic_write_json(p["meta"], meta)


func read_meta(run_id: String) -> Dictionary:
	var p := _paths(run_id)
	if not FileAccess.file_exists(p["meta"]):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(p["meta"]))
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


# ---- 新开一轮 ----

func start_new_run() -> bool:
	## 流程：新 run_id → 写好并验证三份快照与元数据 → 最后原子更新指针。
	## 任一步失败保留旧指针与旧进度。
	var rid := new_run_id()
	State.run_id = rid
	var p := _paths(rid)
	var snap := serialize()
	# 先写普通档与安全档并回读验证
	if not _atomic_write_json(p["main"], snap):
		return false
	if not _atomic_write_json(p["safe"], snap):
		return false
	var meta := {"run_id": rid, "ever_completed": false, "created_at": Time.get_unix_time_from_system()}
	if not _atomic_write_json(p["meta"], meta):
		return false
	# 普通档备份：开局同轮初始快照
	DirAccess.copy_absolute(p["main"], p["backup"])
	# 最后一步：原子更新 active 指针
	var pointer := {"active_run": rid, "spec_version": Data.spec_version}
	if not _atomic_write_json(p["active"], pointer):
		push_error("更新存档指针失败，保留旧进度")
		return false
	return true


# ---- 读取 ----

func read_active_pointer() -> String:
	if not FileAccess.file_exists(active_pointer_path()):
		return ""
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(active_pointer_path()))
	if parsed is Dictionary:
		return str((parsed as Dictionary).get("active_run", ""))
	return ""


func has_valid_save() -> bool:
	var rid := read_active_pointer()
	if rid.is_empty():
		return false
	var p := _paths(rid)
	for key: String in ["main", "backup", "safe"]:
		if FileAccess.file_exists(p[key]):
			var snap := _read_snapshot(p[key])
			if not snap.is_empty() and validate_snapshot(snap)["ok"]:
				return true
	return false


func _read_snapshot(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


func load_active_run() -> Dictionary:
	## 主档优先，失败尝试备份，再失败明确报错；不静默开新局。
	var rid := read_active_pointer()
	if rid.is_empty():
		return {"ok": false, "error": "没有找到存档指针"}
	var p := _paths(rid)
	var attempts: Array[String] = ["main", "backup"]
	var last_error := "没有可用存档"
	var bad_main_kept := false
	for key: String in attempts:
		var snap := _read_snapshot(p[key])
		if snap.is_empty():
			last_error = "存档解析失败：" + key
			if key == "main":
				bad_main_kept = true
			continue
		var check := validate_snapshot(snap)
		if not check["ok"]:
			last_error = str(check["error"])
			if key == "main":
				bad_main_kept = true
			continue
		if str(snap.get("run_id", "")) != rid:
			last_error = "存档 run_id 与指针不一致"
			if key == "main":
				bad_main_kept = true
			continue
		# 完成标记按单调规则合并：有效本轮元数据 ∨ 同轮内存 ∨ 快照
		var meta := read_meta(rid)
		var memory_completed := State.completed
		State.apply_loaded_snapshot(snap)
		var merged: bool = bool(meta.get("ever_completed", false)) or memory_completed or State.completed
		State.ever_completed = State.ever_completed or merged
		if merged and not State.completed:
			State.completed = true
			State.completed_changed.emit()
		if bad_main_kept:
			push_warning("普通档损坏已保留原文件，本次从 " + key + " 恢复")
		return {"ok": true, "error": ""}
	load_feedback.emit(false, last_error)
	return {"ok": false, "error": last_error}


func load_safe_slot() -> Dictionary:
	## 死亡后读取安全进度；只允许当前 run_id 的安全档。
	var rid := read_active_pointer()
	if rid.is_empty():
		return {"ok": false, "error": "没有找到存档指针"}
	var snap := _read_snapshot(_paths(rid)["safe"])
	if snap.is_empty():
		return {"ok": false, "error": "安全档解析失败"}
	var check := validate_snapshot(snap)
	if not check["ok"]:
		return {"ok": false, "error": str(check["error"])}
	if str(snap.get("run_id", "")) != rid:
		return {"ok": false, "error": "安全档 run_id 与当前轮次不一致，拒绝跨轮回退"}
	State.apply_loaded_snapshot(snap)
	return {"ok": true, "error": ""}
