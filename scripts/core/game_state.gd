extends Node
## 自动加载 State：唯一运行时状态。数值来源 Data；UI 只读不写。
## 所有事务（采集/制作/放置/拆除/饮食）走本节点的方法，一次原子完成并发信号。

signal inventory_changed
signal stats_changed
signal clock_changed
signal nodes_changed(instance_id: String)
signal buildings_changed
signal mode_changed(new_mode: int)
signal quest_changed
signal message(text: String, kind: String)  # info / warn / success / error
signal toast(text: String)
signal died
signal completed_changed
signal world_reload_requested

enum Mode { PLAYING, BUILDING, MODAL, SLEEPING, DEAD, RESULT }


class NodeRuntime:
	var instance_id: String
	var kind: String
	var cell: Vector2i
	var charges: int
	var respawn_remaining: float = 0.0
	var removed: bool = false


class BuildingRuntime:
	var instance_id: String
	var kind: String
	var origin: Vector2i
	var lit: bool = false


var inventory: Dictionary[String, int] = {}
var has_axe: bool = false
var health: float = 100.0
var hunger: float = 60.0
var thirst: float = 50.0
var day: int = 1
var minute_of_day: float = 480.0
var effective_seconds: float = 0.0
var completed: bool = false
var ever_completed: bool = false
var run_id: String = ""
var run_map_version: int = 1  # v0.2：每轮地图版本；新局=Data.map_version，旧档=快照自带
var mode: int = Mode.PLAYING
var player_position: Vector2 = Vector2.ZERO
var player_facing: String = "down"

var nodes: Dictionary[String, NodeRuntime] = {}
var buildings: Array[BuildingRuntime] = []
var refunded_instance_ids: Array[String] = []

var world: Node = null  # 世界场景引用，世界就绪时注入
var ui: Node = null      # UI 控制器引用

var inventory_service: Node
var crafting_service: Node
var build_service: Node
var save_service: Node
var sfx: Node

var _autosave_accumulator: float = 0.0
var _building_seq: int = 1


func next_building_id(kind_id: String) -> String:
	var id := "b_" + kind_id + "_" + str(_building_seq)
	_building_seq += 1
	return id


func _derive_safe_building_seq(buildings_list: Array, refunded: Array) -> int:
	## 从现存建筑和历史退款记录推导安全序号起点（v0.3批次0修复）。
	## 不能只看当前还站着的建筑，还要考虑已拆除退款的ID。
	var max_seq := 0
	for b: Dictionary in buildings_list:
		var id_str := str(b.get("instance_id", ""))
		var parts := id_str.rsplit("_", true)
		if parts.size() >= 3:
			var n := int(parts[parts.size() - 1])
			if n > max_seq:
				max_seq = n
	for id_str: String in refunded:
		var parts := id_str.rsplit("_", true)
		if parts.size() >= 3:
			var n := int(parts[parts.size() - 1])
			if n > max_seq:
				max_seq = n
	return max_seq + 1


func _ready() -> void:
	inventory_service = load("res://scripts/systems/inventory_service.gd").new()
	crafting_service = load("res://scripts/systems/crafting_service.gd").new()
	build_service = load("res://scripts/systems/build_service.gd").new()
	save_service = load("res://scripts/systems/save_service.gd").new()
	add_child(inventory_service)
	add_child(build_service)
	add_child(save_service)
	sfx = load("res://scripts/core/sfx.gd").new()
	add_child(sfx)


func reset_for_new_game() -> void:
	var inv_init: Dictionary = Data.initial.get("inventory", {}) as Dictionary
	inventory.clear()
	for item_id: String in Data.item_order:
		inventory[item_id] = int(inv_init.get(item_id, 0))
	has_axe = bool(Data.initial.get("has_axe", false))
	health = float(Data.initial.get("health", 100.0))
	hunger = float(Data.initial.get("hunger", 60.0))
	thirst = float(Data.initial.get("thirst", 50.0))
	day = int(Data.initial.get("day", 1))
	minute_of_day = float(Data.initial.get("minute_of_day", 480.0))
	effective_seconds = 0.0
	completed = false
	ever_completed = false
	run_id = ""
	run_map_version = Data.map_version
	mode = Mode.PLAYING
	player_position = Data.cell_center(Data.spawn_cell)
	player_facing = "down"
	buildings.clear()
	refunded_instance_ids.clear()
	_building_seq = 1
	_autosave_accumulator = 0.0
	_rebuild_nodes()
	inventory_changed.emit()
	stats_changed.emit()
	clock_changed.emit()
	nodes_changed.emit("")
	buildings_changed.emit()
	quest_changed.emit()


