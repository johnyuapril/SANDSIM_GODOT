extends Node2D
# 동굴 난장: 무너지고 타고 터지는 동굴을 달리고 쏘며 출구까지 가는 횡스크롤 액션
# 조작: A/D 달리기, W·스페이스 점프(물속에서는 헤엄), S 잠수, 마우스 조준, 왼쪽 클릭 사격,
#       1~5·휠 무기 바꾸기, 오른쪽 클릭 접착폭탄 터뜨리기, R 다시 시작, P 멈춤, F3 성능 표시, G 새 그래픽 켜고 끄기
# 좌표는 모두 칸 단위. world 노드가 CELL배로 키워 그린다

const CELL := 4.0

const WEAPONS := [
	{"name": "연발총", "rate": 11.0, "color": Color(1, 0.9, 0.5)},
	{"name": "산탄총", "rate": 1.5, "color": Color(1, 0.75, 0.55)},
	{"name": "유탄", "rate": 1.4, "color": Color(0.55, 0.85, 0.4)},
	{"name": "화염방사기", "rate": 32.0, "color": Color(1, 0.5, 0.15)},
	{"name": "접착폭탄", "rate": 2.2, "color": Color(1, 0.35, 0.25)},
]

var world: Node2D
var sim: SandWorld
var T: Terrain
var stage: Stage
var shots
var actors: Node2D
var cam: Camera2D
var hud: Control
var player: Player
var enemies: Array[Enemy] = []
var medkits: Array = []
var state := "play"
var time := 0.0
var kills := 0
var shake := 0.0
var flash := 0.0
var msg := ""
var msg_t := 0.0
var paused := false
var show_perf := false
var arena_on := false
var arena_spawned := 0
var arena_t := 0
var fire_acc := 0.0
var frame := 0
var test_input := {}          # 자동 시험용 가짜 입력 (비어 있으면 실제 키보드)
var test_aim := Vector2.ZERO
var font: Font = preload("res://font.ttf")
var sfx
var lighting
var last_hp := 100.0

func _ready() -> void:
	world = Node2D.new()
	world.scale = Vector2(CELL, CELL)
	add_child(world)
	sim = SandWorld.new()
	sim.grid_width = Stage.W
	sim.grid_height = Stage.H
	sim.res = 1
	sim.materials_path = "res://data/materials.json"
	sim.reactions_path = "res://data/reactions.json"
	sim.bounce_path = "res://data/bounce.json"
	sim.weapons_path = "res://data/weapons.json"
	sim.cell_size = 1.0
	world.add_child(sim)
	if not sim.is_ready_world():
		sim.setup()
	T = Terrain.new(sim)
	shots = preload("res://scripts/shots.gd").new()
	actors = Node2D.new()
	world.add_child(actors)
	world.add_child(shots)
	lighting = preload("res://scripts/lighting.gd").new()
	world.add_child(lighting)
	shots.setup(self)
	actors.draw.connect(_draw_actors)
	cam = Camera2D.new()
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
	lighting.setup(self)
	sfx = preload("res://scripts/sfx.gd").new()
	add_child(sfx)
	if not OS.has_feature("headless") and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	restart()

func restart() -> void:
	shots.clear_all()
	stage = Stage.new(sim)
	stage.build()
	player = Player.new(T, stage.start.x, stage.start.y)
	enemies.clear()
	for e in stage.enemies:
		enemies.append(Enemy.make(T, e[0], e[1], e[2]))
	medkits = stage.medkits.duplicate()
	state = "play"; time = 0.0; kills = 0
	arena_on = false; arena_spawned = 0
	show_msg("출구를 찾아 동굴을 빠져나가세요!", 3.0)
	cam.position = player.center() * CELL
	cam.reset_smoothing()

func show_msg(t: String, sec := 2.0) -> void:
	msg = t; msg_t = sec

