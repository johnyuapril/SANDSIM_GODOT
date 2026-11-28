class_name Enemy
extends Mover
# 적 3종
#  crawler(굴벌레): 땅을 기어 쫓아와 물어뜯음. 막히면 뛰어넘음
#  flyer(동굴나방): 날아다니다 덮침. 불에 약함
#  gunner(광부 포수): 시야에 들어오면 세 발씩 끊어 쏨. 천천히 걸음

var type := "crawler"
var t := 0
var bite_cd := 0
var shoot_cd := 0
var burst := 0
var awake := false
var wobble := 0.0
var home := Vector2.ZERO
var look := 0            # 그림 종류 (포수: 0 방독면, 1 수염 광부)

static func make(t_: Terrain, typ: String, px: float, py: float) -> Enemy:
	var e: Enemy
	match typ:
		"flyer":
			e = Enemy.new(t_, px, py, 6, 5)
			e.hp = 16; e.flying = true; e.step_h = 1
		"gunner":
			e = Enemy.new(t_, px, py, 7, 13)
			e.hp = 55
			e.look = randi() % 2
		_:
			e = Enemy.new(t_, px, py, 10, 7)
			e.hp = 35
	e.type = typ
	e.max_hp = e.hp
	e.wobble = randf() * TAU
	e.home = Vector2(px, py)
	e.shoot_cd = randi_range(40, 120)
	return e

func think(game) -> void:
	if not alive: return
	t += 1
	var p: Player = game.player
	var me := center()
	var to := p.center() - me
	var dist := to.length()
	if not awake:
		if dist < 260 and p.alive:
			awake = true
		else:
			if not flying: vx *= 0.8
			else: vx *= 0.9; vy = sin(t * 0.05 + wobble) * 0.2
			return
	if not p.alive:
		to = Vector2(sin(t * 0.01 + wobble) * 50, 0)
	if bite_cd > 0: bite_cd -= 1
	# 불붙으면 허둥지둥
	if burn > 0 and randf() < 0.05:
		facing = -facing
	match type:
		"crawler":
			var dir := signf(to.x) if absf(to.x) > 2 else 0.0
			if burn > 0: dir = facing
			vx = move_toward(vx, dir * 1.25, 0.2 if on_ground else 0.05)
			if dir != 0: facing = int(dir)
			if on_ground and (blocked_x or (to.y < -20 and absf(to.x) < 40 and randf() < 0.04)):
				vy = -3.6
			if swim > 0.3: vy = maxf(vy - 0.4, -1.5)
		"flyer":
			var want := to.normalized() * 1.7
			want.y += sin(t * 0.13 + wobble) * 1.1
			if dist > 60: want.y -= 0.6   # 멀면 높이 떠서 다가옴
			if burn > 0: want = Vector2(randf_range(-2, 2), randf_range(-2, 1))
			vx = lerpf(vx, want.x, 0.06)
			vy = lerpf(vy, want.y, 0.06)
			facing = 1 if vx >= 0 else -1
		"gunner":
			facing = 1 if to.x > 0 else -1
			var keep := 90.0
			var dir := 0.0
			if absf(to.x) > 220: dir = signf(to.x)
			elif absf(to.x) < keep: dir = -signf(to.x)
			vx = move_toward(vx, dir * 0.55, 0.1)
			if on_ground and blocked_x: vy = -3.2
			if shoot_cd > 0:
				shoot_cd -= 1
			elif dist < 235 and absf(to.y) < 120 and p.alive and T.line_clear(me.x, me.y - 3, p.center().x, p.center().y):
				burst = 3; shoot_cd = 140
			if burst > 0 and t % 7 == 0:
				burst -= 1
				var gun := Vector2(me.x + facing * 4, me.y - 3)
				var aim := (p.center() - gun).normalized().rotated(randf_range(-0.06, 0.06))
				game.shots.enemy_bullet(gun, aim * 4.2)
	# 몸통 박치기·물기
	if p.alive and bite_cd == 0 and rect().grow(1).intersects(p.rect()):
		var dmg := 10.0 if type == "crawler" else (7.0 if type == "flyer" else 6.0)
		p.hurt(dmg, signf(to.x) * 2.5, -2.0)
		bite_cd = 40
		if type == "flyer": vx = -vx * 2; vy = -2