func _rebuild_nodes() -> void:
	nodes.clear()
	for n: Dictionary in Data.world_nodes:
		var rt := NodeRuntime.new()
		rt.instance_id = str(n["instance_id"])
		rt.kind = str(n["kind"])
		rt.cell = n["cell"] as Vector2i
		rt.charges = Data.profiles[rt.kind].charges
		rt.respawn_remaining = 0.0
		rt.removed = false
		nodes[rt.instance_id] = rt


func apply_loaded_snapshot(s: Dictionary) -> bool:
	# 由 SaveService 调用；s 已通过版本与字段校验。
	inventory.clear()
	var inv: Dictionary = s.get("inventory", {}) as Dictionary
	for item_id: String in Data.item_order:
		inventory[item_id] = int(inv.get(item_id, 0))
	has_axe = bool(s.get("has_axe", false))
	health = float(s.get("health", 100.0))
	hunger = float(s.get("hunger", 60.0))
	thirst = float(s.get("thirst", 50.0))
	day = int(s.get("day", 1))
	minute_of_day = float(s.get("minute_of_day", 480.0))
	effective_seconds = float(s.get("effective_seconds", 0.0))
	completed = bool(s.get("completed", false))
	run_id = str(s.get("run_id", run_id))
	run_map_version = int(s.get("map_version", 1))
	player_position = Vector2(float(s.get("player_x", 0.0)), float(s.get("player_y", 0.0)))
	buildings.clear()
	for b: Dictionary in s.get("buildings", []) as Array:
		var rt := BuildingRuntime.new()
		rt.instance_id = str(b.get("instance_id", ""))
		rt.kind = str(b.get("kind", ""))
		rt.origin = Vector2i(int(b["origin"][0]), int(b["origin"][1]))
		rt.lit = bool(b.get("lit", false))
		buildings.append(rt)
	refunded_instance_ids.clear()
	for rid: String in s.get("refunded_instance_ids", []) as Array:
		refunded_instance_ids.append(rid)
	_rebuild_nodes_from_snapshot(s.get("nodes", []) as Array)
	_building_seq = _derive_safe_building_seq(s.get("buildings", []) as Array, s.get("refunded_instance_ids", []) as Array)
	mode = Mode.PLAYING
	world_reload_requested.emit()
	inventory_changed.emit()
	stats_changed.emit()
	clock_changed.emit()
	nodes_changed.emit("")
	buildings_changed.emit()
	quest_changed.emit()
	return true


func _rebuild_nodes_from_snapshot(arr: Array) -> void:
	nodes.clear()
	for n: Dictionary in arr:
		var rt := NodeRuntime.new()
		rt.instance_id = str(n.get("instance_id", ""))
		rt.kind = str(n.get("kind", ""))
		rt.cell = Vector2i(int(n["cell"][0]), int(n["cell"][1]))
		rt.charges = int(n.get("charges", 0))
		rt.respawn_remaining = float(n.get("respawn_remaining", 0.0))
		rt.removed = bool(n.get("removed", false))
		nodes[rt.instance_id] = rt


func set_mode(new_mode: int) -> void:
	if mode == new_mode:
		return
	mode = new_mode
	mode_changed.emit(new_mode)


# ---- 每帧推进：只有 PLAYING 推进有效时间 ----

func tick(delta: float) -> void:
	if mode != Mode.PLAYING:
		return
	var s: Dictionary = Data.survival
	var max_h := float(s.get("max_hunger", 100.0))
	var max_t := float(s.get("max_thirst", 100.0))
	hunger = maxf(0.0, hunger - float(s.get("hunger_loss_per_second", 0.0833)) * delta)
	thirst = maxf(0.0, thirst - float(s.get("thirst_loss_per_second", 0.125)) * delta)
	if hunger <= 0.0 or thirst <= 0.0:
		health -= float(s.get("health_loss_per_second_when_any_empty", 1.0)) * delta
	stats_changed.emit()
	if health <= 0.0:
		health = 0.0
		_enter_dead()
		return
	minute_of_day += float(Data.clock_cfg.get("game_minutes_per_real_second", 2.0)) * delta
	if minute_of_day >= 1440.0:
		minute_of_day -= 1440.0
		day += 1
	clock_changed.emit()
	effective_seconds += delta
	# 资源再生只在有效时间内推进
	for rt: NodeRuntime in nodes.values():
		if rt.respawn_remaining > 0.0:
			rt.respawn_remaining -= delta
			if rt.respawn_remaining <= 0.0:
				rt.respawn_remaining = 0.0
				rt.charges = Data.profiles[rt.kind].charges
				nodes_changed.emit(rt.instance_id)
	_autosave_accumulator += delta
	var interval: float = float(Data.save_cfg.get("autosave_seconds", 30.0))
	if _autosave_accumulator >= interval:
		_autosave_accumulator = 0.0
		save_service.save_main(true)


