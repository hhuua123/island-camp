extends CanvasLayer
## UIController v0.2：按 ui_layout_v2.json 重组 HUD 与面板。
## 只读 State 显示意图；提交仍走既有事务并二次校验。单层 Esc 路由不变。

const UIKitScript := preload("res://scripts/ui/ui_kit.gd")

# ---- v0.2 布局矩形（1280×720 设计空间，ui_layout_v2.json）----
const RECT_STATUS := Rect2(24, 24, 264, 124)
const RECT_QUEST := Rect2(24, 160, 264, 148)
const RECT_RESOURCE := Rect2(440, 24, 400, 52)
const RECT_TIME := Rect2(1076, 24, 180, 168)
const RECT_HELP := Rect2(24, 648, 240, 48)
const RECT_TOOLBAR := Rect2(288, 624, 704, 72)
const RECT_TOAST := Rect2(400, 548, 480, 60)
const RECT_CRAFT := Rect2(340, 160, 600, 400)
const RECT_INVENTORY := Rect2(320, 144, 640, 432)
const RECT_SELECT := Rect2(936, 208, 320, 400)
const RECT_CONFIRM := Rect2(936, 280, 320, 328)

var hud_root: Control
var modal_root: Control
var modal_dim: ColorRect

var status_panel: PanelContainer
var health_row: UIKit.StatusRow
var hunger_row: UIKit.StatusRow
var thirst_row: UIKit.StatusRow
var quest_panel: PanelContainer
var quest_title: Label
var quest_hint: Label
var quest_close: Button
var resource_caps: Dictionary = {}
var day_label: Label
var minimap: UIKit.Minimap
var help_label: Label
var toast_label: Label
var toast_tween: Tween

var toolbar_axe_status: Label
var toolbar_berry: Button
var toolbar_coconut: Button

var craft_panel: PanelContainer
var craft_rows: Array[Dictionary] = []
var inventory_panel: PanelContainer
var inv_rows: Dictionary = {}
var build_select_panel: PanelContainer
var build_select_cards: Dictionary = {}
var confirm_panel: PanelContainer
var confirm_costs: HBoxContainer
var confirm_status: Label
var build_confirm_btn: Button
var confirm_mouse_bound := false

var interaction_card: PanelContainer
var interaction_body: VBoxContainer
var pause_card: PanelContainer
var death_card: PanelContainer
var result_card: PanelContainer
var confirm_card: PanelContainer
var confirm_label: Label
var confirm_action: String = ""
var sleep_dim: ColorRect
var sleep_label: Label

var open_panel: String = ""
var guidance_dismissed := false


func _ready() -> void:
	layer = 10
	State.ui = self
	State.world.interaction.building_card_requested.connect(_open_building_card)
	_build_hud()
	_build_craft_panel()
	_build_inventory_panel()
	_build_select_drawer()
	_build_confirm_card()
	_build_modal_cards()
	_connect_signals()
	_refresh_all()


# ================= HUD =================

func _build_hud() -> void:
	hud_root = Control.new()
	hud_root.name = "HUDRoot"
	hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud_root)

	# 状态卡（三条具名状态行）
	status_panel = _mk_card(RECT_STATUS)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 8)
	status_panel.add_child(sv)
	health_row = UIKit.StatusRow.new("生命", UIKit.V2_HEALTH)
	health_row.position = Vector2(0, 15)
	hunger_row = UIKit.StatusRow.new("饱食", UIKit.V2_HUNGER, "饥饿")
	hunger_row.position = Vector2(0, 49)
	thirst_row = UIKit.StatusRow.new("饮水", UIKit.V2_THIRST, "口渴")
	thirst_row.position = Vector2(0, 83)
	sv.add_child(health_row)
	sv.add_child(hunger_row)
	sv.add_child(thirst_row)
	hud_root.add_child(status_panel)

	# 当前任务卡（标题 + 提示 + 引导关闭入口）
	quest_panel = _mk_card(Rect2(RECT_QUEST.position, Vector2(RECT_QUEST.size.x, 148)))
	var qv := VBoxContainer.new()
	qv.add_theme_constant_override("separation", 4)
	quest_panel.add_child(qv)
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 4)
	quest_title = UIKit.mk_label("任务", 20, UIKit.V2_TITLE)
	title_row.add_child(quest_title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_child(spacer)
	quest_close = UIKit.mk_close_button()
	quest_close.tooltip_text = "收起操作提示"
	quest_close.pressed.connect(func() -> void:
		guidance_dismissed = true
		_refresh_quest())
	title_row.add_child(quest_close)
	qv.add_child(title_row)
	quest_hint = UIKit.mk_label("", 16, UIKit.V2_MUTED)
	quest_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quest_hint.custom_minimum_size = Vector2(232, 0)
	qv.add_child(quest_hint)
	hud_root.add_child(quest_panel)

	# 顶部材料条：四胶囊真正居中
	var rb := HBoxContainer.new()
	rb.add_theme_constant_override("separation", 8)
	rb.position = RECT_RESOURCE.position
	rb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for item_id: String in ["wood", "stone", "fiber", "rope"]:
		var cap := PanelContainer.new()
		cap.add_theme_stylebox_override("panel", UIKit.card_style())
		cap.custom_minimum_size = Vector2(94, 36)
		var h := HBoxContainer.new()
		h.name = "HBox"
		h.add_theme_constant_override("separation", 6)
		cap.add_child(h)
		var icon: Control = UIKit.PlaceholderIcon.new("icon_" + item_id)
		icon.custom_minimum_size = Vector2(28, 28)
		icon.size = Vector2(28, 28)
		h.add_child(icon)
		var l := UIKit.mk_label("0", 18)
		l.name = "Count"
		h.add_child(l)
		cap.tooltip_text = Data.item_name(item_id)
		rb.add_child(cap)
		resource_caps[item_id] = cap
	hud_root.add_child(rb)

	# 时间与小地图卡
	var tc := _mk_card(RECT_TIME)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 8)
	tc.add_child(tv)
	day_label = UIKit.mk_label("第1天 08:00", 20, UIKit.V2_TITLE)
	day_label.custom_minimum_size = Vector2(0, 28)
	tv.add_child(day_label)
	minimap = UIKit.Minimap.new()
	minimap.world = State.world
	tv.add_child(minimap)
	hud_root.add_child(tc)

	# 左下按键帮助（两行短帮助，无长教程）
	help_label = UIKit.mk_label("WASD 移动 · E 交互", 16, Color.WHITE)
	help_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	help_label.add_theme_constant_override("outline_size", 4)
	help_label.position = RECT_HELP.position
	hud_root.add_child(help_label)

	# 底部六项工具栏（名称/数量/快捷键分别布局）
	var tb := _mk_card(Rect2(RECT_TOOLBAR.position, Vector2(RECT_TOOLBAR.size.x, RECT_TOOLBAR.size.y - 8)))
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 6)
	tb.add_child(th)
	# ① 石斧只读徽章
	var axe_cap := PanelContainer.new()
	axe_cap.add_theme_stylebox_override("panel", UIKit.card_style())
	axe_cap.custom_minimum_size = Vector2(104, 56)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 2)
	axe_cap.add_child(av)
	av.add_child(UIKit.mk_label("石斧（—）", 15, UIKit.V2_MUTED))
	toolbar_axe_status = UIKit.mk_label("未持斧", 16)
	av.add_child(toolbar_axe_status)
	th.add_child(axe_cap)
	# ② ③ 浆果 / 椰子
	toolbar_berry = _mk_food_entry("浆果", "1", func() -> void: State.consume_food("berry"))
	toolbar_coconut = _mk_food_entry("椰子", "2", func() -> void: State.consume_food("coconut"))
	th.add_child(toolbar_berry)
	th.add_child(toolbar_coconut)
	# ④ ⑤ ⑥ 面板入口
	th.add_child(_mk_panel_entry("制作", "C", func() -> void: _toggle_panel("craft")))
	th.add_child(_mk_panel_entry("建造", "B", func() -> void: _toggle_panel("build_select")))
	th.add_child(_mk_panel_entry("背包", "Tab", func() -> void: _toggle_panel("inventory")))
	hud_root.add_child(tb)

	# 短反馈消息区
	toast_label = UIKit.mk_label("", 18, Color.WHITE)
	toast_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	toast_label.add_theme_constant_override("outline_size", 4)
	toast_label.position = RECT_TOAST.position
	toast_label.custom_minimum_size = Vector2(RECT_TOAST.size.x, 0)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_label.modulate.a = 0.0
	hud_root.add_child(toast_label)


