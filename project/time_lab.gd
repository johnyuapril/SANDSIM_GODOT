extends Node2D
# 렌더 실험장의 시간 조작: 엔진 시간 기록(history_*)으로 되감기·빨리감기·갈래·복원 붓
#   Q 누르기 = 되감기, W 누르기 = 빨리감기 (오래 누를수록 빨라짐, Shift = 정밀)
#   지금 시점에서 W = 세상이 빨리 흐름(최대 8배, 그 사이 불 붙이기·폭발 등 조작 가능)
#   손을 떼면 그 시점부터 다시 흐름(그 뒤 기록은 사라짐 = 갈래). 스페이스 = 멈춤
#   F 누르기 = 복원 붓(마우스 자리 칸을 처음 지형으로), T = 지금 지형을 복원 기준으로
#   시뮬 아래 막대 = 눌러서 그 시각으로 이동 (주황 점 = 폭발)

const START_RATE := 30.0     # 프레임/초
const MAX_RATE := 900.0
const RAMP := 700.0
const FINE_RATE := 8.0

var lab
var sim: SandWorld
var origin := Vector2.ZERO   # 시뮬 왼쪽 위(화면)
var size := Vector2.ZERO     # 시뮬 크기(화면)
var sc := 4.0
var hold_dir := 0            # 자동 시험도 이걸 씀
var hold_time := 0.0
var acc := 0.0
var rate := 0.0
var fine := false
var manual := 0              # 녹화용: 화면 프레임마다 정해진 틱 수
var was_manual := false
var flowing := false   # 지금에서 빨리 흐르는 중
var settle := 0
var marks: Array = []        # 폭발한 절대 프레임
var msg := ""
var msg_t := 0.0
var dragging := false
var brush := 10
var auto_input := true       # 자동 시험이면 false
var enabled := true


func setup(l, s: SandWorld, pos: Vector2, scale_: float) -> void:
	lab = l
	sim = s
	sc = scale_
	origin = pos
	size = Vector2(s.grid_width, s.grid_height) * scale_
	sim.history_max_mb = 384
	sim.history_enabled = true
	sim.exploded.connect(func(_x, _y, _r, _p):
		marks.append(sim.get_history_dropped() + sim.get_history_index() + 1)
		if marks.size() > 300: marks.pop_front())


# 장면을 새로 만들 때: 기록을 비우고, 40틱 뒤(모래·물이 가라앉은 뒤) 지형을 복원 기준으로
func reset() -> void:
	sim.history_clear()
	sim.history_mark_origin()
	marks.clear()
	settle = 40


func bar_rect() -> Rect2:
	return Rect2(origin.x, origin.y + size.y + 8, size.x, 40)


func _physics_process(_dt: float) -> void:
	if settle > 0 and not sim.is_time_frozen():
		settle -= 1
		if settle == 0:
			sim.history_mark_origin()
	if not enabled:
		return
	var c := cell_at_mouse()
	if auto_input and Input.is_physical_key_pressed(KEY_F) and (hold_dir == 0 or flowing):
		sim.restore_area(c.x, c.y, brush, 0.35)


func cell_at_mouse() -> Vector2i:
	var p := (get_global_mouse_position() - origin) / sc
	return Vector2i(int(floor(p.x)), int(floor(p.y)))


func _process(delta: float) -> void:
	msg_t = maxf(0.0, msg_t - delta)
	if enabled and auto_input:
		hold_dir = 0
		if Input.is_physical_key_pressed(KEY_Q): hold_dir -= 1
		if Input.is_physical_key_pressed(KEY_W): hold_dir += 1
		fine = Input.is_physical_key_pressed(KEY_SHIFT)
	_scrub(delta)
	queue_redraw()


func _scrub(delta: float) -> void:
	if manual != 0:
		hold_dir = signi(manual)
		rate = manual * 60.0
		sim.history_step(manual)
		was_manual = true
		return
	if was_manual:
		was_manual = false
		hold_dir = 0
	delta /= Engine.time_scale   # 빨리 흐르는 동안에도 실제 시간으로 잼
	if hold_dir == 0:
		if Engine.time_scale != 1.0: _flow(1.0)
		if hold_time > 0.0 and not dragging:
			resume()   # 손을 떼면 그 시점부터 다시 흐름(뒤 기록은 버려짐 = 갈래)
		hold_time = 0.0
		acc = 0.0
		rate = 0.0
		return
	hold_time += delta
	if hold_dir > 0 and not is_past():
		# 지금에서 앞으로: 세상이 빨리 흐름 (불 붙이고 빨리 감기 같은 전략)
		if sim.is_time_frozen(): resume()
		var k := 2.0 if fine else minf(FLOW_MAX, 1.5 + hold_time * hold_time * FLOW_RAMP)
		_flow(k)
		rate = k * 60.0
		flowing = true
		return
	flowing = false
	if Engine.time_scale != 1.0: _flow(1.0)
	var r := FINE_RATE if fine else minf(MAX_RATE, START_RATE + hold_time * hold_time * RAMP)
	rate = r * hold_dir
	acc += rate * delta
	var n := int(acc)
	if n == 0:
		sim.set_time_frozen(true)
		return
	acc -= n
	var before := sim.get_history_index()
	sim.history_step(n)
	if sim.get_history_index() == before:
		show_msg("기록의 처음이에요" if hold_dir < 0 else "지금이에요", 0.6)


