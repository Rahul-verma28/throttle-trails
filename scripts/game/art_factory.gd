extends RefCounted
class_name ArtFactory
## Creates bike, wheel and rider art. Uses the rendered (Blender) atlases from
## assets/art/manifest.json when they exist and Settings → Art is "rendered";
## otherwise the classic procedural art. Every result is a BikeArt / WheelArt /
## RiderArt (the rendered classes extend them), so callers don't change.

const MANIFEST := "res://assets/art/manifest.json"

static var _man := {}
static var _loaded := false
static var _tex := {}
static var _parts := {}
## Set by tools (e.g. the contact sheet) to force a mode: "", "classic" or "rendered".
static var force_mode := ""

static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	if FileAccess.file_exists(MANIFEST):
		var j = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
		if j is Dictionary:
			_man = j

static func rendered_on() -> bool:
	if force_mode != "":
		return force_mode == "rendered"
	var s = Save.setting("art") if Save.data.has("settings") else "rendered"
	return s != "classic"

static func has_asset(id: String) -> bool:
	_load()
	return _man.get("assets", {}).has(id)

## {"tex": AtlasTexture, "origin": Vector2 (rest-pose game position of the image's top-left), "ppu": float}
static func part(asset_id: String, part_name: String) -> Dictionary:
	_load()
	var key := asset_id + "/" + part_name
	if _parts.has(key):
		return _parts[key]
	var a: Dictionary = _man.get("assets", {}).get(asset_id, {})
	var p: Dictionary = a.get("parts", {}).get(part_name, {})
	if p.is_empty():
		_parts[key] = {}
		return {}
	var path: String = a.atlas
	if not _tex.has(path):
		_tex[path] = load(path)
	var at := AtlasTexture.new()
	at.atlas = _tex[path]
	var r: Array = p.rect
	at.region = Rect2(r[0], r[1], r[2], r[3])
	var o: Array = p.origin
	var d := {"tex": at, "origin": Vector2(o[0], o[1]), "ppu": float(p.get("ppu", a.get("px_per_unit", ArtRig.PX_PER_UNIT))),
		"frames": int(p.get("frames", 1))}
	_parts[key] = d
	return d

## Whole texture of a single-image asset (particle textures: assets/art/fx/*).
static func texture(asset_id: String) -> Texture2D:
	_load()
	var a: Dictionary = _man.get("assets", {}).get(asset_id, {})
	if a.is_empty():
		return null
	var path: String = a.atlas
	if not _tex.has(path):
		_tex[path] = load(path)
	return _tex[path]

static var _warming: Array[String] = []

## Load an asset's image in the background, so the first use doesn't stall a frame.
static func warm(asset_id: String) -> void:
	if not use_rendered(asset_id):
		return
	var path: String = _man.assets[asset_id].atlas
	if not _tex.has(path) and not path in _warming and ResourceLoader.load_threaded_request(path) == OK:
		_warming.append(path)

## Call every frame while warming: keeps whatever has finished (one per frame).
static func warm_poll() -> void:
	for path in _warming:
		var st := ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			_tex[path] = ResourceLoader.load_threaded_get(path)
		_warming.erase(path)
		return

static func use_rendered(id: String) -> bool:
	return rendered_on() and has_asset(id)

# --- builders --------------------------------------------------------------------
static func bike(def: Dictionary) -> BikeArt:
	var a: BikeArt
	if use_rendered("bike." + def.id):
		a = SpriteBikeArt.new()
	else:
		a = BikeArt.new()
	a.setup(def)
	return a

static func wheel(def: Dictionary) -> WheelArt:
	var w: WheelArt
	if use_rendered("wheel." + def.id):
		w = SpriteWheelArt.new()
		w.asset = "wheel." + def.id
	else:
		w = WheelArt.new()
	w.setup(ArtRig.WHEEL_R, Color("c9ced9") if def.style != "electric" else Color(def.c3), def.c1, def.style == "snow")
	return w

static func rider(def: Dictionary, grip := Vector2(22, -32)) -> RiderArt:
	var r: RiderArt
	if use_rendered("rider." + def.id):
		r = SpriteRiderArt.new()
	else:
		r = RiderArt.new()
	r.setup(def, grip)
	return r

## Sprite helper: a Sprite2D showing a part at its rest-pose position (game units).
static func sprite(asset_id: String, part_name: String) -> Sprite2D:
	var p := part(asset_id, part_name)
	var s := Sprite2D.new()
	if p.is_empty():
		return s
	s.texture = p.tex
	s.centered = false
	s.scale = Vector2.ONE / p.ppu
	s.position = p.origin
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return s