func _mk_card(rect: Rect2) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIKit.panel_style())
	p.position = rect.position
	p.custom_minimum_size = rect.size
	p.focus_mode = Control.FOCUS_NONE
	return p


func _mk_food_entry(food_name: String, key: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(112, 56)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_press)
	var fill := UIKit.V2_CARD
	var s := UIKit.button_style(fill, fill.lightened(0.06), fill.darkened(0.06))
	b.add_theme_stylebox_override("normal", s)
	b.add_theme_stylebox_override("hover", s)
	b.add_theme_stylebox_override("pressed", s)
	b.add_theme_stylebox_override("disabled", UIKit.button_style(UIKit.V2_DISABLED_FILL, UIKit.V2_DISABLED_FILL, UIKit.V2_DISABLED_FILL))
	var v := VBoxContainer.new()
	v.name = "VBox"
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	top.add_child(UIKit.mk_label(food_name, 16))
	var key_l := UIKit.mk_label(key, 14, UIKit.V2_MUTED)
	top.add_child(key_l)
	var count := UIKit.mk_label("×0", 16)
	count.name = "Count"
	v.add_child(count)
	var reason := UIKit.mk_label("", 14, UIKit.V2_DISABLED_TEXT)
	reason.name = "Reason"
	v.add_child(reason)
	return b


func _mk_panel_entry(entry_name: String, key: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(112, 56)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_press)
	var fill := UIKit.V2_CARD
	var s := UIKit.button_style(fill, fill.lightened(0.06), fill.darkened(0.06))
	b.add_theme_stylebox_override("normal", s)
	b.add_theme_stylebox_override("hover", s)
	b.add_theme_stylebox_override("pressed", s)
	b.add_theme_stylebox_override("disabled", UIKit.button_style(UIKit.V2_DISABLED_FILL, UIKit.V2_DISABLED_FILL, UIKit.V2_DISABLED_FILL))
	var v := VBoxContainer.new()
	v.name = "VBox"
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	top.add_child(UIKit.mk_label(entry_name, 16))
	top.add_child(UIKit.mk_label(key, 14, UIKit.V2_MUTED))
	var hint := UIKit.mk_label("打开面板", 14, UIKit.V2_DISABLED_TEXT)
	hint.name = "Hint"
	v.add_child(hint)
	return b


# ================= 制作弹窗 =================

