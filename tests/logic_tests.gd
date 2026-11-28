extends Node
## 无头逻辑验收测试（与正常开局明确分离）。
## 运行：Godot --headless --path . tests/logic_tests.tscn
## 覆盖 ACCEPTANCE.md 中可脱离渲染验证的规则用例；全部通过退出码为 0。

const ERR_ZONE := "只能建在营地区"
const ERR_OCCUPIED := "这里被占用了"
const ERR_FAR := "离角色太远"
const ERR_BLOCKED := "这里会堵住通道"
const ERR_NO_FIRE := "请先建造篝火"
const ERR_FIRE_FAR := "木屋需要靠近篝火"
const ERR_DUPLICATE := "已建造过"

var total: int = 0
var failures: int = 0


func _ready() -> void:
	# T01 测试隔离：所有存档操作限定在测试目录；未配置时拒绝清理并退出
	State.save_service.set_test_root("user://_test_logic/")
	print("TEST user_base=", ProjectSettings.globalize_path("user://"))
	print("TEST test_root=", ProjectSettings.globalize_path(State.save_service.test_root))
	_clean_saves()
	_run_all()
	print("========================================")
	print("逻辑测试：%d 项，失败 %d 项" % [total, failures])
	get_tree().quit(1 if failures > 0 else 0)


func _check(case_id: String, cond: bool, detail: String = "") -> void:
	total += 1
	if cond:
		print("PASS  " + case_id)
	else:
		failures += 1
		print("FAIL  " + case_id + ("  | " + detail if not detail.is_empty() else ""))


func _clean_saves() -> void:
	# 只允许清理测试目录；误在正常试玩数据目录启动时拒绝执行
	if State.save_service.test_root.is_empty():
		push_error("拒绝清理：未配置测试隔离根，正常试玩存档不可触碰")
		print("ABORT  测试隔离未配置")
		get_tree().quit(2)
		return
	var abs := ProjectSettings.globalize_path(State.save_service.test_root)
	_rmtree(abs)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(State.save_service.active_pointer_path()))
	DirAccess.make_dir_recursive_absolute(abs)


func _rmtree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	var d := DirAccess.open(path.get_base_dir())
	if d == null:
		return
	for sub: String in _list_dir(path):
		var full := path.path_join(sub)
		if DirAccess.dir_exists_absolute(full):
			_rmtree(full)
		else:
			DirAccess.remove_absolute(full)
	DirAccess.remove_absolute(path)


func _list_dir(path: String) -> Array[String]:
	var out: Array[String] = []
	var d := DirAccess.open(path)
	if d == null:
		return out
	for n: String in d.get_files():
		out.append(n)
	for n: String in d.get_directories():
		out.append(n)
	return out


