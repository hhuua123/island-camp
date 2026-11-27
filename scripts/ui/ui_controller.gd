extends CanvasLayer
## UIController：读取状态、显示与发送意图；不直接改物资。
## Esc一次只关闭一层界面；UI点击不穿透；模态冻结世界（State.mode）。

const UIKitScript := preload("res://scripts/ui/ui_kit.gd")

var hud_root: Control
var modal_root: Control
var modal_dim: ColorRect

var status_panel: PanelContainer
var health_bar: UIKit.BarControl
var hunger_bar: UIKit.BarControl
var thirst_bar: UIKit.BarControl
var quest_panel: PanelContainer
var quest_title: Label
var quest_lines: Array[Label] = []
var resource_caps: Dictionary = {}   # item_id -> {icon, label}
var day_label: Label
var minimap: UIKit.Minimap
var action_axe: Button
var action_berry: Button
var action_coconut: Button
var hint_label: Label
var hint_close: Button
var toast_label: Label
var toast_tween: Tween

var build_card: PanelContainer
var build_card_title: Label
var build_card_status: Label
var build_card_costs: Label
var build_confirm_btn: Button

var craft_panel: PanelContainer
var craft_rows: Array[Dictionary] = []
var inventory_panel: PanelContainer
var inv_rows: Dictionary = {}
var build_select_panel: PanelContainer
var build_select_cards: Dictionary = {}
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

var open_panel: String = ""       # craft / inventory / build_select / interaction / pause / death / result / confirm
var guidance_dismissed := false


