extends RefCounted
## Visual-only asset adapter. Parent entities own gameplay positions and collisions.

const MANIFEST_PATH: String = "res://data/asset_manifest.json"
const CELL_SIZE: float = 64.0

var _entries: Dictionary = {}
var _textures: Dictionary = {}


func _init(manifest_path: String = MANIFEST_PATH) -> void:
	if not FileAccess.file_exists(manifest_path):
		push_error("Missing island art manifest: " + manifest_path)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	if not parsed is Dictionary:
		push_error("Invalid island art manifest JSON")
		return
	var document: Dictionary = parsed
	var assets: Array = document.get("assets", [])
	for value: Variant in assets:
		var entry: Dictionary = value
		_entries[String(entry["asset_id"])] = entry


func entry_for(asset_id: String) -> Dictionary:
	return _entries.get(asset_id, {})


func texture_for(asset_id: String) -> Texture2D:
	if _textures.has(asset_id):
		return _textures[asset_id] as Texture2D
	var entry: Dictionary = entry_for(asset_id)
	if entry.is_empty():
		push_error("Unknown island art asset: " + asset_id)
		return null
	var resource_path: String = "res://" + String(entry["path"])
	var result: Texture2D = load(resource_path) as Texture2D
	if result == null:
		push_error("Could not load island PNG: " + resource_path)
		return null
	_textures[asset_id] = result
	return result


func apply_world_sprite(sprite: Sprite2D, asset_id: String) -> void:
	var entry: Dictionary = entry_for(asset_id)
	if entry.is_empty():
		push_error("Unknown island sprite: " + asset_id)
		return
	var source: Array = entry["source_canvas_px"]
	var pivot: Array = entry["pivot_source_px"]
	var source_size: Vector2 = Vector2(float(source[0]), float(source[1]))
	var pivot_position: Vector2 = Vector2(float(pivot[0]), float(pivot[1]))
	sprite.texture = texture_for(asset_id)
	sprite.centered = true
	sprite.offset = source_size * 0.5 - pivot_position
	sprite.position = Vector2.ZERO
	sprite.scale = Vector2.ONE * float(entry["uniform_scale"])
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func apply_icon(rect: TextureRect, asset_id: String) -> void:
	rect.texture = texture_for(asset_id)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(40.0, 40.0)
	rect.size = Vector2(40.0, 40.0)
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func draw_terrain_cell(canvas: CanvasItem, asset_id: String, cell: Vector2i) -> void:
	## Call only from this canvas's _draw() callback.
	## Logical coordinates remain 64px cells; original PNG pixels are unchanged.
	var texture: Texture2D = texture_for(asset_id)
	if texture == null:
		return
	var target: Rect2 = Rect2(Vector2(cell) * CELL_SIZE, Vector2(CELL_SIZE, CELL_SIZE))
	canvas.draw_texture_rect(texture, target, false)
