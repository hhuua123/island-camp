extends Control
## 主引导 v0.3：字体接入、双路径（沙盒世界/旧Demo）、世界仓库挂载。
## 沙盒世界使用 WorldInstance + WorldRepository 的新格式存档。
## 旧Demo走原有 SaveService/map2 路径，两条验证路径分开。

const TitleScene := preload("res://scenes/title/title.tscn")
const WorldScene := preload("res://scenes/world/world.tscn")
const UIScene := preload("res://scenes/ui/ui.tscn")

var title_view: Control = null
var world_view: Node = null
var ui_view: CanvasLayer = null
var world_repository: Node = null
var sandbox_world: WorldInstance = null
var is_sandbox_mode := false


func _ready() -> void:
	get_window().min_size = Vector2i(1280, 720)
	add_to_group("main_bridge")
	_setup_font()
	# 挂载世界仓库（沙盒存档服务）
	world_repository = load("res://scripts/systems/world_repository.gd").new()
	world_repository.name = "WorldRepository"
	add_child(world_repository)
	show_title()


func _setup_font() -> void:
	var font_path := "res://assets/fonts/NotoSansCJKsc-Regular.otf"
	if FileAccess.file_exists(font_path) and ResourceLoader.exists(font_path):
		var font := load(font_path)
		if font != null and font is Font:
			ThemeDB.fallback_font = font
			ThemeDB.fallback_font_size = 18
			return
	push_warning("中文字体未找到或加载失败，回退系统字体")
	var sys := SystemFont.new()
	sys.font_names = PackedStringArray(["PingFang SC", "Hiragino Sans GB", "Heiti SC", "Noto Sans CJK SC"])
	ThemeDB.fallback_font = sys
	ThemeDB.fallback_font_size = 18


func show_title() -> void:
	_clear_game()
	if title_view == null:
		title_view = TitleScene.instantiate()
		add_child(title_view)


func show_title_legacy() -> void:
	_clear_game()
	if title_view == null:
		title_view = TitleScene.instantiate()
		add_child(title_view)
	# 直接进入旧Demo模式
	State.reset_for_new_game()
	if not State.save_service.start_new_run():
		if title_view != null:
			title_view.call("show_load_error", "旧Demo存档初始化失败")
		return
	_show_game()


func create_sandbox_world(seed_text: String) -> void:
	## 创建新沙盒世界（v0.3批次1入口）
	var world := WorldInstance.new()
	if not world.create_new_world(seed_text):
		if title_view != null:
			title_view.call("show_load_error", "世界生成失败：所有修复尝试均未成功，请换个种子")
		return
	sandbox_world = world
	is_sandbox_mode = true
	# 初始化 State
	_init_sandbox_state(world)
	if not world_repository.save_world_atomic(world):
		push_error("沙盒世界保存失败")
		return
	_show_game()


func continue_sandbox_world() -> void:
	## 继续沙盒世界（v0.3批次1入口）
	var r: Dictionary = world_repository.load_active_world()
	if not r["ok"]:
		if title_view != null:
			title_view.call("show_load_error", "读取失败：" + str(r["error"]))
		return
	sandbox_world = r["world"]
	is_sandbox_mode = true
	# 恢复玩家状态
	world_repository.apply_player_to_state(r["player"])
	_show_game()


func _init_sandbox_state(world: WorldInstance) -> void:
	## 新沙盒世界初始化 State：资源来自生成器，出生在生成器给的出生点。
	State.reset_for_new_game()
	# 覆盖节点为生成器资源
	State.nodes.clear()
	var world_gen: WorldGenerator = world.generator
	for r: Dictionary in world_gen.resources:
		var rt := State.NodeRuntime.new()
		rt.instance_id = str(r["instance_id"])
		rt.kind = str(r["kind"])
		rt.cell = Vector2i(int(r["cell"][0]), int(r["cell"][1]))
		rt.charges = int(r.get("charges", 1))
		rt.respawn_remaining = 0.0
		rt.removed = false
		State.nodes[rt.instance_id] = rt
	State.inventory_changed.emit()
	State.nodes_changed.emit("")
	# 出生位置
	State.player_position = world.get_spawn_cell() * float(Data.grid_px) + Vector2(32, 32)
	# 初始配置（沙盒模式）
	State.set("total_xp", 0)
	State.set("level", 1)
	State.set("learned_blueprints", [])
	State.set("first_build_xp_given", {})
	State.set("first_recipe_xp_given", {})
	State.set("milestones", {})


func _clear_game() -> void:
	if world_view != null:
		world_view.queue_free()
		world_view = null
	if ui_view != null:
		ui_view.queue_free()
		ui_view = null


func _clear_title() -> void:
	if title_view != null:
		title_view.queue_free()
		title_view = null


func start_new_game() -> void:
	## 旧Demo路径（保留兼容）
	is_sandbox_mode = false
	if world_view != null or ui_view != null:
		return
	State.reset_for_new_game()
	if not State.save_service.start_new_run():
		push_error("新轮初始化失败：保留旧指针与进度")
		if title_view != null:
			title_view.call("show_load_error", "新存档初始化失败，请检查磁盘后重试")
		return
	_show_game()


func continue_game() -> void:
	## 旧Demo路径
	is_sandbox_mode = false
	if world_view != null or ui_view != null:
		return
	var r: Dictionary = State.save_service.load_active_run()
	if not r["ok"]:
		if title_view != null:
			title_view.call("show_load_error", "读取失败：" + str(r["error"]))
		return
	_show_game()


func _show_game() -> void:
	_clear_title()
	world_view = WorldScene.instantiate()
	add_child(world_view)
	ui_view = UIScene.instantiate()
	add_child(ui_view)