# 빨리 흐르기: 지금(기록의 끝)에서 앞으로 감기를 누르면 세상 전체를 빠르게 돌림(물리 틱을 한 화면 프레임에 여러 번)
const FLOW_MAX := 8.0
const FLOW_RAMP := 4.0
func _flow(k: float) -> void:
	Engine.time_scale = k
	Engine.max_physics_steps_per_frame = int(ceil(k)) + 2


func is_past() -> bool:
	return sim.is_time_frozen() and sim.get_history_index() < sim.get_history_length() - 1


# 멈춘 자리에서 다시 흐르기. 과거였다면 그 뒤 기록은 버려짐(갈래)
func resume() -> void:
	var lost := sim.get_history_length() - 1 - sim.get_history_index()
	var cut := sim.get_history_dropped() + sim.get_history_index()
	sim.history_resume()
	marks = marks.filter(func(m): return m <= cut)
	if lost > 0:
		show_msg("갈래: 여기서 새로 흘러요 (%.1f초 미래가 사라짐)" % (lost / 60.0))


func show_msg(s: String, secs := 2.0) -> void:
	msg = s
	msg_t = secs


func _unhandled_input(ev: InputEvent) -> void:
	if not enabled:
		return
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_T:
		sim.history_mark_origin()
		show_msg("지금 지형을 복원 기준으로 삼았어요")
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed and bar_rect().has_point(ev.position):
			dragging = true
			_seek(ev.position.x)
			get_viewport().set_input_as_handled()
		elif not ev.pressed and dragging:
			dragging = false
			resume()   # 막대에서 손을 떼면 그 시각부터 다시 흐름
	elif ev is InputEventMouseMotion and dragging:
		_seek(ev.position.x)


func _seek(x: float) -> void:
	var n := sim.get_history_length()
	if n < 2: return
	var r := bar_rect()
	sim.history_seek(int(round(clampf((x - r.position.x) / r.size.x, 0.0, 1.0) * (n - 1))))


func _draw() -> void:
	if not enabled:
		return
	var font := ThemeDB.fallback_font
	var r := bar_rect()
	var n := sim.get_history_length()
	var i := sim.get_history_index()
	var y := r.position.y + 12
	draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(1, 1, 1, 0.15), 6.0)
	if n > 1:
		var kx := r.position.x + r.size.x * float(i) / (n - 1)
		draw_line(Vector2(r.position.x, y), Vector2(kx, y), Color(0.95, 0.65, 0.3), 6.0)
		draw_line(Vector2(kx, y), Vector2(r.end.x, y), Color(0.55, 0.5, 0.8), 6.0)
		var base := sim.get_history_dropped()
		for m in marks:
			var f: int = m - base
			if f < 0 or f >= n: continue
			draw_circle(Vector2(r.position.x + r.size.x * float(f) / (n - 1), y), 4.0, Color(1, 0.45, 0.2))
		var secs := int(n / 60.0)
		var stp := 1 if secs < 20 else (5 if secs < 120 else 30)
		for s in range(0, secs + 1, stp):
			var tx := r.position.x + r.size.x * float(n - 1 - s * 60) / (n - 1)
			if tx < r.position.x: break
			draw_line(Vector2(tx, y + 6), Vector2(tx, y + 10), Color(1, 1, 1, 0.4), 1.0)
		draw_circle(Vector2(kx, y), 8.0, Color(1, 0.95, 0.85))
	var behind := (n - 1 - i) / 60.0
	var st := "▶ 흐르는 중"
	if hold_dir != 0:
		st = ("◀◀ 되감기 x%.0f" if hold_dir < 0 else ("▶▶ 빨리 흐름 x%.0f" if flowing else "▶▶ 빨리감기 x%.0f")) % (absf(rate) / 60.0 + 0.5)
	elif is_past():
		st = "◀ %.1f초 전 (멈춤) — 스페이스: 여기서 다시 흐르기" % behind
	elif sim.is_time_frozen():
		st = "❚❚ 멈춤"
	var info := "%s   ·   기록 %.1f초 · %.0f MB   ·   Q 되감기 · W 빨리감기(지금에서 = 빨리 흐름) · F 복원 붓 · T 복원 기준" % [st, n / 60.0, sim.get_history_bytes() / 1048576.0]
	draw_string(font, Vector2(r.position.x, r.position.y + 36), info, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.9))
	if msg_t > 0.0:
		var a := minf(1.0, msg_t * 2.0)
		var w := font.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		var p := Vector2(origin.x + size.x / 2 - w / 2, origin.y + 60)
		draw_string_outline(font, p, msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color(0, 0, 0, a * 0.8))
		draw_string(font, p, msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.95, 0.85, a))
	# 과거를 보는 동안 시뮬 테두리
	if is_past() or hold_dir != 0:
		draw_rect(Rect2(origin - Vector2(2, 2), size + Vector2(4, 4)), Color(0.65, 0.55, 1.0, 0.8), false, 3.0)
	if auto_input and Input.is_physical_key_pressed(KEY_F):
		draw_arc(get_global_mouse_position(), brush * sc, 0, TAU, 40, Color(0.7, 1, 0.8, 0.7), 1.5)
