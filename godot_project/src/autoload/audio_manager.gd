extends Node

## Pure GDScript Procedural Combat SFX Synthesizer (Zero External Audio Dependencies!)
## Synthesizes crisp Monster Hunter-inspired katana slashes, meaty weakpoint crunches,
## metallic Valor GP "TING-SHING!", Adept J-Evade time chimes, wyvern roars, tail grinds, and part breaks!

const SAMPLE_RATE: int = 44100
const BGM_RATE: int = 22050
const POOL_SIZE: int = 16

var muted: bool = false
var master_volume: float = 0.62

var _players: Array[AudioStreamPlayer] = []
var _next_idx: int = 0
var _cache: Dictionary = {}
var _bgm_normal: AudioStreamPlayer = null
var _bgm_rage: AudioStreamPlayer = null
var _bgm_norm_mix: float = 0.0
var _bgm_rage_mix: float = 0.0


func _ready() -> void:
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_prebake_sfx()
	_prebake_bgm()


func _load_sfx(path: String, fallback: AudioStream) -> AudioStream:
	if ResourceLoader.exists(path):
		var s := load(path) as AudioStream
		if s != null:
			return s
	return fallback


func _prebake_sfx() -> void:
	_cache[&"slash_light"] = _load_sfx("res://assets/sfx/slash_light.wav", _bake_noise_sweep(0.14, 1750.0, 520.0, 0.42, 420.0, 180.0, 0.14))
	_cache[&"slash_heavy"] = _load_sfx("res://assets/sfx/slash_heavy.wav", _bake_noise_sweep(0.21, 1180.0, 260.0, 0.56, 280.0, 95.0, 0.24))
	_cache[&"slash_spirit"] = _load_sfx("res://assets/sfx/slash_spirit.wav", _bake_noise_sweep(0.24, 2100.0, 460.0, 0.58, 720.0, 290.0, 0.22))
	_cache[&"hit_normal"] = _load_sfx("res://assets/sfx/hit_normal.ogg", _bake_impact(0.12, 145.0, 58.0, 0.52, 0.35))
	_cache[&"hit_weak"] = _load_sfx("res://assets/sfx/hit_weak.ogg", _bake_impact(0.18, 195.0, 48.0, 0.78, 0.62))
	_cache[&"hit_crit"] = _load_sfx("res://assets/sfx/hit_crit.ogg", _bake_chord(0.16, [1480.0, 2220.0], 0.35))
	_cache[&"hit_bounce"] = _load_sfx("res://assets/sfx/hit_bounce.wav", _bake_metallic_ring(0.22, [1920.0, 1340.0, 980.0], 0.46))
	_cache[&"valor_gp"] = _load_sfx("res://assets/sfx/valor_gp.ogg", _bake_metallic_ring(0.52, [1568.0, 2350.0, 3136.0, 185.0], 0.62))
	_cache[&"adept_evade"] = _bake_tone_glide(0.28, 520.0, 1680.0, 0.48, 0.28)
	_cache[&"valor_sheathe"] = _load_sfx("res://assets/sfx/valor_sheathe.wav", _bake_tone_glide(0.22, 920.0, 440.0, 0.44, 0.34))
	_cache[&"valor_activate"] = _bake_chord(0.48, [330.0, 495.0, 660.0, 1320.0], 0.48)
	_cache[&"spirit_up"] = _load_sfx("res://assets/sfx/spirit_up.ogg", _bake_chord(0.32, [587.3, 880.0, 1174.6], 0.45))
	_cache[&"art_activate"] = _bake_chord(0.42, [440.0, 659.2, 880.0, 1760.0], 0.52)
	_cache[&"dodge"] = _load_sfx("res://assets/sfx/dodge.wav", _bake_noise_sweep(0.13, 760.0, 220.0, 0.34, 0.0, 0.0, 0.0))
	_cache[&"sheathe"] = _load_sfx("res://assets/sfx/sheathe.wav", _bake_tone_glide(0.09, 1180.0, 1640.0, 0.28, 0.14))
	_cache[&"potion"] = _bake_chord(0.38, [440.0, 554.4, 659.2, 880.0], 0.36)
	_cache[&"whetstone"] = _load_sfx("res://assets/sfx/whetstone.wav", _bake_metallic_ring(0.34, [2850.0, 3600.0, 2100.0], 0.32))
	_cache[&"boss_grind"] = _load_sfx("res://assets/sfx/boss_grind.wav", _bake_metallic_ring(0.46, [1120.0, 1780.0, 2640.0, 540.0], 0.48))
	_cache[&"boss_roar"] = _load_sfx("res://assets/sfx/boss_roar.wav", _bake_roar(0.85, 162.0, 56.0, 0.68))
	_cache[&"boss_swing"] = _load_sfx("res://assets/sfx/boss_swing.wav", _bake_noise_sweep(0.34, 820.0, 145.0, 0.72, 210.0, 54.0, 0.38))
	_cache[&"boss_explosion"] = _load_sfx("res://assets/sfx/boss_explosion.ogg", _bake_impact(0.45, 140.0, 34.0, 0.85, 0.74))
	_cache[&"part_break"] = _load_sfx("res://assets/sfx/part_break.ogg", _bake_part_break(0.46))
	_cache[&"hunter_hurt"] = _load_sfx("res://assets/sfx/hunter_hurt.ogg", _bake_impact(0.24, 165.0, 48.0, 0.68, 0.52))
	_cache[&"victory"] = _bake_chord(0.75, [523.25, 659.25, 783.99, 1046.5], 0.46)
	_cache[&"defeat"] = _bake_chord(0.75, [349.23, 311.13, 261.63, 220.0], 0.42)
	_cache[&"step_dirt"] = _bake_impact(0.08, 120.0, 48.0, 0.28, 0.36)
	_cache[&"boss_stomp"] = _load_sfx("res://assets/sfx/boss_stomp.ogg", _bake_impact(0.18, 95.0, 32.0, 0.68, 0.25))
	_cache[&"foresight_ping"] = _load_sfx("res://assets/sfx/foresight_ping.ogg", _bake_metallic_ring(0.46, [1760.0, 2640.0, 3520.0], 0.56))
	_cache[&"iai_counter"] = _load_sfx("res://assets/sfx/iai_counter.ogg", _bake_metallic_ring(0.58, [1320.0, 1980.0, 2970.0, 220.0], 0.68))
	_cache[&"helm_burst"] = _load_sfx("res://assets/sfx/helm_burst.ogg", _bake_noise_sweep(0.18, 2400.0, 620.0, 0.52, 880.0, 440.0, 0.24))


