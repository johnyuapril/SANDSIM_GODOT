extends Node2D
# 이세계 드릴러: 이세계 지하를 드릴 기체로 파고 들어가 광석을 캐서 마을에 팔고, 기체를 고쳐 더 깊이 가는 생존 채굴
# 조작: A/D(←/→) 이동·옆으로 파기, W(↑) 마력 추진·위로 파기, S(↓) 아래로 파기,
#       Q 마력 탐지(둘레 광맥·위험 보기), R 귀환 주문서, 마을에서 1~6 사기, P 멈춤, F3 성능, F2 새 세계
# 좌표는 모두 칸 단위. world 노드가 CELL배로 키워 그린다

const CELL := 4.0
const COST := {
	"drill": [180, 560, 1500],
	"tank": [120, 380, 950],
	"cooler": [140, 420, 1050],
	"hull": [140, 420, 1050],
	"cargo": [110, 360, 900],
}
const SHOP := [
	["drill", "드릴", ["1단계 · 흙·바위", "2단계 · 흑요암·용금", "3단계 · 별수정·고대 강철", "4단계 · 더 빠름"]],
	["tank", "마력 탱크", ["100", "150", "220", "320"]],
	["cooler", "냉각 룬", ["열 100%", "열 72%", "열 52%", "열 36%"]],
	["hull", "선체", ["100", "150", "220", "320"]],
	["cargo", "짐칸", ["120", "200", "320", "500"]],
]
const SCROLL_COST := 80
const PAD := Rect2(474, 0, 52, 0)   # x 범위만 씀 (y는 지표)

var world: Node2D
var backdrop: Node2D
var sim: SandWorld
var T: Terrain
var gen: WorldGen
var col: Collapse
var actors: Node2D
var dark: ColorRect
var marks: Node2D
var cam: Camera2D
var hud: Control
var sfx
var pod: Driller
var font: Font = preload("res://font.ttf")

var state := "play"          # play, dead, recall
var money := 0
var scrolls := 1
var docked := false
var best_depth := 0
var trips := 0
var earned := 0
var msg := ""
var msg_t := 0.0
var shake := 0.0
var paused := false
var show_perf := false
var frame := 0
var recall_t := 0.0
var scan_cd := 0.0
var scan_t := 0.0
var scan_origin := Vector2.ZERO
var pings := []              # [위치, 색, 이름]
var sparks := []             # {p, v, life, c}
var floaters := []           # {p, text, life, c}
var hurt_t := 0.0
var last_hp := 100.0
var seed_v := 7
var logic_ms := 0.0
var test_input := {}         # 자동 시험용 가짜 입력
var log_events := []         # 시험용 기록
var dmg_this_tick := 0.0
var alarm_t := 0.0

func _ready() -> void:
	world = Node2D.new()
	world.scale = Vector2(CELL, CELL)
	add_child(world)
	backdrop = Node2D.new()
	world.add_child(backdrop)
	backdrop.draw.connect(_draw_backdrop)
	sim = SandWorld.new()
	sim.grid_width = WorldGen.W
	sim.grid_height = WorldGen.H
	sim.res = 1
	sim.materials_path = "res://data/materials.json"
	sim.reactions_path = "res://data/reactions.json"
	sim.bounce_path = "res://data/bounce.json"
	sim.weapons_path = "res://data/weapons.json"
	sim.cell_size = 1.0
	world.add_child(sim)
	if not sim.is_ready_world():
		sim.setup()
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://scripts/cells.gdshader")
	var air: Color = sim.material_info(sim.material_id("air")).color
	sm.set_shader_parameter("air_color", Vector3(air.r, air.g, air.b))
	sim.material = sm
	T = Terrain.new(sim)
	Driller.setup_tables(sim)
	col = Collapse.new(T)
	actors = Node2D.new()
	world.add_child(actors)
	actors.draw.connect(_draw_actors)
	dark = ColorRect.new()
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dm := ShaderMaterial.new()
	dm.shader = preload("res://scripts/dark.gdshader")
	dark.material = dm
	world.add_child(dark)
	marks = Node2D.new()
	world.add_child(marks)
	marks.draw.connect(_draw_marks)
	cam = Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 7.0
	add_child(cam)
	cam.make_current()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	hud.draw.connect(_draw_hud)
	sim.exploded.connect(_on_exploded)
	sfx = preload("res://scripts/sfx.gd").new()
	add_child(sfx)
	new_world(seed_v)

func new_world(s: int) -> void:
	seed_v = s
	gen = WorldGen.new(sim, s)
	gen.build()
	col.clear()
	backdrop.queue_redraw()
	if pod == null:
		pod = Driller.new(T, 0, 0)
	spawn_at_base()
	pod.reset_full()
	show_msg("이세계 지하에 도착했다. 마나석을 캐서 마을에 팔자!  (S 아래로 파기)", 4.0)

