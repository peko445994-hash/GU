extends Node

## Pure GDScript Procedural Combat SFX Synthesizer (Zero External Audio Dependencies!)
## Synthesizes crisp Monster Hunter-inspired katana slashes, meaty weakpoint crunches,
## metallic Valor GP "TING-SHING!", Adept J-Evade time chimes, wyvern roars, tail grinds, and part breaks!

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 12

var muted: bool = false
var master_volume: float = 0.62

var _players: Array[AudioStreamPlayer] = []
var _next_idx: int = 0
var _cache: Dictionary = {}


func _ready() -> void:
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_prebake_sfx()


func _prebake_sfx() -> void:
	_cache[&"slash_light"] = _bake_noise_sweep(0.14, 1750.0, 520.0, 0.42, 420.0, 180.0, 0.14)
	_cache[&"slash_heavy"] = _bake_noise_sweep(0.21, 1180.0, 260.0, 0.56, 280.0, 95.0, 0.24)
	_cache[&"slash_spirit"] = _bake_noise_sweep(0.24, 2100.0, 460.0, 0.58, 720.0, 290.0, 0.22)
	_cache[&"hit_normal"] = _bake_impact(0.12, 145.0, 58.0, 0.52, 0.35)
	_cache[&"hit_weak"] = _bake_impact(0.18, 195.0, 48.0, 0.78, 0.62)
	_cache[&"hit_crit"] = _bake_chord(0.16, [1480.0, 2220.0], 0.35)
	_cache[&"hit_bounce"] = _bake_metallic_ring(0.22, [1920.0, 1340.0, 980.0], 0.46)
	_cache[&"valor_gp"] = _bake_metallic_ring(0.52, [1568.0, 2350.0, 3136.0, 185.0], 0.62)
	_cache[&"adept_evade"] = _bake_tone_glide(0.28, 520.0, 1680.0, 0.48, 0.28)
	_cache[&"valor_sheathe"] = _bake_tone_glide(0.22, 920.0, 440.0, 0.44, 0.34)
	_cache[&"valor_activate"] = _bake_chord(0.48, [330.0, 495.0, 660.0, 1320.0], 0.48)
	_cache[&"spirit_up"] = _bake_chord(0.32, [587.3, 880.0, 1174.6], 0.45)
	_cache[&"art_activate"] = _bake_chord(0.42, [440.0, 659.2, 880.0, 1760.0], 0.52)
	_cache[&"dodge"] = _bake_noise_sweep(0.13, 760.0, 220.0, 0.34, 0.0, 0.0, 0.0)
	_cache[&"sheathe"] = _bake_tone_glide(0.09, 1180.0, 1640.0, 0.28, 0.14)
	_cache[&"potion"] = _bake_chord(0.38, [440.0, 554.4, 659.2, 880.0], 0.36)
	_cache[&"whetstone"] = _bake_metallic_ring(0.34, [2850.0, 3600.0, 2100.0], 0.32)
	_cache[&"boss_grind"] = _bake_metallic_ring(0.46, [1120.0, 1780.0, 2640.0, 540.0], 0.48)
	_cache[&"boss_roar"] = _bake_roar(0.85, 162.0, 56.0, 0.68)
	_cache[&"boss_swing"] = _bake_noise_sweep(0.34, 820.0, 145.0, 0.72, 210.0, 54.0, 0.38)
	_cache[&"boss_explosion"] = _bake_impact(0.45, 140.0, 34.0, 0.85, 0.74)
	_cache[&"part_break"] = _bake_part_break(0.46)
	_cache[&"hunter_hurt"] = _bake_impact(0.24, 165.0, 48.0, 0.68, 0.52)
	_cache[&"victory"] = _bake_chord(0.75, [523.25, 659.25, 783.99, 1046.5], 0.46)
	_cache[&"defeat"] = _bake_chord(0.75, [349.23, 311.13, 261.63, 220.0], 0.42)


func play(sfx_id: StringName, pitch_jitter: float = 0.06, vol_scale: float = 1.0) -> void:
	if muted or not _cache.has(sfx_id):
		return
	var p: AudioStreamPlayer = _players[_next_idx]
	_next_idx = (_next_idx + 1) % POOL_SIZE
	p.stream = _cache[sfx_id]
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.volume_db = linear_to_db(clampf(master_volume * vol_scale, 0.001, 1.5))
	p.play()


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
	var lp := 0.0
	for i in range(count):
		var u := float(i) / float(maxi(1, count))
		var env := pow(1.0 - u, 2.2)
		var freq := lerpf(f0, f1, pow(u, 0.45))
		phase += TAU * freq / SAMPLE_RATE
		var body := sin(phase) * punch
		lp += 0.25 * (randf_range(-1.0, 1.0) - lp)
		var snap := lp * crunch * pow(1.0 - u, 3.0)
		buf[i] = clampf((body + snap) * env * 1.25, -1.0, 1.0)
	return _make_wav(buf)


func _bake_metallic_ring(dur: float, freqs: Array, gain: float) -> AudioStreamWAV:
	var count := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phases: Array[float] = []
	phases.resize(freqs.size())
	phases.fill(0.0)
	for i in range(count):
		var u := float(i) / float(maxi(1, count))
		var attack := minf(1.0, u * 45.0)
		var env := attack * pow(1.0 - u, 1.85)
		var s := 0.0
		for k in range(freqs.size()):
			var f: float = float(freqs[k])
			phases[k] += TAU * f / SAMPLE_RATE
			s += sin(phases[k]) / float(k + 1)
		var spark := randf_range(-1.0, 1.0) * pow(1.0 - u, 5.5) * 0.42
		buf[i] = clampf((s * gain + spark) * env, -1.0, 1.0)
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
