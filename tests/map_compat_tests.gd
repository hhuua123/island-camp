extends Node
## v0.2 批次2 验收：map1/map2 存档兼容（ACCEPTANCE_V2 §4，M01–M08）。
## map1 三态样本由 tests/save_fixtures.tscn 生成于独立目录，本测试只读加载；
## 新局与损坏试验在本测试自己的沙箱目录内进行。
## 运行：Godot --headless --path . tests/map_compat_tests.tscn

var total: int = 0
var failures: int = 0


func _check(case_id: String, cond: bool, detail: String = "") -> void:
	total += 1
	if cond:
		print("PASS  " + case_id)
	else:
		failures += 1
		print("FAIL  " + case_id + ("  | " + detail if not detail.is_empty() else ""))


func _ready() -> void:
	print("MAPTEST engine=", Engine.get_version_info().get("string", "?"))
	var fixtures_root := "user://_test_fixtures/"
	var manifest_path := fixtures_root + "fixtures_manifest.json"
	if not FileAccess.file_exists(manifest_path):
		print("ABORT  缺少 map1 样本，请先运行 tests/save_fixtures.tscn（换图前）")
		get_tree().quit(2)
		return
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(manifest_path)) as Dictionary
	var ids: Dictionary = manifest["fixtures"]
	_check("PRE-map1-samples", manifest["map_version"] == 1 and ids.size() == 3,
			"样本应为 map_version=1 且三态齐全，实际 %s" % str(manifest))

	# 本测试自己的沙箱（不触碰样本目录）
	State.save_service.set_test_root("user://_map_compat/")
	var sandbox := ProjectSettings.globalize_path("user://_map_compat/")
	_rmtree(sandbox)
	DirAccess.make_dir_recursive_absolute(sandbox)

	_run_map_checks(ids, fixtures_root)

	print("========================================")
	print("地图兼容测试：%d 项，失败 %d 项" % [total, failures])
	get_tree().quit(1 if failures > 0 else 0)


