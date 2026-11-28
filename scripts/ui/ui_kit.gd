class_name UIKit
## UI 基础件：v0.2 统一组件。颜色与尺寸依据 ui_layout_v2.json / V02_VISUAL_SPEC。
## 业务状态一律读取 State，本文件只负责展示。

const MARGIN := 16
const GAP := 12
const RADIUS := 14

# v0.2 视觉系统（V02_VISUAL_SPEC §4）
const V2_PANEL := Color("#FFF1D4")
const V2_CARD := Color("#F5E6C6")
const V2_TEXT := Color("#4C392B")
const V2_MUTED := Color("#6D6358")
const V2_TITLE := Color("#426444")
const V2_BORDER := Color("#D1BC97")
const V2_PRIMARY := Color("#B8CB79")
const V2_DANGER := Color("#B75C46")
const V2_DISABLED_FILL := Color("#E4DECF")
const V2_DISABLED_TEXT := Color("#8E8879")
const V2_HEALTH := Color("#7CB85A")
const V2_HUNGER := Color("#E4A437")
const V2_THIRST := Color("#58B6BF")


static func panel_style(bg: Color = V2_PANEL, radius: int = RADIUS) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.set_border_width_all(1)
	s.border_color = V2_BORDER
	s.content_margin_left = 12.0
	s.content_margin_right = 12.0
	s.content_margin_top = 10.0
	s.content_margin_bottom = 10.0
	return s


static func card_style() -> StyleBoxFlat:
	return panel_style(V2_CARD, 10)


