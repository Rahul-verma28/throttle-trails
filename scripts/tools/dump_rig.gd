extends SceneTree
## Writes assets/art/rig.json: the rig contract the Blender pipeline models against.
## Run: godot --headless --path . -s res://scripts/tools/dump_rig.gd

func _v(v: Vector2) -> Array:
	return [v.x, v.y]

func _initialize() -> void:
	var out := {"format": 1, "px_per_unit": ArtRig.PX_PER_UNIT,
		"rear_hub": _v(ArtRig.REAR), "front_hub": _v(ArtRig.FRONT), "wheel_r": ArtRig.WHEEL_R,
		"fork_upper": ArtRig.FORK_UPPER, "fork_lower": ArtRig.FORK_LOWER,
		"limbs": {"thigh": RiderPose.THIGH, "shin": RiderPose.SHIN, "upper_arm": RiderPose.UPPER_ARM, "forearm": RiderPose.FOREARM},
		"styles": {}, "rider_rest": {}}
	for s in ArtRig.STYLES:
		var d: Dictionary = ArtRig.STYLES[s]
		var e := {}
		for k in d:
			e[k] = _v(d[k])
		e["shock_bottom"] = _v(ArtRig.shock_bottom(s, ArtRig.REAR))
		out.styles[s] = e
	# the rider is rendered once, in the default-grip rest pose
	var j := ArtRig.rider_rest(RiderPose.new().grip)
	for k in j:
		out.rider_rest[k] = _v(j[k])
	# colours and styles straight from db.gd, so the renders match the game
	var db = load("res://scripts/autoload/db.gd").new()
	out["bikes"] = []
	for b in db.bikes:
		out.bikes.append({"id": b.id, "style": b.style, "c1": b.c1.to_html(false), "c2": b.c2.to_html(false), "c3": b.c3.to_html(false)})
	out["riders"] = []
	for r in db.riders:
		var e := {"id": r.id, "design": r.design, "small": r.get("small", false), "head": r.get("head", "")}
		for k in ["suit", "suit2", "helmet", "helm2", "visor", "skin"]:
			e[k] = (r[k] as Color).to_html(false)
		out.riders.append(e)
	var f := FileAccess.open("res://assets/art/rig.json", FileAccess.WRITE)
	# world palettes for the rendered backdrop layers (tools/blender/tt_backdrop.py)
	out["worlds"] = []
	var bd = load("res://scripts/game/backdrop.gd")
	for w in db.worlds:
		var cols: Array = bd.layer_colors(w)
		var lc := []
		for c in cols:
			lc.append((c as Color).to_html(false))
		out.worlds.append({"id": w.id, "shape": w.shape, "sky": [w.sky[0].to_html(false), w.sky[1].to_html(false)],
			"sun": w.sun.to_html(false), "sun_x": w.sun_pos.x, "night": w.get("night", false), "layers": lc,
			"g_top": w.g_top.to_html(false), "g_edge": w.g_edge.to_html(false), "g_body": w.g_body.to_html(false),
			"g_dark": w.g_dark.to_html(false), "pattern": w.get("pattern", "")})
	f.store_string(JSON.stringify(out, "  ", false))
	f.close()
	print("RIG written")
	db.free()
	quit()
