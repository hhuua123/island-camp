extends Node
## InteractionController：目标筛选（最近+稳定ID）、交互距离与视线、按住进度与取消。
## 屏幕上同一时刻只有一个高亮目标；成功结算一次后必须松开E再开始下一次。

signal building_card_requested(instance_id: String)

const KIND_NONE := ""
const KIND_NODE := "node"
const KIND_BUILDING := "building"
const KIND_SPRING := "spring"

var target_kind: String = KIND_NONE
var target_id: String = ""
var target_anchor: Vector2 = Vector2.ZERO
var progress: float = 0.0
var progress_needed: float = 0.0
var latch: bool = false

var _highlight: Node2D
var _prompt: Label


func _ready() -> void:
	State.mode_changed.connect(_on_mode_changed)
	_highlight = HighlightView.new()
	_highlight.name = "Highlight"
	_highlight.z_index = 80
	_highlight.controller = self
	State.world.add_child(_highlight)
	_prompt = Label.new()
	_prompt.add_theme_font_size_override("font_size", 17)
	_prompt.add_theme_color_override("font_color", Color.WHITE)
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	_prompt.add_theme_constant_override("outline_size", 5)
	_highlight.add_child(_prompt)


## 高亮画布：把绘制委托给 Node2D 子类，避免在非 CanvasItem 上调用 draw_*。
class HighlightView:
	extends Node2D
	var controller: Node = null

	func _draw() -> void:
		if controller != null:
			controller.draw_highlight(self)


func _on_mode_changed(_m: int) -> void:
	cancel_progress()


func _physics_process(delta: float) -> void:
	if State.mode != State.Mode.PLAYING:
		if target_kind != KIND_NONE:
			target_kind = KIND_NONE
			target_id = ""
			_highlight.visible = false
		return
	_select_target()
	_handle_interact(delta)
	_highlight.queue_redraw()


# ---- 目标筛选 ----

func _select_target() -> void:
	var best_kind := KIND_NONE
	var best_id := ""
	var best_dist := Data.interaction_range_px
	var best_anchor := Vector2.ZERO
	# 资源节点（采空的浆果/椰子不再是合法采集目标）
	for rt: State.NodeRuntime in State.nodes.values():
		if rt.removed or rt.charges <= 0:
			continue
		var anchor := Data.cell_center(rt.cell)
		var dist := State.player_position.distance_to(anchor)
		if dist <= best_dist:
			if not State.world.segment_blocked_by_solids(State.player_position, anchor, rt.instance_id):
				if dist < best_dist or (absf(dist - best_dist) < 0.001 and (best_id.is_empty() or rt.instance_id < best_id)):
					best_dist = dist
					best_kind = KIND_NODE
					best_id = rt.instance_id
					best_anchor = anchor
	# 建筑（按门前交互格检查；目标自身碰撞不算遮挡）
	for b: State.BuildingRuntime in State.buildings:
		var door := Data.building_door_cell(b.kind, b.origin)
		var anchor := Data.cell_center(door)
		var dist := State.player_position.distance_to(anchor)
		if dist <= best_dist:
			if not State.world.segment_blocked_by_solids(State.player_position, anchor, b.instance_id):
				if dist < best_dist or (absf(dist - best_dist) < 0.001 and (best_id.is_empty() or b.instance_id < best_id)):
					best_dist = dist
					best_kind = KIND_BUILDING
					best_id = b.instance_id
					best_anchor = anchor
	# 泉眼/湖岸饮水（沙盒用湖岸地形查询，旧模式用固定泉眼）
	if _is_sandbox_mode():
		var world: Node = State.world
		var gen: WorldGenerator = world.get("sandbox_gen") if world != null else null
		if gen != null:
			var player_cell := Data.world_to_cell(State.player_position)
			for d: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var shore_cell := player_cell + d
				if gen.is_freshwater_shore(shore_cell):
					var anchor := Data.cell_center(shore_cell)
					var dist := State.player_position.distance_to(anchor)
					if dist <= best_dist:
						if not State.world.segment_blocked_by_solids(State.player_position, anchor, ""):
							best_dist = dist
							best_kind = KIND_SPRING
							best_id = "lake_shore"
							best_anchor = anchor
					break
	else:
		var spring_anchor := Data.cell_center(Data.freshwater_interaction_cell)
		var spring_dist := State.player_position.distance_to(spring_anchor)
		if spring_dist <= best_dist:
			if not State.world.segment_blocked_by_solids(State.player_position, spring_anchor, ""):
				if spring_dist < best_dist or (absf(spring_dist - best_dist) < 0.001 and best_id.is_empty()):
					best_dist = spring_dist
					best_kind = KIND_SPRING
					best_id = "spring_01"
					best_anchor = spring_anchor
	if best_id != target_id:
		cancel_progress()
		target_kind = best_kind
		target_id = best_id
		target_anchor = best_anchor
	else:
		target_anchor = best_anchor
	_highlight.visible = target_kind != KIND_NONE


func cancel_progress() -> void:
	progress = 0.0
	latch = false


