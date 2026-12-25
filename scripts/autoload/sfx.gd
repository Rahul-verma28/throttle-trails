extends Node
## Sound effects, music and the motorcycle engine (loops built by tools/make_engine_sounds.py).

const MIX := 22050.0

var _pool: Array[AudioStreamPlayer] = []
var _cache: Dictionary = {}
var _groups := {
	"land": ["impactSoft_heavy_000", "impactSoft_heavy_001", "impactSoft_heavy_002"],
	"crash": ["impactPunch_heavy_000", "impactPunch_heavy_001", "impactPunch_heavy_002"],
	"metal": ["impactMetal_heavy_000", "impactMetal_heavy_001", "impactMetal_medium_000"],
	"wood": ["impactWood_heavy_000", "impactWood_heavy_001", "impactPlank_medium_000"],
	"rock": ["impactMining_000", "impactMining_001"],
	"tap": ["click_001", "click_002"],
	"select": ["select_002"],
	"buy": ["confirmation_002"],
	"ok": ["confirmation_001"],
	"back": ["back_001"],
	"toggle": ["toggle_001"],
	"error": ["error_004"],
	"checkpoint": ["threeTone1"],
	"powerup": ["powerUp7"],
	"star": ["highUp"],
	"finish": ["jingles_SAX00"],
	"win3": ["jingles_STEEL00"],
	"unlock": ["jingles_PIZZI04"],
	"spring": ["phaseJump1"],
	"snow": ["footstep_snow_000"],
}
var _synth: Dictionary = {}

# --- engine data: revs each loop was made at, idle/redline revs, how eagerly it pops on the overrun
const ENGINES := {
	"single": {"rpm": [1700, 2600, 3900, 5700, 8000], "idle": 1750.0, "red": 8800.0, "pops": 0.75},
	"vtwin": {"rpm": [1000, 1500, 2300, 3400, 4900], "idle": 1000.0, "red": 5400.0, "pops": 0.9},
	"twostroke": {"rpm": [1900, 3000, 4600, 6600, 9200], "idle": 1950.0, "red": 9900.0, "pops": 0.25},
	"four": {"rpm": [2200, 3500, 5400, 8200, 12000], "idle": 2200.0, "red": 13000.0, "pops": 0.6},
	"electric": {"rpm": [1300, 2100, 3300, 5100, 7800], "idle": 900.0, "red": 9000.0, "pops": 0.0},
}
## Which engine sits in which bike.
const STYLE_ENGINE := {"dirt": "single", "snow": "single", "scooter": "twostroke", "pizza": "twostroke",
	"chopper": "vtwin", "racer": "four", "electric": "electric", "lunar": "electric"}
## Speed (share of top speed) at which each gear hits the redline.
const GEARS := [0.24, 0.42, 0.62, 0.84, 1.22]
const ENGINE_DB := -2.0

var _eng: Array[AudioStreamPlayer] = []
var _eng_lpf: AudioEffectLowPassFilter
var _eng_on := false
var _eng_kind := ""
var _eng_speed := 0.0
var _eng_thr_in := 0.0
var _eng_air := false
var _eng_rpm := 0.0
var _eng_load := 0.0
var _eng_vol := 0.0
var _eng_gear := 0
var _eng_shift := 0.0
var _eng_pop_t := -1.0
var _eng_was_thr := false

var _music: AudioStreamPlayer
var _music_idx := -1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 14:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -9.0
	add_child(_music)
	_music.finished.connect(func(): if _music.stream: _music.play())
	_build_synths()
	_build_engine()

func _build_engine() -> void:
	# its own bus, so letting go of the throttle can muffle the engine and nothing else
	var bus := AudioServer.bus_count
	AudioServer.add_bus(bus)
	AudioServer.set_bus_name(bus, "Bike")
	AudioServer.set_bus_send(bus, "Master")
	_eng_lpf = AudioEffectLowPassFilter.new()
	_eng_lpf.cutoff_hz = 2000.0
	_eng_lpf.resonance = 0.35
	AudioServer.add_bus_effect(bus, _eng_lpf)
	for i in 5:
		var p := AudioStreamPlayer.new()
		p.bus = "Bike"
		# web plays sounds as browser "samples" by default, which skips bus effects
		p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		add_child(p)
		_eng.append(p)

func _stream(name: String) -> AudioStream:
	if _synth.has(name):
		return _synth[name]
	if not _cache.has(name):
		_cache[name] = load("res://assets/sfx/%s.ogg" % name)
	return _cache[name]

func play(name: String, vol_db := 0.0, pitch := 1.0) -> void:
	if not Save.setting("sound"):
		return
	var nm := name
	if _groups.has(name):
		var g: Array = _groups[name]
		nm = g[randi() % g.size()]
	var s := _stream(nm)
	if s == null:
		return
	var p: AudioStreamPlayer = null
	for q in _pool:
		if not q.playing:
			p = q
			break
	if p == null:
		p = _pool[randi() % _pool.size()]
	p.stream = s
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.play()