func _build_craft_panel() -> void:
	modal_root = Control.new()
	modal_root.name = "ModalRoot"
	modal_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(modal_root)
	modal_dim = ColorRect.new()
	modal_dim.color = Color(0, 0, 0, 0.35)
	modal_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	modal_dim.visible = false
	modal_root.add_child(modal_dim)

	craft_panel = _mk_modal(RECT_CRAFT, "制作", "Esc/C")
	var body := craft_panel.get_node("Body") as VBoxContainer
	var footer := UIKit.mk_label("材料芯片为 已有/需要；石斧为永久工具", 15, UIKit.V2_MUTED)
	footer.name = "Footer"
	body.add_child(footer)
	for r: Data.RecipeDef in Data.recipes:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UIKit.card_style())
		card.custom_minimum_size = Vector2(568, 118)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)
		var icon: Control = UIKit.PlaceholderIcon.new("icon_axe" if r.id == "craft_axe" else "icon_rope")
		icon.custom_minimum_size = Vector2(40, 40)
		icon.size = Vector2(40, 40)
		row.add_child(icon)
		var name_col := VBoxContainer.new()
		name_col.add_theme_constant_override("separation", 2)
		row.add_child(name_col)
		name_col.add_child(UIKit.mk_label(r.name, 18, UIKit.V2_TITLE))
		var use_line := UIKit.mk_label("永久工具，解锁全部建筑" if r.id == "craft_axe" else "木屋材料，纤维2编一条", 15, UIKit.V2_MUTED)
		name_col.add_child(use_line)
		var reason_l := UIKit.mk_label("", 15, UIKit.V2_DANGER)
		reason_l.name = "Reason"
		reason_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		reason_l.custom_minimum_size = Vector2(210, 0)
		name_col.add_child(reason_l)
		var chips := HBoxContainer.new()
		chips.name = "Chips"
		chips.add_theme_constant_override("separation", 8)
		row.add_child(chips)
		var btn := UIKit.mk_button("制作", Vector2(120, 40), 18, true)
		btn.pressed.connect(func() -> void:
			State.craft(r.id)
			_refresh_craft_panel())
		row.add_child(btn)
		body.add_child(card)
		craft_rows.append({"recipe": r, "chips": chips, "btn": btn, "reason": reason_l})


# ================= 背包弹窗 =================

func _build_inventory_panel() -> void:
	inventory_panel = _mk_modal(RECT_INVENTORY, "背包", "Esc/Tab")
	var body := inventory_panel.get_node("Body") as VBoxContainer
	var footer := UIKit.mk_label("材料芯片为 已有/需要；食物可食用", 15, UIKit.V2_MUTED)
	body.add_child(footer)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	body.add_child(grid)
	for item_id: String in Data.item_order:
		var def: Data.ItemDef = Data.items[item_id]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UIKit.card_style())
		card.custom_minimum_size = Vector2(298, 88)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)
		var icon: Control = UIKit.PlaceholderIcon.new("icon_" + item_id)
		icon.custom_minimum_size = Vector2(40, 40)
		icon.size = Vector2(40, 40)
		row.add_child(icon)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		row.add_child(col)
		var info := UIKit.mk_label("", 17)
		info.name = "Info"
		col.add_child(info)
		var reason := UIKit.mk_label("", 14, UIKit.V2_DISABLED_TEXT)
		reason.name = "Reason"
		col.add_child(reason)
		var eat: Button = null
		if def.category == "food":
			eat = UIKit.mk_button("食用", Vector2(88, 40), 16, true)
			eat.pressed.connect(func() -> void:
				State.consume_food(item_id)
				_refresh_inventory_panel())
			row.add_child(eat)
		grid.add_child(card)
		inv_rows[item_id] = {"info": info, "reason": reason, "eat": eat}


# ================= 建造选择抽屉 =================

func _build_select_drawer() -> void:
	build_select_panel = _mk_modal(RECT_SELECT, "建造选择", "Esc/B")
	var body := build_select_panel.get_node("Body") as VBoxContainer
	for kind_id: String in Data.building_order:
		var def: Data.BuildingDef = Data.buildings[kind_id]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UIKit.card_style())
		card.custom_minimum_size = Vector2(296, 150)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)
		var thumb := UIKit.building_thumb(def.asset_id, Vector2(56, 56))
		row.add_child(thumb)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 3)
		row.add_child(col)
		col.add_child(UIKit.mk_label(def.name, 17, UIKit.V2_TITLE))
		var use_line := UIKit.mk_label("夜间氛围与休息条件" if kind_id == "campfire" else "休息到次日（需篝火在附近）", 14, UIKit.V2_MUTED)
		use_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		use_line.custom_minimum_size = Vector2(150, 0)
		col.add_child(use_line)
		var chips := HBoxContainer.new()
		chips.name = "Chips"
		chips.add_theme_constant_override("separation", 6)
		col.add_child(chips)
		var status_l := UIKit.mk_label("", 14)
		status_l.name = "Status"
		status_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		status_l.custom_minimum_size = Vector2(150, 0)
		col.add_child(status_l)
		var choose := UIKit.mk_button("选择放置", Vector2(102, 40), 16, true)
		choose.name = "Action"
		choose.pressed.connect(func() -> void: _enter_building_mode(kind_id))
		row.add_child(choose)
		body.add_child(card)
		build_select_cards[kind_id] = {"card": card, "chips": chips, "status": status_l, "btn": choose, "label": choose}


# ================= 建造确认卡（BUILDING 态） =================

func _build_confirm_card() -> void:
	confirm_panel = _mk_modal(RECT_CONFIRM, "建造确认", "Esc/右键")
	confirm_panel.visible = false
	var body := confirm_panel.get_node("Body") as VBoxContainer
	confirm_costs = HBoxContainer.new()
	confirm_costs.add_theme_constant_override("separation", 8)
	body.add_child(confirm_costs)
	confirm_status = UIKit.mk_label("", 16)
	confirm_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirm_status.custom_minimum_size = Vector2(296, 0)
	body.add_child(confirm_status)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	body.add_child(hb)
	build_confirm_btn = UIKit.mk_button("确认建造", Vector2(136, 40), 18, true)
	build_confirm_btn.disabled = true
	build_confirm_btn.pressed.connect(func() -> void: _confirm_build())
	var cancel := UIKit.mk_button("取消", Vector2(96, 40), 18)
	cancel.pressed.connect(func() -> void: _cancel_build())
	hb.add_child(build_confirm_btn)
	hb.add_child(cancel)
	var close_entry := UIKit.mk_label("提示：鼠标移入本卡时保留最后的世界预览格", 14, UIKit.V2_MUTED)
	close_entry.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(close_entry)


