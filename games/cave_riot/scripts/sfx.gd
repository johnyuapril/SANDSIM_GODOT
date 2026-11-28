extends Node
# 효과음: 파일 없이 시작할 때 소리를 합성해 둔다 (잡음·사인파·감쇠)

const RATE := 22050
var sounds := {}
var players: Array[AudioStreamPlayer] = []
var next := 0
var last_play := {}

func _ready() -> void:
	for i in 14:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	sounds["mg"] = _make(0.09, func(t, n): return n * exp(-t * 45.0) * 0.9 + sin(t * 900.0) * exp(-t * 60.0) * 0.3)
	sounds["shotgun"] = _make(0.35, func(t, n): return n * exp(-t * 11.0) * 1.0 + sin(t * 380.0) * exp(-t * 18.0) * 0.4)
	sounds["throw"] = _make(0.12, func(t, n): return sin(t * (1400.0 - t * 4000.0)) * exp(-t * 20.0) * 0.4)
	sounds["boom"] = _make(1.1, func(t, n): return (n * 0.8 + sin(t * 220.0 * exp(-t * 2.0)) * 0.5) * exp(-t * 3.2) * minf(1.0, t * 200.0))
	sounds["small_boom"] = _make(0.5, func(t, n): return (n * 0.8 + sin(t * 330.0) * 0.3) * exp(-t * 7.0))
	sounds["hit"] = _make(0.06, func(t, n): return (n * 0.5 + sin(t * 1500.0) * 0.5) * exp(-t * 60.0))
	sounds["ric"] = _make(0.18, func(t, n): return sin(t * (9000.0 - t * 20000.0)) * exp(-t * 18.0) * 0.35)
	sounds["hurt"] = _make(0.2, func(t, n): return sin(t * (700.0 - t * 1500.0)) * exp(-t * 12.0) * 0.6 + n * 0.2 * exp(-t * 30.0))
	sounds["eshot"] = _make(0.12, func(t, n): return (sin(t * 2600.0 - t * t * 9000.0) * 0.5 + n * 0.3) * exp(-t * 25.0))
	sounds["pickup"] = _make(0.25, func(t, n): return sin(t * (2400.0 + t * 6000.0)) * exp(-t * 9.0) * 0.4)
	sounds["flame"] = _make(0.08, func(t, n): return n * 0.35 * (1.0 - t / 0.08))
	sounds["beep"] = _make(0.06, func(t, n): return sin(t * 2 * PI * 1900.0) * 0.35 * (1.0 - t / 0.06))
	sounds["stick"] = _make(0.1, func(t, n): return (n * 0.6 + sin(t * 700.0) * 0.4) * exp(-t * 40.0))
	sounds["splat"] = _make(0.15, func(t, n): return n * exp(-t * 25.0) * 0.7 + sin(t * 500.0) * exp(-t * 20.0) * 0.3)

var _lp := 0.0
func _make(dur: float, f: Callable) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	_lp = 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := randf_range(-1.0, 1.0)
		_lp = _lp * 0.6 + noise * 0.4    # 조금 둥근 잡음
		var v: float = f.call(t, _lp)
		var s := clampi(int(v * 26000.0), -32768, 32767)
		data.encode_s16(i * 2, s)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w

func play(name: String, vol_db := 0.0, pitch := 1.0, min_gap_ms := 0) -> void:
	if not sounds.has(name): return
	var now := Time.get_ticks_msec()
	if min_gap_ms > 0 and now - int(last_play.get(name, -99999)) < min_gap_ms: return
	last_play[name] = now
	var p := players[next]
	next = (next + 1) % players.size()
	p.stream = sounds[name]
	p.volume_db = vol_db
	p.pitch_scale = pitch * randf_range(0.92, 1.08)
	p.play()