func _ready() -> void:
	layer = 10
	State.ui = self
	State.world.interaction.building_card_requested.connect(_open_building_card)
	_build_hud()
	_build_build_card()
	_build_panels()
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

	# 左上状态卡 (16,16) 256×112
	status_panel = UIKit.mk_panel()
	status_panel.position = Vector2(16, 16)
	status_panel.custom_minimum_size = Vector2(256, 112)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	status_panel.add_child(sv)
	sv.add_child(UIKit.mk_label("状态", 20, Palette.UI_TITLE))
	health_bar = UIKit.BarControl.new(100.0, Palette.BUILD_OK)
	hunger_bar = UIKit.BarControl.new(100.0, Palette.UI_SELECT, "饥饿")
	thirst_bar = UIKit.BarControl.new(100.0, Color("#5FB7D8"), "口渴")
	sv.add_child(health_bar)
	sv.add_child(hunger_bar)
	sv.add_child(thirst_bar)
	hud_root.add_child(status_panel)

	# 左侧任务卡 (16,140) 256×152
	quest_panel = UIKit.mk_panel()
	quest_panel.position = Vector2(16, 140)
	quest_panel.custom_minimum_size = Vector2(256, 152)
	var qv := VBoxContainer.new()
	qv.add_theme_constant_override("separation", 6)
	quest_panel.add_child(qv)
	quest_title = UIKit.mk_label("任务", 20, Palette.UI_TITLE)
	qv.add_child(quest_title)
	for i: int in range(2):
		var l := UIKit.mk_label("", 17)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(236, 0)
		quest_lines.append(l)
		qv.add_child(l)
	hud_root.add_child(quest_panel)

	# 顶部资源条：居中 y=16 高48
	var rb := HBoxContainer.new()
	rb.add_theme_constant_override("separation", 10)
	rb.position = Vector2(1280.0 / 2.0 - 250.0, 16)
	rb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for item_id: String in ["wood", "stone", "fiber", "rope"]:
		var cap := UIKit.mk_panel()
		var h := HBoxContainer.new()
		h.name = "HBox"
		h.add_theme_constant_override("separation", 6)
		cap.add_child(h)
		h.add_child(UIKit.PlaceholderIcon.new("icon_" + item_id))
		var l := UIKit.mk_label("0", 18)
		l.name = "Count"
		h.add_child(l)
		rb.add_child(cap)
		resource_caps[item_id] = cap
	hud_root.add_child(rb)

	# 右上时间与小地图：右边距16 宽192
	var tc := VBoxContainer.new()
	tc.position = Vector2(1280 - 16 - 192, 16)
	tc.add_theme_constant_override("separation", 8)
	day_label = UIKit.mk_label("第1天 08:00", 20, Palette.UI_TITLE)
	tc.add_child(day_label)
	minimap = UIKit.Minimap.new()
	tc.add_child(minimap)
	hud_root.add_child(tc)

	# 底部操作条：居中 底边距16 高64
	var ab := HBoxContainer.new()
	ab.add_theme_constant_override("separation", 10)
	ab.position = Vector2(1280.0 / 2.0 - 383.0, 720 - 16 - 64)
	action_axe = UIKit.mk_button("石斧", Vector2(96, 64), 16)
	action_axe.disabled = true
	action_berry = UIKit.mk_button("浆果(1)", Vector2(120, 64), 16)
	action_coconut = UIKit.mk_button("椰子(2)", Vector2(120, 64), 16)
	var craft_btn := UIKit.mk_button("制作(C)", Vector2(120, 64), 16)
	var build_btn := UIKit.mk_button("建造(B)", Vector2(120, 64), 16)
	var bag_btn := UIKit.mk_button("背包(Tab)", Vector2(140, 64), 16)
	action_berry.pressed.connect(func() -> void: State.consume_food("berry"))
	action_coconut.pressed.connect(func() -> void: State.consume_food("coconut"))
	craft_btn.pressed.connect(func() -> void: _toggle_panel("craft"))
	build_btn.pressed.connect(func() -> void: _toggle_panel("build_select"))
	bag_btn.pressed.connect(func() -> void: _toggle_panel("inventory"))
	ab.add_child(action_axe)
	ab.add_child(action_berry)
	ab.add_child(action_coconut)
	ab.add_child(craft_btn)
	ab.add_child(build_btn)
	ab.add_child(bag_btn)
	hud_root.add_child(ab)

	# 左下提示 (16,668) 最多两行
	var hb := HBoxContainer.new()
	hb.position = Vector2(16, 668)
	hb.add_theme_constant_override("separation", 4)
	hint_label = UIKit.mk_label("", 16, Color(1, 1, 1))
	hint_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	hint_label.add_theme_constant_override("outline_size", 4)
	hb.add_child(hint_label)
	hint_close = UIKit.mk_button("✕", Vector2(28, 24), 14)
	hint_close.pressed.connect(func() -> void: guidance_dismissed = true)
	hb.add_child(hint_close)
	hud_root.add_child(hb)

	# 短提示（不抢焦点）
	toast_label = UIKit.mk_label("", 18, Color(1, 1, 1))
	toast_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	toast_label.add_theme_constant_override("outline_size", 4)
	toast_label.position = Vector2(1280.0 / 2.0 - 140.0, 700 - 96)
	toast_label.modulate.a = 0.0
	hud_root.add_child(toast_label)


# ================= 建造卡（BUILDING时右下） =================