func play(sfx_id: StringName, pitch_jitter: float = 0.06, vol_scale: float = 1.0) -> void:
	if muted or not _cache.has(sfx_id):
		return
	var p: AudioStreamPlayer = _players[_next_idx]
	_next_idx = (_next_idx + 1) % POOL_SIZE
	p.stream = _cache[sfx_id]
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.volume_db = linear_to_db(clampf(master_volume * vol_scale, 0.001, 1.5))
	p.play()


func _prebake_bgm() -> void:
	_bgm_normal = AudioStreamPlayer.new()
	_bgm_normal.stream = _bake_bgm_loop(false)
	_bgm_normal.volume_db = -80.0
	add_child(_bgm_normal)

	_bgm_rage = AudioStreamPlayer.new()
	_bgm_rage.stream = _bake_bgm_loop(true)
	_bgm_rage.volume_db = -80.0
	add_child(_bgm_rage)


func step_bgm(in_combat: bool, is_enraged: bool, dt: float) -> void:
	if _bgm_normal == null or _bgm_rage == null:
		return
	var tgt_norm: float = 1.0 if (in_combat and not muted) else 0.0
	var tgt_rage: float = 1.0 if (in_combat and is_enraged and not muted) else 0.0
	_bgm_norm_mix = move_toward(_bgm_norm_mix, tgt_norm, dt * 1.4)
	_bgm_rage_mix = move_toward(_bgm_rage_mix, tgt_rage, dt * 1.2)

	if _bgm_norm_mix > 0.01:
		if not _bgm_normal.playing:
			_bgm_normal.play()
			_bgm_rage.play()
		_bgm_normal.volume_db = linear_to_db(maxf(0.0005, _bgm_norm_mix * master_volume * 0.24))
		_bgm_rage.volume_db = linear_to_db(maxf(0.0005, _bgm_rage_mix * master_volume * 0.22))
	else:
		if _bgm_normal.playing:
			_bgm_normal.stop()
			_bgm_rage.stop()


