# TopHop 3D — sound effects, generated in code (soft tones like the web game's), played from a small pool.
extends Node

const RATE := 22050
var _cache := {}
var _players: Array[AudioStreamPlayer] = []
var muted := false

func _ready() -> void:
	for i in range(10):
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		add_child(p)
		_players.append(p)
	# Made once, up front
	_cache["jump"] = _tones([[300.0, 520.0, 0.09, 0.35, "sine"]])
	_cache["land"] = _tones([[180.0, 120.0, 0.07, 0.3, "sine"]])
	_cache["spring"] = _tones([[220.0, 880.0, 0.25, 0.4, "triangle"], [440.0, 1320.0, 0.2, 0.15, "sine"]])
	_cache["walljump"] = _tones([[360.0, 640.0, 0.08, 0.3, "triangle"]])
	_cache["die"] = _tones([[520.0, 90.0, 0.45, 0.4, "triangle"], [0.0, 0.0, 0.25, 0.25, "noise"]])
	_cache["count"] = _tones([[660.0, 660.0, 0.12, 0.3, "triangle"]])
	_cache["go"] = _tones([[784.0, 784.0, 0.14, 0.35, "triangle"], [1047.0, 1047.0, 0.35, 0.35, "triangle", 0.15]])
	_cache["milestone"] = _tones([[880.0, 880.0, 0.1, 0.25, "triangle"], [1175.0, 1175.0, 0.2, 0.25, "triangle", 0.09]])
	_cache["record"] = _tones([[784.0, 784.0, 0.1, 0.3, "square"], [988.0, 988.0, 0.1, 0.3, "square", 0.1], [1175.0, 1175.0, 0.1, 0.3, "square", 0.2], [1568.0, 1568.0, 0.3, 0.3, "triangle", 0.3]])
	_cache["zap"] = _tones([[0.0, 0.0, 0.25, 0.18, "noise"], [120.0, 90.0, 0.25, 0.2, "square"]])
	_cache["fire"] = _tones([[0.0, 0.0, 0.3, 0.2, "noise"]])
	_cache["over"] = _tones([[523.0, 523.0, 0.18, 0.3, "triangle"], [392.0, 392.0, 0.18, 0.3, "triangle", 0.18], [330.0, 262.0, 0.5, 0.3, "triangle", 0.36]])

func play(id: String, pitch := 1.0) -> void:
	if muted or not _cache.has(id):
		return
	for p in _players:
		if not p.playing:
			p.stream = _cache[id]
			p.pitch_scale = pitch
			p.play()
			return

# Mix a few tones into one sound. Each tone: [f0, f1, duration, volume, wave, (start)]
func _tones(list: Array) -> AudioStreamWAV:
	var total := 0.0
	for t in list:
		total = max(total, (t[5] if t.size() > 5 else 0.0) + t[2])
	var n := int(total * RATE) + 1
	var buf := PackedFloat32Array()
	buf.resize(n)
	for t in list:
		var f0: float = t[0]
		var f1: float = t[1]
		var dur: float = t[2]
		var vol: float = t[3]
		var wave: String = t[4]
		var start := int((t[5] if t.size() > 5 else 0.0) * RATE)
		var cnt := int(dur * RATE)
		var ph := 0.0
		for i in range(cnt):
			var u := float(i) / cnt
			var f := f0 * pow(f1 / f0, u) if f0 > 0.0 and f1 > 0.0 else f0
			ph += f / RATE
			var s := 0.0
			match wave:
				"sine": s = sin(TAU * ph)
				"triangle": s = 1.0 - 4.0 * absf(fposmod(ph, 1.0) - 0.5)
				"square": s = 0.6 if fposmod(ph, 1.0) < 0.5 else -0.6
				"noise": s = randf_range(-1.0, 1.0)
			var env := minf(1.0, u * 40.0) * pow(1.0 - u, 1.6)   # quick attack, soft fade
			if start + i < n:
				buf[start + i] += s * vol * env
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		data.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w
