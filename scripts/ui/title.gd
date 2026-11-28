extends Control
## 标题画面 v0.2（U10）：复用实际营地画面作背景；有存档突出“继续”，无存档突出“开始”。
## 背景图来自真实运行截图（artifacts/screenshots/camp_view_clean.png，由流程驱动生成）。

const UIKitScript := preload("res://scripts/ui/ui_kit.gd")

var continue_btn: Button
var start_btn: Button
var load_error: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# 背景：实际营地画面；缺失时回退深色底
	var bg := TextureRect.new()
	var bg_path := "res://artifacts/screenshots/camp_view_clean.png"
	if ResourceLoader.exists(bg_path):
		bg.texture = load(bg_path)
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.08, 0.05, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.position = Vector2(1280.0 / 2.0 - 140.0, 720.0 / 2.0 - 176.0)
	add_child(v)
	var title := UIKit.mk_label(Data.game_title, 42, Color(1, 1, 1))
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	title.add_theme_constant_override("outline_size", 6)
	v.add_child(title)
	var subtitle := UIKit.mk_label("荒岛小营地 · Demo", 18, Color(1, 1, 1, 0.85))
	subtitle.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	subtitle.add_theme_constant_override("outline_size", 4)
	v.add_child(subtitle)
	start_btn = UIKit.mk_button("开始新游戏", Vector2(280, 44), 20)
	start_btn.pressed.connect(_start_new)
	continue_btn = UIKit.mk_button("继续游戏", Vector2(280, 44), 20)
	continue_btn.pressed.connect(_continue)
	var quit := UIKit.mk_button("退出", Vector2(280, 44), 18)
	quit.pressed.connect(func() -> void: get_tree().quit())
	v.add_child(start_btn)
	v.add_child(continue_btn)
	v.add_child(quit)
	load_error = UIKit.mk_label("", 16, UIKit.V2_PANEL)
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
	# U10 主次：有存档时继续为主按钮（绿色主样式），无存档时开始为主
	var primary_on_start := not has_save
	_apply_primary(start_btn, primary_on_start)
	_apply_primary(continue_btn, has_save)


func _apply_primary(b: Button, primary: bool) -> void:
	var base := UIKit.V2_CARD if primary else UIKit.V2_DISABLED_FILL.darkened(-0.0)
	if primary:
		b.add_theme_stylebox_override("normal", UIKit.button_style(UIKit.V2_PRIMARY, UIKit.V2_PRIMARY.lightened(0.05), UIKit.V2_PRIMARY.darkened(0.08)))
		b.add_theme_stylebox_override("hover", UIKit.button_style(UIKit.V2_PRIMARY.lightened(0.06), UIKit.V2_PRIMARY.lightened(0.06), UIKit.V2_PRIMARY.darkened(0.08)))
		b.add_theme_stylebox_override("pressed", UIKit.button_style(UIKit.V2_PRIMARY.darkened(0.1), UIKit.V2_PRIMARY.darkened(0.1), UIKit.V2_PRIMARY.darkened(0.12)))
	else:
		var fill := Color(UIKit.V2_CARD, 0.88)
		b.add_theme_stylebox_override("normal", UIKit.button_style(fill, fill.lightened(0.05), fill.darkened(0.06)))
		b.add_theme_stylebox_override("hover", UIKit.button_style(fill.lightened(0.06), fill.lightened(0.06), fill.darkened(0.06)))
		b.add_theme_stylebox_override("pressed", UIKit.button_style(fill.darkened(0.08), fill.darkened(0.08), fill.darkened(0.1)))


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
