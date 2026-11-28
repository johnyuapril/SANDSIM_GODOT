class_name Collapse
extends RefCounted
# 천장 무너짐: 굴 천장(아래가 비어 있는 고정 칸)이 받침 기둥에서 너무 멀면 잠깐 흙먼지를 흘리다가 무너진다
# 물질마다 버틸 수 있는 폭(SPAN)이 다르다: 흙은 좁게만, 바위는 넓게, 흑요암·강철·기반암은 안 무너짐
# 흙·점토는 흙가루로 쏟아지고, 바위는 자갈로 부서지거나 가끔 큰 바위 덩어리(강체)로 떨어진다
# 파낸 자리·폭발 자리·기체 둘레를 8칸 단위 구역으로 나눠 조금씩 검사한다

const R := 9
var T: Terrain
var sim: SandWorld
var span := {}            # 물질 -> 버티는 폭
var queue := []           # 검사할 구역 키
var queued := {}
var pending := {}         # 칸 번호 -> 남은 틱
var rng := RandomNumberGenerator.new()
var GAS := -1
var GASROCK := -1
var events := 0           # 이번 틱에 무너진 칸 수 (소리·흔들림용)
var warn_pts := []        # 곧 무너질 칸 위치 (그리기용)
var fallen := {}          # 구역 -> 무너진 칸 수. BUDGET을 넘으면 그 구역은 한동안 자리 잡음(더 안 무너짐)
var settle_t := {}
const BUDGET := 14

func _init(t: Terrain) -> void:
	T = t; sim = t.sim
	var s := {"dirtwall": 10, "clay": 13, "gasrock": 11, "manaore": 16, "rock": 24, "moonore": 22, "lavarock": 22,
		"dragonore": 28, "ice": 12, "wood": 14, "glass": 8}
	for k in s: span[sim.material_id(k)] = s[k]
	GAS = sim.material_id("fgas")
	GASROCK = sim.material_id("gasrock")

func clear() -> void:
	queue.clear(); queued.clear(); pending.clear(); warn_pts.clear(); fallen.clear(); settle_t.clear()

func note(x: int, y: int) -> void:
	var k := Vector2i(x >> 3, y >> 3)
	if queued.has(k): return
	queued[k] = true
	queue.append(k)

func note_area(x: int, y: int, r: int) -> void:
	for yy in range(y - r, y + r + 1, 8):
		for xx in range(x - r, x + r + 1, 8):
			note(xx, yy)

func supports(x: int, y: int) -> bool:
	var k := T.kind_at(x, y)
	return k == Terrain.K_STATIC or k == Terrain.K_POWDER

func is_static(x: int, y: int) -> bool:
	return T.kind_at(x, y) == Terrain.K_STATIC

# 아래가 빈 천장 칸: 그 아래 빈 줄이 가로로 얼마나 이어지나(굴 폭). 버티는 폭보다 넓으면 무너짐
# 천장이 얇으면(바로 위도 비었으면) 절반 폭만 버팀
func unsupported(x: int, y: int, m: int) -> bool:
	var lim: int = span.get(m, 0)
	if lim <= 0: return false
	if sim.body_id_at(x, y) != 0: return false
	if not is_static(x, y - 1): lim = lim / 2
	var run := 1
	for i in range(1, lim + 1):
		if supports(x - i, y + 1): break
		run += 1
	for i in range(1, lim + 1):
		if supports(x + i, y + 1): break
		run += 1
	return run > lim

func settled_at(x: int, y: int) -> bool:
	var k := Vector2i(x >> 3, y >> 3)
	return int(fallen.get(k, 0)) >= BUDGET

