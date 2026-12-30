class_name SoundFX
extends RefCounted
## Biblioteca de audio acogedor (44.1 kHz stereo Vorbis .ogg fabricados en assets/audio/)
## con caché en memoria, bucles sin saltos y respaldo procedural WAV.

const SAMPLE_RATE := 22050
const AUDIO_DIR := "res://assets/audio/"
const POOL_SIZE := 8
const MIN_RETRIGGER_MS := 45
static var _cache: Dictionary = {}
static var _music_cache: Dictionary = {}
static var _pool: Array[AudioStreamPlayer] = []
static var _pool_idx: int = 0
static var _last_play_ms: Dictionary = {}


static func get_tone(kind: String) -> AudioStream:
	if _cache.has(kind):
		return _cache[kind] as AudioStream

	var ogg_path := AUDIO_DIR + "sfx_" + kind + ".ogg"
	if ResourceLoader.exists(ogg_path):
		var ogg := load(ogg_path) as AudioStreamOggVorbis
		if ogg != null:
			if kind == "trimmer_idle" or kind == "trimmer_cut":
				ogg.loop = true
			_cache[kind] = ogg
			return ogg

	var stream := _fallback_wav(kind)
	_cache[kind] = stream
	return stream


static func get_music(track_id: String) -> AudioStream:
	if _music_cache.has(track_id):
		return _music_cache[track_id] as AudioStream
	var ogg_path := AUDIO_DIR + "music_" + track_id + ".ogg"
	if ResourceLoader.exists(ogg_path):
		var ogg := load(ogg_path) as AudioStreamOggVorbis
		if ogg != null:
			ogg.loop = true
			_music_cache[track_id] = ogg
			return ogg
	return null


static func play_one_shot(host: Node, kind: String, pitch: float = 1.0, volume_db: float = 0.0, jitter: float = 0.0) -> void:
	if host == null or not host.is_inside_tree():
		return
	var now_ms: int = Time.get_ticks_msec()
	var prev_ms: int = int(_last_play_ms.get(kind, 0))
	if now_ms - prev_ms < MIN_RETRIGGER_MS:
		return
	_last_play_ms[kind] = now_ms

	var tree := host.get_tree()
	if tree == null or tree.root == null:
		return
	# Pool reutilizable de AudioStreamPlayer (cero alloc/queue_free por clic o cobro!)
	for i in range(_pool.size() - 1, -1, -1):
		if not is_instance_valid(_pool[i]):
			_pool.remove_at(i)
	while _pool.size() < POOL_SIZE:
		var np := AudioStreamPlayer.new()
		np.name = "SfxPool_%d" % _pool.size()
		GameState.add_child(np)
		_pool.append(np)

	var p: AudioStreamPlayer = _pool[_pool_idx % _pool.size()]
	_pool_idx = (_pool_idx + 1) % _pool.size()
	p.stream = get_tone(kind)
	p.pitch_scale = pitch + (randf_range(-jitter, jitter) if jitter > 0.0 else 0.0)
	p.volume_db = volume_db
	p.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	p.play()


static func _fallback_wav(kind: String) -> AudioStreamWAV:
	match kind:
		"pickup", "water_cast", "reel_tick", "ui_open":
			return _make_pop_wav(420.0, 800.0, 0.08, 0.24, 0.35)
		"drop", "ui_close":
			return _make_pop_wav(340.0, 145.0, 0.09, 0.26, 0.15)
		"cash":
			return _make_cha_ching_wav()
		"sell", "water_bite":
			return _make_coin_wav(1318.5, 1975.5, 0.16, 0.18)
		"tick":
			return _make_pop_wav(920.0, 1280.0, 0.04, 0.16, 0.2)
		"buy", "fish_catch", "barge_unload":
			return _make_arpeggio_wav([523.25, 659.25, 783.99, 1046.5], 0.07, 0.18, 0.24)
		"produce":
			return _make_bell_wav(1174.66, 0.18, 0.11)
		"repair":
			return _make_arpeggio_wav([460.0, 620.0, 980.0], 0.055, 0.14, 0.22)
		"break":
			return _make_buzz_wav(260.0, 110.0, 0.26, 0.22)
		"harvest", "cacao_knock":
			return _make_pop_wav(620.0, 210.0, 0.085, 0.24, 0.30)
		"trimmer_idle":
			return _make_trimmer_loop_wav(false)
		"trimmer_cut":
			return _make_trimmer_loop_wav(true)
		"upgrade", "treasure_chime", "fever_chime":
			return _make_arpeggio_wav([440.0, 554.37, 659.25, 880.0, 1108.73], 0.055, 0.22, 0.24)
		"barge_horn":
			return _make_bell_wav(220.0, 0.65, 0.18)
		_:
			return _make_pop_wav(440.0, 440.0, 0.05, 0.15, 0.0)


static func _pack_pcm(samples: PackedFloat32Array) -> AudioStreamWAV:
	var count: int = samples.size()
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var v: float = clampf(samples[i], -1.0, 1.0)
		var s: int = clampi(int(v * 32767.0), -32768, 32767)
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = data
	return wav