func vibrate(ms: int) -> void:
	if Save.setting("vibrate") and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)

# --- music -------------------------------------------------------------------
const TRACKS := ["menu", "w1", "w2", "w3", "w4", "w5", "w6"]

func music(track: String) -> void:
	if not Save.setting("music") or OS.get_cmdline_user_args().has("--no-music"):
		_music.stop()
		_music_idx = -1
		return
	var path := "res://assets/music/%s.ogg" % track
	if not ResourceLoader.exists(path):
		path = "res://assets/music/%s.mp3" % track
	if not ResourceLoader.exists(path):
		return
	if _music.stream and _music.stream.resource_path == path and _music.playing:
		return
	var st = load(path)
	if st is AudioStreamOggVorbis:
		st.loop = true
	elif st is AudioStreamMP3:
		st.loop = true
	_music.stream = st
	_music.play()

func music_stop() -> void:
	_music.stop()

func music_duck(on: bool) -> void:
	var t := create_tween()
	t.tween_property(_music, "volume_db", -18.0 if on else -9.0, 0.3)

# --- engine ------------------------------------------------------------------
## Start or stop the engine. style is the bike's style; leave it out to keep the current engine.
func engine(on: bool, style := "") -> void:
	if style != "":
		var kind: String = STYLE_ENGINE.get(style, "single")
		if kind != _eng_kind:
			_eng_kind = kind
			for i in _eng.size():
				_eng[i].stop()
				var st: AudioStreamOggVorbis = _stream("engine/%s_%d" % [kind, i])
				st.loop = true
				_eng[i].stream = st
		_eng_rpm = ENGINES[kind].idle
		_eng_gear = 0
	_eng_on = on and Save.setting("sound")
	_eng_was_thr = false
	_eng_pop_t = -1.0

## Every frame from the bike: wheel speed (share of top speed), throttle 0..1, wheels off the ground.
func engine_set(speed: float, throttle: float, airborne := false) -> void:
	_eng_speed = clampf(speed, 0.0, 1.3)
	_eng_thr_in = clampf(throttle, 0.0, 1.0)
	_eng_air = airborne

## Stop every sound before the game quits (a playing stream could crash Godot on shutdown).
func shutdown() -> void:
	_eng_on = false
	for p in _eng:
		p.stop()
		p.stream = null
	_eng_kind = ""
	if _music:
		_music.stop()
	for p in _pool:
		p.stop()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		shutdown()

func _process(delta: float) -> void:
	if _eng_kind == "":
		return
	_eng_vol = move_toward(_eng_vol, 1.0 if _eng_on else 0.0, delta * 7.0)
	if _eng_vol <= 0.0:
		for p in _eng:
			if p.playing:
				p.stop()
		return
	var d: Dictionary = ENGINES[_eng_kind]
	var idle: float = d.idle
	var red: float = d.red
	var electric := _eng_kind == "electric"
	# revs: from the wheel through the gearbox; a slipping clutch near standstill; free in the air
	_eng_shift = maxf(0.0, _eng_shift - delta)
	var target: float
	if electric:
		target = idle + (red - idle) * minf(1.0, _eng_speed + _eng_thr_in * 0.08)
	elif _eng_air:
		target = red * 0.97 if _eng_thr_in > 0.1 else lerpf(idle, red, 0.28)
	else:
		if _eng_gear < GEARS.size() - 1 and _eng_speed > GEARS[_eng_gear] * 0.95:
			_eng_gear += 1
			if _eng_thr_in > 0.1:
				_eng_shift = 0.11
		elif _eng_gear > 0 and _eng_speed < GEARS[_eng_gear - 1] * 0.62:
			_eng_gear -= 1
		target = red * _eng_speed / GEARS[_eng_gear]
		var slip := idle + (red - idle) * 0.34 * _eng_thr_in
		target = clampf(maxf(target, slip if _eng_gear == 0 else idle), idle, red)
	var rate := 7.0 if electric else (16.0 if _eng_shift > 0.0 else (9.0 if target > _eng_rpm else 5.0))
	_eng_rpm = lerpf(_eng_rpm, target, 1.0 - exp(-delta * rate))
	var pull := 0.0 if _eng_shift > 0.0 else _eng_thr_in
	_eng_load = lerpf(_eng_load, pull, 1.0 - exp(-delta * 14.0))
	var hot := clampf((_eng_rpm - idle) / (red - idle), 0.0, 1.0)
	_eng_lpf.cutoff_hz = lerpf(2200.0 + 1200.0 * hot, 6500.0 + 5000.0 * hot, _eng_load)
	# a touch of life at idle, and the limiter's stutter when it's held flat out in the air
	var wob := 1.0 + 0.012 * (1.0 - hot) * sin(Time.get_ticks_msec() * 0.011)
	var gain := lerpf(0.55, 1.0, _eng_load) * lerpf(0.8, 1.0, hot) * _eng_vol
	if _eng_air and not electric and _eng_rpm > red * 0.94 and fmod(Time.get_ticks_msec() * 0.001, 0.09) < 0.03:
		gain *= 0.55
	# the two loops nearest these revs, crossfaded at equal power and pitched to fit
	var bands: Array = d.rpm
	var hi := 1
	while hi < bands.size() - 1 and _eng_rpm > bands[hi]:
		hi += 1
	var lo := hi - 1
	var x := clampf(log(_eng_rpm / bands[lo]) / log(float(bands[hi]) / bands[lo]), 0.0, 1.0)
	for i in _eng.size():
		var g := cos(x * PI * 0.5) if i == lo else (sin(x * PI * 0.5) if i == hi else 0.0)
		var p := _eng[i]
		if g < 0.02:
			if p.playing:
				p.stop()
			continue
		p.pitch_scale = clampf(_eng_rpm / bands[i] * wob, 0.4, 2.5)
		p.volume_db = ENGINE_DB + linear_to_db(g * gain)
		if not p.playing:
			p.play(randf() * 1.5)
	# shut the throttle at high revs: unburnt fuel pops in the pipe
	var on_thr := _eng_thr_in > 0.5
	if _eng_was_thr and not on_thr and hot > 0.55 and randf() < d.pops:
		_eng_pop_t = randf_range(0.08, 0.2)
	_eng_was_thr = on_thr
	if _eng_pop_t >= 0.0:
		_eng_pop_t -= delta
		if _eng_pop_t < 0.0:
			play("engine/pop_%d" % (randi() % 3), -9.0, randf_range(0.85, 1.15))
			if randf() < 0.45 and not on_thr:
				_eng_pop_t = randf_range(0.07, 0.22)

