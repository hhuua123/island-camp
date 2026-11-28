extends Node
## ProgressionService（v0.3批次3）：总经验、等级、已学蓝图和稳定奖励去重。
## 经验来自真实成功事务；拆除退款、睡眠跳时、挂机不刷经验。
## 首造经验按建筑类型（不按实例ID）只发一次；升级只解锁已有实际功能的配方。

signal xp_changed(total_xp: int, level: int)
signal level_up(new_level: int)
signal blueprint_learned(blueprint_id: String)

## 经验事件值（PROGRESSION.md §5 初稿）
const XP_HARVEST_FIBER := 2
const XP_HARVEST_STONE := 3
const XP_HARVEST_TREE := 4
const XP_FIRST_RECIPE := 20
const XP_FIRST_BUILDING := 40
const XP_LIVING_TICK := 10  # 每5分钟有效活动

## 等级经验公式：100 + 20×(L-1)
static func xp_for_level(level: int) -> int:
	return 100 + 20 * (level - 1)

## 累计经验达到等级 L 的总需求
static func cumulative_xp_for(level: int) -> int:
	var total := 0
	for l: int in range(1, level):
		total += xp_for_level(l)
	return total

## 从总经验推算等级
static func level_from_xp(total_xp: int) -> int:
	var level := 1
	var remaining := total_xp
	while level < 20 and remaining >= xp_for_level(level):
		remaining -= xp_for_level(level)
		level += 1
	return level

## 首批等级解锁（只列已有实际功能的）
const LEVEL_BLUEPRINTS := {
	1: ["craft_axe", "craft_rope", "campfire"],  # Lv1: 石斧、绳索、篝火
	2: ["plank", "workbench"],  # Lv2: 木板、工作台
	3: ["hut", "water_skin"],  # Lv3: 木屋、水袋
	4: ["crop_plot", "storage_box"],  # Lv4: 种植、储物箱
}

## 建筑类型首造经验记录（按 blueprint_id 不按实例ID）
var first_build_xp_given: Dictionary = {}
## 配方首次制作经验记录
var first_recipe_xp_given: Dictionary = {}
## 生活里程碑记录
var milestones: Dictionary = {}

var _living_accumulator: float = 0.0


func setup_progression_fields() -> void:
	## 在 State 上初始化进度字段（如果还没有的话）
	if State.get("total_xp") == null:
		State.set("total_xp", 0)
	if State.get("level") == null:
		State.set("level", 1)
	if State.get("learned_blueprints") == null:
		State.set("learned_blueprints", [])
	if State.get("first_build_xp_given") == null:
		State.set("first_build_xp_given", {})
	if State.get("first_recipe_xp_given") == null:
		State.set("first_recipe_xp_given", {})
	if State.get("milestones") == null:
		State.set("milestones", {})


func get_level() -> int:
	return int(State.get("level", 1))


func get_total_xp() -> int:
	return int(State.get("total_xp", 0))


func get_learned_blueprints() -> Array:
	return State.get("learned_blueprints", []) as Array


func has_blueprint(bp: String) -> bool:
	return get_learned_blueprints().has(bp)


func award_xp(amount: int, reason: String) -> void:
	if amount <= 0:
		return
	var old_xp := get_total_xp()
	var old_level := get_level()
	var new_xp := old_xp + amount
	var new_level := level_from_xp(new_xp)
	State.set("total_xp", new_xp)
	State.set("level", new_level)
	if new_level > old_level:
		level_up.emit(new_level)
		_on_level_up(new_level)
	xp_changed.emit(new_xp, new_level)


func on_harvest(kind: String) -> void:
	## 采集经验：按一次真实结算发
	var xp := 0
	match kind:
		"fiber": xp = XP_HARVEST_FIBER
		"stone": xp = XP_HARVEST_STONE
		"tree": xp = XP_HARVEST_TREE
		"berry": xp = XP_HARVEST_FIBER
		"coconut": xp = XP_HARVEST_FIBER
	if xp > 0:
		award_xp(xp, "采集_" + kind)


