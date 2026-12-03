extends Node2D
# 총알·산탄·유탄·화염·적 총알과 불꽃 효과. 모두 칸 단위로 움직이고 이 노드 하나가 그린다
# 총알은 한 칸씩 나눠 날아가며 지형·강체·적을 맞힌다
#  - 바위·강철·기반암처럼 단단한 벽에 얕게 맞으면 도탄(튕김)
#  - 무른 벽(흙벽·나무·유리)은 깨지며 파편이 튐, 화약은 불붙음
#  - 통·상자(강체)를 맞히면 밀리고, 기름통·가스통·폭탄상자는 터짐

const BULLET := 0
const PELLET := 1
const GRENADE := 2
const FLAME := 3
const EBULLET := 4
const STICKY := 5     # 접착 폭발탄: 처음 닿은 벽·적에 달라붙어 잠시 뒤(또는 오른쪽 클릭으로) 크게 터짐

const MAX_FLAMES := 260

class Shot:
	var kind := 0
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var life := 60
	var dmg := 5.0
	var bounces := 0
	var age := 0
	var hit_ids := {}
	var stuck := false
	var target = null       # 붙은 적
	var off := Vector2.ZERO
	var dir := Vector2.ZERO    # 붙을 때 날아오던 방향(벽 안쪽)

var game
var T: Terrain
var list: Array[Shot] = []
var sparks: Array = []      # [pos, vel, life, color, size, gravity]
var flames := 0

func setup(g) -> void:
	game = g
	T = g.T

func clear_all() -> void:
	list.clear(); sparks.clear()

func add(kind: int, pos: Vector2, vel: Vector2, life: int, dmg: float, bounces := 0) -> Shot:
	var s := Shot.new()
	s.kind = kind; s.pos = pos; s.vel = vel; s.life = life; s.dmg = dmg; s.bounces = bounces
	list.append(s)
	return s

func enemy_bullet(pos: Vector2, vel: Vector2) -> void:
	add(EBULLET, pos, vel, 160, 7.0)
	var d: float = (pos - game.player.center()).length()
	game.sfx.play("eshot", -8.0 - clampf(d / 300.0, 0.0, 1.0) * 16.0, 1.0, 25)
	spark_burst(pos, vel.normalized(), 3, Color(1, 0.4, 0.3))

func spark(pos: Vector2, vel: Vector2, life: int, color: Color, size := 0.8, grav := 0.08) -> void:
	if sparks.size() > 900: return
	sparks.append([pos, vel, life, color, size, grav])

# 불티: 천천히 떠올라 흔들리다 꺼지는 작은 점
func ember(pos: Vector2) -> void:
	var col := Color(1, 0.75, 0.25) if randf() < 0.5 else Color(1, 0.45, 0.12)
	spark(pos, Vector2(randf_range(-0.15, 0.15), randf_range(-0.6, -0.3)), randi_range(30, 70), col, 0.5, -0.012)

func spark_burst(pos: Vector2, dir: Vector2, n: int, color: Color, speed := 1.5) -> void:
	for i in n:
		var v := dir.rotated(randf_range(-0.8, 0.8)) * randf_range(0.4, 1.0) * speed
		spark(pos, v, randi_range(6, 14), color)

func step() -> void:
	flames = 0
	var keep: Array[Shot] = []
	for s in list:
		if s.kind == FLAME: flames += 1
		if _update(s):
			keep.append(s)
	list = keep
	var ks: Array = []
	for sp in sparks:
		sp[0] += sp[1]
		sp[1].y += sp[5]
		if sp[5] < 0: sp[1].x += randf_range(-0.05, 0.05)
		sp[1] *= 0.94
		sp[2] -= 1
		if sp[2] > 0: ks.append(sp)
	sparks = ks
	queue_redraw()

# 한 발 진행. 계속 날아가면 true
func _update(s: Shot) -> bool:
	s.age += 1
	s.life -= 1
	if s.life <= 0:
		if s.kind == GRENADE:
			_grenade_boom(s)
		elif s.kind == STICKY:
			_sticky_boom(s)
		return false
	if s.kind == STICKY and s.stuck:
		return _stuck_update(s)
	match s.kind:
		GRENADE: s.vel.y += 0.17
		STICKY: s.vel.y += 0.12
		FLAME:
			s.vel *= 0.95
			s.vel.y -= 0.025
		PELLET: s.vel *= 0.985
		BULLET: s.vel.y += 0.01
	var n := maxi(1, ceili(maxf(absf(s.vel.x), absf(s.vel.y))))
	var d := s.vel / n
	for i in n:
		var np := s.pos + d
		var cx := floori(np.x); var cy := floori(np.y)
		var m := T.mat(cx, cy)
		if m < 0 and (cx < 0 or cy < 0 or cx >= T.sim.get_width() or cy >= T.sim.get_height()):
			return false
		# 사람·괴물 맞힘
		if _hit_actor(s, np):
			return false
		if s.stuck:
			return true
		var k: int = Terrain.K_STATIC if m < 0 else T.kind[m]
		if s.kind == FLAME:
			if k == Terrain.K_LIQUID and m != T.OIL:
				if randf() < 0.3 and T.mat(cx, cy - 1) == T.AIR: T.sim.set_cell(cx, cy - 1, T.STEAM)
				return false
			if k == Terrain.K_STATIC or k == Terrain.K_POWDER:
				if randf() < 0.25: T.sim.ignite(cx, cy, 2)
				return false
			if randf() < 0.035 and s.age > 4: T.sim.ignite(cx, cy, 1)
			s.pos = np
			continue
		if k == Terrain.K_LIQUID:
			s.vel *= 0.9 if s.kind != GRENADE else 0.97
			d = s.vel / n
			if s.age % 3 == 0 and s.kind != GRENADE: spark(np, Vector2(0, -0.3), 8, Color(0.8, 0.9, 1, 0.7), 0.6)
		if k == Terrain.K_STATIC or k == Terrain.K_POWDER:
			return _hit_wall(s, np, cx, cy, m)
		s.pos = np
	return true