func key(name: String, code: Key) -> bool:
	if not test_input.is_empty():
		return test_input.get(name, false)
	return Input.is_physical_key_pressed(code)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_R: restart()
			KEY_P: paused = not paused; sim.running = not paused
			KEY_F3: show_perf = not show_perf
			KEY_G: lighting.set_on(not lighting.on); show_msg("새 그래픽 " + ("켬" if lighting.on else "끔"), 1.0)
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				player.weapon = e.physical_keycode - KEY_1
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_DOWN: player.weapon = (player.weapon + 1) % WEAPONS.size()
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP: player.weapon = (player.weapon + WEAPONS.size() - 1) % WEAPONS.size()
		elif e.button_index == MOUSE_BUTTON_RIGHT and state == "play":
			if shots.detonate_sticky() > 0: sfx.play("beep", -4.0, 1.6)
		elif Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

var _jump_was := false

var logic_ms := 0.0

func _physics_process(dt: float) -> void:
	if paused: return
	var t0 := Time.get_ticks_usec()
	_game_step(dt)
	logic_ms = (Time.get_ticks_usec() - t0) / 1000.0

func _game_step(dt: float) -> void:
	frame += 1
	if state == "play": time += dt
	if msg_t > 0: msg_t -= dt
	# 입력
	var jump_down := key("jump", KEY_SPACE) or key("up", KEY_W)
	var jump_pressed := jump_down and not _jump_was
	_jump_was = jump_down
	var aim_cell := test_aim if not test_input.is_empty() else world.get_local_mouse_position()
	var gun := player.center() + Vector2(0, -2)
	player.aim = (aim_cell - gun).normalized() if (aim_cell - gun).length() > 0.5 else player.aim
	if player.aim.x != 0: player.facing = 1 if player.aim.x > 0 else -1
	player.control(key("left", KEY_A), key("right", KEY_D), key("up", KEY_W), key("down", KEY_S), jump_pressed, jump_down)
	player.physics()
	_env_damage(player, 0.6)
	_embers()
	if player.alive and player.on_ground:
		var f := player.feet()
		if sim.body_id_at(int(f.x), int(f.y) + 1) != 0:
			sim.press(f.x, f.y + 1, 25.0)
	var firing: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) if test_input.is_empty() else test_input.get("fire", false)
	if state == "play" and player.alive and firing:
		fire_acc += dt * float(WEAPONS[player.weapon].rate)
		fire_acc = minf(fire_acc, 3.0)
		while fire_acc >= 1.0:
			fire_acc -= 1.0
			_fire(gun)
	else:
		fire_acc = minf(fire_acc + dt * float(WEAPONS[player.weapon].rate), 1.0)
	# 적
	var pc := player.center()
	for e in enemies:
		if not e.alive: continue
		if absf(e.x - pc.x) > 420: continue
		e.think(self)
		e.physics()
		_env_damage(e, 1.0)
		if e.hp <= 0 and e.alive == false: pass
	for e in enemies:
		if not e.alive and e.hp <= 0 and not e.get_meta("dead", false):
			_on_enemy_dead(e)
	shots.step()
	# 구급상자
	var keep := []
	for m in medkits:
		if player.alive and player.rect().grow(2).has_point(m) and player.hp < player.max_hp:
			player.hp = minf(player.max_hp, player.hp + 40)
			show_msg("체력 +40", 1.2)
			sfx.play("pickup", -4.0)
			shots.spark_burst(m, Vector2.UP, 10, Color(0.4, 1, 0.5))
		else:
			keep.append(m)
	medkits = keep
	_arena_waves()
	if player.hp < last_hp - 2.5 and player.alive:
		sfx.play("hurt", -4.0, 1.0, 250)
	last_hp = player.hp
	# 이기고 지기
	if state == "play":
		if not player.alive:
			state = "dead"
			show_msg("쓰러졌다…  R 로 다시 시작", 999)
			_gore(player.center(), 30)
		elif stage.exit_rect.grow(2).intersects(player.rect()):
			state = "win"
			show_msg("탈출 성공!  %d초 · 처치 %d  ·  R 로 다시" % [int(time), kills], 999)
	if player.y > Stage.H + 10 and player.alive:
		player.damage(999)
	# 카메라
	var look := (aim_cell - pc) * 0.18
	look = look.limit_length(60)
	var target := (pc + look) * CELL
	cam.position = cam.position.lerp(target, 0.15)
	var vs := get_viewport_rect().size
	cam.position.x = clampf(cam.position.x, vs.x * 0.5, Stage.W * CELL - vs.x * 0.5)
	cam.position.y = clampf(cam.position.y, vs.y * 0.5, maxf(vs.y * 0.5, Stage.H * CELL - vs.y * 0.5))
	if shake > 0:
		cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake
		shake = maxf(0.0, shake * 0.88 - 0.1)
	else:
		cam.offset = Vector2.ZERO
	if flash > 0: flash = maxf(0.0, flash - 0.06)
	# 화면에 보이는 칸만 그리게 (큰 맵에서 그리기 비용을 1/6로)
	var tl := (cam.position - vs * 0.5) / CELL
	sim.view_rect = Rect2i(floori(tl.x) - 8, floori(tl.y) - 8, ceili(vs.x / CELL) + 16, ceili(vs.y / CELL) + 16)
	lighting.update_view(sim.view_rect)
	actors.queue_redraw()
	hud.queue_redraw()

