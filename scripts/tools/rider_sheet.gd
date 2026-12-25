extends Node2D
## `--rider-sheet=<png>`: renders every rider on a bike, cycling trick poses, for art review.

var out := ""
var _f := 0

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("5aa9e6"))
	var tricks := ["", "superman", "heel", "nohands", "cancan", "nothing", "rocksolid"]
	var i := 0
	for rd in Db.riders:
		var root := Node2D.new()
		root.position = Vector2(140 + (i % 4) * 300, 130 + (i / 4) * 150)
		root.scale = Vector2(1.6, 1.6)
		add_child(root)
		var bdef: Dictionary = Db.bikes[i % Db.bikes.size()]
		var art := ArtFactory.bike(bdef)
		root.add_child(art)
		var r := ArtFactory.rider(rd, Vector2(22, -33))
		r.trick = tricks[i % tricks.size()]
		r.trick_k = 1.0 if r.trick != "" else 0.0
		root.add_child(r)
		for p in [Bike.REAR, Bike.FRONT]:
			var w := ArtFactory.wheel(bdef)
			w.position = p
			root.add_child(w)
		var l := Label.new()
		l.text = "%s  %s" % [rd.name, r.trick]
		l.position = root.position + Vector2(-80, 50)
		l.add_theme_font_size_override("font_size", 18)
		add_child(l)
		i += 1

func _process(_d: float) -> void:
	_f += 1
	if _f == 8:
		get_viewport().get_texture().get_image().save_png(out)
		get_tree().quit()