func _run_map_checks(ids: Dictionary, fixtures_root: String) -> void:
	# ---- M01 新局写 map_version=2，坐标来自 map2 模板 ----
	State.reset_for_new_game()
	_check("M01-new-run", State.save_service.start_new_run())
	State.save_service.save_main(true)
	var m01_snap: Dictionary = State.save_service._read_snapshot(State.save_service._paths(State.run_id)["main"])
	_check("M01-map2-version", int(m01_snap.get("map_version", -1)) == 2, "实际 %s" % str(m01_snap.get("map_version")))
	var m01_tree11: Dictionary = _node_cell(m01_snap, "tree_11")
	var t11: Array = m01_tree11.get("cell", [])
	_check("M01-tree11-new-coord", int(t11[0]) == 26 and int(t11[1]) == 28,
			"新局 tree_11 应为 (26,28)，实际 %s" % str(m01_tree11.get("cell")))
	var b01c: Array = _node_cell(m01_snap, "berry_01").get("cell", [])
	var c02c: Array = _node_cell(m01_snap, "coconut_02").get("cell", [])
	_check("M01-berries-coconut", int(b01c[0]) == 26 and int(b01c[1]) == 22 \
			and int(c02c[0]) == 38 and int(c02c[1]) == 31)

	# ---- M02 加载 map1 新局样本：恢复快照坐标与该轮 map_version ----
	var m02: Dictionary = _load_fixture(ids["new_game"], fixtures_root)
	_check("M02-load-map1", m02["ok"], str(m02["error"]))
	_check("M02-version-kept", State.run_map_version == 1, "实际 %d" % State.run_map_version)
	_check("M02-tree11-old-coord", State.nodes["tree_11"].cell == Vector2i(19, 28),
			"旧档 tree_11 应保持 (19,28)，实际 %s" % str(State.nodes["tree_11"].cell))
	_check("M02-not-rewritten", _node_cell(State.save_service.serialize(), "tree_11").get("cell") == [19, 28],
			"旧档重保存不得重排为 map2 坐标")

	# ---- M03 加载 map1 已建营地样本：建筑/点燃/库存保持；再保存重读 ----
	var m03: Dictionary = _load_fixture(ids["camp_built"], fixtures_root)
	_check("M03-load-camp", m03["ok"], str(m03["error"]))
	var camp_ok := State.building_count("campfire") == 1 and State.building_count("hut") == 1
	var fire: State.BuildingRuntime = null
	for b: State.BuildingRuntime in State.buildings:
		if b.kind == "campfire":
			fire = b
	camp_ok = camp_ok and fire != null and fire.lit
	_check("M03-camp-intact", camp_ok and State.run_map_version == 1 and not State.completed,
			"建筑/点燃/版本/完成标记应保持")
	State.save_service.save_main(false)
	var m03_reload: Dictionary = State.save_service.load_active_run()
	_check("M03-roundtrip", m03_reload["ok"] and State.building_count("hut") == 1 \
			and State.building_by_id(fire.instance_id) != null and State.building_by_id(fire.instance_id).lit,
			"保存重读后建筑与点燃一致")

	# ---- M04 map2 完成采集/建造/食用后保存读档 ----
	State.reset_for_new_game()
	State.save_service.start_new_run()
	State.craft("craft_axe")
	# 材料按真实配方补足：2树(8木)+2石(6石) → 篝火(6木4石)
	State.harvest("tree_11")
	State.harvest("tree_02")
	State.harvest("stone_01")
	State.harvest("stone_08")
	State.player_position = Data.cell_center(Vector2i(33, 25))
	State.build_service.place("campfire", Vector2i(31, 23))
	State.inventory["berry"] = 1
	State.consume_food("berry")
	var m04_wood: int = State.inventory.get("wood", 0)
	State.save_service.save_main(false)
	var m04_reload: Dictionary = State.save_service.load_active_run()
	_check("M04-map2-roundtrip", m04_reload["ok"] and State.run_map_version == 2 \
			and State.building_count("campfire") == 1 \
			and State.inventory.get("wood", 0) == m04_wood and State.inventory.get("berry", 0) == 0,
			"map2 状态应完整恢复")

	# ---- M05 交替加载 map1 / map2，再新建始终用 map2 ----
	var m05a: Dictionary = _load_fixture(ids["rested"], fixtures_root)
	_check("M05-load-map1-rested", m05a["ok"] and State.run_map_version == 1 and State.completed,
			"map1 完成样本应恢复 completed")
	_check("M05-map1-cell", State.nodes["coconut_02"].cell == Vector2i(24, 37),
			"map1 样本 coconut_02 应为原坐标 (24,37)")
	var m05b: Dictionary = State.save_service.load_active_run()
	var m05_after := State.run_map_version
	State.reset_for_new_game()
	State.save_service.start_new_run()
	_check("M05-new-stays-map2", State.run_map_version == 2 and State.nodes["tree_11"].cell == Vector2i(26, 28),
			"再次新建应始终用 map2 模板")

	# ---- M06 损坏主档回退同轮 backup（map1 与 map2 各一） ----
	_corrupt_current_main()
	var m06a: Dictionary = State.save_service.load_active_run()
	_check("M06-map2-backup-recover", m06a["ok"] and State.run_map_version == 2,
			"map2 坏主档应回退同轮备份：" + str(m06a["error"]))
	var m06b := _load_fixture(ids["new_game"], fixtures_root)
	_corrupt_current_main()
	var m06c: Dictionary = State.save_service.load_active_run()
	_check("M06-map1-backup-recover", m06c["ok"] and State.run_map_version == 1,
			"map1 坏主档应回退同轮备份：" + str(m06c["error"]))
	_check("M06-bad-kept", FileAccess.file_exists(State.save_service._paths(State.run_id)["main"]),
			"坏档文件应保留")

	# ---- M07 各版本 safe 恢复 ----
	var m07 := _load_fixture(ids["camp_built"], fixtures_root)
	var m07_safe: Dictionary = State.save_service.load_safe_slot()
	_check("M07-map1-safe", m07_safe["ok"] and State.run_map_version == 1 and State.building_count("campfire") == 1,
			"map1 安全档应恢复该轮营地状态")

	# ---- M08 不支持的地图版本明确拒绝且保留文件（主档与备份同时坏版本） ----
	var bad: Dictionary = State.save_service.serialize()
	bad["map_version"] = 99
	var main_path: String = State.save_service._paths(State.run_id)["main"]
	var backup_path: String = State.save_service._paths(State.run_id)["backup"]
	for target: String in [main_path, backup_path]:
		var f := FileAccess.open(target, FileAccess.WRITE)
		f.store_string(JSON.stringify(bad))
		f.close()
	var m08: Dictionary = State.save_service.load_active_run()
	var m08_err := str(m08["error"])
	_check("M08-reject-unknown-map", not m08["ok"] and m08_err.contains("地图版本"),
			"应明确报地图版本错误，实际：" + m08_err)
	_check("M08-file-kept", FileAccess.file_exists(main_path), "被拒档案应保留")


func _load_fixture(run_id: String, fixtures_root: String) -> Dictionary:
	## 从样本目录只读复制到沙箱，再通过指针加载。
	var src_dir := ProjectSettings.globalize_path(fixtures_root + "runs/" + run_id)
	var dst_dir := ProjectSettings.globalize_path("user://_map_compat/runs/" + run_id)
	DirAccess.make_dir_recursive_absolute(dst_dir)
	for file_name: String in ["save_v1.json", "save_v1.bak.json", "safe_v1.json", "run_meta_v1.json"]:
		var src := src_dir.path_join(file_name)
		if FileAccess.file_exists(src):
			DirAccess.copy_absolute(src, dst_dir.path_join(file_name))
	# 指针指向样本轮
	var f := FileAccess.open(ProjectSettings.globalize_path(State.save_service.active_pointer_path()), FileAccess.WRITE)
	f.store_string(JSON.stringify({"active_run": run_id, "spec_version": Data.spec_version}))
	f.close()
	State.completed = false
	State.ever_completed = false
	var r: Dictionary = State.save_service.load_active_run()
	return r


func _corrupt_current_main() -> void:
	var f := FileAccess.open(State.save_service._paths(State.run_id)["main"], FileAccess.WRITE)
	f.store_string("<<<corrupted>>>")
	f.close()


func _node_cell(snap: Dictionary, instance_id: String) -> Dictionary:
	for n: Dictionary in snap.get("nodes", []) as Array:
		if str(n.get("instance_id", "")) == instance_id:
			return n
	return {}


func _rmtree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	var d := DirAccess.open(path)
	if d == null:
		return
	for n: String in d.get_files():
		DirAccess.remove_absolute(path.path_join(n))
	for n: String in d.get_directories():
		_rmtree(path.path_join(n))
	DirAccess.remove_absolute(path)
