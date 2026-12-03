# scripts/vfx/pixel_fx.gd
# Carregador e reprodutor de spritesheets pixel art exportados pelo pixelfx (PNG + JSON).
class_name PixelFX
extends RefCounted

const FX_DIR: String = "res://assets/vfx/pixelfx/"

static var _cache: Dictionary = {}


static func clear_cache() -> void:
	_cache.clear()


static func _load_entry(fx_name: String) -> Dictionary:
	if _cache.has(fx_name):
		return _cache[fx_name]
	var png_path: String = FX_DIR + fx_name + ".png"
	var json_path: String = FX_DIR + fx_name + ".json"
	if not FileAccess.file_exists(json_path):
		return {}
	var tex: Texture2D = load(png_path)
	if tex == null:
		return {}
	var f: FileAccess = FileAccess.open(json_path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}

	var meta: Dictionary = parsed.get("meta", {})
	var pfx: Dictionary = meta.get("pixelfx", {})
	var fps: float = float(pfx.get("fps", 24.0))
	var is_loop: bool = bool(pfx.get("loop", false))
	var piv_arr: Array = pfx.get("pivot", [0, 0])
	var fsize_arr: Array = pfx.get("frameSize", [64, 64])
	var pivot := Vector2(float(piv_arr[0]), float(piv_arr[1])) if piv_arr.size() >= 2 else Vector2.ZERO
	var fsize := Vector2(float(fsize_arr[0]), float(fsize_arr[1])) if fsize_arr.size() >= 2 else Vector2(64, 64)

	var frames_arr: Array = parsed.get("frames", [])
	var sf := SpriteFrames.new()
	sf.set_animation_speed("default", fps)
	sf.set_animation_loop("default", is_loop)
	for entry in frames_arr:
		var fr: Dictionary = entry.get("frame", {})
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(float(fr.get("x", 0)), float(fr.get("y", 0)), float(fr.get("w", fsize.x)), float(fr.get("h", fsize.y)))
		sf.add_frame("default", atlas)

	var out: Dictionary = {"frames": sf, "pivot": pivot, "size": fsize, "loop": is_loop, "fps": fps}
	_cache[fx_name] = out
	return out


static func spawn(parent: Node, fx_name: String, pos: Vector2, opts: Dictionary = {}) -> AnimatedSprite2D:
	if parent == null or not is_instance_valid(parent):
		return null
	var data: Dictionary = _load_entry(fx_name)
	if data.is_empty():
		return null
	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = data["frames"]
	spr.centered = false
	var pivot: Vector2 = opts["pivot_override"] if opts.has("pivot_override") else data["pivot"]
	var fsize: Vector2 = data["size"]
	var flip_h: bool = bool(opts.get("flip_h", false))
	var flip_v: bool = bool(opts.get("flip_v", false))
	var eff_pivot := Vector2(
		fsize.x - pivot.x if flip_h else pivot.x,
		fsize.y - pivot.y if flip_v else pivot.y
	)
	spr.offset = -eff_pivot + opts.get("offset_add", Vector2.ZERO)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.position = pos
	spr.rotation = float(opts.get("rotation", 0.0))
	spr.scale = opts.get("scale", Vector2.ONE)
	spr.flip_h = flip_h
	spr.flip_v = flip_v
	spr.z_index = int(opts.get("z_index", 6))
	spr.modulate = opts.get("modulate", Color(1.3, 1.3, 1.3, 1.0))
	spr.speed_scale = float(opts.get("speed_scale", 1.0))
	if bool(opts.get("additive", true)):
		spr.material = EnvUtil.additive_material()
	else:
		spr.material = EnvUtil.unshaded_material()

	var is_loop: bool = bool(opts.get("loop", data["loop"]))
	if is_loop != bool(data["loop"]):
		spr.sprite_frames = data["frames"].duplicate()
		spr.sprite_frames.set_animation_loop("default", is_loop)
	parent.add_child(spr)
	spr.play("default")
	if is_loop:
		var n: int = spr.sprite_frames.get_frame_count("default")
		if n > 1:
			spr.frame = randi() % n
	else:
		spr.animation_finished.connect(spr.queue_free)
	return spr
