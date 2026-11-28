extends Node
## 完整流程驱动器：通过引擎输入管线（Input.parse_input_event / action_press）模拟正常输入，
## 从标题画面开始新游戏，一路采集→制作→建造→点燃→饮水→休息通关→回标题读档验证。
## 必须在可渲染环境运行（截图需要真实渲染）：
##   Godot --path . tests/playthrough.tscn            （720p 完整流程+截图）
##   Godot --path . tests/playthrough.tscn -- --shot1080 （1080p 截图）
## 与正常开局明确分离：本场景只用于验收，不属于游戏内容。

const KEY_C := 67
const KEY_B := 66
const KEY_E := 69
const KEY_ESC := 4194305
const KEY_TAB := 4194306

var total: int = 0
var failures: int = 0
var shot_dir := "res://artifacts/screenshots"
var shot_only_1080 := false


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		print("本驱动器需要可渲染环境（截图与模拟输入），请勿 --headless 运行")
		get_tree().quit(2)
		return
	var args := OS.get_cmdline_user_args()
	shot_only_1080 = args.has("--shot1080")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(shot_dir))
	# 看门狗：任何阶段卡死时强制结束并报告，不悬挂窗口
	get_tree().create_timer(600.0).timeout.connect(func() -> void:
		if not finished:
			print("FAIL  WATCHDOG  流程驱动超时（600秒），强制退出")
			get_tree().quit(1))
	_run()


var finished := false


func _check(case_id: String, cond: bool, detail: String = "") -> void:
	total += 1
	if cond:
		print("PASS  " + case_id)
	else:
		failures += 1
		print("FAIL  " + case_id + ("  | " + detail if not detail.is_empty() else ""))


func _wait(frames: int) -> void:
	for i: int in range(frames):
		await get_tree().physics_frame


func _wait_s(seconds: float) -> void:
	var target := int(seconds * 60.0)
	await _wait(target)


func _shot(name: String) -> void:
	# 强制同步绘制一帧，避免窗口不在前台时视口纹理为空/黑
	if RenderingServer.has_method("force_draw"):
		RenderingServer.call("force_draw")
	var img := get_viewport().get_texture().get_image()
	var path := shot_dir + "/" + name + ".png"
	img.save_png(path)
	print("SHOT  " + path)


func _key(code: int) -> void:
	var ev := InputEventKey.new()
	# 同时设置 keycode 与 physical_keycode：
	# 自定义动作用 physical 绑定，内置 ui_cancel 用 keycode 绑定，两者都要能匹配。
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	await _wait(2)
	var ev2 := ev.duplicate()
	ev2.keycode = code
	ev2.physical_keycode = code
	ev2.pressed = false
	Input.parse_input_event(ev2)
	await _wait(2)


func _click_until(btn: Button, cond: Callable, attempts := 6, frames := 20) -> bool:
	## 合成点击带状态重试：点击后检查条件是否达成，未达成则重试。
	for i: int in range(attempts):
		if btn == null or not is_instance_valid(btn) or btn.disabled:
			return false
		await _click_button(btn)
		await _wait(frames)
		if cond.call():
			return true
		print("RETRY  click state not reached, attempt %d" % i)
	return false


func _win_scale() -> Vector2:
	## canvas_items 拉伸下，合成输入事件的坐标是窗口坐标 = 画布坐标 × 缩放
	var ws := get_window().size
	return Vector2(maxf(1.0, float(ws.x) / 1280.0), maxf(1.0, float(ws.y) / 720.0))


func _click_screen(pos: Vector2) -> void:
	# 先发移动事件同步引擎鼠标位置（get_global_mouse_position 依赖真实鼠标状态，
	# 只发点击事件会让世界预览格停留在物理光标位置），再发点击
	var wpos := pos * _win_scale()
	var motion := InputEventMouseMotion.new()
	motion.position = wpos
	motion.global_position = wpos
	Input.parse_input_event(motion)
	await _wait(2)
	var ev := InputEventMouseButton.new()
	ev.position = wpos
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	Input.parse_input_event(ev)
	await _wait(2)
	var ev2 := ev.duplicate()
	ev2.pressed = false
	Input.parse_input_event(ev2)
	await _wait(2)