# ================= 模态卡 =================

func _build_modal_cards() -> void:
	pause_card = _mk_modal(Rect2(560, 240, 360, 280), "暂停", "Esc")
	var pv: VBoxContainer = pause_card.get_node("Body")
	var resume := UIKit.mk_button("继续游戏", Vector2(0, 0), 18, true)
	resume.pressed.connect(func() -> void: _close_panel())
	var restart := UIKit.mk_button("重新开始", Vector2(0, 0), 18)
	restart.pressed.connect(func() -> void: _request_restart())
	var title_btn := UIKit.mk_button("返回标题", Vector2(0, 0), 18)
	title_btn.pressed.connect(_back_to_title)
	pv.add_child(resume)
	pv.add_child(restart)
	pv.add_child(title_btn)
	var vol_row := HBoxContainer.new()
	vol_row.add_theme_constant_override("separation", 8)
	pv.add_child(vol_row)
	vol_row.add_child(UIKit.mk_label("音量", 16))
	var vol_slider := HSlider.new()
	vol_slider.min_value = 0.0
	vol_slider.max_value = 1.0
	vol_slider.step = 0.05
	vol_slider.value = State.sfx.call("get_volume")
	vol_slider.custom_minimum_size = Vector2(200, 24)
	vol_slider.focus_mode = Control.FOCUS_NONE
	vol_slider.value_changed.connect(func(v: float) -> void: State.sfx.call("set_volume", v))
	vol_row.add_child(vol_slider)

	interaction_card = _mk_modal(Rect2(430, 200, 420, 320), "交互", "Esc")
	interaction_body = VBoxContainer.new()
	interaction_body.name = "Content"
	interaction_body.add_theme_constant_override("separation", 10)
	interaction_card.get_node("Body").add_child(interaction_body)

	confirm_card = _mk_modal(Rect2(450, 260, 380, 200), "确认", "Esc")
	confirm_label = UIKit.mk_label("", 16)
	confirm_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirm_label.custom_minimum_size = Vector2(340, 0)
	confirm_card.get_node("Body").add_child(confirm_label)
	var chb := HBoxContainer.new()
	chb.add_theme_constant_override("separation", 10)
	var yes := UIKit.mk_button("确认", Vector2(96, 40), 18, true)
	yes.pressed.connect(func() -> void: _confirm_yes())
	var no := UIKit.mk_button("取消", Vector2(96, 40), 18)
	no.pressed.connect(func() -> void: _close_confirm())
	chb.add_child(yes)
	chb.add_child(no)
	confirm_card.get_node("Body").add_child(chb)

	death_card = _mk_modal(Rect2(450, 200, 380, 300), "你倒下了", "—")
	var dv: VBoxContainer = death_card.get_node("Body")
	dv.add_child(UIKit.mk_label("生命耗尽。营地还需要你。", 16))
	var safe_btn := UIKit.mk_button("读取安全进度", Vector2(0, 0), 18, true)
	safe_btn.pressed.connect(_load_safe)
	var dead_restart := UIKit.mk_button("重新开始", Vector2(0, 0), 18)
	dead_restart.pressed.connect(func() -> void: _request_restart())
	var dead_title := UIKit.mk_button("返回标题", Vector2(0, 0), 18)
	dead_title.pressed.connect(_back_to_title)
	dv.add_child(safe_btn)
	dv.add_child(dead_restart)
	dv.add_child(dead_title)

	result_card = _mk_modal(Rect2(430, 180, 420, 340), "你的第一座营地建好了", "—")
	var rv: VBoxContainer = result_card.get_node("Body")
	var result_info := UIKit.mk_label("", 16)
	result_info.name = "Info"
	result_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_info.custom_minimum_size = Vector2(380, 0)
	rv.add_child(result_info)
	var cont := UIKit.mk_button("继续探索", Vector2(0, 0), 18, true)
	cont.pressed.connect(func() -> void: _finish_result())
	var result_restart := UIKit.mk_button("重新开始", Vector2(0, 0), 18)
	result_restart.pressed.connect(func() -> void: _request_restart())
	rv.add_child(cont)
	rv.add_child(result_restart)

	sleep_dim = ColorRect.new()
	sleep_dim.color = Color(0, 0, 0, 0.0)
	sleep_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	sleep_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	sleep_dim.visible = false
	add_child(sleep_dim)
	sleep_label = UIKit.mk_label("夜幕落下……", 20, Color(1, 1, 1))
	sleep_label.set_anchors_preset(Control.PRESET_CENTER)
	sleep_label.modulate.a = 0.0
	add_child(sleep_label)


func _mk_modal(rect: Rect2, title_text: String, esc_hint: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIKit.panel_style())
	p.position = rect.position
	p.custom_minimum_size = rect.size
	p.focus_mode = Control.FOCUS_NONE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.name = "Body"
	p.add_child(v)
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 6)
	v.add_child(title_row)
	title_row.add_child(UIKit.mk_label(title_text, 22, UIKit.V2_TITLE))
	if not esc_hint.is_empty():
		title_row.add_child(UIKit.mk_label("（" + esc_hint + "）", 14, UIKit.V2_MUTED))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_child(spacer)
	var close := UIKit.mk_close_button()
	close.pressed.connect(func() -> void: _panel_close_pressed(p))
	title_row.add_child(close)
	p.visible = false
	modal_root.add_child(p)
	return p


func _panel_close_pressed(p: PanelContainer) -> void:
	# 关闭按钮走现有关闭/取消路径，不直接改模式
	if p == confirm_card:
		_close_confirm()
	elif p == interaction_card:
		_close_panel()
	elif p == pause_card:
		_close_panel()
	elif p == death_card:
		pass  # 死亡卡按既有按钮操作
	elif p == result_card:
		_finish_result()
	else:
		_close_panel()


# ================= 信号刷新 =================