func _build_build_card() -> void:
	build_card = UIKit.mk_panel()
	build_card.position = Vector2(1280 - 16 - 264, 720 - 16 - 236)
	build_card.custom_minimum_size = Vector2(264, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	build_card.add_child(v)
	build_card_title = UIKit.mk_label("建造", 20, Palette.UI_TITLE)
	v.add_child(build_card_title)
	var thumb_row := HBoxContainer.new()
	thumb_row.add_theme_constant_override("separation", 8)
	thumb_row.add_child(UIKit.building_thumb("building_campfire", Vector2(76, 76)))
	thumb_row.add_child(UIKit.building_thumb("building_hut", Vector2(76, 76)))
	v.add_child(thumb_row)
	build_card_status = UIKit.mk_label("", 17)
	build_card_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(build_card_status)
	build_card_costs = UIKit.mk_label("", 16)
	build_card_costs.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(build_card_costs)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	var ok := UIKit.mk_button("确认建造", Vector2(124, 40), 18)
	ok.pressed.connect(func() -> void: _confirm_build())
	var cancel := UIKit.mk_button("取消", Vector2(92, 40), 18)
	cancel.pressed.connect(func() -> void: _cancel_build())
	hb.add_child(ok)
	hb.add_child(cancel)
	v.add_child(hb)
	build_card.mouse_entered.connect(func() -> void: (State.world as Node).call("set_mouse_over_ui", true))
	build_card.mouse_exited.connect(func() -> void: (State.world as Node).call("set_mouse_over_ui", false))
	build_card.visible = false
	add_child(build_card)


func _confirm_build() -> void:
	if State.mode != State.Mode.BUILDING:
		return
	var world: Node = State.world
	var ok: bool = world.call("confirm_current_preview")
	if ok:
		_cancel_build(true)
	else:
		_show_toast("放置失败，请查看原因")


func _confirm_build_at_screen(screen_pos: Vector2) -> void:
	## 世界点击确认：以点击事件自身坐标为准（不依赖悬停预览格），
	## 与卡片确认共用同一校验路径。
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


func _cancel_build(silent := false) -> void:
	var world: Node = State.world
	world.call("begin_preview", "")
	build_card.visible = false
	State.set_mode(State.Mode.PLAYING)
	if not silent:
		_show_toast("已退出放置")


# ================= 三种主面板 =================

func _build_panels() -> void:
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

	craft_panel = _make_centered_panel("制作", Vector2(480, 300))
	for r: Data.RecipeDef in Data.recipes:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var icon_id := "icon_axe" if r.id == "craft_axe" else "icon_rope"
		row.add_child(UIKit.PlaceholderIcon.new(icon_id))
		var name_l := UIKit.mk_label(r.name, 19)
		name_l.custom_minimum_size = Vector2(120, 0)
		row.add_child(name_l)
		var cost := UIKit.mk_label("", 16)
		cost.name = "Cost"
		row.add_child(cost)
		var btn := UIKit.mk_button("制作", Vector2(96, 40), 18)
		btn.pressed.connect(func() -> void:
			State.craft(r.id)
			_refresh_craft_panel())
		row.add_child(btn)
		craft_panel.get_node("Body").add_child(row)
		craft_rows.append({"recipe": r, "cost": cost, "btn": btn})

	inventory_panel = _make_centered_panel("背包", Vector2(480, 300))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 10)
	inventory_panel.get_node("Body").add_child(grid)
	for item_id: String in Data.item_order:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.add_child(UIKit.PlaceholderIcon.new("icon_" + item_id))
		var info := UIKit.mk_label("", 17)
		info.name = "Info"
		row.add_child(info)
		if Data.items[item_id].category == "food":
			var eat := UIKit.mk_button("食用", Vector2(72, 36), 16)
			eat.pressed.connect(func() -> void:
				State.consume_food(item_id)
				_refresh_inventory_panel())
			row.add_child(eat)
		grid.add_child(row)
		inv_rows[item_id] = info

	build_select_panel = PanelContainer.new()
	build_select_panel.add_theme_stylebox_override("panel", UIKit.panel_style())
	build_select_panel.position = Vector2(1280 - 16 - 264, 120)
	build_select_panel.custom_minimum_size = Vector2(264, 0)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 8)
	bv.name = "Body"
	build_select_panel.add_child(bv)
	bv.add_child(UIKit.mk_label("建造选择", 20, Palette.UI_TITLE))
	for kind_id: String in Data.building_order:
		var def: Data.BuildingDef = Data.buildings[kind_id]
		var card := UIKit.mk_panel()
		var v2 := VBoxContainer.new()
		v2.add_theme_constant_override("separation", 4)
		card.add_child(v2)
		v2.add_child(UIKit.mk_label(def.name, 18, Palette.UI_TITLE))
		v2.add_child(UIKit.building_thumb(def.asset_id, Vector2(84, 84)))
		var cost_l := UIKit.mk_label("", 16)
		cost_l.name = "Cost"
		v2.add_child(cost_l)
		var status_l := UIKit.mk_label("", 16)
		status_l.name = "Status"
		v2.add_child(status_l)
		var choose := UIKit.mk_button("选择放置", Vector2(0, 0), 17)
		choose.pressed.connect(func() -> void: _enter_building_mode(kind_id))
		v2.add_child(choose)
		bv.add_child(card)
		build_select_cards[kind_id] = {"card": card, "cost": cost_l, "status": status_l, "btn": choose}
	build_select_panel.visible = false
	modal_root.add_child(build_select_panel)


