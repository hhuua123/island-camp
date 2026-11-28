extends Control
## 标题画面 v0.3：三个入口——创建沙盒新世界 / 继续世界 / 旧Demo。
## 背景复用实际营地画面；有存档时突出继续。

const UIKitScript := preload("res://scripts/ui/ui_kit.gd")

var new_world_btn: Button
var continue_world_btn: Button
var legacy_btn: Button
var seed_input: LineEdit
var load_error: Label
var seed_panel: PanelContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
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
	v.add_theme_constant_override("separation", 12)
	v.position = Vector2(1280.0 / 2.0 - 160.0, 720.0 / 2.0 - 220.0)
	add_child(v)
	var title := UIKit.mk_label(Data.game_title, 42, Color(1, 1, 1))
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	title.add_theme_constant_override("outline_size", 6)
	v.add_child(title)
	var subtitle := UIKit.mk_label("荒岛小营地 · 沙盒版", 18, Color(1, 1, 1, 0.85))
	subtitle.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	subtitle.add_theme_constant_override("outline_size", 4)
	v.add_child(subtitle)

	new_world_btn = UIKit.mk_button("创建新世界", Vector2(320, 44), 20)
	new_world_btn.pressed.connect(_toggle_seed_panel)
	v.add_child(new_world_btn)

	continue_world_btn = UIKit.mk_button("继续世界", Vector2(320, 44), 20)
	continue_world_btn.pressed.connect(_continue_world)
	v.add_child(continue_world_btn)

	legacy_btn = UIKit.mk_button("旧Demo模式", Vector2(320, 44), 16)
	legacy_btn.pressed.connect(_legacy_mode)
	v.add_child(legacy_btn)

	# 种子输入面板（隐藏，点"创建新世界"展开）
	seed_panel = PanelContainer.new()
	seed_panel.add_theme_stylebox_override("panel", UIKit.panel_style())
	seed_panel.visible = false
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 8)
	seed_panel.add_child(sv)
	sv.add_child(UIKit.mk_label("世界种子（留空随机生成）", 16, UIKit.V2_MUTED))
	seed_input = LineEdit.new()
	seed_input.placeholder_text = "输入种子文字或留空..."
	seed_input.custom_minimum_size = Vector2(280, 36)
	seed_input.focus_mode = Control.FOCUS_CLICK
	sv.add_child(seed_input)
	var gen_row := HBoxContainer.new()
	gen_row.add_theme_constant_override("separation", 8)
	var gen_btn := UIKit.mk_button("生成世界", Vector2(120, 40), 18)
	gen_btn.pressed.connect(_create_world)
	gen_row.add_child(gen_btn)
	var cancel_btn := UIKit.mk_button("取消", Vector2(80, 40), 16)
	cancel_btn.pressed.connect(func() -> void: seed_panel.visible = false)
	gen_row.add_child(cancel_btn)
	sv.add_child(gen_row)
	seed_panel.position = Vector2(1280.0 / 2.0 - 160.0, 720.0 / 2.0 + 60.0)
	add_child(seed_panel)

	load_error = UIKit.mk_label("", 16, UIKit.V2_PANEL)
	load_error.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	load_error.add_theme_constant_override("outline_size", 4)
	load_error.position = Vector2(1280.0 / 2.0 - 240.0, 720 - 80)
	load_error.custom_minimum_size = Vector2(480, 0)
	load_error.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(load_error)
	_refresh_buttons()


func _refresh_buttons() -> void:
	var has_world: bool = _repo() != null and _repo().has_sandbox_world()
	continue_world_btn.disabled = not has_world
	if not has_world:
		continue_world_btn.text = "继续世界（暂无世界）"
	_apply_primary(new_world_btn, not has_world)
	_apply_primary(continue_world_btn, has_world)


func _repo():
	var main: Node = get_tree().get_first_node_in_group("main_bridge")
	if main != null:
		return main.get_node_or_null("WorldRepository")
	return null


func _toggle_seed_panel() -> void:
	seed_panel.visible = not seed_panel.visible


func _create_world() -> void:
	var seed_text := seed_input.text.strip_edges()
	var main: Node = get_tree().get_first_node_in_group("main_bridge")
	if main != null:
		main.call("create_sandbox_world", seed_text)


func _continue_world() -> void:
	var main: Node = get_tree().get_first_node_in_group("main_bridge")
	if main != null:
		main.call("continue_sandbox_world")


func _legacy_mode() -> void:
	var main: Node = get_tree().get_first_node_in_group("main_bridge")
	if main != null:
		main.call("show_title_legacy")


func show_load_error(text: String) -> void:
	load_error.text = text
	_refresh_buttons()


func _apply_primary(b: Button, primary: bool) -> void:
	if primary:
		b.add_theme_stylebox_override("normal", UIKit.button_style(UIKit.V2_PRIMARY, UIKit.V2_PRIMARY.lightened(0.05), UIKit.V2_PRIMARY.darkened(0.08)))
		b.add_theme_stylebox_override("hover", UIKit.button_style(UIKit.V2_PRIMARY.lightened(0.06), UIKit.V2_PRIMARY.lightened(0.06), UIKit.V2_PRIMARY.darkened(0.08)))
		b.add_theme_stylebox_override("pressed", UIKit.button_style(UIKit.V2_PRIMARY.darkened(0.1), UIKit.V2_PRIMARY.darkened(0.1), UIKit.V2_PRIMARY.darkened(0.12)))
	else:
		var fill := Color(UIKit.V2_CARD, 0.88)
		b.add_theme_stylebox_override("normal", UIKit.button_style(fill, fill.lightened(0.05), fill.darkened(0.06)))
		b.add_theme_stylebox_override("hover", UIKit.button_style(fill.lightened(0.06), fill.lightened(0.06), fill.darkened(0.06)))
		b.add_theme_stylebox_override("pressed", UIKit.button_style(fill.darkened(0.08), fill.darkened(0.08), fill.darkened(0.1)))