static func _make_pop_wav(f_start: float, f_end: float, duration: float, volume: float, harmonic: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var out := PackedFloat32Array()
	out.resize(count)
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(maxi(1, count - 1))
		var freq: float = lerpf(f_start, f_end, pow(t, 0.7))
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = clampf(t / 0.08, 0.0, 1.0) * pow(1.0 - t, 1.35) * volume
		out[i] = (sin(phase) + sin(phase * 2.0) * harmonic) * env
	return _pack_pcm(out)


static func _make_coin_wav(f1: float, f2: float, duration: float, volume: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var out := PackedFloat32Array()
	out.resize(count)
	var p1: float = 0.0
	var p2: float = 0.0
	for i in range(count):
		var time_s: float = float(i) / float(SAMPLE_RATE)
		p1 += TAU * f1 / float(SAMPLE_RATE)
		p2 += TAU * f2 / float(SAMPLE_RATE)
		if time_s < 0.055:
			out[i] = sin(p1) * exp(-time_s * 34.0) * volume
		else:
			var lt: float = time_s - 0.055
			out[i] = (sin(p2) * 0.8 + sin(p2 * 2.0) * 0.2) * exp(-lt * 18.0) * volume
	return _pack_pcm(out)


static func _make_cha_ching_wav() -> AudioStreamWAV:
	var duration: float = 0.56
	var count: int = int(SAMPLE_RATE * duration)
	var out := PackedFloat32Array()
	out.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 202612
	var prev_noise: float = 0.0
	var bell_freqs := [2093.0, 2637.02, 3135.96, 4186.01]
	var bell_amps := [0.42, 0.28, 0.22, 0.14]
	var bell_phases := [0.0, 0.0, 0.0, 0.0]
	for i in range(count):
		var time_s: float = float(i) / float(SAMPLE_RATE)
		var sample: float = 0.0
		if time_s < 0.11:
			var raw: float = rng.randf_range(-1.0, 1.0)
			var hp: float = raw - prev_noise * 0.82
			prev_noise = raw
			sample += hp * clampf(time_s / 0.008, 0.0, 1.0) * exp(-time_s * 32.0) * 0.28
		if time_s >= 0.075:
			var bt: float = time_s - 0.075
			var ring: float = 0.0
			for b in range(bell_freqs.size()):
				bell_phases[b] += TAU * bell_freqs[b] / float(SAMPLE_RATE)
				ring += sin(bell_phases[b]) * bell_amps[b] * exp(-bt * (6.8 if b < 2 else 11.5))
			sample += ring * clampf(bt / 0.004, 0.0, 1.0) * 0.50
		out[i] = sample
	return _pack_pcm(out)


static func _make_bell_wav(freq: float, duration: float, volume: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var out := PackedFloat32Array()
	out.resize(count)
	var p1: float = 0.0
	var p2: float = 0.0
	for i in range(count):
		var time_s: float = float(i) / float(SAMPLE_RATE)
		p1 += TAU * freq / float(SAMPLE_RATE)
		p2 += TAU * (freq * 2.0) / float(SAMPLE_RATE)
		out[i] = (sin(p1) * 0.8 + sin(p2) * 0.25) * clampf(time_s / 0.005, 0.0, 1.0) * exp(-time_s * 18.0) * volume
	return _pack_pcm(out)


static func _make_arpeggio_wav(notes: Array, step_s: float, tail_s: float, volume: float) -> AudioStreamWAV:
	var duration: float = step_s * float(notes.size() - 1) + tail_s
	var count: int = int(SAMPLE_RATE * duration)
	var out := PackedFloat32Array()
	out.resize(count)
	for n in range(notes.size()):
		var start_i: int = int(float(n) * step_s * SAMPLE_RATE)
		var note_len: float = tail_s if n == notes.size() - 1 else (step_s + 0.08)
		var end_i: int = mini(count, start_i + int(note_len * SAMPLE_RATE))
		var freq: float = float(notes[n])
		var phase: float = 0.0
		for i in range(start_i, end_i):
			var lt: float = float(i - start_i) / float(SAMPLE_RATE)
			phase += TAU * freq / float(SAMPLE_RATE)
			out[i] += (sin(phase) * 0.8 + sin(phase * 2.0) * 0.2) * clampf(lt / 0.005, 0.0, 1.0) * exp(-lt * 11.0) * volume
	return _pack_pcm(out)


static func _make_buzz_wav(f_start: float, f_end: float, duration: float, volume: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var out := PackedFloat32Array()
	out.resize(count)
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(maxi(1, count - 1))
		phase += TAU * lerpf(f_start, f_end, t) / float(SAMPLE_RATE)
		var tri: float = absf(fmod(phase / PI, 2.0) - 1.0) * 2.0 - 1.0
		out[i] = (tri * 0.7 + sin(phase) * 0.3) * clampf(t / 0.05, 0.0, 1.0) * (1.0 - t) * volume
	return _pack_pcm(out)


static func _make_trimmer_loop_wav(cutting: bool) -> AudioStreamWAV:
	var duration: float = 0.50
	var count: int = int(SAMPLE_RATE * duration)
	var out := PackedFloat32Array()
	out.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9091 if cutting else 4041
	var prev_n: float = 0.0
	var base_hz: float = 96.0 if cutting else 54.0
	var chop_hz: float = 16.0 if cutting else 8.0
	var vol: float = 0.28 if cutting else 0.20
	for i in range(count):
		var time_s: float = float(i) / float(SAMPLE_RATE)
		var w1: float = sin(TAU * base_hz * time_s)
		var w2: float = sin(TAU * base_hz * 2.0 * time_s)
		var raw: float = rng.randf_range(-1.0, 1.0)
		var hp: float = raw - prev_n * (0.72 if cutting else 0.90)
		prev_n = raw
		var pulse: float = 0.65 + 0.35 * sin(TAU * chop_hz * time_s)
		out[i] = clampf(((w1 * 0.55 + w2 * 0.30) * pulse + hp * (0.30 if cutting else 0.08) * pulse) * vol, -1.0, 1.0)
	var wav := _pack_pcm(out)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	return wav


static func stop_all() -> void:
	for player in _pool:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
	_pool.clear()
	_cache.clear()
	_music_cache.clear()