func _make_centered_panel(title_text: String, panel_size: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIKit.panel_style())
	p.custom_minimum_size = panel_size
	p.position = Vector2(1280.0 / 2.0 - panel_size.x / 2.0, 720.0 / 2.0 - panel_size.y / 2.0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.name = "Body"
	p.add_child(v)
	v.add_child(UIKit.mk_label(title_text, 22, Palette.UI_TITLE))
	p.visible = false
	modal_root.add_child(p)
	return p


# ================= 模态卡（暂停/交互/确认/死亡/通关/睡眠） =================

func _build_modal_cards() -> void:
	pause_card = _make_centered_panel("暂停", Vector2(360, 300))
	var pv: VBoxContainer = pause_card.get_node("Body")
	var resume := UIKit.mk_button("继续游戏", Vector2(0, 0), 19)
	resume.pressed.connect(func() -> void: _close_panel())
	var restart := UIKit.mk_button("重新开始", Vector2(0, 0), 19)
	restart.pressed.connect(func() -> void: _request_restart())
	var title_btn := UIKit.mk_button("返回标题", Vector2(0, 0), 19)
	title_btn.pressed.connect(_back_to_title)
	pv.add_child(resume)
	pv.add_child(restart)
	pv.add_child(title_btn)
	# 音量可调（规格：默认适中）
	var vol_row := HBoxContainer.new()
	vol_row.add_theme_constant_override("separation", 8)
	var vol_label := UIKit.mk_label("音量", 17)
	vol_label.custom_minimum_size = Vector2(44, 0)
	vol_row.add_child(vol_label)
	var vol_slider := HSlider.new()
	vol_slider.min_value = 0.0
	vol_slider.max_value = 1.0
	vol_slider.step = 0.05
	vol_slider.value = State.sfx.call("get_volume")
	vol_slider.custom_minimum_size = Vector2(180, 24)
	vol_slider.focus_mode = Control.FOCUS_NONE
	vol_slider.value_changed.connect(func(v: float) -> void: State.sfx.call("set_volume", v))
	vol_row.add_child(vol_slider)
	pv.add_child(vol_row)

	interaction_card = _make_centered_panel("交互", Vector2(420, 0))
	interaction_body = interaction_card.get_node("Body")

	confirm_card = _make_centered_panel("确认", Vector2(380, 0))
	confirm_label = UIKit.mk_label("", 17)
	confirm_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirm_card.get_node("Body").add_child(confirm_label)
	var chb := HBoxContainer.new()
	chb.add_theme_constant_override("separation", 10)
	var yes := UIKit.mk_button("确认", Vector2(96, 40), 18)
	yes.pressed.connect(func() -> void: _confirm_yes())
	var no := UIKit.mk_button("取消", Vector2(96, 40), 18)
	no.pressed.connect(func() -> void: _close_confirm())
	chb.add_child(yes)
	chb.add_child(no)
	confirm_card.get_node("Body").add_child(chb)

	death_card = _make_centered_panel("你倒下了", Vector2(380, 0))
	var dv: VBoxContainer = death_card.get_node("Body")
	dv.add_child(UIKit.mk_label("生命耗尽。营地还需要你。", 17))
	var safe_btn := UIKit.mk_button("读取安全进度", Vector2(0, 0), 19)
	safe_btn.pressed.connect(_load_safe)
	var dead_restart := UIKit.mk_button("重新开始", Vector2(0, 0), 19)
	dead_restart.pressed.connect(func() -> void: _request_restart())
	var dead_title := UIKit.mk_button("返回标题", Vector2(0, 0), 19)
	dead_title.pressed.connect(_back_to_title)
	dv.add_child(safe_btn)
	dv.add_child(dead_restart)
	dv.add_child(dead_title)

	result_card = _make_centered_panel("你的第一座营地建好了", Vector2(420, 0))
	var rv: VBoxContainer = result_card.get_node("Body")
	var result_info := UIKit.mk_label("", 17)
	result_info.name = "Info"
	rv.add_child(result_info)
	var cont := UIKit.mk_button("继续探索", Vector2(0, 0), 19)
	cont.pressed.connect(func() -> void: _finish_result())
	var result_restart := UIKit.mk_button("重新开始", Vector2(0, 0), 19)
	result_restart.pressed.connect(func() -> void: _request_restart())
	rv.add_child(cont)
	rv.add_child(result_restart)

	sleep_dim = ColorRect.new()
	sleep_dim.color = Color(0, 0, 0, 0.0)
	sleep_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	sleep_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	# 关键：创建时必须隐藏；否则 alpha=0 的全屏 STOP 遮罩会拦截所有UI点击
	sleep_dim.visible = false
	add_child(sleep_dim)
	sleep_label = UIKit.mk_label("夜幕落下……", 20, Color(1, 1, 1))
	sleep_label.set_anchors_preset(Control.PRESET_CENTER)
	sleep_label.modulate.a = 0.0
	add_child(sleep_label)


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
	health_bar.set_value(State.health)
	hunger_bar.set_value(State.hunger)
	thirst_bar.set_value(State.thirst)
	action_axe.text = "石斧·已制作" if State.has_axe else "石斧·未制作"


func _refresh_inventory_ui() -> void:
	for item_id: String in resource_caps:
		var cap: PanelContainer = resource_caps[item_id]
		var l: Label = cap.get_node("HBox/Count")
		l.text = str(State.inventory.get(item_id, 0))
	var berry_n: int = State.inventory.get("berry", 0)
	var coco_n: int = State.inventory.get("coconut", 0)
	action_berry.text = "浆果(1)×" + str(berry_n)
	action_coconut.text = "椰子(2)×" + str(coco_n)
	action_berry.disabled = berry_n <= 0
	action_coconut.disabled = coco_n <= 0
	_refresh_craft_panel()
	_refresh_inventory_panel()
	if State.mode == State.Mode.BUILDING:
		_refresh_build_card_costs()


func _refresh_clock() -> void:
	var hh := int(State.minute_of_day) / 60
	var mm := int(State.minute_of_day) % 60
	day_label.text = "第%d天 %02d:%02d" % [State.day, hh, mm]


func _refresh_quest() -> void:
	var q: Dictionary = State.current_quest()
	quest_title.text = str(q["title"])
	var lines: Array = q["lines"]
	for i: int in range(quest_lines.size()):
		quest_lines[i].text = str(lines[i]) if i < lines.size() else ""


func _refresh_craft_panel() -> void:
	for row: Dictionary in craft_rows:
		var r: Data.RecipeDef = row["recipe"]
		var cost_l: Label = row["cost"]
		var btn: Button = row["btn"]
		var parts: Array[String] = []
		for item_id: String in r.cost:
			parts.append(Data.item_name(item_id) + str(State.inventory.get(item_id, 0)) + "/" + str(r.cost[item_id]))
		cost_l.text = " ".join(parts)
		var check: Dictionary = State.crafting_service.can_craft(r)
		if r.id == "craft_axe" and State.has_axe:
			btn.text = "已拥有"
			btn.disabled = true
		elif not check["ok"] and str(check["reason"]).begins_with("需要"):
			btn.text = "未解锁"
			btn.disabled = true
		else:
			btn.text = "制作"
			btn.disabled = not check["ok"]


func _refresh_inventory_panel() -> void:
	for item_id: String in inv_rows:
		var info: Label = inv_rows[item_id]
		var def: Data.ItemDef = Data.items[item_id]
		var suffix := ""
		if def.category == "food":
			suffix = " 饱食+" + str(def.effect_hunger) + (" 饮水+" + str(def.effect_thirst) if def.effect_thirst > 0 else "")
		info.text = def.name + " ×" + str(State.inventory.get(item_id, 0)) + suffix


func _refresh_build_select() -> void:
	for kind_id: String in build_select_cards:
		var def: Data.BuildingDef = Data.buildings[kind_id]
		var entry: Dictionary = build_select_cards[kind_id]
		var cost_l: Label = entry["cost"]
		var status_l: Label = entry["status"]
		var btn: Button = entry["btn"]
		var parts: Array[String] = []
		for item_id: String in def.cost:
			parts.append(Data.item_name(item_id) + str(State.inventory.get(item_id, 0)) + "/" + str(def.cost[item_id]))
		cost_l.text = " ".join(parts)
		if State.building_count(kind_id) >= def.max_count:
			status_l.text = "已建造"
			btn.disabled = true
		elif kind_id == "hut" and State.building_count("campfire") == 0:
			status_l.text = "请先建造篝火"
			btn.disabled = true
		elif not State.has_axe:
			status_l.text = "需要先制作石斧"
			btn.disabled = true
		elif not State.inventory_service.has_all(def.cost):
			status_l.text = "材料不足"
			btn.disabled = false  # 仍可进入预览查看原因
		else:
			status_l.text = "可以建造"
			btn.disabled = false


func _on_message(text: String, kind: String) -> void:
	if kind == "warn" or kind == "error":
		State.sfx.play("fail")
	_show_toast(text)


func _show_toast(text: String) -> void:
	toast_label.text = text
	toast_label.position = Vector2(1280.0 / 2.0 - float(text.length()) * 9.0, 700 - 96)
	if toast_tween != null and toast_tween.is_valid():
		toast_tween.kill()
	toast_label.modulate.a = 1.0
	toast_tween = toast_label.create_tween()
	toast_tween.tween_interval(1.6)
	toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.5)