func _fire(gun: Vector2) -> void:
	var a := player.aim
	var muzzle := gun + a * 5.0
	# 총구가 벽 속이면 몸 쪽에서 쏜다
	if T.solid(int(muzzle.x), int(muzzle.y)): muzzle = gun
	match player.weapon:
		0:
			var d := a.rotated(randf_range(-0.045, 0.045))
			shots.add(shots.BULLET, muzzle, d * 9.0, 90, 7.0, 2)
			sfx.play("mg", -7.0)
			lighting.flash(muzzle, 26.0, 0.8, 3, Color(1, 0.85, 0.5))
			shots.spark_burst(muzzle, a, 2, Color(1, 0.9, 0.5), 1.2)
			shake = maxf(shake, 1.2)
		1:
			for i in 9:
				var d := a.rotated(randf_range(-0.26, 0.26))
				shots.add(shots.PELLET, muzzle, d * randf_range(7.0, 9.5), randi_range(22, 32), 6.0, 1)
			shots.spark_burst(muzzle, a, 8, Color(1, 0.85, 0.5), 2.2)
			player.vx -= a.x * 1.6
			sfx.play("shotgun", -2.0)
			lighting.flash(muzzle, 45.0, 1.2, 5, Color(1, 0.85, 0.5))
			player.vy -= a.y * 1.2
			shake = maxf(shake, 5.0)
		2:
			shots.add(shots.GRENADE, muzzle, a * 5.2 + Vector2(player.vx * 0.5, -0.4), 100, 0.0)
			sfx.play("throw", -6.0)
			shake = maxf(shake, 2.0)
		3:
			if shots.flames < shots.MAX_FLAMES:
				var d := a.rotated(randf_range(-0.12, 0.12))
				shots.add(shots.FLAME, muzzle, d * randf_range(3.0, 4.2) + Vector2(player.vx, player.vy) * 0.5, randi_range(22, 32), 0.9)
				sfx.play("flame", -12.0, 1.0, 55)
		4:
			shots.add(shots.STICKY, muzzle, a * 6.2 + Vector2(player.vx, player.vy) * 0.4, 300, 0.0)
			sfx.play("throw", -6.0, 0.8)

func hit_enemy(e: Enemy, dmg: float, knock: Vector2) -> void:
	e.damage(dmg, knock.x, knock.y - 0.2)
	e.awake = true
	sfx.play("hit", -9.0, 1.0, 35)

func _on_enemy_dead(e: Enemy) -> void:
	e.set_meta("dead", true)
	kills += 1
	var c := e.center()
	_gore(c, 14 if e.type == "flyer" else 24)
	sfx.play("splat", -4.0)
	if e.type == "gunner":
		# 등에 멘 가스통이 터진다
		sim.explode(int(c.x), int(c.y), 7, 3.5)
	if e.type == "crawler" and randf() < 0.5:
		sim.paint(int(c.x), int(c.y), 2, sim.material_id("slime"), 0.6)

