extends StaticBody2D
## 建筑：占地矩形碰撞（只按地面部分）+ 占位视觉 + 程序火焰。
## 图片锚点为占地底边中点；建筑格原点是占地矩形左上角。

var rt: State.BuildingRuntime
var def: Data.BuildingDef
var art: PlaceholderArt
var flame: Node2D
var flame_t: float = 0.0


func setup(p_rt: State.BuildingRuntime) -> void:
	rt = p_rt
	def = Data.buildings[rt.kind]
	var g := float(Data.grid_px)
	var center := Vector2((float(rt.origin.x) + float(def.footprint.x) / 2.0) * g,
			(float(rt.origin.y) + float(def.footprint.y) / 2.0) * g)
	position = center
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(def.footprint) * g
	shape.shape = rect
	add_child(shape)
	# 视觉锚点：占地底边中点 → 相对建筑中心
	art = PlaceholderArt.new()
	art.setup(def.asset_id)
	art.position = Vector2(0.0, float(def.footprint.y) * g / 2.0)
	add_child(art)
	flame = Node2D.new()
	flame.name = "Flame"
	flame.z_index = 5
	flame.draw.connect(_draw_flame)
	add_child(flame)
	set_process(true)
	refresh_state(rt)


func refresh_state(p_rt: State.BuildingRuntime) -> void:
	rt = p_rt
	flame.visible = rt.lit


func _process(delta: float) -> void:
	if flame.visible:
		flame_t += delta
		flame.queue_redraw()


func _draw_flame() -> void:
	# 程序火焰：篝火点燃后常亮并轻微变化（素材基底不含火焰）
	var base_y := -18.0
	var flicker := sin(flame_t * 9.0) * 3.0 + sin(flame_t * 13.7) * 2.0
	var h := 26.0 + flicker
	var w := 12.0 + flicker * 0.3
	var pts := PackedVector2Array([
		Vector2(-w, base_y),
		Vector2(0.0, base_y - h),
		Vector2(w, base_y),
	])
	draw_colored_polygon(pts, Palette.FLAME)
	var pts2 := PackedVector2Array([
		Vector2(-w * 0.5, base_y),
		Vector2(0.0, base_y - h * 0.62),
		Vector2(w * 0.5, base_y),
	])
	draw_colored_polygon(pts2, Color("#FBD37A"))
	# 光晕
	draw_circle(Vector2(0.0, base_y - 4.0), 34.0 + flicker, Color(1.0, 0.72, 0.35, 0.12))
