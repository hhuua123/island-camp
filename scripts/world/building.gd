extends StaticBody2D
## 建筑：占地矩形碰撞（只按地面部分）+ 正式素材 + 程序火焰。
## W05：根节点位于占地南侧底边中点（Y排序原点）；
## Art 本地坐标为零（素材锚点即南缘中点）；碰撞形状相对上移半足迹。
## 业务层继续使用 origin/footprint 计算，不依赖渲染节点位置。

var rt: State.BuildingRuntime
var def: Data.BuildingDef
var art: PlaceholderArt
var flame: Node2D


func setup(p_rt: State.BuildingRuntime) -> void:
	rt = p_rt
	def = Data.buildings[rt.kind]
	var g := float(Data.grid_px)
	# 南侧底边中点（W05 排序原点）
	position = Vector2((float(rt.origin.x) + float(def.footprint.x) / 2.0) * g,
			(float(rt.origin.y) + float(def.footprint.y)) * g)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(def.footprint) * g
	shape.shape = rect
	shape.position = Vector2(0.0, -float(def.footprint.y) * g / 2.0)
	add_child(shape)
	# 视觉锚点即本节点原点（素材 pivot 对齐南缘中点）
	art = PlaceholderArt.new()
	art.setup(def.asset_id)
	add_child(art)
	flame = FlameView.new()
	flame.name = "Flame"
	flame.building = self
	flame.z_index = 5
	add_child(flame)
	refresh_state(rt)


func refresh_state(p_rt: State.BuildingRuntime) -> void:
	rt = p_rt
	flame.visible = rt.lit


## W04：火焰由自身节点绘制并对齐素材木柴中心（素材篝火只含石圈木柴）。
class FlameView:
	extends Node2D
	var building: Node = null
	var t: float = 0.0
	# 正式篝火素材的木柴中心约在锚点上方24px（素材 pivot 610,1020 → 显示缩放后）
	const BASE_Y := -24.0

	func _process(delta: float) -> void:
		if visible:
			t += delta
			queue_redraw()

	func _draw() -> void:
		var flicker := sin(t * 9.0) * 3.5 + sin(t * 13.7) * 2.5
		var h := 34.0 + flicker
		var w := 15.0 + flicker * 0.3
		var pts := PackedVector2Array([
			Vector2(-w, BASE_Y),
			Vector2(0.0, BASE_Y - h),
			Vector2(w, BASE_Y),
		])
		draw_colored_polygon(pts, Palette.FLAME)
		var pts2 := PackedVector2Array([
			Vector2(-w * 0.5, BASE_Y),
			Vector2(0.0, BASE_Y - h * 0.62),
			Vector2(w * 0.5, BASE_Y),
		])
		draw_colored_polygon(pts2, Color("#FBD37A"))
		# 光晕：柔和氛围，不盖住 UI
		draw_circle(Vector2(0.0, BASE_Y - 4.0), 46.0 + flicker, Color(1.0, 0.72, 0.35, 0.12))
