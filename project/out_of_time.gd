extends Node2D
# "나만 시간 밖" 시험: 주인공은 시간 밖이라 되감는 동안에도 움직이고, 몬스터는 시간 안이라 세상과 같이 되감겨요.
# L로 가까운 몬스터를 묶으면 그 몬스터는 시간이 멈춘 채로 남고(되감기·빨리 흐름에 안 따라감) 주변만 바뀌어요.
#   ←→ 이동 · ↑ 점프 · L 묶기/풀기
# 엔진 시간 기록(SandWorld.history_*)은 칸과 몸체만 되돌리므로, 여기 물체들은 자기 기록을 프레임 번호로 따로 들고 있어요.

const GRAV := 0.16          # 칸/틱²
const MAX_FALL := 3.0

class Actor:
	var pos := Vector2.ZERO  # 발 가운데(칸)
	var vel := Vector2.ZERO
	var size := Vector2(4, 8)
	var dir := 1
	var alive := true
	var on_ground := false
	var tethered := false
	var is_player := false
	var rec := {}            # 절대 프레임 -> [x, y, vx, vy, dir, alive, heat]
	var slow_acc := 0.0      # 빨리 흐르는 동안 시간 밖 물체는 보통 속도로
	var death_t := 0.0
	var heat := 0.0          # 불 속에 있던 시간(틱). 용암은 바로 쓰러짐

var lab
var sim: SandWorld
var tl
var active := false
var player: Actor
var monsters: Array = []
var kinds := {}              # 물질 번호 -> 종류
var fire_id := -1
var lava_id := -1
var last_frame := -1
var auto_input := true
var in_x := 0                # 자동 시험용 입력
var in_jump := false


func setup(l, s: SandWorld, t) -> void:
	lab = l
	sim = s
	tl = t
	for id in 256:
		var info: Dictionary = sim.material_info(id)
		if info.is_empty(): break
		kinds[id] = info.kind
	fire_id = sim.material_id("fire")
	lava_id = sim.material_id("lava")


func spawn(player_at: Vector2, monster_at: Array) -> void:
	active = true
	player = Actor.new()
	player.is_player = true
	player.tethered = true      # 주인공은 언제나 시간 밖
	player.pos = player_at
	monsters.clear()
	for p in monster_at:
		var m := Actor.new()
		m.pos = p
		m.size = Vector2(7, 6)
		m.dir = -1
		monsters.append(m)
	last_frame = -1


func stop() -> void:
	active = false
	monsters.clear()
	player = null


func frame_abs() -> int:
	return sim.get_history_dropped() + sim.get_history_index()


# ---------- 칸 충돌 ----------
func solid(x: int, y: int) -> bool:
	var m := sim.get_cell(x, y)
	if m < 0: return true
	var k: String = kinds.get(m, "gas")
	return k == "static" or k == "powder"


func hits(p: Vector2, sz: Vector2) -> bool:
	var x0 := int(floor(p.x - sz.x * 0.5))
	var x1 := int(floor(p.x + sz.x * 0.5 - 0.01))
	var y0 := int(floor(p.y - sz.y))
	var y1 := int(floor(p.y - 0.01))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if solid(x, y): return true
	return false


const BURN_TICKS := 70.0     # 불 속에서 이만큼 버티면 쓰러짐

# 0 = 없음, 1 = 불(타는 칸 포함), 2 = 용암
func hazard(a: Actor) -> int:
	var x0 := int(floor(a.pos.x - a.size.x * 0.5)) - 1
	var x1 := int(floor(a.pos.x + a.size.x * 0.5))
	var y0 := int(floor(a.pos.y - a.size.y)) - 1
	var y1 := int(floor(a.pos.y))
	var h := 0
	for y in range(y0, y1 + 1, 2):
		for x in range(x0, x1 + 1, 2):
			var m := sim.get_cell(x, y)
			if m == lava_id: return 2
			if m == fire_id or sim.is_burning(x, y): h = 1
	return h