func _hit_actor(s: Shot, p: Vector2) -> bool:
	if s.kind == EBULLET:
		var pl: Player = game.player
		if pl.alive and pl.rect().has_point(p):
			pl.hurt(s.dmg, s.vel.x * 0.4, -1.0)
			spark_burst(p, -s.vel.normalized(), 5, Color(0.8, 0.1, 0.1))
			return true
		return false
	for e in game.enemies:
		if not e.alive or s.hit_ids.has(e.get_instance_id()): continue
		if e.rect().grow(0.5 if s.kind != FLAME else 1.5).has_point(p):
			if s.kind == GRENADE:
				_grenade_boom(s)
				return true
			if s.kind == STICKY:
				_stick(s, e)
				return false
			if s.kind == FLAME:
				game.hit_enemy(e, s.dmg, Vector2.ZERO)
				e.burn = maxi(e.burn, 150)
				s.hit_ids[e.get_instance_id()] = true
				s.life -= 4
				return false
			game.hit_enemy(e, s.dmg, s.vel * (0.25 if s.kind == PELLET else 0.12))
			spark_burst(p, -s.vel.normalized(), 4, Color(0.75, 0.08, 0.1))
			return true
	return false

func _hit_wall(s: Shot, np: Vector2, cx: int, cy: int, m: int) -> bool:
	var body := T.sim.body_id_at(cx, cy)
	if s.kind == STICKY:
		_stick(s, null)
		return true
	if s.kind == GRENADE:
		# 축별로 튕김
		var fx := T.solid(floori(np.x), floori(s.pos.y))
		var fy := T.solid(floori(s.pos.x), floori(np.y))
		if fx or not fy: s.vel.x = -s.vel.x * 0.5
		if fy or not fx: s.vel.y = -s.vel.y * 0.45
		s.vel.x *= 0.85
		if body != 0: T.sim.hit(cx, cy, s.vel.x, s.vel.y, 0.5)
		return true
	if body != 0:
		T.sim.hit(cx, cy, s.vel.x, s.vel.y, s.dmg * 0.6)
		spark_burst(s.pos, -s.vel.normalized(), 4, Color(1, 0.85, 0.5))
		return false
	# 도탄: 단단한 벽에 얕게 맞으면 튕긴다
	var hard := T.hardness(m)
	if s.kind != EBULLET and s.bounces > 0 and hard >= 5.0:
		var fx := T.solid(floori(np.x), floori(s.pos.y))
		var fy := T.solid(floori(s.pos.x), floori(np.y))
		var nrm := Vector2.ZERO
		if fx and not fy: nrm = Vector2(-signf(s.vel.x), 0)
		elif fy and not fx: nrm = Vector2(0, -signf(s.vel.y))
		else: nrm = -s.vel.normalized()
		var cosi := absf(s.vel.normalized().dot(nrm))
		if cosi < 0.55:
			s.vel = s.vel.bounce(nrm) * 0.75
			s.bounces -= 1
			s.dmg *= 0.7
			spark_burst(s.pos, nrm, 5, Color(1, 0.95, 0.6), 2.0)
			game.sfx.play("ric", -15.0, 1.0, 60)
			return true
	T.chip(cx, cy, s.dmg * (0.6 if s.kind == PELLET else 1.0), s.vel.x, s.vel.y)
	var col := Color(1, 0.8, 0.4) if hard >= 5.0 else Color(0.75, 0.6, 0.45)
	spark_burst(s.pos, -s.vel.normalized(), 3, col)
	return false

func _stick(s: Shot, e) -> void:
	s.stuck = true
	s.dir = s.vel.normalized() if s.vel.length() > 0.01 else Vector2.RIGHT
	s.vel = Vector2.ZERO
	s.life = mini(s.life, 75)
	if e != null:
		s.target = e
		s.off = s.pos - e.center()
	game.sfx.play("stick", -6.0)