func spawn_at_base() -> void:
	pod.x = 492.0; pod.y = float(WorldGen.SURF - pod.h - 1)
	pod.vx = 0; pod.vy = 0
	pod.prog.clear()
	cam.position = pod.center() * CELL
	cam.reset_smoothing()

func show_msg(t: String, sec := 2.5) -> void:
	msg = t; msg_t = sec

func key(name: String, codes: Array) -> bool:
	if not test_input.is_empty() or name == "_test":
		return test_input.get(name, false)
	for c in codes:
		if Input.is_physical_key_pressed(c): return true
	return false

func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo): return
	match e.physical_keycode:
		KEY_P:
			paused = not paused; sim.running = not paused
		KEY_F3: show_perf = not show_perf
		KEY_F2:
			if state != "recall": new_world(randi() % 100000)
		KEY_Q: scan()
		KEY_R: start_recall()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if state == "dead": respawn()
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6:
			if docked: buy(e.physical_keycode - KEY_1)

func _physics_process(dt: float) -> void:
	if paused: return
	var t0 := Time.get_ticks_usec()
	_step(dt)
	logic_ms = (Time.get_ticks_usec() - t0) / 1000.0

func _step(dt: float) -> void:
	frame += 1
	if msg_t > 0: msg_t -= dt
	if scan_cd > 0: scan_cd -= dt
	if scan_t > 0: scan_t -= dt
	dmg_this_tick = 0.0
	var can_ctl := state == "play" and pod.alive
	var l := can_ctl and key("left", [KEY_A, KEY_LEFT])
	var r := can_ctl and key("right", [KEY_D, KEY_RIGHT])
	var u := can_ctl and key("up", [KEY_W, KEY_UP])
	var d := can_ctl and key("down", [KEY_S, KEY_DOWN])
	if pod.alive:
		pod.control(l, r, u, d)
		pod.physics()
		var broke := pod.drill_step(dt)
		for b in broke: _break(b[0], b[1])
		var got := pod.vacuum()
		if got > 0: sfx.play("pickup", -10.0, 1.0 + randf() * 0.3, 60)
		_drill_fx()
		_resources(dt)
	col.step(3)
	if col.events > 0:
		shake = maxf(shake, 1.5)
		sfx.play("crumble", -6.0, randf_range(0.8, 1.2), 250)
	if not col.pending.is_empty() and frame % 50 == 0:
		var near := false
		for p in col.warn_pts:
			if p.distance_to(pod.center()) < 40: near = true; break
		if near: sfx.play("creak", -8.0, randf_range(0.7, 1.1), 600)
	if frame % 30 == 0:
		var c := pod.center()
		col.note_area(int(c.x), int(c.y), 20)
	_dock()
	if state == "recall":
		recall_t -= dt
		if frame % 3 == 0:
			spark(pod.center() + Vector2(randf_range(-6, 6), randf_range(-6, 6)), Vector2(0, -0.6), Color(0.6, 0.8, 1.0), 30)
		if recall_t <= 0:
			state = "play"
			spawn_at_base()
			sfx.play("warp", -4.0)
			show_msg("귀환 주문서로 마을에 돌아왔다", 2.0)
	if state == "play" and not pod.alive:
		_die()
	_fx_step()
	var cdepth := int(pod.center().y) - WorldGen.SURF
	best_depth = maxi(best_depth, cdepth)
	# 카메라·그릴 칸 범위
	shake = maxf(0.0, shake - dt * 6.0)
	cam.position = pod.center() * CELL
	cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake * CELL
	var vs := get_viewport_rect().size
	var tl := (cam.get_screen_center_position() - vs * 0.5) / CELL
	var vr := Rect2i(floori(tl.x) - 4, floori(tl.y) - 4, ceili(vs.x / CELL) + 8, ceili(vs.y / CELL) + 8)
	sim.view_rect = vr
	dark.position = Vector2(vr.position); dark.size = Vector2(vr.size)
	var dmat: ShaderMaterial = dark.material
	dmat.set_shader_parameter("rect_pos", Vector2(vr.position))
	dmat.set_shader_parameter("rect_size", Vector2(vr.size))
	dmat.set_shader_parameter("light_pos", pod.center())
	var ld := Vector2(pod.drill_dir) if pod.drill_dir != Vector2i.ZERO else Vector2(pod.facing, 0.25).normalized()
	dmat.set_shader_parameter("light_dir", ld)
	dmat.set_shader_parameter("surf_y", float(WorldGen.SURF))
	actors.queue_redraw()
	marks.queue_redraw()
	hud.queue_redraw()