func _enter_dead() -> void:
	if mode == Mode.DEAD:
		return
	# v0.3批次3：沙盒模式死亡→当前世界重生（保留建筑/等级/蓝图）
	if _is_sandbox_mode():
		_sandbox_respawn()
		return
	set_mode(Mode.DEAD)
	sfx.play("fail")
	died.emit()


func _sandbox_respawn() -> void:
	## 沙盒死亡重生：保留等级、蓝图、建筑；恢复基础生存值并传回出生/港湾。
	var main: Node = get_tree().get_first_node_in_group("main_bridge")
	if main == null or main.get("sandbox_world") == null:
		return
	var world_inst: WorldInstance = main.get("sandbox_world")
	var gen: WorldGenerator = world_inst.generator
	if gen == null:
		return
	# 恢复基础值
	health = 50.0
	hunger = 40.0
	thirst = 40.0
	# 传回出生点（或港湾）
	player_position = Vector2(gen.spawn_cell.x + 0.5, gen.spawn_cell.y + 0.5) * float(Data.grid_px)
	# 保持 mode 为 PLAYING（不是 DEAD）
	mode = Mode.PLAYING
	stats_changed.emit()
	message.emit("你在营地附近醒来，感觉虚弱但还活着。", "warn")
	sfx.play("fail")
	notify_transaction("sleep")  # 触发一次保存


func _is_sandbox_mode() -> bool:
	var main: Node = get_tree().get_first_node_in_group("main_bridge")
	if main != null:
		return main.get("is_sandbox_mode") == true
	return false


# ---- 事务 ----

func notify_transaction(event: String) -> void:
	# 事务成功后保存稳定快照（balance.json transaction_events）
	var events: Array = Data.save_cfg.get("transaction_events", []) as Array
	if events.has(event):
		save_service.save_main(true)


func craft(recipe_id: String) -> bool:
	return crafting_service.craft(recipe_id)


func harvest(node_id: String) -> bool:
	# 提交一次采集；调用方（InteractionController）已确认进度与工具条件。
	var rt: NodeRuntime = nodes.get(node_id)
	if rt == null or rt.removed or rt.charges <= 0:
		return false
	var profile: Data.NodeProfile = Data.profiles[rt.kind]
	rt.charges -= 1
	if rt.charges <= 0:
		if profile.respawn_seconds > 0.0:
			rt.respawn_remaining = profile.respawn_seconds
		else:
			rt.removed = true
	for item_id: String in profile.yield_items:
		inventory[item_id] = inventory.get(item_id, 0) + profile.yield_items[item_id]
	inventory_changed.emit()
	nodes_changed.emit(node_id)
	quest_changed.emit()
	sfx.play("harvest")
	# v0.3：采集经验
	var prog: Node = get_node_or_null("../ProgressionService")
	if prog == null:
		prog = get_tree().root.get_node_or_null("Main/ProgressionService")
	if prog != null:
		prog.call("on_harvest", rt.kind)
	notify_transaction("harvest")
	return true


func can_consume_food(item_id: String) -> Dictionary:
	## 无副作用的可用性判断：UI按钮状态与消费事务共用同一条件（v0.2 U03）。
	var def: Data.ItemDef = Data.items.get(item_id)
	if def == null or def.category != "food":
		return {"ok": false, "reason": "不是食物"}
	if inventory.get(item_id, 0) <= 0:
		return {"ok": false, "reason": "没有" + def.name}
	var max_h := float(Data.survival.get("max_hunger", 100.0))
	var max_t := float(Data.survival.get("max_thirst", 100.0))
	if def.effect_hunger > 0 and def.effect_thirst > 0:
		if hunger >= max_h and thirst >= max_t:
			return {"ok": false, "reason": "饱食和饮水都已满"}
	elif def.effect_hunger > 0:
		if hunger >= max_h:
			return {"ok": false, "reason": "饱食已满"}
	return {"ok": true, "reason": ""}


func consume_food(item_id: String) -> bool:
	# 浆果：饱食满拒绝；椰子：两项都满拒绝。提交端保留完整校验。
	var def: Data.ItemDef = Data.items.get(item_id)
	if def == null or def.category != "food":
		return false
	var check := can_consume_food(item_id)
	if not check["ok"]:
		message.emit(str(check["reason"]), "warn")
		return false
	if inventory.get(item_id, 0) <= 0:
		return false
	var max_h := float(Data.survival.get("max_hunger", 100.0))
	var max_t := float(Data.survival.get("max_thirst", 100.0))
	inventory[item_id] = inventory.get(item_id, 0) - 1
	hunger = minf(max_h, hunger + float(def.effect_hunger))
	thirst = minf(max_t, thirst + float(def.effect_thirst))
	inventory_changed.emit()
	stats_changed.emit()
	sfx.play("craft")
	message.emit(def.name + " +" + str(def.effect_hunger) + "饱食" + (" +" + str(def.effect_thirst) + "饮水" if def.effect_thirst > 0 else ""), "success")
	notify_transaction("consume")
	return true


