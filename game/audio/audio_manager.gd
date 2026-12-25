extends Node
## Original procedural audio: every sound is synthesised at startup into PCM buffers (no external files).
## Ambience loops (birds, dripping water, parit water, rain), a kapcai engine loop and one-shot SFX.

const RATE := 22050

static var library: Dictionary = {}
var streams: Dictionary = {}
var night := false
var location := ""
var scene_timer := 1.5
var foot_distance := 0.
var left_step := true
var previous := Vector3.INF
var amb_player: AudioStreamPlayer
var rain_player: AudioStreamPlayer
var motor_player: AudioStreamPlayer
var pool: Array = []
var pool_idx: int = 0
var sfx_volume: float = 0.9
var amb_volume: float = 0.8
var _amb_target_db: float = -10.0
var _rain_target_db: float = -80.0
var _motor_target_db: float = -80.0
var drip_timer: float = 0.6
var bird_timer: float = 3.0
var rand := RandomNumberGenerator.new()
var near_water: bool = false
var water_kind: String = ""
var rain_on: bool = false
var rng_seed := 77

func _ready() -> void:
	rand.seed = rng_seed
	if library.is_empty():
		_build_streams()
		library = streams
	else:
		streams = library
	amb_player = _make_player("Ambience", true)
	rain_player = _make_player("Ambience", true)
	motor_player = _make_player("SFX", true)
	amb_player.stream = streams["ambience"]
	rain_player.stream = streams["rain"]
	motor_player.stream = streams["motor"]
	for i in range(10):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		pool.append(p)
	amb_player.play()
	rain_player.play()
	motor_player.play()

func _make_player(bus: String, loop: bool) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.volume_db = -80.0
	p.stream_paused = false
	add_child(p)
	return p

func _set_stream(p: AudioStreamPlayer, name: String) -> void:
	p.stream = streams[name]

