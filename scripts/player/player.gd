extends CharacterBody2D
## PlayerController：移动、朝向、碰撞、镜头。不写任何制作/建造成本。
## 只在 PLAYING 状态接受移动输入；海水不可走。

var art: PlaceholderArt
var camera: Camera2D
var _facing: String = "down"
var _walk_anim_t: float = 0.0
var _moving: bool = false


func _ready() -> void:
	State.player_facing = "down"
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = float(Data.player_collision_radius)
	shape.shape = circle
	add_child(shape)
	art = PlaceholderArt.new()
	art.setup("hero_down")
	add_child(art)
	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	# v0.2 镜头候选：为北侧（泉眼方向）留出视野；zoom 保持 1
	camera.offset = Vector2(-96.0, -128.0)
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = Data.map_cells.x * Data.grid_px
	camera.limit_bottom = Data.map_cells.y * Data.grid_px
	add_child(camera)
	camera.make_current()
	position = State.player_position
	_apply_facing(State.player_facing)


func _physics_process(delta: float) -> void:
	# PLAYING 与 BUILDING 允许移动（用户试玩反馈：建造中应可走动改变位置）；
	# BUILDING 下世界时间仍冻结（State.tick 只在 PLAYING 推进）。
	var can_move: bool = State.mode == State.Mode.PLAYING or State.mode == State.Mode.BUILDING
	if not can_move:
		velocity = Vector2.ZERO
		_moving = false
		return
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = dir * Data.player_speed
	var before := global_position
	move_and_slide()
	# 海水不可走：进入水格则整帧回退
	if State.world != null and not (State.world as Node).call("is_land_pos", global_position):
		global_position = before
	_moving = velocity.length_squared() > 1.0
	if _moving:
		_walk_anim_t += delta
		var bob := sin(_walk_anim_t * 10.0) * 0.04
		art.scale = Vector2(1.0 + bob, 1.0 - bob)
		var f := _dominant_facing(dir)
		if f != _facing:
			_apply_facing(f)
	else:
		art.scale = Vector2.ONE
	State.player_position = global_position


func _dominant_facing(dir: Vector2) -> String:
	if absf(dir.x) > absf(dir.y):
		return "right" if dir.x > 0.0 else "left"
	if absf(dir.y) > 0.0001:
		return "down" if dir.y > 0.0 else "up"
	return _facing


func _apply_facing(f: String) -> void:
	_facing = f
	State.player_facing = f
	art.setup("hero_" + f)
