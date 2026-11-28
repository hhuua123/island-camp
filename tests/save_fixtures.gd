extends Node
## map1 存档样本生成器（v0.2/v0.3 批次0修复）。
## 在隔离目录生成三种真实状态样本：新局 / 已建营地点燃 / 已休息完成。
## v0.3 修复：显式读取仓库保留的 map1 reference JSON 来初始化世界定义，
## 而不是依赖当前 data/world.json 可能已更新为 map2+ 的情况。
## 运行：Godot --headless --path . tests/save_fixtures.tscn

var fixture_root := "user://_test_fixtures/"
const MAP1_REFERENCE := "res://docs/art_pack/world_map1_reference.json"


func _ready() -> void:
	State.save_service.set_test_root(fixture_root)
	print("FIXTURE engine=", Engine.get_version_info().get("string", "?"))
	print("FIXTURE test_root=", ProjectSettings.globalize_path(fixture_root))

	# v0.3 修复：显式加载 map1 reference，确保样本始终基于旧地图
	if not _load_map1_reference():
		print("FAIL  无法加载 map1 reference")
		get_tree().quit(1)
		return

	# 清空旧样本目录
	_rmtree(ProjectSettings.globalize_path(fixture_root))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(fixture_root))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(State.save_service.active_pointer_path()))

	var ids: Dictionary = {}

	# 样本1：新局（仅初始状态）
	State.reset_for_new_game()
	if not State.save_service.start_new_run():
		print("FAIL fixture new_game run init")
		get_tree().quit(1)
		return
	ids["new_game"] = State.run_id
	print("FIXTURE new_game run=", State.run_id)

	# 样本2：已建营地（篝火点燃 + 木屋）
	_setup_progress_to_camp()
	if not State.save_service.start_new_run():
		print("FAIL fixture camp run init")
		get_tree().quit(1)
		return
	ids["camp_built"] = State.run_id
	_apply_camp_progress()
	State.save_service.save_main(false)
	print("FIXTURE camp_built run=", State.run_id)

	# 样本3：已休息完成
	_setup_progress_to_camp()
	if not State.save_service.start_new_run():
		print("FAIL fixture rested run init")
		get_tree().quit(1)
		return
	_apply_camp_progress()
	State.hunger = 60.0
	State.thirst = 50.0
	State.sleep_to_next_day()
	State.save_service.save_main(false)
	ids["rested"] = State.run_id
	print("FIXTURE rested run=", State.run_id)

	# 恢复当前正式地图定义，避免影响后续测试
	_reload_current_world()

	# 样本清单（批次2的M测试按此定位）
	var manifest := {
		"generated_at": Time.get_unix_time_from_system(),
		"engine": str(Engine.get_version_info().get("string", "?")),
		"map_version": State.save_service.serialize().get("map_version", -1),
		"fixtures": ids,
	}
	var f := FileAccess.open(fixture_root + "fixtures_manifest.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(manifest, "  "))
	f.close()
	print("FIXTURE done map_version=", manifest["map_version"])
	get_tree().quit(0)


func _load_map1_reference() -> bool:
	## 显式读取仓库保留的 map1 reference 来替换 Data 的世界定义。
	if not FileAccess.file_exists(MAP1_REFERENCE):
		push_error("缺少 map1 reference: " + MAP1_REFERENCE)
		return false
	var text := FileAccess.get_file_as_string(MAP1_REFERENCE)
	var parsed: Variant = JSON.parse_string(text)
	if parsed == null or not (parsed is Dictionary):
		push_error("map1 reference JSON 解析失败")
		return false
	var d: Dictionary = parsed
	# 覆盖 Data 的关键世界字段
	Data.map_cells = Vector2i(int(d["size_cells"][0]), int(d["size_cells"][1]))
	Data.spawn_cell = Vector2i(int(d["spawn_cell"][0]), int(d["spawn_cell"][1]))
	var fw: Dictionary = d.get("freshwater", {}) as Dictionary
	Data.freshwater_cell = Vector2i(int(fw["cell"][0]), int(fw["cell"][1]))
	Data.freshwater_interaction_cell = Vector2i(int(fw["interaction_cell"][0]), int(fw["interaction_cell"][1]))
	var zone: Dictionary = d.get("camp_zone", {}) as Dictionary
	Data.camp_zone = Rect2i(int(zone["x"]), int(zone["y"]), int(zone["w"]), int(zone["h"]))
	Data.protected_cells.clear()
	for c: Array in d.get("protected_cells", []) as Array:
		Data.protected_cells.append(Vector2i(int(c[0]), int(c[1])))
	Data.world_nodes.clear()
	for n: Dictionary in d.get("nodes", []) as Array:
		Data.world_nodes.append({
			"instance_id": str(n.get("instance_id", "")),
			"kind": str(n.get("kind", "")),
			"cell": Vector2i(int(n["cell"][0]), int(n["cell"][1])),
		})
	print("FIXTURE map1 loaded: cells=", str(Data.map_cells), " nodes=", Data.world_nodes.size())
	return true


func _reload_current_world() -> void:
	## 恢复当前正式 data/world.json 定义
	Data._load_world(Data._parse_json("world.json"))


func _setup_progress_to_camp() -> void:
	State.reset_for_new_game()
	State.craft("craft_axe")
	for id: String in ["tree_11", "tree_01", "tree_02", "tree_03", "tree_04", "tree_05", "tree_06"]:
		State.harvest(id)
	for id: String in ["stone_01", "stone_02", "stone_03", "stone_04"]:
		State.harvest(id)
	for id: String in ["fiber_01", "fiber_02", "fiber_03"]:
		State.harvest(id)
	for i: int in range(4):
		State.craft("craft_rope")


func _apply_camp_progress() -> void:
	State.player_position = Data.cell_center(Vector2i(33, 25))
	State.build_service.place("campfire", Vector2i(31, 23))
	for b: State.BuildingRuntime in State.buildings:
		if b.kind == "campfire":
			State.ignite(b.instance_id)
	State.build_service.place("hut", Vector2i(34, 23))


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
