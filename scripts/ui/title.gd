extends Control
## 标题画面：开始新游戏 / 继续游戏（无有效存档置灰）/ 退出。
## 背景为占位色块；视觉版可替换为运行中岛屿静态视角。

const UIKitScript := preload("res://scripts/ui/ui_kit.gd")

var continue_btn: Button
var load_error: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Palette.WATER.darkened(0.55)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.position = Vector2(1280.0 / 2.0 - 130.0, 720.0 / 2.0 - 160.0)
	add_child(v)
	var title := UIKit.mk_label(Data.game_title, 42, Color(1, 1, 1))
	v.add_child(title)
	var subtitle := UIKit.mk_label("荒岛小营地 · Demo", 18, Color(1, 1, 1, 0.75))
	v.add_child(subtitle)
	var start := UIKit.mk_button("开始新游戏", Vector2(260, 44), 20)
	start.pressed.connect(_start_new)
	continue_btn = UIKit.mk_button("继续游戏", Vector2(260, 44), 20)
	continue_btn.pressed.connect(_continue)
	var quit := UIKit.mk_button("退出", Vector2(260, 44), 20)
	quit.pressed.connect(func() -> void: get_tree().quit())
	v.add_child(start)
	v.add_child(continue_btn)
	v.add_child(quit)
	load_error = UIKit.mk_label("", 16, Palette.UI_BASE)
	load_error.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	load_error.add_theme_constant_override("outline_size", 4)
	load_error.position = Vector2(1280.0 / 2.0 - 240.0, 720.0 / 2.0 + 160.0)
	load_error.custom_minimum_size = Vector2(480, 0)
	load_error.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(load_error)
	_refresh_continue()


func _refresh_continue() -> void:
	var has_save: bool = State.save_service.has_valid_save()
	continue_btn.disabled = not has_save
	if not has_save:
		continue_btn.text = "继续游戏（暂无存档）"


func _start_new() -> void:
	var main: Node = get_tree().get_first_node_in_group("main_bridge")
	if main != null:
		main.call("start_new_game")


func _continue() -> void:
	var main: Node = get_tree().get_first_node_in_group("main_bridge")
	if main != null:
		main.call("continue_game")


func show_load_error(text: String) -> void:
	load_error.text = text
	_refresh_continue()
