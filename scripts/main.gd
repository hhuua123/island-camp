extends Control
## M0 引导：设置窗口最小尺寸并显示自检信息。
## M1 起本节点将负责标题画面与游戏场景的切换。

func _ready() -> void:
	get_window().min_size = Vector2i(1280, 720)
	var label: Label = Label.new()
	label.name = "M0SelfCheck"
	label.text = "荒岛小营地 · M0 空工程自检通过"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.add_theme_font_size_override("font_size", 32)
	add_child(label)