func _bake_bgm_loop(enraged_layer: bool) -> AudioStreamWAV:
	var dur: float = 5.0
	var count: int = int(dur * BGM_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var beat_dur: float = 0.625 # 96 BPM -> 8 beats in 5.0s
	for i in range(count):
		var t: float = float(i) / float(BGM_RATE)
		# Phase-locked harmonic drone (exact multiples of 0.2 Hz -> zero loop seam!)
		var drone: float = sin(TAU * 73.4 * t) * 0.34 + sin(TAU * 110.0 * t) * 0.22 + sin(TAU * 146.8 * t) * 0.14
		var bar_env: float = 0.72 + 0.28 * sin(TAU * 0.2 * t)
		var beat_pos: float = fmod(t, beat_dur) / beat_dur
		var beat_idx: int = int(t / beat_dur) % 8
		var drum: float = 0.0
		if not enraged_layer:
			# Taiko / frame-drum heartbeat on beats 0, 2, 4, 5.5, 6
			if beat_idx in [0, 2, 4, 6]:
				var d_env: float = pow(1.0 - beat_pos, 4.5)
				drum = sin(TAU * lerpf(86.0, 44.0, beat_pos) * beat_pos * beat_dur) * d_env * 0.55
			var sample_n: float = (drone * bar_env * 0.48 + drum) * 0.72
			buf[i] = clampf(sample_n, -0.95, 0.95)
		else:
			# Driving double-time war-drum + tense D-minor brass fifth pulse
			var sub_pos: float = fmod(t, beat_dur * 0.5) / (beat_dur * 0.5)
			var war_env: float = pow(1.0 - sub_pos, 4.0)
			drum = sin(TAU * lerpf(118.0, 48.0, sub_pos) * sub_pos * beat_dur * 0.5) * war_env * 0.58
			var fifth_pulse: float = (sin(TAU * 110.0 * t) * 0.28 + sin(TAU * 165.0 * t) * 0.20 + sin(TAU * 174.6 * t) * 0.12) * (0.45 + 0.55 * (1.0 - beat_pos))
			buf[i] = clampf((drum + fifth_pulse * 0.55) * 0.78, -0.95, 0.95)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = BGM_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in range(count):
		bytes.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32767.0))
	wav.data = bytes
	return wav


func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		bytes.encode_s16(i * 2, v)
	wav.data = bytes
	return wav


func _bake_noise_sweep(dur: float, f0: float, f1: float, n_gain: float, t0: float, t1: float, t_gain: float) -> AudioStreamWAV:
	var count := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var phase := 0.0
	for i in range(count):
		var u := float(i) / float(maxi(1, count))
		var env := sin(minf(1.0, u * 5.0) * PI * 0.5) * pow(1.0 - u, 1.7)
		var cut := lerpf(f0, f1, u)
		var alpha := clampf((TAU * cut / SAMPLE_RATE), 0.01, 0.95)
		var n := randf_range(-1.0, 1.0)
		lp += alpha * (n - lp)
		var out := lp * n_gain
		if t_gain > 0.0:
			var tf := lerpf(t0, t1, u)
			phase += TAU * tf / SAMPLE_RATE
			out += sin(phase) * t_gain
		buf[i] = out * env
	return _make_wav(buf)


func _bake_impact(dur: float, f0: float, f1: float, punch: float, crunch: float) -> AudioStreamWAV:
	var count := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	var sub_phase := 0.0
	var lp := 0.0
	var hp_prev := 0.0
	for i in range(count):
		var u := float(i) / float(maxi(1, count))
		var env := pow(1.0 - u, 1.95)
		var freq := lerpf(f0, f1, pow(u, 0.38))
		phase += TAU * freq / SAMPLE_RATE
		sub_phase += TAU * (freq * 0.52) / SAMPLE_RATE
		var body := tanh((sin(phase) * 0.78 + sin(sub_phase) * 0.58) * 1.45) * punch
		var wn := randf_range(-1.0, 1.0)
		lp += 0.24 * (wn - lp)
		var hp := wn - hp_prev
		hp_prev = wn * 0.65 + hp_prev * 0.35
		var tear := lp * crunch * pow(1.0 - u, 2.4)
		var transient := hp * crunch * 0.55 * pow(1.0 - u, 14.0)
		buf[i] = clampf((body + tear + transient) * env * 1.18, -0.98, 0.98)
	return _make_wav(buf)