# ---- 드릴로 부순 칸 ----
func _break(c: Vector2i, m: int) -> void:
	var kind := T.kind[m]
	var back := -Vector2(pod.drill_dir)
	col.note(c.x, c.y)
	if Driller.DUST.has(m):
		if pod.cargo_n >= pod.cap():
			sim.set_cell(c.x, c.y, T.AIR)   # 짐칸이 차서 가루가 흩어져 버림
		return
	var lm: int = T.loose[m]
	if lm >= 0 and Driller.DUST.has(lm):
		sim.set_cell(c.x, c.y, lm)          # 광맥 → 광석 가루 (빨아들임)
		return
	if m == col.GASROCK:
		sim.set_cell(c.x, c.y, col.GAS)     # 마기석 → 마기 가스가 샘
		return
	sim.set_cell(c.x, c.y, T.AIR)
	var spray := 0.45 if kind == Terrain.K_POWDER else 0.1
	if randf() < spray:
		var sm := m if kind == Terrain.K_POWDER else lm
		if sm > 0:
			var v := back * randf_range(0.6, 1.6) + Vector2(randf_range(-0.8, 0.8), randf_range(-1.2, -0.2))
			sim.shoot(c.x + 0.5 + back.x * 2, c.y + 0.5 + back.y * 2, v.x, v.y, sm)

func head_pos() -> Vector2:
	var c := pod.center()
	if pod.drill_dir == Vector2i.ZERO: return c
	return c + Vector2(pod.drill_dir) * Vector2(pod.w * 0.5 + 1.0, pod.h * 0.5 + 1.0)

func _drill_fx() -> void:
	if pod.drill_hard <= 0.0:
		return
	var hp := head_pos()
	var hard := pod.drill_hard >= 4.0 or pod.too_hard
	if frame % 7 == 0:
		if pod.too_hard: sfx.play("clank", -6.0, randf_range(0.9, 1.1))
		else: sfx.play("grind" if hard else "drill", -11.0, randf_range(0.9, 1.1))
	if pod.too_hard and frame % 90 == 0:
		show_msg("너무 단단하다! 드릴을 올려야 뚫린다", 1.5)
	if hard:
		for i in 2:
			var v := Vector2(-pod.drill_dir) * randf_range(0.3, 1.2) + Vector2(randf_range(-0.9, 0.9), randf_range(-0.9, 0.9))
			spark(hp, v, Color(1.0, randf_range(0.6, 0.95), 0.3), randi_range(8, 18))
		# 드릴 불꽃이 둘레 마기 가스에 옮겨 붙음
		if frame % 4 == 0:
			_ignite_gas_near(hp, 3, 0.55)
	pod.spark_t += 1

func _ignite_gas_near(p: Vector2, r: int, prob: float) -> bool:
	for yy in range(int(p.y) - r, int(p.y) + r + 1):
		for xx in range(int(p.x) - r, int(p.x) + r + 1):
			if sim.get_cell(xx, yy) == col.GAS and randf() < prob:
				sim.ignite(xx, yy, 1)
				log_events.append(["ignite", frame])
				return true
	return false

# ---- 마력·열·선체 ----
func _resources(dt: float) -> void:
	var c := pod.center()
	var depth := c.y - WorldGen.SURF
	var f := pod.fill()
	var cool: float = Driller.COOLER[pod.lv.cooler]
	var use := 0.4
	if pod.moving: use += 0.45
	if pod.thrusting: use += 2.0
	if pod.drill_hard > 0: use += 0.35 + 0.22 * pod.drill_hard
	use *= 1.0 + 0.5 * f
	if docked: use = 0.0
	pod.fuel = maxf(0.0, pod.fuel - use * dt)
	# 추진 불꽃이 아래쪽 마기 가스를 태움
	if pod.thrusting and frame % 5 == 0:
		_ignite_gas_near(c + Vector2(0, pod.h * 0.5 + 2), 2, 0.5)
	# 열: 깊을수록 뜨겁고, 단단한 걸 갈면 더 오름. 냉각 룬이 줄여 줌. 물속은 식음
	var amb := clampf((depth - 60.0) / 540.0, 0.0, 1.0) * 96.0
	var target := amb * cool
	pod.heat += (target - pod.heat) * 0.12 * dt
	if pod.drill_hard > 0: pod.heat += pod.drill_hard * 0.85 * cool * dt
	if pod.swim > 0.3 and pod.liquid_mat == T.WATER: pod.heat -= 18.0 * dt
	var hz: Dictionary = pod.hazard
	if hz.get("lava", 0) > 0:
		pod.heat += 45.0 * dt
		_hurt(20.0 * dt * minf(2.0, hz.lava / 3.0 + 0.5))
	if hz.get("acid", 0) > 0: _hurt(9.0 * dt)
	if hz.get("fire", 0) > 0: _hurt(4.0 * dt); pod.heat += 10.0 * dt
	pod.heat = clampf(pod.heat, 0.0, 100.0)
	if pod.heat >= 99.5:
		_hurt(8.0 * dt)
		_alarm("과열! 선체가 녹고 있다 — 식히거나 올라가라")
	if pod.fuel <= 0.0 and not docked:
		_hurt(1.6 * dt)
		_alarm("마력 고갈! 생명 유지 장치가 꺼져 간다 — R 귀환 주문서")
	# 떨어져 부딪힘
	if pod.landed_speed > 3.3:
		_hurt((pod.landed_speed - 3.3) * 16.0)
		shake = maxf(shake, 2.0)
		sfx.play("clank", -3.0, 0.6)
	pod.landed_speed = 0.0
	# 떨어지는 바위 덩어리에 깔림
	var bx := pod.ix(); var by := pod.iy()
	var crushed := 0
	for xx in [bx + 1, bx + pod.w / 2, bx + pod.w - 2]:
		if sim.body_id_at(xx, by) != 0 or sim.body_id_at(xx, by - 1) != 0: crushed += 1
	if crushed > 0:
		_hurt(10.0 * dt * crushed)
		if frame % 20 == 0: show_msg("바위에 깔렸다! 옆으로 빠져나와라", 1.0)
	# 낮은 체력·마력 경고
	if pod.fuel < pod.tank() * 0.2 and pod.fuel > 0 and not docked and frame % 180 == 0:
		_alarm("마력이 얼마 안 남았다")
	if pod.hp < last_hp - 0.3:
		hurt_t = 0.25
	last_hp = pod.hp
	if alarm_t > 0: alarm_t -= dt

