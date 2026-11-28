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
	sounds["drill"] = _make(0.12, func(t, n): return (n * 0.45 + sin(t * 520.0) * 0.25 + sin(t * 1040.0) * 0.12) * (1.0 - t / 0.12 * 0.3))
	sounds["grind"] = _make(0.12, func(t, n): return (n * 0.5 + sin(t * 1900.0) * 0.3 + sin(t * 2900.0) * 0.15) * (1.0 - t / 0.12 * 0.3))
	sounds["clank"] = _make(0.15, func(t, n): return (sin(t * 3100.0) * 0.5 + sin(t * 4700.0) * 0.3 + n * 0.2) * exp(-t * 30.0))
	sounds["boom"] = _make(1.1, func(t, n): return (n * 0.8 + sin(t * 220.0 * exp(-t * 2.0)) * 0.5) * exp(-t * 3.2) * minf(1.0, t * 200.0))
	sounds["small_boom"] = _make(0.5, func(t, n): return (n * 0.8 + sin(t * 330.0) * 0.3) * exp(-t * 7.0))
	sounds["crumble"] = _make(0.6, func(t, n): return n * 0.7 * exp(-t * 4.0) * (0.6 + 0.4 * sin(t * 60.0)))
	sounds["creak"] = _make(0.45, func(t, n): return sin(t * (180.0 + sin(t * 30.0) * 40.0)) * 0.35 * sin(t / 0.45 * PI))
	sounds["hurt"] = _make(0.2, func(t, n): return sin(t * (700.0 - t * 1500.0)) * exp(-t * 12.0) * 0.6 + n * 0.2 * exp(-t * 30.0))
	sounds["pickup"] = _make(0.08, func(t, n): return sin(t * (3000.0 + t * 9000.0)) * exp(-t * 30.0) * 0.25)
	sounds["coin"] = _make(0.35, func(t, n): return (sin(t * 6200.0) * 0.3 + sin(t * 8300.0) * 0.2) * exp(-t * 9.0))
	sounds["alarm"] = _make(0.3, func(t, n): return sin(t * 5000.0) * 0.25 * (1.0 if fmod(t, 0.15) < 0.08 else 0.0))
	sounds["scan"] = _make(0.7, func(t, n): return sin(t * (900.0 + t * 2600.0)) * 0.3 * exp(-t * 3.0))
	sounds["splash"] = _make(0.4, func(t, n): return n * 0.5 * exp(-t * 6.0))
	sounds["thrust"] = _make(0.1, func(t, n): return n * 0.18)
	sounds["warp"] = _make(1.2, func(t, n): return sin(t * (400.0 + t * 1800.0)) * 0.3 * sin(t / 1.2 * PI) + n * 0.1 * sin(t / 1.2 * PI))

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