# 한 틱 움직이기 (가로 → 세로, 한 칸씩 끊어서), 턱은 2칸까지 올라감
func move(a: Actor) -> void:
	a.vel.y = minf(MAX_FALL, a.vel.y + GRAV)
	var dx := a.vel.x
	var steps := int(ceil(absf(dx)))
	for s in steps:
		var d := clampf(dx, -1.0, 1.0)
		dx -= d
		var np := a.pos + Vector2(d, 0)
		if not hits(np, a.size):
			a.pos = np
		elif a.on_ground and not hits(np + Vector2(0, -1), a.size):
			a.pos = np + Vector2(0, -1)
		elif a.on_ground and not hits(np + Vector2(0, -2), a.size):
			a.pos = np + Vector2(0, -2)
		else:
			a.vel.x = 0
			if not a.is_player: a.dir = -a.dir
			break
	var dy := a.vel.y
	a.on_ground = false
	steps = int(ceil(absf(dy)))
	for s in steps:
		var d := clampf(dy, -1.0, 1.0)
		dy -= d
		var np := a.pos + Vector2(0, d)
		if not hits(np, a.size):
			a.pos = np
		else:
			if d > 0: a.on_ground = true
			a.vel.y = 0
			break
	# 되살아난 지형에 묻히면 위로 밀어냄
	var lift := 0
	while hits(a.pos, a.size) and lift < 24:
		a.pos.y -= 1
		lift += 1


func step_actor(a: Actor) -> void:
	if not a.alive:
		a.death_t += 1.0 / 60.0
		a.vel.x = 0.0
		move(a)   # 쓰러져도 떨어지기는 함
		return
	if a.is_player:
		var ix := in_x
		var jump := in_jump
		if auto_input:
			ix = int(Input.is_physical_key_pressed(KEY_RIGHT)) - int(Input.is_physical_key_pressed(KEY_LEFT))
			jump = Input.is_physical_key_pressed(KEY_UP)
		a.vel.x = ix * 1.1
		if ix != 0: a.dir = ix
		if jump and a.on_ground: a.vel.y = -2.9
	else:
		a.vel.x = a.dir * 0.45
		# 낭떠러지 앞에서 돌아서지 않음(떨어질 수 있음)
	move(a)
	if not a.is_player:
		var h := hazard(a)
		a.heat = maxf(0.0, a.heat + (1.0 if h == 1 else -0.5))
		if h == 2 or a.heat > BURN_TICKS:
			a.alive = false
			a.death_t = 0.0
	if a.pos.y > sim.grid_height + 20:
		a.alive = false


func _physics_process(_dt: float) -> void:
	if not active or player == null: return
	var frozen := sim.is_time_frozen()
	var f := frame_abs()
	var scale := Engine.time_scale
	# 시간 밖(주인공·묶인 몬스터): 빨리 흐를 때도 보통 속도
	var outside: Array = [player]
	for m in monsters:
		if m.tethered: outside.append(m)
	for a in outside:
		a.slow_acc += 1.0 / maxf(1.0, scale)
		if a.slow_acc >= 1.0:
			a.slow_acc -= 1.0
			if a.is_player or not frozen:
				step_actor(a)
	# 시간 안(묶이지 않은 몬스터)
	for m in monsters:
		if m.tethered: continue
		if frozen:
			# 되감기·막대 이동: 그 프레임의 기록으로
			if f != last_frame and m.rec.has(f):
				var r: Array = m.rec[f]
				m.pos = Vector2(r[0], r[1]); m.vel = Vector2(r[2], r[3]); m.dir = r[4]; m.alive = r[5]; m.heat = r[6]
		else:
			step_actor(m)
	# 기록 (묶인 몬스터도 기록해 둠: 풀린 뒤 되감으면 그 상태로)
	if not frozen:
		for m in monsters:
			m.rec[f] = [m.pos.x, m.pos.y, m.vel.x, m.vel.y, m.dir, m.alive, m.heat]
			if m.rec.size() > 40000:
				var lo := sim.get_history_dropped()
				for k in m.rec.keys():
					if k < lo: m.rec.erase(k)
	last_frame = f


func nearest_monster(r: float) -> Actor:
	var best: Actor = null
	var bd := r
	for m in monsters:
		var d: float = m.pos.distance_to(player.pos)
		if d < bd: bd = d; best = m
	return best


func toggle_tether() -> void:
	if player == null: return
	var m := nearest_monster(60.0)
	if m == null:
		tl.show_msg("가까이에 묶을 몬스터가 없어요", 1.0)
		return
	m.tethered = not m.tethered
	tl.show_msg("몬스터를 묶었어요: 시간이 멈춘 채로 남아요" if m.tethered else "몬스터를 풀었어요: 다시 시간을 따라가요", 1.5)