func _process(_delta: float) -> void:
	_refresh_hint()
	if State.mode == State.Mode.BUILDING:
		_refresh_build_card_costs()


func _refresh_hint() -> void:
	var line2 := "WASD移动 · E交互 · C制作 · B建造 · Tab背包"
	if State.mode == State.Mode.BUILDING:
		line2 = "放置模式：点击世界或卡片确认 · 右键/Esc取消"
	elif State.mode == State.Mode.SLEEPING:
		line2 = "休息中……"
	else:
		var it: Node = (State.world as Node).get("interaction")
		if it != null and it.get("target_kind") == "node" and not str(it.get("target_id")).is_empty():
			line2 = "按住E采集，移动或松开会取消"
		elif it != null and it.get("target_kind") == "spring":
			line2 = "按住E饮水"
	var line1 := ""
	if not guidance_dismissed and not State.completed:
		line1 = "C制作石斧，按住E采集；口渴时去蓝色水滴处饮水"
	hint_label.text = (line1 + "\n" if not line1.is_empty() else "") + line2
	hint_close.visible = not line1.is_empty()
	var hb_parent: Node = hint_label.get_parent()
	if hb_parent is HBoxContainer:
		(hb_parent as HBoxContainer).position = Vector2(16, 720 - 16 - (44 if not line1.is_empty() else 24))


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
	for c: Node in interaction_body.get_children():
		if c.name != "交互" and not (c is Label and c.text == "交互"):
			c.queue_free()