func _alarm(t: String) -> void:
	if alarm_t <= 0:
		sfx.play("alarm", -6.0)
		show_msg(t, 1.6)
		alarm_t = 1.5

func _hurt(a: float) -> void:
	if not pod.alive or a <= 0: return
	dmg_this_tick += a
	pod.hp -= a
	if a > 3.0:
		sfx.play("hurt", -5.0, 1.0, 200)
	if pod.hp <= 0:
		pod.hp = 0
		pod.alive = false

func _on_exploded(x: float, y: float, r: float, p: float) -> void:
	col.note_area(int(x), int(y), int(r) + 10)
	var d := Vector2(x, y).distance_to(pod.center())
	var reach := r * 2.0 + 9.0
	if d < 80: shake = maxf(shake, clampf(p * 2.5 * (1.0 - d / 80.0), 0.5, 5.0))
	if d < 100: sfx.play("boom" if p >= 2 else "small_boom", -4.0 - d * 0.08, randf_range(0.8, 1.1), 90)
	if state == "play" and pod.alive and d < reach:
		var k := (1.0 - d / reach)
		var a := minf(p * 13.0 * k, 30.0 - dmg_this_tick)
		_hurt(a)
		var push := (pod.center() - Vector2(x, y)).normalized() * p * k * 1.5
		pod.vx += push.x; pod.vy += push.y
		log_events.append(["boom_hit", frame, a])

# ---- 마을 ----
func _dock() -> void:
	var c := pod.center()
	var was := docked
	docked = state == "play" and pod.alive and c.x > PAD.position.x and c.x < PAD.end.x and c.y < WorldGen.SURF + 2 and c.y > WorldGen.SURF - 20
	if docked and not was:
		trips += 1
		var v := pod.cargo_value()
		if v > 0:
			money += v; earned += v
			var parts := []
			for m in pod.cargo:
				parts.append("%s %d" % [Driller.DUST[m][0], pod.cargo[m]])
			show_msg("팔았다: %s  →  %d 금화" % [", ".join(parts), v], 3.5)
			sfx.play("coin", -2.0)
			floater(c + Vector2(0, -8), "+%d 금화" % v, Color(1, 0.85, 0.3))
		pod.cargo.clear(); pod.cargo_n = 0
	if docked:
		# 마력 채우기·고치기 (금화가 있는 만큼)
		var need_f := pod.tank() - pod.fuel
		if need_f > 0.01:
			var amt := minf(need_f, money / 0.4) if money > 0 else 0.0
			# 돈이 없어도 탱크 절반까지는 마을이 채워 준다 (마을의 친절)
			var free := pod.tank() * 0.5
			if pod.fuel + amt < free: amt = free - pod.fuel
			var cost := int(ceil(maxf(0.0, amt - maxf(0.0, free - pod.fuel)) * 0.4))
			pod.fuel += amt
			money = maxi(0, money - cost)
		var need_h := pod.max_hp - pod.hp
		if need_h > 0.01 and money > 0:
			var amt2 := minf(need_h, money / 0.8)
			pod.hp += amt2
			money = maxi(0, money - int(ceil(amt2 * 0.8)))
		pod.heat = maxf(0.0, pod.heat - 30.0 / 60.0)