# 붙은 폭탄: 적을 따라가고, 붙은 벽이 사라지면 떨어진다. 점점 빨리 삑삑
func _stuck_update(s: Shot) -> bool:
	if s.target != null:
		if s.target.alive:
			s.pos = s.target.center() + s.off
		else:
			s.target = null; s.stuck = false
	else:
		var near := false
		for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if T.solid(floori(s.pos.x) + o.x, floori(s.pos.y) + o.y): near = true; break
		if not near: s.stuck = false
	var period := 6 if s.life < 25 else (12 if s.life < 50 else 20)
	if s.life % period == 0: game.sfx.play("beep", -12.0, 1.0)
	return true

func _sticky_boom(s: Shot) -> void:
	T.sim.explode(floori(s.pos.x), floori(s.pos.y), 16, 7.0)
	T.sim.ignite(floori(s.pos.x), floori(s.pos.y), 4)
	# 벽에 붙어 있었으면 벽 안쪽으로 굴을 뚫는다(성형 폭약). 기반암은 그대로
	if s.stuck and s.target == null:
		var c := s.pos + s.dir * 8.0
		var R := 11
		for y in range(floori(c.y) - R, floori(c.y) + R + 1):
			for x in range(floori(c.x) - R, floori(c.x) + R + 1):
				var dd := Vector2(x + 0.5, y + 0.5) - c
				if dd.length() > R: continue
				var m := T.mat(x, y)
				if m < 0 or m == T.BEDROCK or T.sim.body_id_at(x, y) != 0: continue
				var k := T.kind[m]
				if k != Terrain.K_STATIC and k != Terrain.K_POWDER: continue
				T.sim.set_cell(x, y, T.AIR)
				if randf() < 0.12:
					var lm: int = T.loose[m] if k == Terrain.K_STATIC else m
					if lm >= 0 and lm != T.AIR:
						var v := (dd.normalized() + s.dir * 0.6) * randf_range(1.5, 4.0)
						T.sim.shoot(x + 0.5, y + 0.5, v.x, v.y - 1.0, lm)

# 오른쪽 클릭: 붙어 있는 접착탄을 모두 바로 터뜨림
func detonate_sticky() -> int:
	var n := 0
	for s in list:
		if s.kind == STICKY and s.life > 2:
			s.life = 2 + n * 3   # 한꺼번에 터지면 조금씩 어긋나게
			n += 1
	return n

func _grenade_boom(s: Shot) -> void:
	T.sim.explode(floori(s.pos.x), floori(s.pos.y), 12, 5.0)
	T.sim.ignite(floori(s.pos.x), floori(s.pos.y), 5)

const TEX_ITEMS: Texture2D = preload("res://art/items.png")

# 수류탄·접착폭탄 그림 (16x16 칸 그림을 약 3.5칸 크기로)
func _item(k: int, pos: Vector2, rot: float) -> void:
	draw_set_transform(pos, rot, Vector2(0.22, 0.22))
	draw_texture_rect_region(TEX_ITEMS, Rect2(-8, -8, 16, 16), Rect2(k * 16, 0, 16, 16))
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	for s in list:
		match s.kind:
			BULLET:
				draw_line(s.pos - s.vel * 0.9, s.pos, Color(1, 0.92, 0.55), 0.9)
			PELLET:
				draw_line(s.pos - s.vel * 0.6, s.pos, Color(1, 0.85, 0.7), 0.7)
			EBULLET:
				draw_circle(s.pos, 1.6, Color(1, 0.2, 0.15, 0.35))
				draw_circle(s.pos, 0.9, Color(1, 0.55, 0.4))
			GRENADE:
				_item(1, s.pos, s.age * 0.3)
				if (s.life / 6) % 2 == 0:
					draw_circle(s.pos, 0.6, Color(1, 0.2, 0.1))
			STICKY:
				_item(2, s.pos, 0.0 if s.stuck else s.age * 0.25)
				var per := 6 if s.life < 25 else (12 if s.life < 50 else 20)
				if not s.stuck or (s.life % per) < per / 2:
					draw_circle(s.pos + Vector2(0, -0.6), 0.55, Color(1, 0.9, 0.3) if s.stuck else Color(1, 0.4, 0.3))
			FLAME:
				var f := clampf(s.age / 26.0, 0.0, 1.0)
				var c := Color(1, 0.9, 0.4).lerp(Color(0.9, 0.2, 0.05), f)
				c.a = 0.85 * (1.0 - f * 0.6)
				draw_circle(s.pos, 0.8 + f * 2.2, c)
	for sp in sparks:
		var c: Color = sp[3]
		c.a *= clampf(sp[2] / 8.0, 0.0, 1.0)
		draw_rect(Rect2(sp[0] - Vector2(sp[4], sp[4]) * 0.5, Vector2(sp[4], sp[4])), c)