# ---- 交互处理 ----

func _handle_interact(delta: float) -> void:
	var holding := Input.is_action_pressed("interact")
	if not holding:
		latch = false
		progress = 0.0
		return
	if latch:
		return
	match target_kind:
		KIND_NODE:
			_handle_node(delta)
		KIND_SPRING:
			_handle_spring(delta)
		KIND_BUILDING:
			if Input.is_action_just_pressed("interact"):
				building_card_requested.emit(target_id)
		_:
			pass


func _handle_node(delta: float) -> void:
	var rt: State.NodeRuntime = State.nodes.get(target_id)
	if rt == null or rt.removed or rt.charges <= 0:
		cancel_progress()
		return
	var profile: Data.NodeProfile = Data.profiles[rt.kind]
	if not profile.requires_tool.is_empty():
		if profile.requires_tool == "axe" and not State.has_axe:
			_set_prompt("需要先制作石斧（按 C 打开制作）")
			return
	# 采集期间不能边走边采
	if _movement_input():
		cancel_progress()
		return
	progress_needed = profile.harvest_seconds
	if Input.is_action_just_pressed("interact"):
		progress = 0.0
	progress += delta
	if progress >= progress_needed:
		progress = 0.0
		latch = true
		if State.harvest(target_id):
			FloatFeedback.for_node(rt, profile)


func _handle_spring(delta: float) -> void:
	if _movement_input():
		cancel_progress()
		return
	progress_needed = Data.freshwater_drink_seconds
	if Input.is_action_just_pressed("interact"):
		progress = 0.0
	progress += delta
	if progress >= progress_needed:
		progress = 0.0
		latch = true
		State.drink_full()
		State.world.spawn_float_text("饮水已补满", target_anchor, Color("#9AD8F5"))


func _movement_input() -> bool:
	return Input.get_vector("move_left", "move_right", "move_up", "move_down") != Vector2.ZERO


func _set_prompt(text: String) -> void:
	_prompt.text = text


# ---- 高亮绘制 ----

func draw_highlight(canvas: Node2D) -> void:
	if State.mode != State.Mode.PLAYING or target_kind == KIND_NONE:
		return
	var color := Color(1, 1, 1, 0.75)
	match target_kind:
		KIND_NODE:
			canvas.draw_circle(target_anchor, 30.0, Color(1, 1, 1, 0.12))
			canvas.draw_arc(target_anchor, 30.0, 0, TAU, 32, color, 2.0)
		KIND_BUILDING:
			var b: State.BuildingRuntime = State.building_by_id(target_id)
			if b != null:
				var def: Data.BuildingDef = Data.buildings[b.kind]
				var rect := Rect2(Vector2(b.origin) * float(Data.grid_px), Vector2(def.footprint) * float(Data.grid_px))
				canvas.draw_rect(rect.grow(4.0), Color(1, 1, 1, 0.12))
				canvas.draw_rect(rect.grow(4.0), color, false, 2.0)
		KIND_SPRING:
			canvas.draw_circle(Data.cell_center(Data.freshwater_cell), 26.0, Color(1, 1, 1, 0.12))
			canvas.draw_arc(Data.cell_center(Data.freshwater_cell), 26.0, 0, TAU, 32, color, 2.0)
	# 进度条
	if progress > 0.0 and progress_needed > 0.0:
		var bar_pos := target_anchor + Vector2(-28.0, -46.0)
		canvas.draw_rect(Rect2(bar_pos, Vector2(56.0, 7.0)), Color(0, 0, 0, 0.6))
		canvas.draw_rect(Rect2(bar_pos + Vector2(1.0, 1.0), Vector2(54.0 * progress / progress_needed, 5.0)), Palette.UI_SELECT)
	# 提示文字
	match target_kind:
		KIND_NODE:
			var rt: State.NodeRuntime = State.nodes.get(target_id)
			if rt != null:
				var profile: Data.NodeProfile = Data.profiles[rt.kind]
				if not profile.requires_tool.is_empty() and not State.has_axe:
					_prompt.text = "需要先制作石斧"
				else:
					_prompt.text = "按住E采集 " + profile.name
		KIND_BUILDING:
			_prompt.text = "按E打开"
		KIND_SPRING:
			_prompt.text = "按住E饮水"
	_prompt.position = target_anchor + Vector2(-48.0, -92.0)


## 飘字内容：一次产出的物资清单。
class FloatFeedback:
	static func for_node(rt: State.NodeRuntime, profile: Data.NodeProfile) -> void:
		var parts: Array[String] = []
		for item_id: String in profile.yield_items:
			parts.append(Data.item_name(item_id) + "+" + str(profile.yield_items[item_id]))
		State.world.spawn_float_text(" ".join(parts), Data.cell_center(rt.cell), Color("#FFE9B0"))
		State.world.wiggle_node(rt.instance_id)


func _is_sandbox_mode() -> bool:
	var main: Node = get_tree().get_first_node_in_group("main_bridge")
	if main != null:
		return main.get("is_sandbox_mode") == true
	return false