func drink_full() -> void:
	# 泉眼饮水：按住1秒后补满。
	var max_t := float(Data.survival.get("max_thirst", 100.0))
	thirst = max_t
	stats_changed.emit()
	message.emit("饮水已补满", "success")
	sfx.play("drink")
	notify_transaction("drink")


func ignite(building_id: String) -> bool:
	for b: BuildingRuntime in buildings:
		if b.instance_id == building_id:
			if b.kind != "campfire":
				return false
			b.lit = true
			buildings_changed.emit()
			quest_changed.emit()
			message.emit("篝火已点燃", "success")
			sfx.play("success")
			notify_transaction("ignite")
			return true
	return false


func sleep_to_next_day() -> bool:
	# 一次性执行固定消耗与跳时；调用方已确认条件满足。
	var c: Dictionary = Data.sleep_cfg
	hunger = maxf(0.0, hunger - float(c.get("cost_hunger", 10.0)))
	thirst = maxf(0.0, thirst - float(c.get("cost_thirst", 15.0)))
	day += 1
	minute_of_day = float(c.get("target_next_day_minute", 360.0))
	if not completed:
		completed = true
		completed_changed.emit()
	ever_completed = true
	stats_changed.emit()
	clock_changed.emit()
	quest_changed.emit()
	sfx.play("success")
	save_service.persist_ever_completed()
	save_service.save_main(false)
	notify_transaction("sleep")
	return true


# ---- 任务派生（BUILD_GUIDE 第9节固定顺序）----

func current_quest() -> Dictionary:
	# 返回 {stage, title, lines: Array[String]}，派生顺序冻结。
	if completed:
		return {"stage": "done", "title": "营地已建成", "lines": ["继续探索小岛吧"]}
	if not has_axe:
		return {"stage": "campfire", "title": "制作石斧", "lines": ["按 C 打开制作面板", "木材3 石头2 纤维2"]}
	var has_fire := false
	var fire_lit := false
	for b: BuildingRuntime in buildings:
		if b.kind == "campfire":
			has_fire = true
			fire_lit = fire_lit or b.lit
	if not has_fire:
		return {"stage": "campfire", "title": "建立并点燃篝火", "lines": ["按 B 打开建造面板", _cost_line("campfire")]}
	if not fire_lit:
		return {"stage": "campfire", "title": "点燃篝火", "lines": ["靠近篝火按 E 点燃"]}
	var has_hut := false
	for b: BuildingRuntime in buildings:
		if b.kind == "hut":
			has_hut = true
	if not has_hut:
		var rope_have: int = inventory.get("rope", 0)
		var rope_need: int = Data.buildings["hut"].cost.get("rope", 0)
		return {"stage": "hut", "title": "建造木屋", "lines": ["绳索 " + str(mini(rope_have, rope_need)) + "/" + str(rope_need), _cost_line("hut")]}
	return {"stage": "rest", "title": "回木屋休息到次日", "lines": ["需要已点燃的篝火在附近", "饱食≥20 饮水≥25"]}


func _cost_line(kind_id: String) -> String:
	var parts: Array[String] = []
	var def: Data.BuildingDef = Data.buildings[kind_id]
	for item_id: String in def.cost:
		parts.append(Data.item_name(item_id) + str(def.cost[item_id]))
	return "材料：" + " ".join(parts)


# ---- 建筑辅助 ----

func building_count(kind_id: String) -> int:
	var n := 0
	for b: BuildingRuntime in buildings:
		if b.kind == kind_id:
			n += 1
	return n


func register_building(rt: BuildingRuntime) -> void:
	buildings.append(rt)
	buildings_changed.emit()
	quest_changed.emit()


func remove_building(instance_id: String) -> bool:
	for i: int in range(buildings.size()):
		if buildings[i].instance_id == instance_id:
			buildings.remove_at(i)
			buildings_changed.emit()
			quest_changed.emit()
			return true
	return false


func building_by_id(instance_id: String) -> BuildingRuntime:
	for b: BuildingRuntime in buildings:
		if b.instance_id == instance_id:
			return b
	return null


func player_cell() -> Vector2i:
	return Data.world_to_cell(player_position)