func _unhandled_input(ev: InputEvent) -> void:
	if not active: return
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_L:
		toggle_tether()
		get_viewport().set_input_as_handled()


func _process(_d: float) -> void:
	if active: queue_redraw()


# ---------- 그리기 ----------
func to_screen(c: Vector2) -> Vector2:
	return sim.position + c * sim.scale.x


func _draw() -> void:
	if not active or player == null: return
	var s := sim.scale.x
	var t := Time.get_ticks_msec() / 1000.0
	# 묶은 줄
	for m in monsters:
		if m.tethered:
			var a := to_screen(player.pos - Vector2(0, player.size.y * 0.6))
			var b := to_screen(m.pos - Vector2(0, m.size.y * 0.5))
			var n := 14
			for i in n:
				var k := float(i) / n
				var p := a.lerp(b, k) + Vector2(0, sin(k * PI) * 18.0)
				draw_circle(p, 2.0, Color(1, 0.85, 0.35, 0.85))
	for m in monsters: _draw_monster(m, s, t)
	_draw_player(player, s, t)


func _glow(center: Vector2, r: float, t: float) -> void:
	# 시간 밖 표시: 금빛 고리가 천천히 돎
	for i in 3:
		var a0 := t * 1.5 + i * TAU / 3.0
		draw_arc(center, r, a0, a0 + 1.4, 16, Color(1, 0.85, 0.35, 0.9), 2.0, true)


func _draw_player(a: Actor, s: float, t: float) -> void:
	var r := Rect2(to_screen(a.pos - Vector2(a.size.x * 0.5, a.size.y)), a.size * s)
	draw_rect(r, Color(0.55, 0.85, 1.0))
	draw_rect(Rect2(r.position + Vector2(0, 0), Vector2(r.size.x, r.size.y * 0.35)), Color(0.95, 0.9, 0.8))
	var eye := r.position + Vector2(r.size.x * (0.65 if a.dir > 0 else 0.35), r.size.y * 0.2)
	draw_circle(eye, 2.0, Color(0.1, 0.1, 0.15))
	draw_rect(r, Color(0.08, 0.08, 0.12), false, 2.0)
	_glow(r.get_center(), maxf(r.size.x, r.size.y) * 0.75, t)


func _draw_monster(m: Actor, s: float, t: float) -> void:
	var c := to_screen(m.pos - Vector2(0, m.size.y * 0.5))
	var w := m.size.x * s * 0.5
	var h := m.size.y * s * 0.5
	if not m.alive:
		# 쓰러짐: 납작한 잿빛
		draw_rect(Rect2(c + Vector2(-w, h * 0.3), Vector2(w * 2, h * 0.7)), Color(0.3, 0.27, 0.27))
		draw_line(c + Vector2(-w * 0.4, h * 0.5), c + Vector2(-w * 0.1, h * 0.8), Color(0.8, 0.8, 0.8), 2.0)
		draw_line(c + Vector2(-w * 0.1, h * 0.5), c + Vector2(-w * 0.4, h * 0.8), Color(0.8, 0.8, 0.8), 2.0)
	else:
		var bob := sin(t * 8.0 + m.pos.x) * 1.5
		var pts := PackedVector2Array()
		for i in 16:
			var a := TAU * i / 16.0
			var rr := 1.0 + 0.08 * sin(a * 3.0 + t * 6.0)
			pts.append(c + Vector2(cos(a) * w * rr, sin(a) * h * rr * (0.8 if sin(a) < 0 else 1.0) + bob))
		draw_colored_polygon(pts, Color(0.85, 0.3, 0.35).lerp(Color(1, 0.75, 0.3), clampf(m.heat / BURN_TICKS, 0.0, 1.0)))
		pts.append(pts[0])
		draw_polyline(pts, Color(0.1, 0.05, 0.08), 2.0, true)
		var ex := c + Vector2(w * 0.35 * m.dir, -h * 0.2 + bob)
		draw_circle(ex, 3.0, Color(1, 1, 0.85))
		draw_circle(ex + Vector2(m.dir, 0), 1.5, Color(0.1, 0.05, 0.08))
	if m.tethered:
		_glow(c, maxf(w, h) * 1.4, t)