func on_craft(recipe_id: String) -> void:
	## 制作经验：首次制作该配方给额外经验；正常制作少量经验
	var first_dict: Dictionary = State.get("first_recipe_xp_given", {})
	if not first_dict.has(recipe_id):
		first_dict[recipe_id] = true
		State.set("first_recipe_xp_given", first_dict)
		award_xp(XP_FIRST_RECIPE, "首次制作_" + recipe_id)
	else:
		award_xp(2, "制作_" + recipe_id)


func on_building_placed(kind: String) -> void:
	## 建筑首造经验：按建筑类型只给一次（不按实例ID）
	var first_dict: Dictionary = State.get("first_build_xp_given", {})
	if not first_dict.has(kind):
		first_dict[kind] = true
		State.set("first_build_xp_given", first_dict)
		award_xp(XP_FIRST_BUILDING, "首次建造_" + kind)


func on_milestone(key: String, xp: int) -> void:
	## 一次性里程碑：按稳定key只发一次
	var m: Dictionary = State.get("milestones", {})
	if m.has(key):
		return
	m[key] = true
	State.set("milestones", m)
	award_xp(xp, "里程碑_" + key)


func on_living_tick(delta: float) -> void:
	## 有效活动经验：每累计5分钟有效活动给10点
	_living_accumulator += delta
	if _living_accumulator >= 300.0:  # 5分钟
		_living_accumulator -= 300.0
		award_xp(XP_LIVING_TICK, "有效活动")


func on_sleep() -> void:
	## 睡眠跳时不发活动经验
	_living_accumulator = 0.0


func is_blueprint_unlocked(bp: String) -> bool:
	## 检查蓝图是否已解锁（等级+已学集合）
	if has_blueprint(bp):
		return true
	var level := get_level()
	for l: int in LEVEL_BLUEPRINTS:
		if l <= level:
			var bps: Array = LEVEL_BLUEPRINTS[l]
			if bps.has(bp):
				return true
	return false


func get_unlocked_blueprints_for_level(level: int) -> Array:
	var result: Array = []
	for l: int in LEVEL_BLUEPRINTS:
		if l <= level:
			for bp: String in LEVEL_BLUEPRINTS[l]:
				result.append(bp)
	return result


func _on_level_up(new_level: int) -> void:
	## 升级时自动学习该等级的基础蓝图
	var newly: Array = []
	if LEVEL_BLUEPRINTS.has(new_level):
		var learned: Array = State.get("learned_blueprints", [])
		for bp: String in LEVEL_BLUEPRINTS[new_level]:
			if not learned.has(bp):
				learned.append(bp)
				newly.append(bp)
				blueprint_learned.emit(bp)
		State.set("learned_blueprints", learned)
	if not newly.is_empty():
		State.message.emit("等级 %d 解锁：%s" % [new_level, "、".join(newly)], "success")


func from_dict(d: Dictionary) -> void:
	State.set("total_xp", int(d.get("total_xp", 0)))
	State.set("level", int(d.get("level", 1)))
	State.set("learned_blueprints", d.get("learned_blueprints", []))
	State.set("first_build_xp_given", d.get("first_build_xp_given", {}))
	State.set("first_recipe_xp_given", d.get("first_recipe_xp_given", {}))
	State.set("milestones", d.get("milestones", {}))
	first_build_xp_given = State.get("first_build_xp_given", {})
	first_recipe_xp_given = State.get("first_recipe_xp_given", {})
	milestones = State.get("milestones", {})


func to_dict() -> Dictionary:
	return {
		"total_xp": get_total_xp(),
		"level": get_level(),
		"learned_blueprints": get_learned_blueprints(),
		"first_build_xp_given": State.get("first_build_xp_given", {}),
		"first_recipe_xp_given": State.get("first_recipe_xp_given", {}),
		"milestones": State.get("milestones", {}),
	}
