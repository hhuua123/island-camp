extends Node
## map1 存档样本生成器（v0.2 批次0/2 用）。
## 在隔离目录生成三种真实状态样本：新局 / 已建营地点燃 / 已休息完成。
## 必须在 data/world.json 切换到 map2 之前运行，样本才对应 map_version=1。
## 运行：Godot --headless --path . tests/save_fixtures.tscn

var fixture_root := "user://_test_fixtures/"


func _ready() -> void:
	State.save_service.set_test_root(fixture_root)
	print("FIXTURE engine=", Engine.get_version_info().get("string", "?"))
	print("FIXTURE test_root=", ProjectSettings.globalize_path(fixture_root))
	var abs := ProjectSettings.globalize_path(fixture_root)
	_rmtree(abs)
	DirAccess.make_dir_recursive_absolute(abs)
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


func _setup_progress_to_camp() -> void:
	# 用游戏自身事务推进到"材料已齐可建营地"的状态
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