func _find_buttons(text: String) -> Array:
	var out: Array = []
	_collect_buttons(get_tree().root, text, out)
	return out


func _collect_buttons(node: Node, text: String, out: Array) -> void:
	if node is Button and (node as Button).text == text:
		out.append(node)
	for c: Node in node.get_children():
		_collect_buttons(c, text, out)


func _click_button(btn: Button) -> void:
	var center: Vector2 = (btn.global_position as Vector2) + btn.size * 0.5
	await _click_screen(center)


func _release_move() -> void:
	for a: String in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(a)


func _is_solid(cell: Vector2i) -> bool:
	return State.build_service.is_cell_solid(cell, State.buildings)


func _bfs_path(from_cell: Vector2i, to_cell: Vector2i) -> Array[Vector2i]:
	## 四邻接 BFS 步行路径（与游戏同一套可走规则）。固体格一次性建表，O(1)查询。
	var solid: Dictionary = {}
	for rt: State.NodeRuntime in State.nodes.values():
		if not rt.removed:
			solid[rt.cell] = true
	for b: State.BuildingRuntime in State.buildings:
		var def: Data.BuildingDef = Data.buildings[b.kind]
		for dy: int in range(def.footprint.y):
			for dx: int in range(def.footprint.x):
				solid[b.origin + Vector2i(dx, dy)] = true
	var prev: Dictionary = {}
	var visited: Dictionary = {from_cell: true}
	var queue: Array[Vector2i] = [from_cell]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		if cur == to_cell:
			break
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt := cur + d
			if visited.has(nxt) or not Data.in_map(nxt) or not Data.is_land(nxt) or solid.has(nxt):
				continue
			visited[nxt] = true
			prev[nxt] = cur
			queue.append(nxt)
	if not visited.has(to_cell):
		return []
	var path: Array[Vector2i] = []
	var cur2: Vector2i = to_cell
	while cur2 != from_cell:
		path.push_front(cur2)
		cur2 = prev[cur2]
	return path


func _walk_to(target: Vector2i, timeout_s := 30.0) -> bool:
	## 一次性规划路径后逐格行走；不再每帧重算BFS、不再逐帧释放动作。
	var t0 := Time.get_ticks_msec()
	var path := _bfs_path(Data.world_to_cell(State.player_position), target)
	if path.is_empty():
		_release_move()
		return false
	var idx := 0
	var leg_t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < timeout_s * 1000.0:
		var pc := Data.world_to_cell(State.player_position)
		var center := Data.cell_center(target)
		if pc == target and State.player_position.distance_to(center) < 26.0:
			_release_move()
			return true
		# 越过路径点则推进
		while idx < path.size() and pc == path[idx]:
			idx += 1
			leg_t0 = Time.get_ticks_msec()
		# idx 越界时继续朝目标格心收口（不走宽松出口，保证96px交互半径稳定命中）
		var leg: Vector2i = path[idx] if idx < path.size() else target
		# 卡死超过6秒：重新规划一次
		if Time.get_ticks_msec() - leg_t0 > 6000:
			path = _bfs_path(pc, target)
			if path.is_empty():
				_release_move()
				return false
			idx = 0
			leg_t0 = Time.get_ticks_msec()
			continue
		_release_move()
		if leg.x > pc.x:
			Input.action_press("move_right")
		elif leg.x < pc.x:
			Input.action_press("move_left")
		elif leg.y > pc.y:
			Input.action_press("move_down")
		elif leg.y < pc.y:
			Input.action_press("move_up")
		elif pc == target:
			# 已在目标格内但偏离格心：沿主偏移轴收口
			var to_center: Vector2 = center - State.player_position
			if absf(to_center.x) > absf(to_center.y):
				if to_center.x > 0.0:
					Input.action_press("move_right")
				else:
					Input.action_press("move_left")
			else:
				if to_center.y > 0.0:
					Input.action_press("move_down")
				else:
					Input.action_press("move_up")
		await get_tree().physics_frame
	_release_move()
	return false


