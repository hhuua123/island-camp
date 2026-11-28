class_name Sfx
extends Node
## 代码合成操作短音（规格：采集、制作、建造、饮水、成功、失败六种）。
## 全部为运行时生成的 AudioStreamWAV，无外部音频文件；默认音量适中。

const SAMPLE_RATE := 22050
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []


func _ready() -> void:
	for i: int in range(8):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)
	# 2026-11-28 用户指令：默认静音，直到用户明确要求恢复才改回
	set_volume(0.0)
	_build_all()


func set_volume(v: float) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(clampf(v, 0.0001, 1.0)))


func get_volume() -> float:
	return db_to_linear(AudioServer.get_bus_volume_db(0))


func play(id: String) -> void:
	if not _streams.has(id):
		return
	var player: AudioStreamPlayer = _players[0]
	for p: AudioStreamPlayer in _players:
		if not p.playing:
			player = p
			break
	player.stream = _streams[id]
	player.play()


# ---- 合成 ----

func _build_all() -> void:
	# 采集：短促的"咔嗒"，噪声瞬态+快速下滑正弦
	_streams["harvest"] = _tone_with_click(280.0, 170.0, 0.12, 0.55, true)
	# 制作：两连升调（叮-叮）
	_streams["craft"] = _sequence([440.0, 660.0], 0.07, 0.1, 0.5)
	# 建造：低频闷响+起始敲击
	_streams["build"] = _tone_with_click(150.0, 110.0, 0.16, 0.6, true)
	# 饮水：三连泡泡上行
	_streams["drink"] = _sequence([520.0, 700.0, 900.0], 0.05, 0.05, 0.42)
	# 成功：上行小琶音
	_streams["success"] = _sequence([523.0, 659.0, 784.0], 0.09, 0.03, 0.5)
	# 失败：低频钝嗡
	var saw := _saw(160.0, 120.0, 0.22)
	var saw_env := _envelope(saw.size(), 0.02, 0.5)
	for i: int in range(saw.size()):
		saw[i] *= saw_env[i]
	_streams["fail"] = _write_samples(saw, 0.5)


func _write_samples(samples: PackedFloat32Array, gain := 1.0) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i: int in range(samples.size()):
		var v := int(clampf(samples[i] * gain, -1.0, 1.0) * 32767.0)
		bytes.encode_s16(i * 2, v)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = bytes
	return stream


func _envelope(n: int, attack := 0.02, release_from := 0.6) -> PackedFloat32Array:
	## 快攻慢放的幅度包络
	var env := PackedFloat32Array()
	env.resize(n)
	for i: int in range(n):
		var t := float(i) / float(n)
		var a := 1.0
		if t < attack:
			a = t / attack
		elif t > release_from:
			a = 1.0 - (t - release_from) / (1.0 - release_from)
		env[i] = a * a
	return env


func _sine(freq_start: float, freq_end: float, duration: float) -> PackedFloat32Array:
	var n := int(duration * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i: int in range(n):
		var t := float(i) / float(n)
		var f: float = lerpf(freq_start, freq_end, t)
		phase += TAU * f / float(SAMPLE_RATE)
		out[i] = sin(phase)
	return out


func _saw(freq_start: float, freq_end: float, duration: float) -> PackedFloat32Array:
	var n := int(duration * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i: int in range(n):
		var t := float(i) / float(n)
		var f: float = lerpf(freq_start, freq_end, t)
		phase += f / float(SAMPLE_RATE)
		out[i] = (frac(phase) * 2.0 - 1.0) * 0.7
	return out


func frac(v: float) -> float:
	return v - floorf(v)


func _tone_with_click(freq_start: float, freq_end: float, duration: float, gain: float, click: bool) -> AudioStreamWAV:
	var body := _sine(freq_start, freq_end, duration)
	var env := _envelope(body.size(), 0.01, 0.35)
	var out := PackedFloat32Array()
	out.resize(body.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in range(body.size()):
		var noise := rng.randf_range(-1.0, 1.0) * 0.35 if (click and i < body.size() / 12) else 0.0
		out[i] = (body[i] * env[i]) + noise * env[i]
	return _write_samples(out, gain)


func _sequence(freqs: Array, note_len: float, gap: float, gain: float) -> AudioStreamWAV:
	var total_n := int((freqs.size() * (note_len + gap)) * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(total_n)
	for k: int in range(freqs.size()):
		var note := _sine(freqs[k], freqs[k] * 1.01, note_len)
		var env := _envelope(note.size(), 0.03, 0.5)
		var offset := int(float(k) * (note_len + gap) * SAMPLE_RATE)
		for i: int in range(note.size()):
			var idx := offset + i
			if idx < total_n:
				out[idx] += note[i] * env[i]
	return _write_samples(out, gain)