func _connect_signals() -> void:
	State.inventory_changed.connect(_refresh_inventory_ui)
	State.stats_changed.connect(_refresh_stats)
	State.clock_changed.connect(_refresh_clock)
	State.quest_changed.connect(_refresh_quest)
	State.message.connect(_on_message)
	State.toast.connect(_show_toast)
	State.died.connect(_on_died)
	State.buildings_changed.connect(func() -> void:
		_refresh_quest()
		_refresh_build_select())
	State.mode_changed.connect(_on_mode_changed)


func _refresh_all() -> void:
	_refresh_inventory_ui()
	_refresh_stats()
	_refresh_clock()
	_refresh_quest()
	_refresh_build_select()


func _refresh_stats() -> void:
	health_row.set_value(State.health)
	hunger_row.set_value(State.hunger)
	thirst_row.set_value(State.thirst)
	toolbar_axe_status.text = "持有石斧" if State.has_axe else "未持斧"
	toolbar_axe_status.add_theme_color_override("font_color", UIKit.V2_TEXT if State.has_axe else UIKit.V2_DISABLED_TEXT)


func _refresh_inventory_ui() -> void:
	for item_id: String in resource_caps:
		var cap: PanelContainer = resource_caps[item_id]
		var l: Label = cap.get_node("HBox/Count")
		l.text = str(State.inventory.get(item_id, 0))
	# 工具栏食物：与背包同一条件来源（can_consume_food）
	_refresh_food_entry(toolbar_berry, "berry")
	_refresh_food_entry(toolbar_coconut, "coconut")
	_refresh_craft_panel()
	_refresh_inventory_panel()
	if State.mode == State.Mode.BUILDING:
		_refresh_confirm_card()


func _refresh_food_entry(b: Button, item_id: String) -> void:
	var count: int = State.inventory.get(item_id, 0)
	var check: Dictionary = State.can_consume_food(item_id)
	var count_l: Label = b.get_node("VBox/Count")
	count_l.text = "×" + str(count)
	var reason_l: Label = b.get_node("VBox/Reason")
	b.disabled = not check["ok"]
	reason_l.text = str(check["reason"]) if not check["ok"] else ("按" + ("1" if item_id == "berry" else "2") + "食用")
	b.tooltip_text = str(check["reason"]) if not check["ok"] else Data.item_name(item_id)


func _refresh_clock() -> void:
	var hh := int(State.minute_of_day) / 60
	var mm := int(State.minute_of_day) % 60
	day_label.text = "第%d天 %02d:%02d" % [State.day, hh, mm]


func _refresh_quest() -> void:
	var q: Dictionary = State.current_quest()
	quest_title.text = str(q["title"])
	var lines: Array = q["lines"]
	var text := ""
	for i: int in range(lines.size()):
		text += str(lines[i]) + ("\n" if i < lines.size() - 1 else "")
	if guidance_dismissed and not text.is_empty():
		# 收起新手操作说明，保留任务标题与材料行
		var kept: Array[String] = []
		for ln: String in text.split("\n"):
			if not ln.begins_with("按 ") and not ln.contains("打开制作") and not ln.contains("打开建造"):
				kept.append(ln)
		text = "\n".join(kept)
	quest_hint.text = text
	# 卡高按状态调整（64完成 / 88收起 / 148默认）
	var h := 148
	if State.completed:
		h = 64
	elif guidance_dismissed:
		h = 88
	quest_panel.custom_minimum_size = Vector2(RECT_QUEST.size.x, h)
	quest_panel.size = Vector2(RECT_QUEST.size.x, h)
	quest_close.visible = not State.completed


func _refresh_craft_panel() -> void:
	for row: Dictionary in craft_rows:
		var r: Data.RecipeDef = row["recipe"]
		var chips: HBoxContainer = row["chips"]
		var btn: Button = row["btn"]
		var reason_l: Label = row["reason"]
		for c: Node in chips.get_children():
			c.queue_free()
		for item_id: String in r.cost:
			chips.add_child(UIKit.cost_chip(item_id, State.inventory.get(item_id, 0), r.cost[item_id]))
		var check: Dictionary = State.crafting_service.can_craft(r)
		if r.id == "craft_axe" and State.has_axe:
			btn.text = "已拥有"
			btn.disabled = true
			reason_l.text = "永久工具"
			reason_l.add_theme_color_override("font_color", UIKit.V2_MUTED)
		elif not check["ok"] and str(check["reason"]).begins_with("需要"):
			btn.text = "未解锁"
			btn.disabled = true
			reason_l.text = str(check["reason"])
			reason_l.add_theme_color_override("font_color", UIKit.V2_DANGER)
		elif not check["ok"]:
			btn.text = "制作"
			btn.disabled = true
			reason_l.text = str(check["reason"])
			reason_l.add_theme_color_override("font_color", UIKit.V2_DANGER)
		else:
			btn.text = "制作"
			btn.disabled = false
			reason_l.text = "材料已齐，可制作"
			reason_l.add_theme_color_override("font_color", UIKit.V2_MUTED)


func _refresh_inventory_panel() -> void:
	for item_id: String in inv_rows:
		var entry: Dictionary = inv_rows[item_id]
		var def: Data.ItemDef = Data.items[item_id]
		var info: Label = entry["info"]
		var reason: Label = entry["reason"]
		var eat: Button = entry["eat"]
		var count: int = State.inventory.get(item_id, 0)
		info.text = def.name + " ×" + str(count)
		if def.category == "food":
			var check: Dictionary = State.can_consume_food(item_id)
			var effect := "（饱食+" + str(def.effect_hunger) + (" 饮水+" + str(def.effect_thirst) if def.effect_thirst > 0 else "") + "）"
			eat.disabled = not check["ok"]
			eat.text = "食用" if check["ok"] else "暂无"
			reason.text = "" if check["ok"] else str(check["reason"])
			reason.add_theme_color_override("font_color", UIKit.V2_DANGER if not check["ok"] else UIKit.V2_MUTED)
			info.text = def.name + " ×" + str(count) + "　" + effect
		else:
			info.text = def.name + " ×" + str(count)
			reason.text = "材料"
			reason.add_theme_color_override("font_color", UIKit.V2_MUTED)