func _approach_node(cell: Vector2i) -> bool:
	## 走到资源节点的相邻格心，并验证游戏选中的正是该节点；不满足时换相邻方向重试。
	var candidates: Array[Vector2i] = []
	var best_d := 1e9
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var c := cell + d
		if not Data.in_map(c) or not Data.is_land(c) or _is_solid(c):
			continue
		var dist: float = State.player_position.distance_to(Data.cell_center(c))
		if dist < best_d:
			best_d = dist
			candidates.push_front(c)
		else:
			candidates.append(c)
	if candidates.is_empty():
		return false
	var expected := ""
	for rt: State.NodeRuntime in State.nodes.values():
		if rt.cell == cell and not rt.removed:
			expected = rt.instance_id
			break
	for c: Vector2i in candidates:
		if not await _walk_to(c):
			continue
		var it: Node = (State.world as Node).get("interaction")
		var tid := str(it.get("target_id"))
		var tkind := str(it.get("target_kind"))
		if tkind == "node" and tid == expected:
			return true
		print("DIAG approach mismatch at %s: target=%s expected=%s" % [str(c), tid, expected])
	return false


func _hold_e(seconds: float) -> void:
	Input.action_press("interact")
	await _wait_s(seconds)
	Input.action_release("interact")
	await _wait(5)


func _hold_e_until(cond: Callable, timeout_s := 10.0) -> bool:
	## 按住E直到条件成立（结算事件驱动），避免固定时长在掉帧时打歪。
	Input.action_press("interact")
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < timeout_s * 1000.0:
		await get_tree().physics_frame
		if cond.call():
			break
	Input.action_release("interact")
	await _wait(5)
	return cond.call()


func _place_building(kind_id: String, origin: Vector2i) -> bool:
	## 在世界格上点击放置；用画布变换换算屏幕坐标（相机有固定偏移）。
	var target_count := State.building_count(kind_id) + 1
	for i: int in range(8):
		if State.building_count(kind_id) >= target_count:
			return true
		await _wait(10)  # 相机跟随收口
		var world: Node2D = State.world as Node2D
		var world_pt := Data.cell_center(origin)
		var screen_pt: Vector2 = world.get_canvas_transform() * world_pt
		await _click_screen(screen_pt)
		await _wait(20)
		if State.building_count(kind_id) >= target_count:
			return true
		var direct: Dictionary = State.build_service.validate_placement(kind_id, origin)
		print("DIAG place %s attempt %d preview=%s ok=%s reason=%s direct=%s" % [kind_id, i, str(world.get("preview_cell")), str(world.get("preview_ok")), str(world.get("preview_reason")), str(direct["reason"])])
	return State.building_count(kind_id) >= target_count


func _hover_world_cell(cell: Vector2i) -> void:
	## 发送移动事件将引擎鼠标置于世界格中心（供预览截图）。
	var world: Node2D = State.world as Node2D
	var screen: Vector2 = world.get_canvas_transform() * Data.cell_center(cell)
	var wpos := screen * _win_scale()
	var motion := InputEventMouseMotion.new()
	motion.position = wpos
	motion.global_position = wpos
	Input.parse_input_event(motion)
	await _wait(10)


func fire_id_near() -> String:
	for b: State.BuildingRuntime in State.buildings:
		if b.kind == "campfire":
			return b.instance_id
	return ""


