class_name Mover
extends RefCounted
# 칸 지형 위에서 움직이는 몸 (플레이어·적 공용)
# 위치 x, y = 몸 상자의 왼쪽 위(칸 단위, 소수). 한 칸씩 나눠 움직이며 앞쪽 줄만 검사한다
# - 가로로 막히면 step_h칸까지 올라타 본다(경사·1칸 턱·울퉁불퉁한 동굴 바닥)
# - 땅 위를 걷다 발밑이 비면 step_h칸까지 내려 붙는다(내리막)
# - 액체 속이면 중력·속도가 줄고 뜬다(수영)
# - 모래가 쏟아져 몸에 박히면 밀어 올리거나 몸에 낀 가루를 튀겨 낸다

var T: Terrain
var x := 0.0
var y := 0.0
var w := 6
var h := 14
var vx := 0.0
var vy := 0.0
var step_h := 3
var gravity := 0.28
var max_fall := 6.0
var flying := false
var on_ground := false
var was_ground := false
var swim := 0.0          # 몸이 액체에 잠긴 정도 0~1
var liquid_mat := -1
var hp := 100.0
var max_hp := 100.0
var alive := true
var burn := 0            # 불붙은 남은 프레임
var hurt_flash := 0
var hazard := {}         # 이번 프레임에 닿은 위험: fire, lava, acid 칸 수
var facing := 1
var blocked_x := false
var landed_speed := 0.0

func _init(t: Terrain, px: float, py: float, bw: int, bh: int) -> void:
	T = t; x = px; y = py; w = bw; h = bh

func center() -> Vector2:
	return Vector2(x + w * 0.5, y + h * 0.5)

func feet() -> Vector2:
	return Vector2(x + w * 0.5, y + h)

func rect() -> Rect2:
	return Rect2(x, y, w, h)

func ix() -> int: return floori(x)
func iy() -> int: return floori(y)

func box_free(bx: int, by: int) -> bool:
	for yy in range(by, by + h):
		for xx in range(bx, bx + w):
			if T.solid(xx, yy): return false
	return true

func col_free(cx: int, by: int) -> bool:
	for yy in range(by, by + h):
		if T.solid(cx, yy): return false
	return true

func row_free(bx: int, ry: int) -> bool:
	for xx in range(bx, bx + w):
		if T.solid(xx, ry): return false
	return true

func ground_below() -> bool:
	return not row_free(ix(), iy() + h)

# 몸 안을 훑어 액체·불·용암·산을 센다
func sense() -> void:
	var liq := 0; var n := 0
	var fire := 0; var lava := 0; var acid := 0
	var counts := {}
	var bx := ix(); var by := iy()
	for yy in range(by, by + h, 2):
		for xx in [bx, bx + w / 2, bx + w - 1]:
			var m := T.mat(xx, yy)
			n += 1
			if m < 0: continue
			var k := T.kind[m]
			if k == Terrain.K_LIQUID:
				liq += 1
				counts[m] = counts.get(m, 0) + 1
			if m == T.FIRE or (k == Terrain.K_STATIC and T.sim.is_burning(xx, yy)): fire += 1
			if m == T.LAVA: lava += 1
			if m == T.ACID: acid += 1
	# 발밑 한 줄의 불타는 바닥도 뜨겁다
	for xx in [bx, bx + w - 1]:
		if T.sim.is_burning(xx, by + h): fire += 1
	swim = float(liq) / maxf(1.0, n)
	liquid_mat = -1
	var best := 0
	for m in counts:
		if counts[m] > best: best = counts[m]; liquid_mat = m
	hazard = {"fire": fire, "lava": lava, "acid": acid}

# 모래가 덮치거나 떨어진 덩어리가 겹치면 빠져나온다
func unstuck() -> void:
	var bx := ix(); var by := iy()
	if box_free(bx, by): return
	for up in range(1, 7):
		if box_free(bx, by - up):
			y -= up; return
	for side in [1, -1, 2, -2, 3, -3]:
		if box_free(bx + side, by):
			x += side; return
	# 몸에 낀 칸을 튀겨 낸다 (기반암은 안 건드림, 대신 위로 뺀다)
	var bedrock := false
	for yy in range(by, by + h):
		for xx in range(bx, bx + w):
			var m := T.mat(xx, yy)
			if m < 0: continue
			if m == T.BEDROCK: bedrock = true; continue
			var k := T.kind[m]
			if k == Terrain.K_POWDER or k == Terrain.K_STATIC:
				if T.sim.body_id_at(xx, yy) != 0: continue
				T.sim.set_cell(xx, yy, T.AIR)
				if k == Terrain.K_POWDER and randf() < 0.5:
					T.sim.shoot(xx + 0.5, by - 1.0, randf_range(-1.2, 1.2), randf_range(-1.5, -0.4), m)
	if bedrock:
		y -= 1