static func button_style(normal: Color, hover: Color, pressed: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = normal
	s.set_corner_radius_all(10)
	s.content_margin_left = 14.0
	s.content_margin_right = 14.0
	s.content_margin_top = 8.0
	s.content_margin_bottom = 8.0
	s.set_border_width_all(1)
	s.border_color = Color(0.0, 0.0, 0.0, 0.1)
	return s


static func mk_button(text: String, size := Vector2.ZERO, font_size := 18, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", V2_TEXT)
	b.add_theme_color_override("font_hover_color", V2_TEXT)
	b.add_theme_color_override("font_pressed_color", V2_TEXT)
	b.add_theme_color_override("font_disabled_color", V2_DISABLED_TEXT)
	if primary:
		b.add_theme_stylebox_override("normal", button_style(V2_PRIMARY, V2_PRIMARY.lightened(0.05), V2_PRIMARY.darkened(0.08)))
		b.add_theme_stylebox_override("hover", button_style(V2_PRIMARY.lightened(0.06), V2_PRIMARY.lightened(0.06), V2_PRIMARY.darkened(0.08)))
		b.add_theme_stylebox_override("pressed", button_style(V2_PRIMARY.darkened(0.1), V2_PRIMARY.darkened(0.1), V2_PRIMARY.darkened(0.12)))
	else:
		var normal := V2_CARD
		b.add_theme_stylebox_override("normal", button_style(normal, normal.lightened(0.04), normal.darkened(0.06)))
		b.add_theme_stylebox_override("hover", button_style(normal.lightened(0.06), normal.lightened(0.06), normal.darkened(0.06)))
		b.add_theme_stylebox_override("pressed", button_style(normal.darkened(0.08), normal.darkened(0.08), normal.darkened(0.1)))
	b.add_theme_stylebox_override("disabled", button_style(V2_DISABLED_FILL, V2_DISABLED_FILL, V2_DISABLED_FILL))
	b.focus_mode = Control.FOCUS_NONE
	if size.x > 0.0:
		b.custom_minimum_size = size
	return b


## 32×32 面板关闭按钮（U02：每个面板有可见关闭入口）
static func mk_close_button() -> Button:
	var b := Button.new()
	b.text = "×"
	b.custom_minimum_size = Vector2(32, 32)
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", V2_MUTED)
	b.add_theme_color_override("font_hover_color", V2_DANGER)
	b.add_theme_color_override("font_pressed_color", V2_DANGER)
	var s := StyleBoxFlat.new()
	s.bg_color = Color(V2_CARD, 0.0)
	s.set_corner_radius_all(8)
	s.set_border_width_all(1)
	s.border_color = V2_BORDER
	s.content_margin_left = 4.0
	s.content_margin_right = 4.0
	s.content_margin_top = 4.0
	s.content_margin_bottom = 4.0
	b.add_theme_stylebox_override("normal", s)
	var sh := s.duplicate() as StyleBoxFlat
	sh.bg_color = Color(V2_DANGER, 0.12)
	b.add_theme_stylebox_override("hover", sh)
	b.add_theme_stylebox_override("pressed", sh)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = "关闭（Esc）"
	return b


static func mk_label(text: String, font_size := 18, color: Color = V2_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.focus_mode = Control.FOCUS_NONE
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func mk_panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", panel_style())
	p.focus_mode = Control.FOCUS_NONE
	return p


## 状态条：背景+填充+数值+低位文字。颜色变化不是唯一提醒（附文字）。
class BarControl:
	extends Control
	var value: float = 100.0
	var max_value: float = 100.0
	var fill_color: Color = Palette.BUILD_OK
	var low_text: String = ""

	func _init(p_max: float = 100.0, p_color: Color = Palette.BUILD_OK, p_low: String = "") -> void:
		max_value = p_max
		fill_color = p_color
		low_text = p_low
		custom_minimum_size = Vector2(160, 22)

	func set_value(v: float) -> void:
		value = v
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0, 0, 0, 0.25))
		var frac := clampf(value / max_value, 0.0, 1.0)
		var fill := Rect2(Vector2.ZERO, Vector2(size.x * frac, size.y))
		var c := fill_color
		if value <= 25.0:
			c = Palette.BUILD_DENY
		draw_rect(fill, c)
		var text := str(ceili(value))
		draw_string(ThemeDB.fallback_font, Vector2(6, size.y - 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
		if value <= 25.0 and not low_text.is_empty():
			draw_string(ThemeDB.fallback_font, Vector2(size.x - 44, size.y - 6), low_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Palette.BUILD_DENY)


## 40×40 物品图标：正式素材走 TextureRect（素材包 apply_icon），占位走代码绘制。
class PlaceholderIcon:
	extends Control
	var asset_id: String = ""
	var _tex_rect: TextureRect = null

	func _init(p_id: String = "") -> void:
		asset_id = p_id
		custom_minimum_size = Vector2(40, 40)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if Data.is_generated_art(p_id) and Data.art_library != null:
			_tex_rect = TextureRect.new()
			Data.art_library.apply_icon(_tex_rect, p_id)
			_tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(_tex_rect)

	func _draw() -> void:
		if _tex_rect != null:
			return
		var c := Vector2(20, 20)
		match asset_id:
			"icon_axe":
				draw_line(Vector2(8, 32), Vector2(28, 10), Palette.WOOD, 4.0)
				draw_rect(Rect2(18, 4, 16, 12), Palette.STONE)
			"icon_wood":
				draw_rect(Rect2(8, 14, 24, 8), Palette.WOOD)
				draw_rect(Rect2(10, 24, 20, 8), Palette.WOOD.darkened(0.12))
			"icon_stone":
				draw_circle(Vector2(15, 22), 7.0, Palette.STONE)
				draw_circle(Vector2(25, 18), 8.0, Palette.STONE.darkened(0.08))
			"icon_fiber":
				for i: int in range(5):
					var x := 12.0 + float(i) * 4.0
					draw_line(Vector2(x, 34), Vector2(x - 3 + float(i) * 1.5, 8), Palette.FIBER, 2.5)
			"icon_rope":
				draw_arc(Vector2(20, 20), 9.0, 0, TAU, 24, Palette.ROPE, 5.0)
				draw_line(Vector2(26, 24), Vector2(32, 32), Palette.ROPE, 4.0)
			"icon_berry":
				for p: Vector2 in [Vector2(15, 22), Vector2(23, 18), Vector2(19, 27)]:
					draw_circle(p, 4.5, Palette.BERRY_RED)
				draw_rect(Rect2(19, 8, 2, 8), Palette.FIBER)
			"icon_coconut":
				draw_circle(Vector2(20, 22), 10.0, Palette.COCONUT)
				for p: Vector2 in [Vector2(17, 20), Vector2(21, 19), Vector2(19, 23)]:
					draw_circle(p, 1.0, Color("#4A3A20"))
			_:
				draw_rect(Rect2(Vector2(8, 8), Vector2(24, 24)), Color.MAGENTA)


## 建筑缩略图：直接复用建筑图等比缩放（规格：不额外生成按钮缩略图）。
static func building_thumb(asset_id: String, thumb_size := Vector2(84, 84)) -> Control:
	if Data.is_generated_art(asset_id) and Data.art_library != null:
		var rect := TextureRect.new()
		rect.texture = Data.art_library.texture_for(asset_id)
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.custom_minimum_size = thumb_size
		rect.size = thumb_size
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return rect
	return PlaceholderIcon.new("icon_" + asset_id)


## 简化小地图 v0.3.1：按当前地形查询绘制，使用真实世界尺寸统一投影。
class Minimap:
	extends Control
	var terrain_tex: ImageTexture = null
	var world: Node = null

	func _init() -> void:
		custom_minimum_size = Vector2(160, 120)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		_build_terrain_texture()

	func _terrain_at(cell: Vector2i) -> int:
		if world != null:
			return world.call("_terrain_at", cell)
		return 2

	func _build_terrain_texture() -> void:
		var map_w: int = Data.map_cells.x
		var map_h: int = Data.map_cells.y
		var w := int(custom_minimum_size.x)
		var h := int(custom_minimum_size.y)
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for py: int in range(h):
			for px: int in range(w):
				var cell := Vector2i(int(float(px) / float(w) * float(map_w)), int(float(py) / float(h) * float(map_h)))
				var t := _terrain_at(cell)
				var col := Palette.WATER
				if t == 0:
					col = Palette.GRASS
				elif t == 1:
					col = Palette.SAND
				elif t == 3:
					col = Color("#6BC8E8")
				elif t == 4:
					col = Palette.STONE
				img.set_pixel(px, py, col)
		terrain_tex = ImageTexture.create_from_image(img)

	func _process(_d: float) -> void:
		queue_redraw()

	func world_to_map(p: Vector2) -> Vector2:
		var map_w: int = Data.map_cells.x
		var map_h: int = Data.map_cells.y
		return Vector2(p.x / float(Data.grid_px) / float(map_w) * custom_minimum_size.x,
				p.y / float(Data.grid_px) / float(map_h) * custom_minimum_size.y)

	func _draw() -> void:
		if terrain_tex != null:
			draw_texture_rect(terrain_tex, Rect2(Vector2.ZERO, custom_minimum_size), false)
		for b: State.BuildingRuntime in State.buildings:
			var p := world_to_map(Data.building_center_world(b.kind, b.origin))
			draw_circle(p, 3.0, Palette.UI_SELECT if not b.lit else Palette.FLAME)
		var me := world_to_map(State.player_position)
		draw_circle(me, 3.5, Color.WHITE)
		draw_arc(me, 5.0, 0, TAU, 16, Color(0, 0, 0, 0.6), 1.0)## 状态行（U05）：名称 + 条 + 数值，26px 高；低值文字警示与数值一致。
class StatusRow:
	extends Control
	var row_name: String = ""
	var fill_color: Color = V2_HEALTH
	var low_text: String = ""
	var bar: BarControl = null
	var name_label: Label = null
	var value_label: Label = null

	func _init(p_name: String, p_color: Color, p_low := "") -> void:
		row_name = p_name
		fill_color = p_color
		low_text = p_low
		custom_minimum_size = Vector2(240, 26)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_label = UIKit.mk_label(p_name, 16)
		name_label.position = Vector2(0, 2)
		name_label.custom_minimum_size = Vector2(56, 0)
		add_child(name_label)
		bar = BarControl.new(100.0, p_color, p_low)
		bar.position = Vector2(60, 3)
		bar.custom_minimum_size = Vector2(136, 20)
		add_child(bar)
		value_label = UIKit.mk_label("0", 16)
		value_label.position = Vector2(202, 2)
		value_label.custom_minimum_size = Vector2(38, 0)
		add_child(value_label)

	func set_value(v: float) -> void:
		bar.set_value(v)
		value_label.text = str(ceili(v))
		if v <= 25.0 and not low_text.is_empty():
			value_label.add_theme_color_override("font_color", UIKit.V2_DANGER)
		else:
			value_label.add_theme_color_override("font_color", UIKit.V2_TEXT)


## 成本芯片（U07）：图标 + “已有/需要”；缺项标红并给出文字缺口。
static func cost_chip(item_id: String, have: int, need: int) -> Control:
	var chip := HBoxContainer.new()
	chip.add_theme_constant_override("separation", 3)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon_scale := 24
	var icon: Control
	if Data.is_generated_art("icon_" + item_id) and Data.art_library != null:
		icon = TextureRect.new()
		Data.art_library.apply_icon(icon, "icon_" + item_id)
		icon.custom_minimum_size = Vector2(icon_scale, icon_scale)
		icon.size = Vector2(icon_scale, icon_scale)
	else:
		icon = PlaceholderIcon.new("icon_" + item_id)
	chip.add_child(icon)
	var missing := have < need
	var text := str(have) + "/" + str(need)
	var l := mk_label(text, 16, V2_DANGER if missing else V2_TEXT)
	if missing:
		l.text = text + " 缺" + str(need - have)
		chip.tooltip_text = Data.item_name(item_id) + "：还缺×" + str(need - have)
	else:
		chip.tooltip_text = Data.item_name(item_id) + "：已满足"
	chip.add_child(l)
	return chip