func up_cost(kind: String) -> int:
	var l: int = pod.lv[kind]
	return -1 if l >= 3 else COST[kind][l]

func buy(i: int) -> void:
	if i == 5:
		if scrolls >= 3: show_msg("주문서는 3장까지만 들고 다닐 수 있다"); return
		if money < SCROLL_COST: show_msg("금화가 모자란다"); return
		money -= SCROLL_COST; scrolls += 1
		sfx.play("coin", -4.0)
		show_msg("귀환 주문서를 샀다 (%d장)" % scrolls)
		return
	var kind: String = SHOP[i][0]
	var c := up_cost(kind)
	if c < 0: show_msg("이미 최고 단계다"); return
	if money < c: show_msg("금화가 모자란다 (%d 필요)" % c); return
	money -= c
	pod.lv[kind] += 1
	if kind == "hull":
		var old := pod.max_hp
		pod.max_hp = Driller.HULL[pod.lv.hull]; pod.hp += pod.max_hp - old
	if kind == "tank":
		pod.fuel = pod.tank()
	sfx.play("coin", -2.0, 1.3)
	show_msg("%s 강화! → %s" % [SHOP[i][1], SHOP[i][2][pod.lv[kind]]], 2.5)

func start_recall() -> void:
	if state != "play" or not pod.alive or docked: return
	if scrolls <= 0:
		show_msg("귀환 주문서가 없다! (마을에서 %d 금화)" % SCROLL_COST); return
	scrolls -= 1
	state = "recall"
	recall_t = 2.0
	sfx.play("warp", -4.0, 0.8)
	show_msg("귀환 주문을 읊는 중… (2초)", 2.0)

func _die() -> void:
	state = "dead"
	var c := pod.center()
	sim.explode(int(c.x), int(c.y), 5, 2.0)
	for i in 30:
		spark(c, Vector2(randf_range(-2, 2), randf_range(-2.5, 0.5)), Color(1, randf_range(0.4, 0.9), 0.2), randi_range(20, 50))
	var lost := pod.cargo_value()
	pod.cargo.clear(); pod.cargo_n = 0
	var fee := int(money * 0.3)
	money -= fee
	show_msg("기체가 부서졌다… 짐(%d 금화어치)을 잃고 수리비 %d 금화.  Enter로 마을에서 다시" % [lost, fee], 999)
	log_events.append(["dead", frame])

func respawn() -> void:
	state = "play"
	pod.reset_full()
	spawn_at_base()
	msg_t = 0

# ---- 마력 탐지 ----
func scan() -> void:
	if state != "play" or scan_cd > 0: return
	if pod.fuel < 5:
		show_msg("탐지할 마력이 없다"); return
	pod.fuel -= 5
	scan_cd = 2.5; scan_t = 6.0
	scan_origin = pod.center()
	pings.clear()
	var R := 70
	var cx := int(scan_origin.x); var cy := int(scan_origin.y)
	var names := {}
	var pal := {
		"water": Color(0.3, 0.55, 1.0), "lava": Color(1.0, 0.45, 0.1), "gasrock": Color(0.78, 0.4, 0.95),
		"fgas": Color(0.85, 0.45, 1.0), "sand": Color(0.95, 0.85, 0.45), "steel": Color(0.7, 0.8, 0.9),
		"manaore": Color(0.43, 0.75, 1.0), "moonore": Color(0.9, 0.92, 1.0), "dragonore": Color(1.0, 0.8, 0.28),
		"starore": Color(1.0, 0.6, 1.0), "stardust": Color(1.0, 0.6, 1.0), "dragondust": Color(1.0, 0.8, 0.28),
	}
	for k in pal: names[sim.material_id(k)] = pal[k]
	for yy in range(cy - R, cy + R, 2):
		for xx in range(cx - R, cx + R, 2):
			if (xx - cx) * (xx - cx) + (yy - cy) * (yy - cy) > R * R: continue
			var m := sim.get_cell(xx, yy)
			if names.has(m): pings.append([Vector2(xx + 1, yy + 1), names[m]])
	sfx.play("scan", -4.0)

# ---- 효과 ----
func spark(p: Vector2, v: Vector2, c: Color, life: int) -> void:
	if sparks.size() > 300: return
	sparks.append({"p": p, "v": v, "life": life, "max": life, "c": c})

func floater(p: Vector2, t: String, c: Color) -> void:
	floaters.append({"p": p, "t": t, "life": 90, "c": c})