func _gore(c: Vector2, n: int) -> void:
	for i in n:
		sim.shoot(c.x + randf_range(-2, 2), c.y + randf_range(-2, 2), randf_range(-2.4, 2.4), randf_range(-3.2, -0.4), T.BLOOD)
	shots.spark_burst(c, Vector2.UP, 10, Color(0.7, 0.05, 0.08), 2.5)

# 불·용암·산에 닿으면 다치고 불이 옮겨 붙는다. 불붙은 몸은 주변에 불을 퍼뜨린다
# 화면 안의 칸을 몇 개 골라 불이면 불티를 띄운다
func _embers() -> void:
	var v: Rect2i = sim.view_rect
	var fire_id: int = T.FIRE
	for i in 160:
		var x := randi_range(v.position.x, v.end.x - 1)
		var y := randi_range(v.position.y, v.end.y - 1)
		if sim.get_cell(x, y) == fire_id and randf() < 0.5:
			shots.ember(Vector2(x + randf(), y))

func _env_damage(m: Mover, mult: float) -> void:
	if not m.alive: return
	var hz := m.hazard
	var dmg := 0.0
	if hz.get("fire", 0) > 0:
		m.burn = maxi(m.burn, 45 if m is Player else 100)
	if hz.get("lava", 0) > 0:
		dmg += 2.2 * hz.lava
		m.burn = maxi(m.burn, 160)
	if hz.get("acid", 0) > 0:
		dmg += 0.35 * hz.acid
	if m.burn > 0:
		dmg += 0.28
		if frame % 6 == 0:
			var c := m.center()
			shots.spark(c + Vector2(randf_range(-3, 3), randf_range(-4, 2)), Vector2(randf_range(-0.2, 0.2), -0.6), 14, Color(1, 0.6, 0.15), 1.2)
		if not (m is Player) and randf() < 0.04:   # 불붙은 적은 주변에 불을 옮김 (플레이어는 안 옮김: 스스로 불길에 갇히지 않게)
			var c2 := m.center()
			sim.ignite(int(c2.x), int(c2.y), 1)
	if dmg > 0:
		if m is Player:
			(m as Player).hp -= dmg * mult
			if (m as Player).hp <= 0: (m as Player).alive = false; (m as Player).hp = 0
		else:
			m.damage(dmg * mult)
		m.hurt_flash = maxi(m.hurt_flash, 2)

func _on_exploded(x: int, y: int, r: int, p: float) -> void:
	var c := Vector2(x + 0.5, y + 0.5)
	var R := r * 2.4 + 5.0
	var all: Array = [player]
	all.append_array(enemies)
	for m in all:
		if not m.alive: continue
		var d: Vector2 = m.center() - c
		var dist := d.length()
		if dist > R: continue
		var f := 1.0 - dist / R
		var dir := d.normalized() if dist > 0.1 else Vector2.UP
		var dmg := p * 9.0 * f
		var kx := dir.x * f * p * 1.0
		var ky := dir.y * f * p * 0.8 - 1.5 * f
		if m is Player:
			(m as Player).hurt(dmg * 0.55, kx, ky)
			(m as Player).invuln = 0
		else:
			hit_enemy(m, dmg, Vector2(kx, ky))
	var pd := (player.center() - c).length()
	lighting.flash(c, r * 7.0 + 20.0, 1.6, 22)
	var vol := -2.0 - clampf(pd / 400.0, 0.0, 1.0) * 22.0
	if r >= 9: sfx.play("boom", vol, clampf(14.0 / r, 0.7, 1.3), 40)
	else: sfx.play("small_boom", vol - 2.0, 1.0, 30)
	shake = maxf(shake, clampf(r * 1.4 - pd * 0.03, 2.0, 16.0))
	flash = maxf(flash, clampf(r / 40.0, 0.03, 0.2) * clampf(1.0 - pd / 500.0, 0.0, 1.0))