func _run_all() -> void:
	# ---- A01 新开局 ----
	State.reset_for_new_game()
	_check("A01-initial", State.health == 100.0 and State.hunger == 60.0 and State.thirst == 50.0,
			"hp=%.1f hunger=%.1f thirst=%.1f" % [State.health, State.hunger, State.thirst])
	_check("A01-inventory", State.inventory["wood"] == 3 and State.inventory["stone"] == 2 \
			and State.inventory["fiber"] == 2 and State.inventory["coconut"] == 1 \
			and State.inventory["rope"] == 0 and State.inventory["berry"] == 0 and not State.has_axe)
	_check("A01-clock", State.day == 1 and absf(State.minute_of_day - 480.0) < 0.001)
	var run_ok: bool = State.save_service.start_new_run()
	_check("A01-new-run", run_ok and not State.run_id.is_empty())
	var p: Dictionary = State.save_service._paths(State.run_id)
	_check("A01-run-files", FileAccess.file_exists(p["main"]) and FileAccess.file_exists(p["safe"]) \
			and FileAccess.file_exists(p["backup"]) and FileAccess.file_exists(p["meta"]),
			"开局应生成普通档/备份/安全档/元数据")
	_check("A01-pointer", State.save_service.read_active_pointer() == State.run_id)

	# ---- A03 石斧前锁定 ----
	_check("A03-rope-locked", not State.craft("craft_rope") and State.inventory["fiber"] == 2,
			"石斧前绳索应锁定且不扣料")
	var zone_check: Dictionary = State.build_service.validate_placement("campfire", Vector2i(31, 23))
	_check("A03-build-locked", not zone_check["ok"] and str(zone_check["reason"]) == "需要先制作石斧",
			str(zone_check["reason"]))

	# ---- A02 制作石斧 ----
	_check("A02-craft-axe", State.craft("craft_axe") and State.has_axe \
			and State.inventory["wood"] == 0 and State.inventory["stone"] == 0 and State.inventory["fiber"] == 0)
	var wood_before: int = State.inventory["wood"]
	_check("A02-no-repeat", not State.craft("craft_axe") and State.inventory["wood"] == wood_before,
			"石斧不能重复制作")

	# ---- A04 空材料绳索 ----
	var a04: Dictionary = State.crafting_service.can_craft(State.crafting_service.find_recipe("craft_rope"))
	_check("A04-missing-material", not a04["ok"] and str(a04["reason"]).begins_with("材料不足"),
			str(a04["reason"]))

	# ---- A05 采集 7树/4石/3纤维 ----
	for id: String in ["tree_01", "tree_02", "tree_03", "tree_04", "tree_05", "tree_06", "tree_07"]:
		State.harvest(id)
	for id: String in ["stone_01", "stone_02", "stone_03", "stone_04"]:
		State.harvest(id)
	for id: String in ["fiber_01", "fiber_02", "fiber_03"]:
		State.harvest(id)
	_check("A05-yield", State.inventory["wood"] == 28 and State.inventory["stone"] == 12 and State.inventory["fiber"] == 9,
			"木%d 石%d 纤维%d" % [State.inventory["wood"], State.inventory["stone"], State.inventory["fiber"]])
	_check("A05-tree-removed", State.nodes["tree_01"].removed and State.nodes["tree_01"].charges == 0)

	# ---- A06 4绳+篝火+木屋 ----
	for i: int in range(4):
		State.craft("craft_rope")
	_check("A06-rope", State.inventory["rope"] == 4 and State.inventory["fiber"] == 1)
	# 玩家实际会走到营地附近再建造；测试同样把玩家放在营地内
	State.player_position = Data.cell_center(Vector2i(33, 25))
	var camp_check: Dictionary = State.build_service.validate_placement("campfire", Vector2i(31, 23))
	_check("A06-campfire-valid", camp_check["ok"], str(camp_check["reason"]))
	_check("A06-campfire-place", State.build_service.place("campfire", Vector2i(31, 23)) \
			and State.inventory["wood"] == 22 and State.inventory["stone"] == 8)
	var hut_check: Dictionary = State.build_service.validate_placement("hut", Vector2i(34, 23))
	_check("A06-hut-valid", hut_check["ok"], str(hut_check["reason"]))
	_check("A06-hut-place", State.build_service.place("hut", Vector2i(34, 23)) \
			and State.inventory["wood"] == 2 and State.inventory["stone"] == 0 \
			and State.inventory["fiber"] == 1 and State.inventory["rope"] == 0,
			"结算后应余木2 纤维1 石0 绳0")
	_check("A06-buildings", State.building_count("campfire") == 1 and State.building_count("hut") == 1)

	# ---- C07 重复建造 ----
	var dup: Dictionary = State.build_service.validate_placement("campfire", Vector2i(33, 23))
	_check("C07-duplicate", not dup["ok"] and str(dup["reason"]).begins_with(ERR_DUPLICATE), str(dup["reason"]))

	# ---- C10 点燃 ----
	var fire: State.BuildingRuntime = null
	for b: State.BuildingRuntime in State.buildings:
		if b.kind == "campfire":
			fire = b
	_check("C10-ignite", State.ignite(fire.instance_id) and fire.lit)

	# ---- A07 拆除木屋：全额返还（绳索4，纤维不额外） ----
	var hut: State.BuildingRuntime = null
	for b: State.BuildingRuntime in State.buildings:
		if b.kind == "hut":
			hut = b
	var fiber_before: int = State.inventory["fiber"]
	_check("A07-dismantle", State.build_service.dismantle(hut.instance_id) \
			and State.inventory["wood"] == 22 and State.inventory["stone"] == 8 \
			and State.inventory["rope"] == 4 and State.inventory["fiber"] == fiber_before,
			"木%d 石%d 绳%d 纤维%d" % [State.inventory["wood"], State.inventory["stone"], State.inventory["rope"], State.inventory["fiber"]])
	# ---- A08 同一实例二次拆除无退款 ----
	var wood_after_a07: int = State.inventory["wood"]
	_check("A08-no-double-refund", not State.build_service.dismantle(hut.instance_id) \
			and State.inventory["wood"] == wood_after_a07)

	# ---- A09 原子制作 ----
	State.inventory["fiber"] = 2
	_check("A09-craft-once", State.craft("craft_rope") and State.inventory["fiber"] == 0)
	var rope_before: int = State.inventory["rope"]
	_check("A09-no-negative", not State.craft("craft_rope") and State.inventory["fiber"] == 0 \
			and State.inventory["rope"] == rope_before, "不足时不扣料不发产物")

	# ---- B06 浆果再生 ----
	var berry: State.NodeRuntime = State.nodes["berry_01"]
	for i: int in range(3):
		State.harvest("berry_01")
	_check("B06-empty", berry.charges == 0 and berry.respawn_remaining > 0.0)
	State.tick(90.0)
	_check("B06-respawn", berry.charges == 3 and berry.respawn_remaining == 0.0,
			"charges=%d" % berry.charges)

	# ---- B07 椰子再生剩余时间入档 ----
	State.harvest("coconut_01")
	State.harvest("coconut_01")
	_check("B07-empty", State.nodes["coconut_01"].charges == 0)
	State.tick(60.0)
	var coco_left: float = State.nodes["coconut_01"].respawn_remaining
	_check("B07-timer", absf(coco_left - 30.0) < 0.001, "应剩约30秒，实际 %.2f" % coco_left)

	# ---- C02 非法放置（用空建筑表绕开数量限制，专测占地规则） ----
	var water: Dictionary = State.build_service.validate_placement("campfire", Vector2i(2, 2), {"buildings": []})
	_check("C02-zone", not water["ok"] and str(water["reason"]) == ERR_ZONE, str(water["reason"]))
	var prot: Dictionary = State.build_service.validate_placement("campfire", Vector2i(30, 27), {"buildings": []})
	_check("C02-protected", not prot["ok"] and str(prot["reason"]) == ERR_OCCUPIED, str(prot["reason"]))
	var spring: Dictionary = State.build_service.validate_placement("campfire", Vector2i(24, 22), {"buildings": []})
	_check("C02-spring", not spring["ok"] and str(spring["reason"]) == ERR_OCCUPIED, str(spring["reason"]))

	# ---- C03 距离过远 ----
	State.player_position = Data.cell_center(Data.spawn_cell)
	var far: Dictionary = State.build_service.validate_placement("campfire", Vector2i(39, 32), {"buildings": []})
	_check("C03-far", not far["ok"] and str(far["reason"]) == ERR_FAR, str(far["reason"]))

	# ---- C04 未建篝火先放木屋 ----
	var hut_no_fire: Dictionary = State.build_service.validate_placement("hut", Vector2i(34, 23), {"buildings": []})
	_check("C04-no-fire", not hut_no_fire["ok"] and str(hut_no_fire["reason"]) == ERR_NO_FIRE, str(hut_no_fire["reason"]))

	# ---- C05 木屋-篝火 384px 精确边界 ----
	_check("C05-exact-ok", State.build_service.fire_distance_ok(Vector2.ZERO, Vector2(384.0, 0.0)))
	_check("C05-over", not State.build_service.fire_distance_ok(Vector2.ZERO, Vector2(384.1, 0.0)))

	# ---- C06 通路封死（BFS 注入测试） ----
	State.player_position = Data.cell_center(Vector2i(33, 25))
	var extra: Array = [Vector2i(24, 23), Vector2i(26, 23), Vector2i(25, 24), Vector2i(24, 22), Vector2i(26, 22), Vector2i(25, 21)]
	var blocked: Dictionary = State.build_service.validate_placement("hut", Vector2i(34, 23), {"extra_solid_cells": extra})
	_check("C06-blocked", not blocked["ok"] and str(blocked["reason"]) == ERR_BLOCKED, str(blocked["reason"]))
	var open: Dictionary = State.build_service.validate_placement("hut", Vector2i(34, 23), {"extra_solid_cells": []})
	_check("C06-open", open["ok"], str(open["reason"]))

	# ---- D01 有效时间推进 ----
	var h0 := State.hunger
	var t0 := State.thirst
	State.tick(120.0)
	_check("D01-decay", absf(h0 - State.hunger - 10.0) < 0.05 and absf(t0 - State.thirst - 15.0) < 0.05,
			"hungerΔ%.3f thirstΔ%.3f" % [h0 - State.hunger, t0 - State.thirst])

	# ---- D02 暂停冻结 ----
	State.set_mode(State.Mode.MODAL)
	var h1 := State.hunger
	State.tick(60.0)
	_check("D02-frozen", State.hunger == h1 and State.minute_of_day >= 0.0)
	State.set_mode(State.Mode.PLAYING)

	# ---- D03 浆果 ----
	State.inventory["berry"] = 1
	State.hunger = 90.0
	_check("D03-berry", State.consume_food("berry") and absf(State.hunger - 100.0) < 0.001 and State.inventory["berry"] == 0)
	State.inventory["berry"] = 1
	_check("D03-full-reject", not State.consume_food("berry") and State.inventory["berry"] == 1)

	# ---- D04 椰子 ----
	State.inventory["coconut"] = 1
	State.hunger = 50.0
	State.thirst = 50.0
	_check("D04-coconut", State.consume_food("coconut") and absf(State.hunger - 65.0) < 0.001 \
			and absf(State.thirst - 75.0) < 0.001 and State.inventory["coconut"] == 0)
	State.hunger = 100.0
	State.thirst = 100.0
	State.inventory["coconut"] = 1
	_check("D04-full-reject", not State.consume_food("coconut") and State.inventory["coconut"] == 1)

	# ---- D05 泉眼 ----
	State.thirst = 30.0
	State.drink_full()
	_check("D05-drink", absf(State.thirst - 100.0) < 0.001)

	# ---- D06 饥渴双空只扣一份生命 ----
	State.hunger = 0.0
	State.thirst = 0.0
	State.health = 50.0
	State.tick(10.0)
	_check("D06-single-drain", absf(State.health - 40.0) < 0.05, "health=%.2f" % State.health)
	State.hunger = 50.0
	State.thirst = 50.0
	State.health = 50.0

	# ---- E06 存档往返 ----
	State.player_position = Vector2(1234.0, 567.0)
	var snap: Dictionary = State.save_service.serialize()
	State.save_service._atomic_write_json(p["main"], snap)
	var loaded: Dictionary = State.save_service._read_snapshot(p["main"])
	_check("E06-roundtrip-pre", not loaded.is_empty())
	State.apply_loaded_snapshot(loaded)
	_check("E06-roundtrip", absf(State.player_position.x - 1234.0) < 0.001 \
			and State.building_count("campfire") == 1 \
			and State.building_by_id(fire.instance_id) != null \
			and State.building_by_id(fire.instance_id).lit \
			and State.nodes["tree_01"].removed \
			and State.nodes["berry_01"].charges == 3 \
			and State.inventory["wood"] == 22,
			"建筑/节点/背包应一致恢复")

	# ---- 安全档条件 ----
	State.hunger = 19.0
	_check("safe-low-no", not State.save_service.save_safe(true), "饱食<20不应更新安全档")
	State.hunger = 25.0
	State.thirst = 30.0
	_check("safe-ok", State.save_service.save_safe(true))

	# ---- E07 主档损坏用备份 ----
	var f := FileAccess.open(p["main"], FileAccess.WRITE)
	f.store_string("<<<损坏的存档>>>")
	f.close()
	var recover: Dictionary = State.save_service.load_active_run()
	_check("E07-backup-recover", recover["ok"], str(recover["error"]))
	_check("E07-bad-kept", FileAccess.file_exists(p["main"]), "坏档文件应保留")

	# ---- E12 通关标记单调合并 ----
	State.save_service._atomic_write_json(p["meta"], {"run_id": State.run_id, "ever_completed": true})
	var snap12: Dictionary = State.save_service.serialize()
	snap12["completed"] = false
	State.save_service._atomic_write_json(p["main"], snap12)
	State.completed = false
	State.ever_completed = false
	var merged: Dictionary = State.save_service.load_active_run()
	_check("E12-merge", merged["ok"] and State.completed, "元数据ever_completed应令完成标记保持")

	# ---- E08 不支持的版本 ----
	# 原子写入门禁会拒收坏版本，因此用 FileAccess 直接落盘模拟外部损坏
	var bad_ver: Dictionary = State.save_service.serialize()
	bad_ver["save_version"] = 99
	var f99 := FileAccess.open(p["main"], FileAccess.WRITE)
	f99.store_string(JSON.stringify(bad_ver))
	f99.close()
	var f99b := FileAccess.open(p["backup"], FileAccess.WRITE)
	f99b.store_string(JSON.stringify(bad_ver))
	f99b.close()
	var ver_r: Dictionary = State.save_service.load_active_run()
	_check("E08-version", not ver_r["ok"] and str(ver_r["error"]).contains("版本"), str(ver_r["error"]))

	# ---- E13 新轮隔离 ----
	State.hunger = 60.0
	State.thirst = 50.0
	State.health = 100.0
	var old_run := State.run_id
	_check("E13-new-run", State.save_service.start_new_run() and State.run_id != old_run)
	var p13: Dictionary = State.save_service._paths(State.run_id)
	var f13 := FileAccess.open(p13["main"], FileAccess.WRITE)
	f13.store_string("<<<损坏>>>")
	f13.close()
	var f13b := FileAccess.open(p13["backup"], FileAccess.WRITE)
	f13b.store_string("<<<损坏>>>")
	f13b.close()
	var cross: Dictionary = State.save_service.load_active_run()
	_check("E13-isolated", not cross["ok"], "新轮损坏时不得加载上一轮世界：" + str(cross["error"]))
	# 真实断言①：B 的安全档恢复成功且归属当前轮 B
	var rid_b := State.run_id
	var rid_a := old_run
	var safe_b: Dictionary = State.save_service.load_safe_slot()
	_check("E13-safe-restore", safe_b["ok"] and State.run_id == rid_b and State.run_id != rid_a,
			"安全档应恢复当前轮 %s，实际 %s" % [rid_b, State.run_id])
	# 真实断言②：把 A 轮的安全档内容放入 B 目录，必须拒绝跨轮恢复
	var paths_a: Dictionary = State.save_service._paths(rid_a)
	var paths_b: Dictionary = State.save_service._paths(rid_b)
	if FileAccess.file_exists(paths_a["safe"]):
		DirAccess.copy_absolute(paths_a["safe"], paths_b["safe"])
		var stolen: Dictionary = State.save_service.load_safe_slot()
		_check("E13-cross-run-reject", not stolen["ok"] and str(stolen["error"]).contains("不一致"),
				"跨轮安全档必须被拒绝，实际：" + str(stolen["error"]))