func _refresh_build_select() -> void:
	for kind_id: String in build_select_cards:
		var def: Data.BuildingDef = Data.buildings[kind_id]
		var entry: Dictionary = build_select_cards[kind_id]
		var chips: HBoxContainer = entry["chips"]
		var status_l: Label = entry["status"]
		var btn: Button = entry["btn"]
		for c: Node in chips.get_children():
			c.queue_free()
		for item_id: String in def.cost:
			chips.add_child(UIKit.cost_chip(item_id, State.inventory.get(item_id, 0), def.cost[item_id]))
		if State.building_count(kind_id) >= def.max_count:
			status_l.text = "已建造（各限一座）"
			btn.text = "已建造"
			btn.disabled = true
		elif kind_id == "hut" and State.building_count("campfire") == 0:
			status_l.text = "请先建造篝火"
			btn.text = "未解锁"
			btn.disabled = true
		elif not State.has_axe:
			status_l.text = "需要先制作石斧"
			btn.text = "未解锁"
			btn.disabled = true
		elif not State.inventory_service.has_all(def.cost):
			status_l.text = "材料不足（可先查看位置）"
			btn.text = "查看位置"
			btn.disabled = false
		else:
			status_l.text = "可以建造"
			btn.text = "选择放置"
			btn.disabled = false
		status_l.add_theme_color_override("font_color", UIKit.V2_TEXT if not btn.disabled else UIKit.V2_MUTED)


func _on_message(text: String, kind: String) -> void:
	if kind == "warn" or kind == "error":
		State.sfx.play("fail")
	_show_toast(text)


func _show_toast(text: String) -> void:
	toast_label.text = text
	if toast_tween != null and toast_tween.is_valid():
		toast_tween.kill()
	toast_label.modulate.a = 1.0
	toast_tween = toast_label.create_tween()
	toast_tween.tween_interval(1.6)
	toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.5)


func _process(_delta: float) -> void:
	_refresh_hint()
	if State.mode == State.Mode.BUILDING:
		_refresh_confirm_card()


func _refresh_hint() -> void:
	var line := "WASD 移动 · E 交互"
	if State.mode == State.Mode.BUILDING:
		line = "WASD 移动 · 右键 / Esc 取消"
	elif State.mode == State.Mode.MODAL:
		line = "Esc 关闭当前界面"
	elif State.mode == State.Mode.SLEEPING:
		line = "休息中……"
	help_label.text = line


# ================= 面板管理 =================

func _toggle_panel(name: String) -> void:
	if open_panel == name:
		_close_panel()
		return
	if State.mode == State.Mode.BUILDING or State.mode == State.Mode.SLEEPING or State.mode == State.Mode.DEAD or State.mode == State.Mode.RESULT:
		return
	_close_panel()
	match name:
		"craft":
			craft_panel.visible = true
			_refresh_craft_panel()
		"inventory":
			inventory_panel.visible = true
			_refresh_inventory_panel()
		"build_select":
			build_select_panel.visible = true
			_refresh_build_select()
		"interaction":
			interaction_card.visible = true
	open_panel = name
	modal_dim.visible = true
	State.set_mode(State.Mode.MODAL)


func _close_panel() -> void:
	if open_panel.is_empty():
		return
	match open_panel:
		"craft":
			craft_panel.visible = false
		"inventory":
			inventory_panel.visible = false
		"build_select":
			build_select_panel.visible = false
		"interaction":
			interaction_card.visible = false
			_clear_interaction_body()
		"pause":
			pause_card.visible = false
	open_panel = ""
	modal_dim.visible = false
	if State.mode == State.Mode.MODAL:
		State.set_mode(State.Mode.PLAYING)


func _clear_interaction_body() -> void:
	# 只清理内容区；标题栏与关闭按钮由 _mk_modal 持有，不受影响
	for c: Node in interaction_body.get_children():
		c.queue_free()


func _on_mode_changed(_m: int) -> void:
	pass


# ================= 建造流程 =================

func _enter_building_mode(kind_id: String) -> void:
	_close_panel()
	var world: Node = State.world
	State.set_mode(State.Mode.BUILDING)
	world.call("begin_preview", kind_id)
	if not confirm_mouse_bound:
		confirm_mouse_bound = true
		confirm_panel.mouse_entered.connect(func() -> void: (State.world as Node).call("set_mouse_over_ui", true))
		confirm_panel.mouse_exited.connect(func() -> void: (State.world as Node).call("set_mouse_over_ui", false))
	confirm_panel.visible = true
	_show_toast("进入放置模式：移动查看位置，点击世界确认")


func _refresh_confirm_card() -> void:
	var kind_id := str((State.world as Node).get("preview_kind"))
	if kind_id.is_empty():
		return
	var def: Data.BuildingDef = Data.buildings[kind_id]
	for c: Node in confirm_costs.get_children():
		c.queue_free()
	for item_id: String in def.cost:
		confirm_costs.add_child(UIKit.cost_chip(item_id, State.inventory.get(item_id, 0), def.cost[item_id]))
	# 合法性状态与确认按钮同步（U04）
	var ok: bool = (State.world as Node).get("preview_ok")
	var reason: String = (State.world as Node).get("preview_reason")
	if ok:
		confirm_status.text = "✔ 可以建造"
		confirm_status.add_theme_color_override("font_color", UIKit.V2_HEALTH)
		build_confirm_btn.disabled = false
	else:
		var shown := reason if not reason.is_empty() else "移动鼠标选择位置"
		confirm_status.text = "✘ " + shown
		confirm_status.add_theme_color_override("font_color", UIKit.V2_DANGER)
		build_confirm_btn.disabled = true