func _arena_waves() -> void:
	if state != "play": return
	if not arena_on and player.x > stage.arena_x:
		arena_on = true
		show_msg("광장이다! 몰려온다!", 2.0)
	if arena_on and arena_spawned < 10:
		arena_t += 1
		if arena_t % 150 == 0:
			var sx := 1880.0 if arena_spawned % 2 == 0 else 1600.0
			var typ := "flyer" if arena_spawned % 3 == 2 else "crawler"
			var sy := 120.0 if typ == "flyer" else float(stage.floor_y[int(sx)] - 20)
			var e := Enemy.make(T, typ, sx, sy)
			e.awake = true
			enemies.append(e)
			arena_spawned += 1

# ---- 그리기 ----
func _draw_actors() -> void:
	var cv := actors
	_find_flames()
	# 출구
	var ex: Rect2 = stage.exit_rect
	var es := TEX_EXIT.get_size() * DOT
	cv.draw_texture_rect(TEX_EXIT, Rect2(Vector2(ex.get_center().x - es.x * 0.5, ex.end.y - es.y + 1), es), false)
	# 구급상자 (살짝 떠서 흔들림)
	for m in medkits:
		var bob := sin(frame * 0.06 + m.x) * 0.5
		cv.draw_texture_rect_region(TEX_ITEMS, Rect2(m + Vector2(-3.2, -3.2 + bob), Vector2(6.4, 6.4)), Rect2(0, 0, 16, 16))
	for e in enemies:
		if e.alive: _draw_enemy(cv, e)
	if player.alive: _draw_player(cv)
	# 조준점
	if state == "play" and player.alive:
		var a := world.get_local_mouse_position() if test_input.is_empty() else test_aim
		var col: Color = WEAPONS[player.weapon].color
		cv.draw_arc(a, 3.0, 0, TAU, 16, col, 0.5)
		cv.draw_line(a - Vector2(5, 0), a - Vector2(2, 0), col, 0.5)
		cv.draw_line(a + Vector2(2, 0), a + Vector2(5, 0), col, 0.5)
		cv.draw_line(a - Vector2(0, 5), a - Vector2(0, 2), col, 0.5)
		cv.draw_line(a + Vector2(0, 2), a + Vector2(0, 5), col, 0.5)

# 그림 한 점 = 0.5칸 (캐릭터는 칸의 2배 해상도)
const DOT := 0.5
const TEX_PLAYER: Texture2D = preload("res://art/player.png")    # 24x29 칸 13장: 서기2 달리기6 오름 떨어짐 헤엄2 맞음
const TEX_WEAPONS: Texture2D = preload("res://art/weapons.png")  # 28x11 칸 5장
const TEX_CRAWLER: Texture2D = preload("res://art/crawler.png")  # 29x16 칸 4장
const TEX_MOTH: Texture2D = preload("res://art/moth.png")        # 20x16 칸 4장
const TEX_GUNNER := [preload("res://art/gunner_mask.png"), preload("res://art/gunner_beard.png")]  # 31x27 칸: 걷기4 겨눔 쏨
const TEX_ITEMS: Texture2D = preload("res://art/items.png")      # 16x16 칸: 구급상자 수류탄 접착폭탄
const TEX_EXIT: Texture2D = preload("res://art/exit.png")
const FIRE_GRID := 4
var flame_spots: Array = []   # 이번 프레임 불꽃 자리 [발 위치, 크기 0~2] (빛 계산용)
var run_phase := 0.0

func _mod(m: Mover) -> Color:
	if m.hurt_flash > 0: return Color(2.2, 2.2, 2.2)
	if m.burn > 0 and (frame / 3) % 2 == 0: return Color(1.5, 0.85, 0.5)
	return Color.WHITE