func _fx_step() -> void:
	var keep := []
	for s in sparks:
		s.life -= 1
		s.v.y += 0.05
		s.p += s.v
		if s.life > 0 and not T.solid(int(s.p.x), int(s.p.y)): keep.append(s)
	sparks = keep
	var k2 := []
	for f in floaters:
		f.life -= 1; f.p.y -= 0.15
		if f.life > 0: k2.append(f)
	floaters = k2
	if hurt_t > 0: hurt_t -= 1.0 / 60.0
	if pod.thrusting and pod.alive and frame % 2 == 0:
		var c := pod.center() + Vector2(randf_range(-2, 2), pod.h * 0.5)
		spark(c, Vector2(randf_range(-0.3, 0.3), randf_range(0.6, 1.2)), Color(0.5, 0.75, 1.0), 12)
		if frame % 8 == 0: sfx.play("thrust", -16.0, randf_range(0.8, 1.2))

# ---- 그리기 ----
func _draw_backdrop() -> void:
	if gen == null: return
	var W := WorldGen.W; var H := WorldGen.H
	var sky := PackedVector2Array([Vector2(0, -300), Vector2(W, -300), Vector2(W, WorldGen.SURF + 30), Vector2(0, WorldGen.SURF + 30)])
	backdrop.draw_polygon(sky, PackedColorArray([Color(0.32, 0.22, 0.52), Color(0.32, 0.22, 0.52), Color(0.95, 0.6, 0.5), Color(0.95, 0.6, 0.5)]))
	# 두 개의 달
	backdrop.draw_circle(Vector2(300, 10), 9, Color(1, 0.95, 0.85, 0.9))
	backdrop.draw_circle(Vector2(760, 30), 5, Color(0.7, 0.9, 1, 0.85))
	# 땅속 뒷벽: 깊을수록 보랏빛으로 어두워짐
	for x in W:
		var s: int = gen.surf[x]
		backdrop.draw_rect(Rect2(x, s, 1, H - s), Color(0.13, 0.09, 0.08))
	var bands := 12
	for i in bands:
		var y0 := WorldGen.SURF + 40 + i * 55
		var t := float(i) / bands
		backdrop.draw_rect(Rect2(0, y0, W, 55), Color(0.08 * t, 0.0, 0.12 * t, 0.5))

func _draw_actors() -> void:
	var cv := actors
	# 마을
	var sy := float(WorldGen.SURF)
	cv.draw_rect(Rect2(PAD.position.x, sy - 1, PAD.size.x, 1), Color(0.9, 0.8, 0.5))
	cv.draw_rect(Rect2(450, sy - 22, 22, 22), Color(0.45, 0.3, 0.2))
	cv.draw_colored_polygon(PackedVector2Array([Vector2(447, sy - 22), Vector2(461, sy - 32), Vector2(475, sy - 22)]), Color(0.6, 0.2, 0.25))
	cv.draw_rect(Rect2(457, sy - 10, 7, 10), Color(0.95, 0.75, 0.35))
	cv.draw_rect(Rect2(530, sy - 16, 16, 16), Color(0.35, 0.3, 0.4))
	cv.draw_colored_polygon(PackedVector2Array([Vector2(528, sy - 16), Vector2(538, sy - 24), Vector2(548, sy - 16)]), Color(0.25, 0.35, 0.6))
	var glow := 0.6 + 0.4 * sin(frame * 0.05)
	cv.draw_rect(Rect2(500, sy - 14, 2, 13), Color(0.5, 0.4, 0.3))
	cv.draw_circle(Vector2(501, sy - 15), 2.2, Color(0.5, 0.9, 1.0, glow))
	# 기체
	if pod.alive and state != "dead":
		_draw_pod(cv)
	for s in sparks:
		var a: float = float(s.life) / s.max
		cv.draw_rect(Rect2(s.p, Vector2(0.8, 0.8)), Color(s.c.r, s.c.g, s.c.b, a))