func _confirm_build() -> void:
	if State.mode != State.Mode.BUILDING:
		return
	var world: Node = State.world
	var ok: bool = world.call("confirm_current_preview")
	if ok:
		_cancel_build(true)
	else:
		_show_toast("放置失败，请查看原因")


func _cancel_build(silent := false) -> void:
	var world: Node = State.world
	world.call("begin_preview", "")
	confirm_panel.visible = false
	State.set_mode(State.Mode.PLAYING)
	if not silent:
		_show_toast("已退出放置")


# ================= 建筑交互卡 =================

func _open_building_card(instance_id: String) -> void:
	if State.mode != State.Mode.PLAYING:
		return
	var b: State.BuildingRuntime = State.building_by_id(instance_id)
	if b == null:
		return
	_toggle_panel("interaction")
	if open_panel != "interaction":
		return
	interaction_card.visible = true
	_clear_interaction_body()
	match b.kind:
		"campfire":
			_fill_campfire_card(b)
		"hut":
			_fill_hut_card(b)


func _fill_campfire_card(b: State.BuildingRuntime) -> void:
	interaction_body.add_child(UIKit.mk_label("篝火", 20, UIKit.V2_TITLE))
	interaction_body.add_child(UIKit.mk_label("已点燃" if b.lit else "未点燃", 16))
	if not b.lit:
		var ignite := UIKit.mk_button("点燃篝火", Vector2(0, 0), 18, true)
		ignite.pressed.connect(func() -> void:
			State.ignite(b.instance_id)
			_close_panel())
		interaction_body.add_child(ignite)
	_add_dismantle_button(b)
	var close := UIKit.mk_button("关闭（Esc）", Vector2(0, 0), 16)
	close.pressed.connect(func() -> void: _close_panel())
	interaction_body.add_child(close)


func _fill_hut_card(b: State.BuildingRuntime) -> void:
	interaction_body.add_child(UIKit.mk_label("简易木屋", 20, UIKit.V2_TITLE))
	var missing := _sleep_missing(b)
	var cond := UIKit.mk_label("", 15)
	cond.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cond.custom_minimum_size = Vector2(360, 0)
	if missing.is_empty():
		cond.text = "休息条件全部满足。"
		cond.add_theme_color_override("font_color", UIKit.V2_HEALTH)
	else:
		cond.text = "尚缺：" + "；".join(missing)
		cond.add_theme_color_override("font_color", UIKit.V2_DANGER)
	interaction_body.add_child(cond)
	var rest := UIKit.mk_button("休息到次日", Vector2(0, 0), 18, true)
	rest.disabled = not missing.is_empty()
	rest.pressed.connect(func() -> void:
		_close_panel()
		_begin_sleep(b))
	interaction_body.add_child(rest)
	_add_dismantle_button(b)
	var close := UIKit.mk_button("关闭（Esc）", Vector2(0, 0), 16)
	close.pressed.connect(func() -> void: _close_panel())
	interaction_body.add_child(close)


func _sleep_missing(b: State.BuildingRuntime) -> Array[String]:
	var missing: Array[String] = []
	if State.health <= 0.0:
		missing.append("生命大于0")
	if State.hunger < float(Data.sleep_cfg.get("min_hunger", 20.0)):
		missing.append("饱食≥20")
	if State.thirst < float(Data.sleep_cfg.get("min_thirst", 25.0)):
		missing.append("饮水≥25")
	var fire_near := false
	for c: State.BuildingRuntime in State.buildings:
		if c.kind == "campfire" and c.lit:
			var dist := Data.building_center_world(c.kind, c.origin).distance_to(Data.building_center_world(b.kind, b.origin))
			if dist <= float(Data.sleep_cfg.get("campfire_center_max_distance_cells", 6) * Data.grid_px):
				fire_near = true
	if not fire_near:
		missing.append("384像素内有已点燃的篝火")
	return missing


func _add_dismantle_button(b: State.BuildingRuntime) -> void:
	var def: Data.BuildingDef = Data.buildings[b.kind]
	var parts: Array[String] = []
	for item_id: String in def.cost:
		parts.append(Data.item_name(item_id) + "×" + str(def.cost[item_id]))
	var btn := UIKit.mk_button("拆除并返还材料（" + " ".join(parts) + "）", Vector2(0, 0), 15)
	btn.pressed.connect(func() -> void:
		_close_panel()
		_request_dismantle(b.instance_id))
	interaction_body.add_child(btn)


func _request_dismantle(instance_id: String) -> void:
	_close_panel()
	confirm_label.text = "确认拆除？将全额返还该建筑原始成本。"
	confirm_action = "dismantle:" + instance_id
	confirm_card.visible = true
	modal_dim.visible = true
	open_panel = "confirm"
	State.set_mode(State.Mode.MODAL)


func _confirm_yes() -> void:
	if confirm_action.begins_with("dismantle:"):
		State.build_service.dismantle(confirm_action.substr("dismantle:".length()))
	elif confirm_action == "restart":
		_do_restart()
	_close_confirm()


func _close_confirm() -> void:
	confirm_card.visible = false
	confirm_action = ""
	if open_panel == "confirm":
		open_panel = ""
	modal_dim.visible = false
	if State.mode == State.Mode.MODAL:
		State.set_mode(State.Mode.PLAYING)


# ================= 睡眠 / 通关 / 死亡 =================

func _begin_sleep(b: State.BuildingRuntime) -> void:
	State.set_mode(State.Mode.SLEEPING)
	sleep_dim.visible = true
	sleep_label.modulate.a = 0.0
	var first_time := not State.completed
	var tween := create_tween()
	tween.tween_property(sleep_dim, "color:a", 1.0, 1.2)
	tween.tween_property(sleep_label, "modulate:a", 1.0, 0.3)
	tween.tween_interval(1.5)
	tween.tween_callback(func() -> void:
		State.sleep_to_next_day()
		if first_time:
			_show_result()
		else:
			var back := create_tween()
			sleep_label.modulate.a = 0.0
			back.tween_property(sleep_dim, "color:a", 0.0, 0.7)
			back.tween_callback(func() -> void:
				sleep_dim.visible = false
				State.set_mode(State.Mode.PLAYING)
				_show_toast("又是平静的一夜，第%d天开始了" % State.day)))