# --- procedural one-shots -----------------------------------------------------
func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = int(MIX)
	w.stereo = false
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var v := int(clampf(samples[i], -1.0, 1.0) * 32000.0)
		bytes.encode_s16(i * 2, v)
	w.data = bytes
	return w

func _build_synths() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# coin: two bright tones
	var a := PackedFloat32Array()
	var n := int(MIX * 0.22)
	a.resize(n)
	for i in n:
		var t := i / MIX
		var f := 1318.0 if t < 0.06 else 1760.0
		var env := exp(-t * 18.0) if t < 0.06 else exp(-(t - 0.06) * 14.0)
		a[i] = (sin(TAU * f * t) * 0.6 + sin(TAU * f * 2.0 * t) * 0.15) * env * 0.7
	_synth["coin"] = _wav(a)
	# whoosh (flip): filtered noise swell
	n = int(MIX * 0.45)
	a = PackedFloat32Array(); a.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / n
		var env := sin(PI * t)
		lp += (rng.randf_range(-1, 1) - lp) * (0.05 + 0.25 * env)
		a[i] = lp * env * 1.6
	_synth["whoosh"] = _wav(a)
	# explosion: low noise boom
	n = int(MIX * 1.1)
	a = PackedFloat32Array(); a.resize(n)
	lp = 0.0
	var lp2 := 0.0
	for i in n:
		var t := i / MIX
		var env := exp(-t * 4.0)
		lp += (rng.randf_range(-1, 1) - lp) * 0.12
		lp2 += (lp - lp2) * 0.2
		a[i] = (lp2 * 3.0 + sin(TAU * (55.0 - t * 30.0) * t) * 0.5) * env
	_synth["boom"] = _wav(a)
	# splash
	n = int(MIX * 0.8)
	a = PackedFloat32Array(); a.resize(n)
	lp = 0.0
	for i in n:
		var t := i / MIX
		var env := exp(-t * 5.0) * (1.0 - exp(-t * 60.0))
		lp += (rng.randf_range(-1, 1) - lp) * (0.6 - t * 0.5)
		a[i] = lp * env * 0.9
	_synth["splash"] = _wav(a)
	# boost: rising zap
	n = int(MIX * 0.5)
	a = PackedFloat32Array(); a.resize(n)
	var ph := 0.0
	for i in n:
		var t := i / MIX
		ph += (220.0 + t * 1400.0) / MIX
		a[i] = (fmod(ph, 1.0) * 2.0 - 1.0) * 0.35 * exp(-t * 3.0)
	_synth["boost"] = _wav(a)
	# flip bonus ding
	n = int(MIX * 0.5)
	a = PackedFloat32Array(); a.resize(n)
	for i in n:
		var t := i / MIX
		a[i] = (sin(TAU * 880.0 * t) + sin(TAU * 1320.0 * t) * 0.6 + sin(TAU * 1760.0 * t) * 0.3) * exp(-t * 7.0) * 0.35
	_synth["ding"] = _wav(a)