func _draw_pod(cv: Node2D) -> void:
	var p := Vector2(pod.x, pod.y)
	var w := float(pod.w); var h := float(pod.h)
	var body := Color(0.75, 0.55, 0.25).lerp(Color(0.55, 0.6, 0.8), pod.lv.hull / 3.0)
	if hurt_t > 0 and frame % 4 < 2: body = Color(1, 0.4, 0.4)
	if state == "recall": body = body.lerp(Color(0.6, 0.8, 1.0), 0.5 + 0.5 * sin(frame * 0.4))
	var heat_c := Color(1, 0.3, 0.1, clampf((pod.heat - 50.0) / 50.0, 0, 0.6))
	# 바퀴(무한궤도)
	cv.draw_rect(Rect2(p.x, p.y + h - 1.6, w, 1.6), Color(0.2, 0.2, 0.22))
	for i in 4:
		var tx := p.x + fmod(i * 2.0 + pod.x * 2.0, w)
		cv.draw_rect(Rect2(tx, p.y + h - 1.4, 0.6, 1.2), Color(0.45, 0.45, 0.5))
	cv.draw_rect(Rect2(p.x, p.y + 1, w, h - 2.4), body)
	cv.draw_rect(Rect2(p.x, p.y + 1, w, h - 2.4), heat_c)
	# 조종석 창
	var wx := p.x + (w - 3.2 if pod.facing > 0 else 0.6)
	cv.draw_rect(Rect2(wx, p.y + 1.6, 2.6, 1.8), Color(0.4, 0.85, 1.0))
	# 룬 줄무늬
	cv.draw_rect(Rect2(p.x + 0.5, p.y + 3.8, w - 1, 0.4), Color(0.5, 0.95, 1.0, 0.6 + 0.4 * sin(frame * 0.2)))
	# 드릴
	var dd := pod.drill_dir
	if dd == Vector2i.ZERO: dd = Vector2i(pod.facing, 0)
	var c := pod.center()
	var spin := float(frame % 6) / 6.0
	var tip: Vector2; var b1: Vector2; var b2: Vector2
	if dd.y != 0:
		var base_y := p.y + (h if dd.y > 0 else 0.0)
		tip = Vector2(c.x, base_y + dd.y * 3.2)
		b1 = Vector2(c.x - 2.6, base_y); b2 = Vector2(c.x + 2.6, base_y)
	else:
		var base_x := p.x + (w if dd.x > 0 else 0.0)
		tip = Vector2(base_x + dd.x * 3.4, c.y)
		b1 = Vector2(base_x, c.y - 2.4); b2 = Vector2(base_x, c.y + 2.4)
	var dc: Color = [Color(0.6, 0.6, 0.65), Color(0.75, 0.6, 0.3), Color(0.5, 0.85, 0.95), Color(1.0, 0.6, 1.0)][pod.lv.drill]
	cv.draw_colored_polygon(PackedVector2Array([b1, tip, b2]), dc)
	if pod.drill_hard > 0:
		var m1 := b1.lerp(tip, spin); var m2 := b2.lerp(tip, spin)
		cv.draw_line(m1, m2, Color(0, 0, 0, 0.5), 0.4)

func _draw_marks() -> void:
	# 무너지려는 천장 (먼지 경고)
	for p in col.warn_pts:
		if p.distance_to(pod.center()) < 60 and frame % 20 < 12:
			marks.draw_rect(Rect2(p.x, p.y + 1, 1, 0.5), Color(1, 0.8, 0.5, 0.5))
	# 탐지 핑: 퍼지는 고리를 따라 나타났다가 서서히 사라짐
	if scan_t > 0:
		var age := 6.0 - scan_t
		var ring := age * 60.0
		if ring < 75:
			marks.draw_arc(scan_origin, ring, 0, TAU, 64, Color(0.5, 0.9, 1.0, 0.5), 0.6)
		var a := clampf(scan_t / 2.0, 0.0, 1.0)
		for pg in pings:
			if pg[0].distance_to(scan_origin) > ring: continue
			var cc: Color = pg[1]
			marks.draw_rect(Rect2(pg[0] - Vector2(0.8, 0.8), Vector2(1.6, 1.6)), Color(cc.r, cc.g, cc.b, 0.75 * a))
	for f in floaters:
		marks.draw_set_transform(f.p, 0, Vector2(1.0 / CELL, 1.0 / CELL))
		marks.draw_string(font, Vector2(-40, 0), f.t, HORIZONTAL_ALIGNMENT_CENTER, 80, 16, Color(f.c.r, f.c.g, f.c.b, minf(1.0, f.life / 30.0)))
		marks.draw_set_transform(Vector2.ZERO)

func _bar(pos: Vector2, label: String, v: float, vmax: float, c: Color, warn: bool) -> void:
	var w := 220.0
	hud.draw_rect(Rect2(pos, Vector2(w, 16)), Color(0, 0, 0, 0.55))
	var cc := c
	if warn and frame % 30 < 15: cc = Color(1, 0.25, 0.2)
	hud.draw_rect(Rect2(pos, Vector2(w * clampf(v / vmax, 0, 1), 16)), cc)
	hud.draw_rect(Rect2(pos, Vector2(w, 16)), Color(1, 1, 1, 0.3), false, 1.0)
	hud.draw_string(font, pos + Vector2(6, 13), "%s  %d / %d" % [label, int(v), int(vmax)], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)