func _show_result() -> void:
	State.set_mode(State.Mode.RESULT)
	var info: Label = result_card.get_node("Body/Info")
	var built: Array[String] = []
	for b: State.BuildingRuntime in State.buildings:
		built.append(Data.buildings[b.kind].name + ("（燃烧中）" if b.lit else ""))
	var total := int(State.effective_seconds)
	info.text = "已建建筑：" + ("、".join(built) if not built.is_empty() else "无") + "\n本轮有效游玩：%d分%02d秒" % [total / 60, total % 60]
	result_card.visible = true
	modal_dim.visible = true
	open_panel = "result"
	sleep_label.modulate.a = 0.0
	var back := create_tween()
	back.tween_property(sleep_dim, "color:a", 0.0, 0.6)
	back.tween_callback(func() -> void: sleep_dim.visible = false)


func _finish_result() -> void:
	result_card.visible = false
	modal_dim.visible = false
	open_panel = ""
	State.set_mode(State.Mode.PLAYING)
	_show_toast("继续探索小岛吧")


func _on_died() -> void:
	_close_panel()
	death_card.visible = true
	modal_dim.visible = true
	open_panel = "death"


func _load_safe() -> void:
	var r: Dictionary = State.save_service.load_safe_slot()
	if r["ok"]:
		death_card.visible = false
		modal_dim.visible = false
		open_panel = ""
		_show_toast("已恢复安全进度")
	else:
		_show_toast(str(r["error"]))


# ================= 重新开始 / 标题 =================

func _request_restart() -> void:
	_close_panel()
	if death_card.visible:
		death_card.visible = false
	if result_card.visible:
		result_card.visible = false
	confirm_label.text = "重新开始会覆盖本轮进度，确认重新开始？"
	confirm_action = "restart"
	confirm_card.visible = true
	modal_dim.visible = true
	open_panel = "confirm"
	State.set_mode(State.Mode.MODAL)


func _do_restart() -> void:
	State.reset_for_new_game()
	State.save_service.start_new_run()
	(State.world as Node).call("reload_full")
	_close_all_cards()
	State.set_mode(State.Mode.PLAYING)
	_show_toast("新的一轮开始了")


func _close_all_cards() -> void:
	for c: Control in [craft_panel, inventory_panel, build_select_panel, interaction_card, pause_card, death_card, result_card, confirm_card]:
		c.visible = false
	confirm_panel.visible = false
	open_panel = ""
	modal_dim.visible = false


func _back_to_title() -> void:
	_close_all_cards()
	State.set_mode(State.Mode.PLAYING)
	var main: Node = get_tree().get_first_node_in_group("main_bridge")
	if main != null:
		main.call("show_title")


# ================= 输入路由 =================

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var action := ""
		if event.is_action("craft_panel"):
			action = "craft"
		elif event.is_action("build_panel"):
			action = "build_select"
		elif event.is_action("inventory_panel"):
			action = "inventory"
		elif event.is_action("eat_berry"):
			action = "berry"
		elif event.is_action("eat_coconut"):
			action = "coconut"
		elif event.is_action("ui_cancel"):
			action = "esc"
		if not action.is_empty():
			get_viewport().set_input_as_handled()
			_route_action(action, event)
	elif event is InputEventMouseButton and event.pressed:
		if State.mode == State.Mode.BUILDING:
			if event.button_index == MOUSE_BUTTON_LEFT:
				get_viewport().set_input_as_handled()
				_confirm_build_at_screen(event.position)
			elif event.is_action("cancel_action"):
				get_viewport().set_input_as_handled()
				_cancel_build()


func _route_action(action: String, _event: InputEvent) -> void:
	match action:
		"esc":
			_route_escape()
		"craft", "build_select", "inventory":
			if State.mode == State.Mode.MODAL and open_panel == action:
				_close_panel()
			elif State.mode == State.Mode.PLAYING:
				_toggle_panel(action)
		"berry":
			if State.mode == State.Mode.PLAYING:
				State.consume_food("berry")
		"coconut":
			if State.mode == State.Mode.PLAYING:
				State.consume_food("coconut")


func _route_escape() -> void:
	# Esc 一次只关一层，不重复触发暂停
	if State.mode == State.Mode.SLEEPING or State.mode == State.Mode.DEAD or State.mode == State.Mode.RESULT:
		return
	if open_panel == "confirm":
		_close_confirm()
		return
	if not open_panel.is_empty():
		_close_panel()
		return
	if State.mode == State.Mode.BUILDING:
		_cancel_build()
		return
	if State.mode == State.Mode.MODAL:
		_close_panel()
		return
	pause_card.visible = true
	modal_dim.visible = true
	open_panel = "pause"
	State.set_mode(State.Mode.MODAL)


func _confirm_build_at_screen(screen_pos: Vector2) -> void:
	## 世界点击确认：以点击事件坐标为准；与卡片确认共用校验。
	if State.mode != State.Mode.BUILDING:
		return
	var world: Node = State.world
	var world_pos: Vector2 = (world as Node2D).get_canvas_transform().affine_inverse() * screen_pos
	var cell := Data.world_to_cell(world_pos)
	var kind_id := str(world.get("preview_kind"))
	if kind_id.is_empty():
		return
	var check: Dictionary = State.build_service.validate_placement(kind_id, cell)
	if not check["ok"]:
		State.message.emit(str(check["reason"]), "warn")
		return
	if State.build_service.place(kind_id, cell):
		_cancel_build(true)