# 그림 띠(sheet)의 k번째 칸을 발 밑 가운데(foot)에 맞춰 그린다
func _draw_sheet(cv: Node2D, tex: Texture2D, cw: int, ch: int, k: int, foot: Vector2, flip: bool, mod: Color, ax := -1.0) -> void:
	cv.draw_set_transform(foot, 0.0, Vector2(-DOT if flip else DOT, DOT))
	var ox := -cw * 0.5 if ax < 0 else -ax
	cv.draw_texture_rect_region(tex, Rect2(ox, -ch, cw, ch), Rect2(k * cw, 0, cw, ch), mod)
	cv.draw_set_transform(Vector2.ZERO)

func _player_frame(p: Player) -> int:
	if p.invuln > 6: return 12
	if p.swim > 0.5 and not p.on_ground: return 10 + (frame / 12) % 2
	if not p.on_ground: return 8 if p.vy < 0 else 9
	if absf(p.vx) > 0.3:
		run_phase += absf(p.vx) * 0.16
		return 2 + int(run_phase) % 6
	return (frame / 40) % 2

# 불 자리 모으기: 엔진이 4칸 네모마다 타는 칸 수를 알려 준다. 불꽃 모양은 셰이더가 그리고, 여기선 빛 자리만 정한다
func _find_flames() -> void:
	var g := FIRE_GRID
	var cells: PackedInt32Array = sim.fire_grid(sim.view_rect, g, T.FIRE)
	flame_spots.clear()
	var have := {}
	for i in range(0, cells.size(), 4):
		have[Vector2i(cells[i], cells[i + 1])] = cells[i + 2]
	for i in range(0, cells.size(), 4):
		var bx := cells[i]; var by := cells[i + 1]; var nb := cells[i + 2]; var nf := cells[i + 3]
		var above: int = have.get(Vector2i(bx, by - 1), 0)
		if above > 0: continue          # 타는 무리의 윗면에만 얹는다
		var n := nb + nf / 2
		if nb == 0 and nf < 6: continue  # 흩날리는 불 알갱이는 불티로만
		var si := 2 if n >= 9 else (1 if n >= 4 else 0)
		var foot := Vector2(bx * g + g * 0.5, by * g + g)
		flame_spots.append([foot, si])

func _draw_player(cv: Node2D) -> void:
	var p := player
	if p.invuln > 0 and (frame / 2) % 2 == 0: return
	var foot := Vector2(p.x + p.w * 0.5, p.y + p.h + 0.5)
	_draw_sheet(cv, TEX_PLAYER, 24, 29, _player_frame(p), foot, p.facing < 0, _mod(p))
	# 총: 가슴 높이에서 조준 방향으로 돌린다 (왼쪽을 볼 땐 위아래 뒤집기)
	var gun := p.center() + Vector2(p.facing * 0.8, 1.2)
	var gs := 0.36
	cv.draw_set_transform(gun, p.aim.angle(), Vector2(gs, -gs if p.aim.x < 0 else gs))
	cv.draw_texture_rect_region(TEX_WEAPONS, Rect2(-11, -6, 28, 11), Rect2(p.weapon * 28, 0, 28, 11), _mod(p))
	cv.draw_set_transform(Vector2.ZERO)

func _draw_enemy(cv: Node2D, e: Enemy) -> void:
	var x := e.x; var y := e.y
	match e.type:
		"crawler":
			var k := (e.t / 7) % 4 if absf(e.vx) > 0.1 or not e.on_ground else 0
			_draw_sheet(cv, TEX_CRAWLER, 29, 16, k, Vector2(e.x + e.w * 0.5 + e.facing * 1.0, e.y + e.h + 0.5), e.facing < 0, _mod(e))
		"flyer":
			_draw_sheet(cv, TEX_MOTH, 20, 16, (e.t / 4) % 4, Vector2(e.x + e.w * 0.5, e.y + e.h + 2.5), e.facing < 0, _mod(e))
		"gunner":
			var k := 0
			if e.burst > 0: k = 5 if e.t % 7 < 3 else 4
			elif absf(e.vx) > 0.05: k = (e.t / 8) % 4
			elif e.awake: k = 4
			_draw_sheet(cv, TEX_GUNNER[e.look], 31, 27, k, Vector2(e.x + e.w * 0.5, e.y + e.h + 0.5), e.facing < 0, _mod(e), 10.0)
	if e.hp < e.max_hp:
		var w := float(e.w)
		cv.draw_rect(Rect2(x, y - 2.5, w, 0.8), Color(0, 0, 0, 0.6))
		cv.draw_rect(Rect2(x, y - 2.5, w * e.hp / e.max_hp, 0.8), Color(0.9, 0.2, 0.2))