func step(budget := 2) -> void:
	events = 0
	# 대기 중인 무너짐
	var W := sim.get_width()
	var done := []
	warn_pts.clear()
	for key in pending:
		pending[key] -= 1
		var x: int = key % W; var y: int = key / W
		if pending[key] > 0:
			warn_pts.append(Vector2(x, y))
			if rng.randf() < 0.06:
				var m := T.mat(x, y)
				var lm: int = T.loose[m] if m >= 0 else -1
				if lm > 0: sim.shoot(x + rng.randf(), y + 1.2, rng.randf_range(-0.2, 0.2), 0.3, lm)
			continue
		done.append(key)
	for key in done:
		pending.erase(key)
		var x: int = key % W; var y: int = key / W
		var m := T.mat(x, y)
		if m < 0 or not span.has(m): continue
		if supports(x, y + 1): continue
		if not unsupported(x, y, m) or settled_at(x, y): continue
		_fall(x, y, m)
	# 자리 잡은 구역은 시간이 지나면 다시 무너질 수 있음
	for k in settle_t.keys():
		settle_t[k] -= 1
		if settle_t[k] <= 0:
			settle_t.erase(k); fallen.erase(k)
	# 구역 검사
	for i in budget:
		if queue.is_empty(): break
		var k: Vector2i = queue.pop_front()
		queued.erase(k)
		_scan(k.x * 8 + 4, k.y * 8 + 4)

func _scan(cx: int, cy: int) -> void:
	var W := sim.get_width()
	for y in range(cy - R, cy + R):
		for x in range(cx - R, cx + R):
			var m := T.mat(x, y)
			if m < 0: continue
			if m == GASROCK and rng.randf() < 0.03:
				_leak(x, y)
			if not span.has(m): continue
			if supports(x, y + 1): continue
			var key := y * W + x
			if pending.has(key): continue
			if span[m] >= 16 and rng.randf() < 0.6: continue    # 바위는 잘 버팀
			if unsupported(x, y, m) and not settled_at(x, y):
				pending[key] = rng.randi_range(35, 140)

# 드러난 마기석은 마기 가스를 조금씩 내뿜는다
func _leak(x: int, y: int) -> void:
	for o in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1)]:
		if T.mat(x + o.x, y + o.y) == T.AIR:
			sim.set_cell(x + o.x, y + o.y, GAS)
			return

func _fall(x: int, y: int, m: int) -> void:
	events += 1
	var rk := Vector2i(x >> 3, y >> 3)
	fallen[rk] = int(fallen.get(rk, 0)) + 1
	if fallen[rk] >= BUDGET: settle_t[rk] = 1800
	var lm: int = T.loose[m]
	if lm < 0: lm = T.AIR
	# 바위 천장은 가끔 큰 덩어리째 떨어진다
	if span[m] >= 16 and rng.randf() < 0.22:
		var r := rng.randi_range(2, 3)
		var ok := true
		for yy in range(y - r * 2 + 1, y + 1):
			for xx in range(x - r, x + r + 1):
				if T.mat(xx, yy) == T.BEDROCK: ok = false
		if ok:
			for yy in range(y - r * 2 + 1, y + 1):
				for xx in range(x - r, x + r + 1):
					if is_static(xx, yy) and sim.body_id_at(xx, yy) == 0: sim.set_cell(xx, yy, T.AIR)
			sim.add_boulder(x, y - r + 1, r)
			note_area(x, y - r * 2, 10)
			return
	# 이 칸과 바로 위 몇 칸이 가루가 되어 쏟아짐
	var depth := rng.randi_range(1, 3)
	for d in depth:
		var mm := T.mat(x, y - d)
		if mm < 0 or not span.has(mm) or sim.body_id_at(x, y - d) != 0: break
		var l2: int = T.loose[mm]
		sim.set_cell(x, y - d, l2 if l2 >= 0 else T.AIR)
	# 옆 칸도 줄줄이 검사
	for o in [-1, 1]:
		var mm: int = T.mat(x + o, y)
		if mm >= 0 and span.has(mm) and not supports(x + o, y + 1):
			var key: int = y * sim.get_width() + x + o
			if not pending.has(key): pending[key] = rng.randi_range(4, 20)
	note(x, y - 4)