func physics() -> void:
	if not alive:
		return
	unstuck()
	sense()
	var g := gravity
	var mf := max_fall
	if flying:
		g = 0.0
	elif swim > 0.3:
		g *= 0.22; mf = 1.4
		vx *= 0.88; vy *= 0.9
	vy = minf(vy + g, mf)
	was_ground = on_ground
	_move_x(vx)
	_move_y(vy)
	if was_ground and not on_ground and vy >= 0 and not flying:
		# 내리막에 붙기
		for d in range(1, step_h + 1):
			if not row_free(ix(), iy() + h - 1 + d):
				y = floorf(y) + d - 1
				if d > 1: y = floorf(y)
				on_ground = true; vy = 0
				break
	if burn > 0:
		burn -= 1
		if swim > 0.3 and liquid_mat != T.OIL: burn = 0
	if hurt_flash > 0: hurt_flash -= 1

func _move_x(dx: float) -> void:
	blocked_x = false
	var target := x + dx
	var s := 1 if dx > 0 else -1
	while floori(x) != floori(target):
		var nx := floori(x) + s
		var edge := nx + w - 1 if s > 0 else nx
		if col_free(edge, iy()):
			x = float(nx) + (0.0 if s > 0 else 0.999)
			continue
		var climbed := false
		if on_ground or swim > 0.3 or flying:
			for up in range(1, step_h + 1):
				if box_free(nx, iy() - up):
					y -= up; x = float(nx) + (0.0 if s > 0 else 0.999); climbed = true
					break
		if not climbed and _shove_col(edge, iy(), s):
			x = float(nx) + (0.0 if s > 0 else 0.999)
			vx *= 0.6
			continue
		if not climbed:
			blocked_x = true
			vx = 0.0
			x = float(floori(x)) + (0.999 if s > 0 else 0.0)
			return
	x = target

func _move_y(dy: float) -> void:
	on_ground = false
	var target := y + dy
	var s := 1 if dy > 0 else -1
	if dy == 0.0:
		on_ground = not row_free(ix(), iy() + h)
		return
	while floori(y) != floori(target):
		var ny := floori(y) + s
		var edge := ny + h - 1 if s > 0 else ny
		if row_free(ix(), edge):
			y = float(ny) + (0.0 if s > 0 else 0.999)
			continue
		if s < 0 and _shove_row(ix(), edge):
			y = float(ny) + 0.999
			vy *= 0.7
			continue
		if s > 0:
			on_ground = true
			landed_speed = vy
		vy = 0.0
		y = float(floori(y)) + (0.999 if s > 0 else 0.0)
		if s > 0: y = float(floori(y))
		return
	y = target
	if s > 0 and not row_free(ix(), iy() + h):
		on_ground = true

# 가루(모래·흙·자갈)는 몸으로 밀어 헤치고 지나간다: 막은 칸이 모두 가루면 튕겨 내고 지나감
func _shove_col(cx: int, by: int, dir: int) -> bool:
	var cells := []
	for yy in range(by, by + h):
		var m := T.mat(cx, yy)
		if m < 0: return false
		var k := T.kind[m]
		if k == Terrain.K_STATIC: return false
		if k == Terrain.K_POWDER:
			if T.sim.body_id_at(cx, yy) != 0: return false
			cells.append(Vector3i(cx, yy, m))
	for c in cells:
		T.sim.set_cell(c.x, c.y, T.AIR)
		if randf() < 0.6:
			T.sim.shoot(c.x + 0.5, c.y + 0.5, dir * randf_range(0.3, 1.2), randf_range(-1.6, -0.3), c.z)
	return true

func _shove_row(bx: int, ry: int) -> bool:
	var cells := []
	for xx in range(bx, bx + w):
		var m := T.mat(xx, ry)
		if m < 0: return false
		var k := T.kind[m]
		if k == Terrain.K_STATIC: return false
		if k == Terrain.K_POWDER:
			if T.sim.body_id_at(xx, ry) != 0: return false
			cells.append(Vector3i(xx, ry, m))
	for c in cells:
		T.sim.set_cell(c.x, c.y, T.AIR)
		if randf() < 0.5:
			T.sim.shoot(c.x + 0.5, c.y + 0.5, randf_range(-1.5, 1.5), randf_range(-0.6, 0.2), c.z)
	return true

func damage(amount: float, kx := 0.0, ky := 0.0) -> void:
	if not alive: return
	hp -= amount
	vx += kx; vy += ky
	hurt_flash = 8
	if hp <= 0:
		hp = 0
		alive = false