func apply_settings(settings: Dictionary) -> void:
	sfx_volume = float(settings.get("sfx", 0.9))
	amb_volume = float(settings.get("ambience", 0.8))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(maxf(sfx_volume, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Ambience"), linear_to_db(maxf(amb_volume, 0.0001)))

func play(name: String, volume_db: float = 0.0, pitch: float = 1.0, pitch_rand: float = 0.0) -> void:
	if not streams.has(name):
		return
	var p: AudioStreamPlayer = pool[pool_idx]
	pool_idx = (pool_idx + 1) % pool.size()
	p.bus = "Ambience" if name in ["bird","drip","crickets","cups","cluck","water"] else "SFX"
	p.stream = streams[name]
	p.volume_db = volume_db
	p.pitch_scale = pitch + (rand.randf_range(-pitch_rand, pitch_rand) if pitch_rand > 0.0 else 0.0)
	p.play()

func set_weather(rain: bool, heavy: bool) -> void:
	rain_on = rain
	_rain_target_db = (-11.0 if heavy else -17.0) if rain else -80.0

func set_moving(mode: String, speed: float) -> void:
	if mode == "kapcai":
		motor_player.pitch_scale = clampf(.84+absf(speed)*.057,.84,1.69)
		_motor_target_db = clampf(-16.0 + speed * 0.6, -16.0, -6.0)
	else:
		_motor_target_db = -80.0

func set_place(water_kind_name: String, raining: bool) -> void:
	water_kind = water_kind_name
	# ambience gets a little quieter while raining so the rain can breathe
	_amb_target_db = -13.0 if raining else (-9.0 if water_kind_name != "" else -12.0)

func set_context(place: String, after_dusk: bool) -> void:
	if location != place:
		location = place
		scene_timer = .75
	night = after_dusk

func walk(pos: Vector3, moving: bool, wet: bool) -> void:
	var step := previous.distance_to(pos)
	previous = pos
	if not moving or step>.86:
		foot_distance=0.
		return
	foot_distance += step
	if foot_distance<.78: return
	foot_distance = fmod(foot_distance,.78)
	left_step = not left_step
	play("squelch" if wet else "foot",-15.,.96 if left_step else 1.07,.07)

func _exit_tree() -> void:
	for node in get_children():
		if node is AudioStreamPlayer:
			node.stop()
			node.stream = null

func _process(delta: float) -> void:
	# smooth loop volumes
	_fade(amb_player, _amb_target_db, delta, 2.5)
	_fade(rain_player, _rain_target_db, delta, 3.0)
	_fade(motor_player, _motor_target_db, delta, 6.0)
	scene_timer -= delta
	if scene_timer <= 0.:
		scene_timer = rand.randf_range(3.1,6.5)
		match location:
			"warung","market":
				play("cups",-17.,1.,.18)
			"home":
				if not night: play("cluck",-17.,1.,.12)
			"river":
				play("water",-12.,.88,.22)
	if rain_on or water_kind!="":
		drip_timer -= delta
		if drip_timer <= 0.:
			drip_timer = rand.randf_range(.57,2.3) if rain_on else rand.randf_range(2.7,5.5)
			play("drip",rand.randf_range(-23.,-17.),1.,.23)
	if not rain_on:
		bird_timer -= delta
		if bird_timer <= 0.:
			bird_timer = rand.randf_range(2.1,4.7) if night else rand.randf_range(4.,10.)
			play("crickets" if night else "bird",rand.randf_range(-25.,-17.),1.,.18)

func _fade(p: AudioStreamPlayer, target: float, delta: float, speed: float) -> void:
	if absf(p.volume_db - target) < 0.3:
		p.volume_db = target
		return
	p.volume_db = move_toward(p.volume_db, target, speed * delta * 20.0)

# ================================================================ synthesis
func _wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var n := samples.size()
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		# IMPORTANT (Android crash fix, v1.0.1): the loop end must stay strictly inside the sample
		# data. Godot 4.7.2's Android mixer (AudioStreamPlaybackWAV::_mix_internal, AudioTrack
		# thread) reads past the buffer when loop_end reaches the sample count and the app dies
		# with SIGSEGV a couple of seconds after launch (godotengine/godot#126555).
		# Looping n - 1 samples is seamless (one skipped sample at 22 kHz) and safe.
		w.loop_end = maxi(n - 1, 1)
	return w

func _buf(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * RATE))
	b.fill(0.0)
	return b

func _tone(b: PackedFloat32Array, start_s: float, dur_s: float, f0: float, f1: float, amp: float, decay: float = 5.0, wave: int = 0, attack: float = 0.005) -> void:
	var i0 := int(start_s * RATE)
	var n := int(dur_s * RATE)
	var phase := 0.0
	for i in n:
		var idx := i0 + i
		if idx < 0 or idx >= b.size():
			continue
		var tt := float(i) / RATE
		var u := float(i) / float(maxi(n - 1, 1))
		var fr := f0 + (f1 - f0) * u
		phase += TAU * fr / RATE
		var s := sin(phase)
		if wave == 1:
			s = 1.0 if s > 0.0 else -1.0
			s *= 0.6
		elif wave == 2:
			s = sin(phase) + 0.35 * sin(phase * 2.0) + 0.18 * sin(phase * 3.0)
		var env := exp(-tt * decay) * minf(tt / maxf(attack, 0.0005), 1.0)
		b[idx] += s * amp * env

func _noise_burst(b: PackedFloat32Array, start_s: float, dur_s: float, amp: float, decay: float, lp: float = 0.5, hp: float = 0.0) -> void:
	var i0 := int(start_s * RATE)
	var n := int(dur_s * RATE)
	var prev := 0.0
	var prev_out := 0.0
	for i in n:
		var idx := i0 + i
		if idx < 0 or idx >= b.size():
			continue
		var tt := float(i) / RATE
		var w := rand.randf_range(-1.0, 1.0)
		prev = prev + lp * (w - prev)
		var s := prev
		if hp > 0.0:
			s = prev - prev_out + (1.0 - hp) * 0.0
			prev_out = prev
		b[idx] += s * amp * exp(-tt * decay) * minf(tt * 400.0, 1.0)

func _build_streams() -> void:
	# ---- drip: "plink" of water from the roof
	var b := _buf(0.22)
	_tone(b, 0.0, 0.2, 780.0, 1500.0, 0.5, 16.0)
	_tone(b, 0.0, 0.05, 2100.0, 2600.0, 0.18, 30.0)
	streams["drip"] = _wav(b)

	# ---- bird: two quick chirps
	b = _buf(0.5)
	_tone(b, 0.0, 0.11, 2300.0, 3200.0, 0.32, 9.0, 2)
	_tone(b, 0.14, 0.1, 2900.0, 2100.0, 0.28, 10.0, 2)
	_tone(b, 0.26, 0.14, 2500.0, 3400.0, 0.26, 8.0, 2)
	streams["bird"] = _wav(b)

	# ---- ambience: slow parit water + distant insects (4 s seamless loop)
	b = _buf(4.0)
	var prev := 0.0
	var prev2 := 0.0
	for i in b.size():
		var tt := float(i) / RATE
		var w := rand.randf_range(-1.0, 1.0)
		prev = prev + 0.08 * (w - prev)
		prev2 = prev2 + 0.35 * (prev - prev2)
		var mod := 0.6 + 0.4 * sin(TAU * tt / 4.0 * 3.0) * sin(TAU * tt / 4.0)
		var fade := minf(float(i) / (RATE * 0.05), 1.0) * minf(float(b.size() - i) / (RATE * 0.05), 1.0)
		b[i] = (prev*.31 + (prev - prev2) * 0.45 * mod) * fade
	streams["ambience"] = _wav(b,true)
	b = _buf(3.08)
	_noise_burst(b,0.,3.06,.5,.99,.27)
	_tone(b, 0.35, 0.16, 900.0, 1500.0, 0.07, 14.0)
	_tone(b, 1.5, 0.14, 1000.0, 1700.0, 0.06, 14.0)
	_tone(b, 2.7, 0.2, 820.0, 1400.0, 0.07, 13.0)
	streams["water"] = _wav(b)

	# ---- rain loop (3 s)
	b = _buf(3.0)
	var lp1 := 0.0
	var lp2 := 0.0
	for i in b.size():
		var w := rand.randf_range(-1.0, 1.0)
		lp1 += 0.45 * (w - lp1)
		lp2 += 0.05 * (w - lp2)
		var fade := minf(float(i) / (RATE * 0.08), 1.0) * minf(float(b.size() - i) / (RATE * 0.08), 1.0)
		b[i] = (lp1 * 0.24 + lp2 * 0.5) * fade
	streams["rain"] = _wav(b, true)

	# ---- kapcai engine loop (1.2 s)
	b = _buf(1.2)
	for i in b.size():
		var tt := float(i) / RATE
		var p := fmod(tt, 0.12) / 0.12
		var saw := (p * 2.0 - 1.0)
		var pulse := exp(-p * 4.5)
		var s := saw * 0.35 * (0.5 + 0.5 * pulse) + sin(TAU * 58.0 * tt) * 0.35 + sin(TAU * 116.0 * tt) * 0.12
		var fade := minf(float(i) / (RATE * 0.02), 1.0) * minf(float(b.size() - i) / (RATE * 0.02), 1.0)
		b[i] = s * 0.6 * fade
	streams["motor"] = _wav(b, true)

	# ---- UI tap
	b = _buf(0.07)
	_tone(b, 0.0, 0.06, 660.0, 520.0, 0.4, 40.0, 2)
	streams["tap"] = _wav(b)

	# ---- coin / sale
	b = _buf(0.34)
	_tone(b, 0.0, 0.12, 1320.0, 1320.0, 0.35, 10.0, 2)
	_tone(b, 0.09, 0.22, 1760.0, 1760.0, 0.35, 10.0, 2)
	streams["coin"] = _wav(b)

	# ---- success jingle
	b = _buf(0.8)
	_tone(b, 0.0, 0.22, 523.0, 523.0, 0.32, 5.0, 2)
	_tone(b, 0.12, 0.22, 659.0, 659.0, 0.32, 5.0, 2)
	_tone(b, 0.24, 0.45, 784.0, 784.0, 0.34, 4.0, 2)
	streams["success"] = _wav(b)

	# ---- fail / soft thud
	b = _buf(0.5)
	_tone(b, 0.0, 0.22, 392.0, 370.0, 0.32, 6.0, 2)
	_tone(b, 0.16, 0.3, 294.0, 262.0, 0.3, 6.0, 2)
	streams["fail"] = _wav(b)

	# ---- splash
	b = _buf(0.45)
	_noise_burst(b, 0.0, 0.4, 0.65, 9.0, 0.35)
	_tone(b, 0.02, 0.2, 320.0, 150.0, 0.22, 12.0)
	streams["splash"] = _wav(b)

	# ---- reel tick
	b = _buf(0.06)
	_noise_burst(b, 0.0, 0.05, 0.5, 60.0, 0.8)
	streams["reel"] = _wav(b)

	# ---- chop (rubber tap / sack)
	b = _buf(0.16)
	_tone(b, 0.0, 0.14, 190.0, 90.0, 0.55, 26.0)
	_noise_burst(b, 0.0, 0.06, 0.3, 50.0, 0.5)
	streams["chop"] = _wav(b)

	# ---- pluck / fruit pick
	b = _buf(0.2)
	_tone(b, 0.0, 0.18, 420.0, 700.0, 0.35, 22.0, 2)
	streams["pluck"] = _wav(b)

	# ---- kenduri motif (gamelan-ish 4 notes)
	b = _buf(1.4)
	_tone(b, 0.0, 0.5, 392.0, 392.0, 0.26, 3.0, 2)
	_tone(b, 0.2, 0.5, 440.0, 440.0, 0.26, 3.0, 2)
	_tone(b, 0.4, 0.5, 587.0, 587.0, 0.28, 3.0, 2)
	_tone(b, 0.62, 0.7, 523.0, 523.0, 0.26, 2.6, 2)
	streams["kenduri"] = _wav(b)

	# Rice straw, damp earth and soles on the lane.
	for wet in [false,true]:
		b = _buf(.24)
		_noise_burst(b,0.,.16,.85,31.,.12)
		_noise_burst(b,.055,.163,.48,28.,.28 if wet else .61)
		_tone(b,.015,.118,117.,62.,.38,33.)
		if wet:
			for j in 9:
				_tone(b,rand.randf_range(.03,.12),.06,rand.randf_range(306.,842.),1030.,.07,56.)
		streams["squelch" if wet else "foot"] = _wav(b)

	b = _buf(.94)
	for j in 3:
		var start := [.0,.214,.616][j] as float
		for hz in [1281.,2360.,4192.]:
			_tone(b,start,.298,hz,hz*.997,.166,18.,0,.001)
		_noise_burst(b,start,.095,.3,40.)
	streams["cups"] = _wav(b)

	b = _buf(.71)
	for i in 3:
		var onset := .155*i+.063*i*i
		_tone(b,onset,.097,490.+i*62,266.,.38,18.,2)
		_tone(b,onset,.082,1040.,637.,.17,24.,2)
		_noise_burst(b,onset,.1,.33,27.,.29)
	streams["cluck"] = _wav(b)
	b = _buf(1.39)
	for i in 4:
		for j in 4:
			_tone(b,.33*i+.032*j,.026,3718.,4056.,.158,47.,0,.004)
	streams["crickets"] = _wav(b)