func _on_mode_changed(_m: int) -> void:
	pass


# ================= 建造流程 =================

func _enter_building_mode(kind_id: String) -> void:
	_close_panel()
	var world: Node = State.world
	State.set_mode(State.Mode.BUILDING)
	world.call("begin_preview", kind_id)
	build_card_title.text = Data.buildings[kind_id].name
	build_card.visible = true
	_refresh_build_card_costs()
	_show_toast("进入放置模式，点击世界或卡片确认")


func _refresh_build_card_costs() -> void:
	var kind_id := str((State.world as Node).get("preview_kind"))
	if kind_id.is_empty():
		return
	var def: Data.BuildingDef = Data.buildings[kind_id]
	var parts: Array[String] = []
	for item_id: String in def.cost:
		parts.append(Data.item_name(item_id) + str(State.inventory.get(item_id, 0)) + "/" + str(def.cost[item_id]))
	build_card_costs.text = "材料：" + " ".join(parts) + "\n占地 " + str(def.footprint.x) + "×" + str(def.footprint.y) + "格"
	var ok: bool = (State.world as Node).get("preview_ok")
	var reason: String = (State.world as Node).get("preview_reason")
	if ok:
		build_card_status.text = "✔ 合法位置"
		build_card_status.add_theme_color_override("font_color", Palette.BUILD_OK)
	else:
		build_card_status.text = "✘ " + (reason if not reason.is_empty() else "移动鼠标选择位置")
		build_card_status.add_theme_color_override("font_color", Palette.BUILD_DENY)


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
	_clear_interaction_body()
	interaction_card.visible = true
	match b.kind:
		"campfire":
			_fill_campfire_card(b)
		"hut":
			_fill_hut_card(b)


