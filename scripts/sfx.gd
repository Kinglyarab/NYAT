extends Node
# Tiny synthesized sound effects (autoload "Sfx"), so the rhythm game has a beat
# before real audio exists. Each sound is generated once into an AudioStreamWAV.

const RATE := 22050
var _streams: Dictionary = {}
var _players: Array = []

func _ready() -> void:
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_streams["beat"] = _make(0.09, func(t): return _env(t, 0.004, 0.08) * sin(TAU * (150.0 - t * 600.0) * t) * 0.55)
	_streams["tick"] = _make(0.05, func(t): return _env(t, 0.002, 0.04) * (randf() * 2.0 - 1.0) * 0.12)
	_streams["hit"] = _make(0.14, func(t): return _env(t, 0.003, 0.13) * (sin(TAU * 660.0 * t) * 0.35 + sin(TAU * 990.0 * t) * 0.15))
	_streams["perfect"] = _make(0.16, func(t): return _env(t, 0.003, 0.15) * (sin(TAU * 880.0 * t) * 0.35 + sin(TAU * 1320.0 * t) * 0.18))
	_streams["miss"] = _make(0.12, func(t): return _env(t, 0.004, 0.11) * sin(TAU * (220.0 - t * 300.0) * t) * 0.3)
	_streams["catch"] = _arp([523.0, 659.0, 784.0], 0.07, 0.3)
	_streams["new_entry"] = _arp([523.0, 659.0, 784.0, 1047.0, 1319.0], 0.08, 0.35)
	_streams["sit"] = _make(0.1, func(t): return _env(t, 0.003, 0.09) * sin(TAU * (300.0 - t * 800.0) * t) * 0.35)
	_streams["chime"] = _arp([1175.0, 1568.0], 0.09, 0.2)

func play(name: String, pitch := 1.0, volume_db := 0.0) -> void:
	if not _streams.has(name):
		return
	for p in _players:
		if not p.playing:
			p.stream = _streams[name]
			p.pitch_scale = pitch
			p.volume_db = volume_db
			p.play()
			return

func _env(t: float, attack: float, decay: float) -> float:
	if t < attack:
		return t / attack
	return maxf(0.0, 1.0 - (t - attack) / decay)

func _make(length: float, fn: Callable) -> AudioStreamWAV:
	var n := int(length * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var v := clampf(float(fn.call(float(i) / RATE)), -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	return s

func _arp(freqs: Array, step: float, tail: float) -> AudioStreamWAV:
	var total := step * freqs.size() + tail
	return _make(total, func(t):
		var v := 0.0
		for i in freqs.size():
			var t0 := i * step
			if t >= t0:
				var lt: float = t - t0
				v += _env(lt, 0.004, tail) * sin(TAU * float(freqs[i]) * lt) * 0.22
		return v)