func _draw_hud() -> void:
	var vs := hud.size
	# 표지판·출구 글씨는 화면 좌표로 (작은 글씨가 뭉개지지 않게)
	var origin := cam.get_screen_center_position() - vs * 0.5
	for s in stage.signs:
		var sp: Vector2 = Vector2(s[0], s[1]) * CELL - origin
		if sp.x > -400 and sp.x < vs.x + 50:
			hud.draw_multiline_string(font, sp, s[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, -1, Color(1, 1, 1, 0.6))
	var ep: Vector2 = (stage.exit_rect.position + Vector2(0, -4)) * CELL - origin
	hud.draw_string(font, ep, "출구", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.6, 1, 1))
	if flash > 0:
		hud.draw_rect(Rect2(Vector2.ZERO, vs), Color(1, 0.85, 0.6, flash))
	# 체력
	hud.draw_rect(Rect2(20, 20, 260, 22), Color(0, 0, 0, 0.6))
	var hpf := player.hp / player.max_hp
	hud.draw_rect(Rect2(22, 22, 256 * hpf, 18), Color(0.85, 0.2, 0.2).lerp(Color(0.3, 0.85, 0.35), hpf))
	hud.draw_string(font, Vector2(28, 37), "체력 %d" % int(ceil(player.hp)), HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
	if player.burn > 0:
		hud.draw_string(font, Vector2(290, 37), "불붙음! 물에 뛰어드세요", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.6, 0.2))
	# 무기
	for i in WEAPONS.size():
		var r := Rect2(20 + i * 136, 52, 128, 30)
		var on: bool = i == player.weapon
		hud.draw_rect(r, Color(0.15, 0.17, 0.22, 0.85) if not on else (WEAPONS[i].color as Color).darkened(0.35))
		hud.draw_rect(r, (WEAPONS[i].color as Color) if on else Color(1, 1, 1, 0.15), false, 2.0)
		hud.draw_string(font, r.position + Vector2(8, 21), "%d %s" % [i + 1, WEAPONS[i].name], HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
	var alive_n := 0
	for e in enemies:
		if e.alive: alive_n += 1
	hud.draw_string(font, Vector2(vs.x - 300, 37), "처치 %d   남은 적 %d   %d초" % [kills, alive_n, int(time)], HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
	# 진행 막대
	var prog := clampf(player.x / stage.exit_rect.position.x, 0, 1)
	hud.draw_rect(Rect2(vs.x - 300, 48, 260, 6), Color(1, 1, 1, 0.15))
	hud.draw_rect(Rect2(vs.x - 300, 48, 260 * prog, 6), Color(0.5, 1, 1, 0.7))
	if msg_t > 0 and msg != "":
		var fs := 34
		var sz := font.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var pos := Vector2((vs.x - sz.x) * 0.5, vs.y * 0.32)
		hud.draw_rect(Rect2(pos - Vector2(20, fs + 6), sz + Vector2(40, 22)), Color(0, 0, 0, 0.55))
		hud.draw_string(font, pos, msg, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	if show_perf:
		hud.draw_string(font, Vector2(20, vs.y - 20), "%d fps · 활동 칸 %d · 알갱이 %d · 탄 %d · 강체 %d" % [Engine.get_frames_per_second(), sim.get_active_cells(), sim.get_particle_count(), shots.list.size(), sim.get_body_count()], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.7))
	if paused:
		hud.draw_string(font, Vector2(vs.x * 0.5 - 50, vs.y * 0.5), "멈춤 (P)", HORIZONTAL_ALIGNMENT_LEFT, -1, 30)