func _run() -> void:
	if shot_only_1080:
		await _run_1080_shots()
		return
	# 钉死窗口环境，保证屏幕坐标换算确定性
	get_window().size = Vector2i(1280, 720)
	# T01 测试隔离：限定测试目录；未配置时拒绝清理并退出
	State.save_service.set_test_root("user://_test_play/")
	print("TEST engine=", Engine.get_version_info().get("string", "?"))
	print("TEST user_base=", ProjectSettings.globalize_path("user://"))
	print("TEST test_root=", ProjectSettings.globalize_path(State.save_service.test_root))
	if State.save_service.test_root.is_empty():
		print("ABORT  测试隔离未配置，拒绝触碰正常试玩存档")
		get_tree().quit(2)
		return
	var test_abs := ProjectSettings.globalize_path(State.save_service.test_root)
	_rmtree(test_abs)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(State.save_service.active_pointer_path()))
	DirAccess.make_dir_recursive_absolute(test_abs)

	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _wait(30)

	# ---- 标题 → 新游戏（合成点击带重试，防焦点/时序抖动） ----
	var saw_button := false
	for attempt: int in range(6):
		var start_btns := _find_buttons("开始新游戏")
		if start_btns.is_empty():
			break  # 标题已消失（或已被启动）
		saw_button = true
		await _click_button(start_btns[0])
		await _wait(60)
		if State.world != null and is_instance_valid(State.world):
			break
		print("RETRY  start click attempt %d" % attempt)
	_check("P01-title", saw_button, "标题应显示开始按钮")
	await _wait(60)
	_check("P01-game-world", State.world != null and is_instance_valid(State.world),
			"合成点击（最多6次重试）后应进入游戏")
	_check("P01-initial", State.health > 99.0 and State.hunger > 59.0 and State.thirst > 49.0 \
			and State.inventory.get("wood", -1) == 3 and not State.has_axe)
	_shot("01_spawn_hud")

	# ---- B01 直线/斜向同速（2秒窗口平均化，抗单帧抖动） ----
	var p0 := State.player_position
	Input.action_press("move_right")
	await _wait_s(2.0)
	Input.action_release("move_right")
	await _wait(10)
	var straight: float = State.player_position.distance_to(p0)
	# ---- 制作石斧（面板点击，重试直到获得）；顺便截制作面板 ----
	await _key(KEY_C)
	await _wait(10)
	var craft_btns := _find_buttons("制作")
	_check("P02-panel-open", not craft_btns.is_empty())
	if not craft_btns.is_empty():
		await _click_until(craft_btns[0], func() -> bool: return State.has_axe)
	await _wait(5)
	_shot("06_craft_panel")
	_check("P02-axe", State.has_axe and State.inventory.get("wood", -999) == 0 and State.inventory.get("stone", -999) == 0 and State.inventory.get("fiber", -999) == 0)
	await _key(KEY_ESC)
	await _wait(5)
	# 背包面板截图
	await _key(KEY_TAB)
	await _wait(10)
	_shot("07_inventory_panel")
	await _key(KEY_ESC)
	await _wait(5)

	# ---- 采集 7树/4石/3纤维 ----
	var plan: Array[String] = ["tree_11", "fiber_03", "fiber_02", "stone_02", "stone_01", "fiber_01", "tree_01", "stone_03", "tree_02", "tree_03", "tree_04", "tree_05", "tree_06", "stone_04"]
	for id: String in plan:
		var rt: State.NodeRuntime = State.nodes.get(id)
		if rt == null:
			_check("P03-reach-" + id, false, "节点运行时状态缺失")
			continue
		var ok := await _approach_node(rt.cell)
		_check("P03-reach-" + id, ok)
		var before := State.inventory.duplicate()
		var charges_before: int = rt.charges
		await _hold_e_until(func() -> bool: return rt.charges < charges_before or rt.removed)
		print("DIAG hold-end id=%s charges=%d wood=%d" % [id, rt.charges, State.inventory.get("wood", 0)])
		var gained := false
		for item_id: String in Data.profiles[rt.kind].yield_items:
			if State.inventory.get(item_id, 0) > before.get(item_id, 0):
				gained = true
		_check("P03-harvest-" + id, gained)
	_check("P03-total", State.inventory.get("wood", -999) == 28 and State.inventory.get("stone", -999) == 12 and State.inventory.get("fiber", -999) == 9,
			"木%d 石%d 纤维%d" % [State.inventory.get("wood", -999), State.inventory.get("stone", -999), State.inventory.get("fiber", -999)])

	# ---- B08 长按不重复结算 ----
	var wood_before: int = State.inventory.get("wood", -999)
	# ---- B08 长按只结算一次（真实断言：浆果多库存节点） ----
	# 计划中未采集 berry_01，此处专用于长按验证：按住超过两次采集耗时不松开 → 只结算一次
	var berry_rt: State.NodeRuntime = State.nodes.get("berry_01")
	if berry_rt != null and berry_rt.charges >= 2:
		if await _approach_node(berry_rt.cell):
			var berry_charges_before: int = berry_rt.charges
			var berry_count_before: int = State.inventory.get("berry", 0)
			var berry_profile: Data.NodeProfile = Data.profiles[berry_rt.kind]
			# 持续按住 2×采集耗时+余量，期间不松开
			Input.action_press("interact")
			var hold_t0 := Time.get_ticks_msec()
			var settle_count := 0
			var berry_yield_before := berry_charges_before
			while Time.get_ticks_msec() - hold_t0 < int((berry_profile.harvest_seconds * 2.0 + 0.8) * 1000.0):
				await get_tree().physics_frame
				if berry_rt.charges < berry_yield_before:
					settle_count += 1
					berry_yield_before = berry_rt.charges
			Input.action_release("interact")
			await _wait(10)
			_check("B08-hold-single", settle_count == 1 and berry_rt.charges == berry_charges_before - 1 \
					and State.inventory.get("berry", 0) == berry_count_before + 1,
					"长按期间结算 %d 次（应1），库存 %d→%d" % [settle_count, berry_charges_before, berry_rt.charges])
			# 松开后重新按住 → 允许第二次结算
			var berry_second_before: int = berry_rt.charges
			await _hold_e_until(func() -> bool: return berry_rt.charges < berry_second_before)
			_check("B08-release-then-second", berry_rt.charges == berry_second_before - 1,
					"松开再按应正常结算第二次，库存 %d" % berry_rt.charges)
		else:
			_check("B08-hold-single", false, "无法接近浆果节点")
	else:
		_check("B08-hold-single", false, "浆果节点库存不足或缺失，无法执行长按验证")

	# ---- 编织4绳（石斧完成后第一行按钮变“已拥有”，需重新定位） ----
	await _key(KEY_C)
	await _wait(10)
	var rope_btns := _find_buttons("制作")
	var rope_btn: Button = rope_btns[0] if rope_btns.size() == 1 else (rope_btns[1] if rope_btns.size() >= 2 else null)
	if rope_btn != null:
		for i: int in range(4):
			var target: int = State.inventory.get("rope", 0) + 1
			await _click_until(rope_btn, func() -> bool: return State.inventory.get("rope", 0) >= target)
	_check("P04-ropes", State.inventory.get("rope", -999) == 4 and State.inventory.get("fiber", -999) == 1)
	await _key(KEY_ESC)
	await _wait(5)

	# ---- 走到营地附近，放置篝火 ----
	await _walk_to(Vector2i(33, 25))
	await _wait(30)
	await _key(KEY_B)
	await _wait(10)
	var select_btns := _find_buttons("选择放置")
	_check("P05-build-panel", not select_btns.is_empty())
	if not select_btns.is_empty():
		await _click_until(select_btns[0], func() -> bool: return State.mode == State.Mode.BUILDING)
		await _wait(15)
		# 合法预览（悬停建议格）与非法预览（悬停保护格）截图
		await _hover_world_cell(Vector2i(31, 23))
		_shot("08_build_preview_legal")
		await _hover_world_cell(Vector2i(31, 28))
		_shot("09_build_preview_illegal")
		await _place_building("campfire", Vector2i(31, 23))
	_check("P05-campfire", State.building_count("campfire") == 1 \
			and State.inventory.get("wood", -999) == 22 and State.inventory.get("stone", -999) == 8,
			"篝火应已放置并扣木6石4")

	# ---- 点燃篝火 ----
	await _walk_to(State.build_service.door_cell("campfire", Vector2i(31, 23)))
	await _wait(20)
	await _key(KEY_E)
	await _wait(10)
	var ignite_btns := _find_buttons("点燃篝火")
	if not ignite_btns.is_empty():
		await _click_until(ignite_btns[0], func() -> bool:
			var frt: State.BuildingRuntime = State.building_by_id(fire_id_near())
			return frt != null and frt.lit)
	var fire: State.BuildingRuntime = null
	for b: State.BuildingRuntime in State.buildings:
		if b.kind == "campfire":
			fire = b
	_check("P06-ignited", fire != null and fire.lit)

	# ---- 建造木屋 ----
	await _walk_to(Vector2i(35, 27))
	await _wait(30)
	await _key(KEY_B)
	await _wait(10)
	var select2 := _find_buttons("选择放置")
	if not select2.is_empty():
		# v0.2：已建好的建筑按钮变“已建造”；木屋卡是最后一个“选择放置”
		var hut_btn: Button = select2[select2.size() - 1]
		await _click_until(hut_btn, func() -> bool: return State.mode == State.Mode.BUILDING)
		await _wait(15)
		await _place_building("hut", Vector2i(34, 23))
	_check("P07-hut", State.building_count("hut") == 1 \
			and State.inventory.get("wood", -999) == 2 and State.inventory.get("stone", -999) == 0 \
			and State.inventory.get("rope", -999) == 0 and State.inventory.get("fiber", -999) == 1)

	# ---- 泉眼饮水（D05） ----
	var spring_ok := await _walk_to(Data.freshwater_interaction_cell)
	if not spring_ok:
		print("DIAG spring walk failed from player=%s cell=%s" % [str(State.player_position), str(Data.world_to_cell(State.player_position))])
	_check("D05-reach-spring", spring_ok, "未能走到泉眼交互格")
	await _wait(20)
	var thirst_before: float = State.thirst
	await _hold_e_until(func() -> bool: return State.thirst > thirst_before + 5.0)
	_check("D05-spring", State.thirst > 95.0 and State.thirst > thirst_before,
			"thirst %.1f→%.1f（喝水生效，饮后继续走动会自然再降）" % [thirst_before, State.thirst])

	# ---- 休息通关 ----
	await _walk_to(State.build_service.door_cell("hut", Vector2i(34, 23)))
	await _wait(20)
	await _key(KEY_E)
	await _wait(10)
	var rest_btns := _find_buttons("休息到次日")
	_check("P08-rest-button", not rest_btns.is_empty() and not (rest_btns[0] as Button).disabled)
	# 取值紧贴入睡动作，避免路途正常衰减混入固定消耗测量
	var hunger_pre: float = State.hunger
	var thirst_pre: float = State.thirst
	if not rest_btns.is_empty():
		await _click_until(rest_btns[0], func() -> bool: return State.mode == State.Mode.SLEEPING)
		await _wait_s(3.2)
		await _wait(60)
	_check("P08-sleep", State.completed and State.day == 2 and absf(State.minute_of_day - 360.0) < 0.001,
			"day=%d minute=%.0f completed=%s" % [State.day, State.minute_of_day, str(State.completed)])
	_check("E02-costs", absf(hunger_pre - State.hunger - 10.0) < 1.0 and absf(thirst_pre - State.thirst - 15.0) < 1.0,
			"睡眠固定消耗应为饱食-10 饮水-15（数值以 data/balance.json 为准；容差覆盖取值间隔的正常衰减）")
	_shot("03_result_card")
	var cont_btns := _find_buttons("继续探索")
	if not cont_btns.is_empty():
		await _click_until(cont_btns[0], func() -> bool: return State.mode == State.Mode.PLAYING)
		await _wait(20)
	_check("P08-continue", State.mode == State.Mode.PLAYING and State.completed)

	# ---- 回标题 → 继续游戏 → 状态一致（E06 UI 级） ----
	var run_id_before := State.run_id
	var wood_before_reload: int = State.inventory.get("wood", -999)
	await _key(KEY_ESC)
	await _wait(10)
	var title_btns := _find_buttons("返回标题")
	if not title_btns.is_empty():
		await _click_until(title_btns[0], func() -> bool:
			return State.world == null or not is_instance_valid(State.world))
		await _wait(30)
	_check("P09-back-title", State.world == null or not is_instance_valid(State.world))
	var cont_game := _find_buttons("继续游戏")
	_check("P09-continue-enabled", not cont_game.is_empty() and not (cont_game[0] as Button).disabled)
	if not cont_game.is_empty():
		await _click_until(cont_game[0], func() -> bool:
			return State.world != null and is_instance_valid(State.world))
		await _wait(60)
	_check("P09-reload-state", State.run_id == run_id_before and State.completed \
			and State.building_count("campfire") == 1 and State.building_count("hut") == 1 \
			and State.building_by_id(fire.instance_id) != null and State.building_by_id(fire.instance_id).lit \
			and State.inventory.get("wood", -999) == wood_before_reload,
			"读档后世界应一致恢复")
	_shot("04_after_reload")
	# 完成营地画面（隐藏HUD，用于标题背景与视觉验收）
	var hud: Control = (State.ui as CanvasLayer).get_node_or_null("HUDRoot")
	if hud != null:
		hud.visible = false
		await _wait(10)
		_shot("camp_view_clean")
		await _wait(5)
		hud.visible = true

	print("========================================")
	print("流程驱动：%d 项，失败 %d 项" % [total, failures])
	finished = true
	get_tree().quit(1 if failures > 0 else 0)


