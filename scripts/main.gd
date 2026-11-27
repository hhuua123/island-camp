extends Control
## 主引导：字体接入、窗口尺寸、标题画面与游戏场景切换。
## 本节点通过 main_bridge 组向 UI/标题提供返回能力。

const TitleScene := preload("res://scenes/title/title.tscn")
const WorldScene := preload("res://scenes/world/world.tscn")
const UIScene := preload("res://scenes/ui/ui.tscn")

var title_view: Control = null
var world_view: Node = null
var ui_view: CanvasLayer = null


func _ready() -> void:
	get_window().min_size = Vector2i(1280, 720)
	add_to_group("main_bridge")
	_setup_font()
	show_title()


func _setup_font() -> void:
	var font_path := "res://assets/fonts/NotoSansCJKsc-Regular.otf"
	if ResourceLoader.exists(font_path):
		ThemeDB.fallback_font = load(font_path)
		ThemeDB.fallback_font_size = 18
	else:
		push_warning("未找到中文开源字体，回退系统字体 PingFang SC")
		var sys := SystemFont.new()
		sys.font_names = PackedStringArray(["PingFang SC", "Hiragino Sans GB", "Heiti SC"])
		ThemeDB.fallback_font = sys


func show_title() -> void:
	_clear_game()
	if title_view == null:
		title_view = TitleScene.instantiate()
		add_child(title_view)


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
	if world_view != null or ui_view != null:
		return  # 已在游戏中：忽略标题按钮的重复点击
	State.reset_for_new_game()
	if not State.save_service.start_new_run():
		push_error("新轮初始化失败：保留旧指针与进度")
		if title_view != null:
			title_view.call("show_load_error", "新存档初始化失败，请检查磁盘后重试")
		return
	_show_game()


func continue_game() -> void:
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
