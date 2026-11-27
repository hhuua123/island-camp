extends StaticBody2D
## 资源节点：静态碰撞体（半径20圆形，格中心为圆心）+ 占位视觉。
## 视觉子节点可摆动；碰撞体保持稳定。

var rt: State.NodeRuntime
var art: PlaceholderArt
var profile: Data.NodeProfile


func setup(p_rt: State.NodeRuntime) -> void:
	rt = p_rt
	profile = Data.profiles[rt.kind]
	position = Data.cell_center(rt.cell)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = float(profile.collision_radius_px)
	shape.shape = circle
	add_child(shape)
	art = PlaceholderArt.new()
	art.setup(profile.asset_id)
	add_child(art)
	refresh_state(rt)


func refresh_state(p_rt: State.NodeRuntime) -> void:
	rt = p_rt
	var empty := rt.charges <= 0 and profile.respawn_seconds > 0.0
	art.empty_state = empty
	art.setup(profile.asset_id, empty)


func wiggle() -> void:
	# 只摆动视觉子节点，碰撞体不动
	var tween := art.create_tween()
	tween.tween_property(art, "rotation", 0.12, 0.08)
	tween.tween_property(art, "rotation", -0.08, 0.1)
	tween.tween_property(art, "rotation", 0.0, 0.08)