func _fill_campfire_card(b: State.BuildingRuntime) -> void:
	var header := UIKit.mk_label("篝火", 22, Palette.UI_TITLE)
	interaction_body.add_child(header)
	interaction_body.add_child(UIKit.mk_label("已点燃" if b.lit else "未点燃", 17))
	if not b.lit:
		var ignite := UIKit.mk_button("点燃篝火", Vector2(0, 0), 19)
		ignite.pressed.connect(func() -> void:
			State.ignite(b.instance_id)
			_close_panel())
		interaction_body.add_child(ignite)
	_add_dismantle_button(b)
	var close := UIKit.mk_button("关闭", Vector2(0, 0), 17)
	close.pressed.connect(func() -> void: _close_panel())
	interaction_body.add_child(close)


func _fill_hut_card(b: State.BuildingRuntime) -> void:
	interaction_body.add_child(UIKit.mk_label("简易木屋", 22, Palette.UI_TITLE))
	var missing := _sleep_missing(b)
	var cond := UIKit.mk_label("", 16)
	cond.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if missing.is_empty():
		cond.text = "休息条件全部满足。"
		cond.add_theme_color_override("font_color", Palette.BUILD_OK)
	else:
		cond.text = "尚缺：" + "；".join(missing)
		cond.add_theme_color_override("font_color", Palette.BUILD_DENY)
	interaction_body.add_child(cond)
	var rest := UIKit.mk_button("休息到次日", Vector2(0, 0), 19)
	rest.disabled = not missing.is_empty()
	rest.pressed.connect(func() -> void:
		_close_panel()
		_begin_sleep(b))
	interaction_body.add_child(rest)
	_add_dismantle_button(b)
	var close := UIKit.mk_button("关闭", Vector2(0, 0), 17)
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
	var btn := UIKit.mk_button("拆除并返还材料（" + " ".join(parts) + "）", Vector2(0, 0), 16)
	btn.pressed.connect(func() -> void:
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
		# 3秒过渡不推进普通计时：SLEEPING 状态下 State.tick 不推进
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
	build_card.visible = false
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


func _route_action(action: String, event: InputEvent) -> void:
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
		# 暂停卡等其他模态
		_close_panel()
		return
	# PLAYING → 打开暂停
	pause_card.visible = true
	modal_dim.visible = true
	open_panel = "pause"
	State.set_mode(State.Mode.MODAL)