func _draw_hud() -> void:
	var vs := hud.size
	var x0 := 16.0; var y0 := 14.0
	_bar(Vector2(x0, y0), "마력", pod.fuel, pod.tank(), Color(0.35, 0.6, 1.0), pod.fuel < pod.tank() * 0.2)
	_bar(Vector2(x0, y0 + 22), "선체", pod.hp, pod.max_hp, Color(0.4, 0.85, 0.45), pod.hp < pod.max_hp * 0.3)
	_bar(Vector2(x0, y0 + 44), "열기", pod.heat, 100, Color(1.0, 0.55, 0.2), pod.heat > 80)
	_bar(Vector2(x0, y0 + 66), "짐칸", pod.cargo_n, pod.cap(), Color(0.85, 0.75, 0.4), pod.cargo_n >= pod.cap())
	var depth := maxi(0, int(pod.center().y) - WorldGen.SURF)
	var info := "깊이 %d m   금화 %d   짐 값 %d   주문서 %d장" % [depth, money, pod.cargo_value(), scrolls]
	hud.draw_string(font, Vector2(x0, y0 + 104), info, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.95, 0.8))
	var lvs := "드릴 %d · 탱크 %d · 냉각 %d · 선체 %d · 짐칸 %d" % [pod.lv.drill + 1, pod.lv.tank + 1, pod.lv.cooler + 1, pod.lv.hull + 1, pod.lv.cargo + 1]
	hud.draw_string(font, Vector2(x0, y0 + 124), lvs, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.8, 0.85, 0.95, 0.8))
	# 돌아갈 마력 어림 (위로 올라가는 데 드는 양)
	if depth > 10 and not docked:
		var dx := absf(pod.center().x - 500.0)
		var need := depth / 18.0 * 2.9 * (1.0 + 0.5 * pod.fill()) + dx / 45.0 * 0.9 + 3.0
		var col_c := Color(0.7, 1, 0.7) if pod.fuel > need * 1.5 else (Color(1, 0.9, 0.4) if pod.fuel > need else Color(1, 0.4, 0.3))
		hud.draw_string(font, Vector2(x0, y0 + 146), "돌아갈 마력 어림: %d" % int(need), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col_c)
	if docked: _draw_shop(vs)
	if msg_t > 0:
		var a := clampf(msg_t, 0.0, 1.0)
		hud.draw_rect(Rect2(vs.x * 0.5 - 420, vs.y * 0.18 - 26, 840, 38), Color(0, 0, 0, 0.5 * a))
		hud.draw_string(font, Vector2(vs.x * 0.5 - 420, vs.y * 0.18), msg, HORIZONTAL_ALIGNMENT_CENTER, 840, 20, Color(1, 1, 1, a))
	if hurt_t > 0:
		hud.draw_rect(Rect2(Vector2.ZERO, vs), Color(1, 0, 0, hurt_t * 0.4))
	hud.draw_string(font, Vector2(16, vs.y - 16), "A/D 이동·옆 파기   W 추진·위 파기   S 아래 파기   Q 마력 탐지   R 귀환 주문서   P 멈춤   F2 새 세계", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.55))
	if show_perf:
		hud.draw_string(font, Vector2(vs.x - 520, 24), "%d fps · 로직 %.1fms · 활동 칸 %d · 강체 %d · 무너짐 대기 %d" % [Engine.get_frames_per_second(), logic_ms, sim.get_active_cells(), sim.get_body_count(), col.pending.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.8))
	if paused:
		hud.draw_string(font, Vector2(0, vs.y * 0.5), "멈춤 (P)", HORIZONTAL_ALIGNMENT_CENTER, vs.x, 32, Color.WHITE)

func _draw_shop(vs: Vector2) -> void:
	var w := 460.0; var h := 236.0
	var p := Vector2(vs.x - w - 20, 20)
	hud.draw_rect(Rect2(p, Vector2(w, h)), Color(0.08, 0.06, 0.12, 0.85))
	hud.draw_rect(Rect2(p, Vector2(w, h)), Color(0.9, 0.75, 0.4, 0.7), false, 2.0)
	hud.draw_string(font, p + Vector2(14, 26), "마을 상점  (금화 %d)" % money, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.9, 0.6))
	for i in SHOP.size():
		var kind: String = SHOP[i][0]
		var l: int = pod.lv[kind]
		var c := up_cost(kind)
		var line := "%d  %s  %s" % [i + 1, SHOP[i][1], SHOP[i][2][l]]
		var right := "최고" if c < 0 else ("→ %s   %d" % [SHOP[i][2][l + 1], c])
		var cc := Color(1, 1, 1) if c >= 0 and money >= c else Color(0.6, 0.6, 0.65)
		hud.draw_string(font, p + Vector2(14, 56 + i * 28), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, cc)
		hud.draw_string(font, p + Vector2(250, 56 + i * 28), right, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, cc)
	var cc2 := Color(1, 1, 1) if money >= SCROLL_COST else Color(0.6, 0.6, 0.65)
	hud.draw_string(font, p + Vector2(14, 56 + 5 * 28), "6  귀환 주문서 (%d장)" % scrolls, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, cc2)
	hud.draw_string(font, p + Vector2(250, 56 + 5 * 28), "%d" % SCROLL_COST, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, cc2)
	hud.draw_string(font, p + Vector2(14, h - 12), "마을에 오면 짐을 팔고, 금화로 마력·선체를 채운다", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.8, 0.8, 0.85, 0.8))