func _bake_metallic_ring(dur: float, freqs: Array, gain: float) -> AudioStreamWAV:
	var count := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phases: Array[float] = []
	phases.resize(freqs.size())
	phases.fill(0.0)
	var sub_p := 0.0
	for i in range(count):
		var u := float(i) / float(maxi(1, count))
		var attack := minf(1.0, u * 55.0)
		var env := attack * pow(1.0 - u, 1.75)
		var s := 0.0
		for k in range(freqs.size()):
			var f: float = float(freqs[k])
			phases[k] += TAU * f / SAMPLE_RATE
			s += sin(phases[k]) / float(k + 1)
			s += sin(phases[k] * 1.49) * 0.16 / float(k + 1)
		sub_p += TAU * lerpf(180.0, 62.0, pow(u, 0.4)) / SAMPLE_RATE
		var sub_thump := sin(sub_p) * pow(1.0 - u, 6.0) * 0.45
		var spark := randf_range(-1.0, 1.0) * pow(1.0 - u, 8.0) * 0.52
		buf[i] = clampf(tanh((s * gain + spark + sub_thump) * env * 1.15), -0.98, 0.98)
	return _make_wav(buf)


func _bake_tone_glide(dur: float, f0: float, f1: float, gain: float, noise_mix: float) -> AudioStreamWAV:
	var count := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	var lp := 0.0
	for i in range(count):
		var u := float(i) / float(maxi(1, count))
		var env := minf(1.0, u * 18.0) * pow(1.0 - u, 1.6)
		var f := lerpf(f0, f1, u)
		phase += TAU * f / SAMPLE_RATE
		lp += 0.3 * (randf_range(-1.0, 1.0) - lp)
		buf[i] = (sin(phase) * gain + lp * noise_mix) * env
	return _make_wav(buf)


func _bake_chord(dur: float, freqs: Array, gain: float) -> AudioStreamWAV:
	var count := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phases: Array[float] = []
	phases.resize(freqs.size())
	phases.fill(0.0)
	var inv := 1.0 / maxf(1.0, float(freqs.size()))
	for i in range(count):
		var u := float(i) / float(maxi(1, count))
		var env := minf(1.0, u * 14.0) * pow(1.0 - u, 1.45)
		var s := 0.0
		for k in range(freqs.size()):
			phases[k] += TAU * float(freqs[k]) / SAMPLE_RATE
			s += sin(phases[k]) * 0.75 + sin(phases[k] * 2.0) * 0.25
		buf[i] = clampf(s * inv * gain * env * 1.4, -1.0, 1.0)
	return _make_wav(buf)


func _bake_roar(dur: float, f0: float, f1: float, gain: float) -> AudioStreamWAV:
	var count := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	var phase2 := 0.0
	var lp := 0.0
	for i in range(count):
		var u := float(i) / float(maxi(1, count))
		var env := minf(1.0, u * 9.0) * pow(1.0 - u, 1.15)
		var vib := sin(u * 48.0) * 14.0
		var f := lerpf(f0, f1, u) + vib
		phase += TAU * f / SAMPLE_RATE
		phase2 += TAU * (f * 0.67) / SAMPLE_RATE
		lp += 0.14 * (randf_range(-1.0, 1.0) - lp)
		var raw := (sin(phase) * 0.55 + signf(sin(phase2)) * 0.22 + lp * 0.9) * gain
		buf[i] = clampf(tanh(raw * 1.4) * env, -1.0, 1.0)
	return _make_wav(buf)


func _bake_part_break(dur: float) -> AudioStreamWAV:
	var count := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var p1 := 0.0
	var p2 := 0.0
	var p3 := 0.0
	for i in range(count):
		var u := float(i) / float(maxi(1, count))
		var crack := randf_range(-1.0, 1.0) * pow(1.0 - u, 4.0) * 0.78
		p1 += TAU * lerpf(210.0, 52.0, u) / SAMPLE_RATE
		p2 += TAU * 587.3 / SAMPLE_RATE
		p3 += TAU * 880.0 / SAMPLE_RATE
		var chime := (sin(p2) * 0.35 + sin(p3) * 0.35) * smoothstep(0.08, 0.22, u) * pow(1.0 - u, 1.3)
		buf[i] = clampf((crack + sin(p1) * 0.55 * pow(1.0 - u, 2.2) + chime), -1.0, 1.0)
	return _make_wav(buf)