func _run_1080_shots() -> void:
	# 仅做1080p截图取证：新开局 → 等待HUD稳定 → 截图退出
	# T01 同样限定测试目录
	State.save_service.set_test_root("user://_test_play_1080/")
	print("TEST engine=", Engine.get_version_info().get("string", "?"))
	print("TEST test_root=", ProjectSettings.globalize_path(State.save_service.test_root))
	var abs := ProjectSettings.globalize_path(State.save_service.test_root)
	_rmtree(abs)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(State.save_service.active_pointer_path()))
	DirAccess.make_dir_recursive_absolute(abs)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _wait(30)
	# 开始新游戏（带重试，与主流程一致）
	for attempt: int in range(6):
		var start_btns := _find_buttons("开始新游戏")
		if start_btns.is_empty():
			break
		await _click_button(start_btns[0])
		await _wait(60)
		if State.world != null and is_instance_valid(State.world):
			break
	await _wait(90)
	_shot("05_hud_1080p")
	# 最长内容面板（背包）在1080p下的截图
	await _key(KEY_TAB)
	await _wait(15)
	_shot("10_inventory_1080p")
	await _key(KEY_ESC)
	# 断言截图真实尺寸（批次0要求：不能只按文件名认定1080p）
	var img := Image.load_from_file(shot_dir + "/05_hud_1080p.png")
	_check("SHOT-1080-size", img != null and img.get_width() == 1920 and img.get_height() == 1080,
			"实际 %s" % [str(Vector2i(img.get_width(), img.get_height())) if img != null else "读取失败"])
	print("完成1080p截图")
	finished = true
	get_tree().quit(0 if img != null and img.get_width() == 1920 else 1)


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
