class_name WorldGen
extends RefCounted
# 이세계 지하 만들기: 1000×760칸. 가운데 위쪽에 마을(기지), 그 아래로 지층이 깊어질수록 단단하고 위험해진다
# 지층: 흙·점토(얕음) → 바위(중간) → 흑요암(깊음) → 기반암(맵 끝, 절대 안 부서짐)
# 숨은 것: 모래 주머니(파면 쏟아짐), 물 주머니(물이 밀려듦), 마기석(파면 마기 가스가 새고 드릴 불꽃에 터짐),
#          용암 주머니(깊은 곳), 고대 강철 유적(안에 별수정), 광맥 넷(마나석·월은·용금·별수정)
# 기지에서 옆으로 멀어질수록 광맥이 많고 위험도 커진다

const W := 1000
const H := 760
const SURF := 80          # 지표 평균 높이
const BASE_X0 := 440
const BASE_X1 := 560

var sim: SandWorld
var rng := RandomNumberGenerator.new()
var surf := PackedInt32Array()     # 칸 x마다 지표 y
var ids := {}
var stats := {}

func _init(s: SandWorld, seed_v := 7) -> void:
	sim = s
	rng.seed = seed_v

func M(id: String) -> int:
	if not ids.has(id): ids[id] = sim.material_id(id)
	return ids[id]

func depth_at(x: int, y: int) -> int:
	return y - surf[clampi(x, 0, W - 1)]

# 기지에서 떨어진 정도 0~1
func far(x: int) -> float:
	return clampf(absf(x - (BASE_X0 + BASE_X1) * 0.5) / 450.0, 0.0, 1.0)

func build() -> void:
	sim.clear()
	var n1 := FastNoiseLite.new(); n1.seed = rng.randi(); n1.frequency = 0.012
	var n2 := FastNoiseLite.new(); n2.seed = rng.randi(); n2.frequency = 0.03
	var hills := FastNoiseLite.new(); hills.seed = rng.randi(); hills.frequency = 0.006
	surf.resize(W)
	for x in W:
		var h := SURF + int(hills.get_noise_1d(x) * 22.0)
		if x >= BASE_X0 - 30 and x <= BASE_X1 + 30:
			var t := clampf(minf(x - (BASE_X0 - 30), (BASE_X1 + 30) - x) / 30.0, 0.0, 1.0)
			h = int(lerpf(h, SURF, t))
		surf[x] = h
	var DIRT := M("dirtwall"); var CLAY := M("clay"); var ROCK := M("rock"); var DARK := M("darkstone")
	# 바탕 지층 (2×2 덩어리로 계산해서 빠르게)
	for by in range(0, H, 2):
		for bx in range(0, W, 2):
			var d := by - surf[bx]
			if d < 0: continue
			var n := n1.get_noise_2d(bx, by) * 0.6 + n2.get_noise_2d(bx, by) * 0.4
			var m := DIRT
			var rock_t := clampf((d - 40) / 260.0, 0.0, 1.0)    # 깊을수록 바위가 많아짐
			if n > 0.45 - rock_t * 0.9: m = ROCK
			elif d < 140 and n < -0.35: m = CLAY
			if d > 380 and n > 0.55 - clampf((d - 380) / 200.0, 0.0, 1.0) * 0.8: m = DARK
			if d < 3: m = DIRT
			sim.fill_rect(bx, by, bx + 1, by + 1, m)
	# 지표는 칸 단위로 다듬기 (2칸 계단 없애기)
	for x in W:
		for y in range(maxi(0, surf[x] - 2), surf[x] + 2):
			sim.set_cell(x, y, DIRT if y >= surf[x] else M("air"))
	_pockets()
	_veins()
	_ruins()
	_bedrock()
	# 기지 아래 시작 갱도 조금 (처음 내려가는 길 안내)
	for y in range(SURF, SURF + 6):
		for x in range(BASE_X0 + 50, BASE_X0 + 62):
			sim.set_cell(x, y, M("air"))

func _blob(cx: int, cy: int, r: float, m: int, only_static := true) -> int:
	var n := 0
	var ri := int(ceil(r)) + 2
	for y in range(cy - ri, cy + ri + 1):
		for x in range(cx - ri, cx + ri + 1):
			if x < 4 or x >= W - 4 or y >= H - 8: continue
			if depth_at(x, y) < 6: continue
			var a := atan2(y - cy, x - cx)
			var rr := r * (0.75 + 0.25 * sin(a * 3.0 + cx) + 0.12 * sin(a * 7.0 + cy))
			if (x - cx) * (x - cx) + (y - cy) * (y - cy) > rr * rr: continue
			var cur := sim.get_cell(x, y)
			if only_static and (cur == M("air") or cur == M("bedrock")): continue
			sim.set_cell(x, y, m)
			n += 1
	return n

# 물·용암은 빈 굴을 판 뒤 채운다 (위쪽 일부는 공기로 남겨 물결이 생기게)
func _liquid_pocket(cx: int, cy: int, r: float, liq: int, fill := 0.85) -> void:
	var top := cy - r + r * 2.0 * (1.0 - fill)
	var ri := int(ceil(r)) + 2
	for y in range(cy - ri, cy + ri + 1):
		for x in range(cx - ri, cx + ri + 1):
			if x < 4 or x >= W - 4 or y >= H - 8 or depth_at(x, y) < 8: continue
			var a := atan2(y - cy, x - cx)
			var rr := r * (0.8 + 0.2 * sin(a * 2.0 + cx))
			if (x - cx) * (x - cx) + (y - cy) * (y - cy) > rr * rr: continue
			sim.set_cell(x, y, liq if y >= top else M("air"))

func _pockets() -> void:
	var cnt := {"sand": 0, "water": 0, "gas": 0, "lava": 0, "cave": 0}
	for i in 560:
		var x := rng.randi_range(10, W - 10)
		var y := rng.randi_range(SURF + 12, H - 30)
		var d := depth_at(x, y)
		var fr := far(x)
		var roll := rng.randf()
		if d < 20: continue
		# 기지 바로 아래 얕은 곳은 조금 덜 위험하게
		var safe := absf(x - 500) < 90 and d < 90
		if roll < 0.30:
			_blob(x, y, rng.randf_range(4, 9 + d * 0.02), M("sand")); cnt.sand += 1
		elif roll < 0.48 and not safe:
			_liquid_pocket(x, y, rng.randf_range(5, 10 + d * 0.02), M("water"), rng.randf_range(0.7, 1.0)); cnt.water += 1
		elif roll < 0.64 and d > 70 and not safe:
			_blob(x, y, rng.randf_range(4, 8 + fr * 4), M("gasrock")); cnt.gas += 1
		elif roll < 0.72 and d > 330:
			_liquid_pocket(x, y, rng.randf_range(5, 9 + d * 0.015), M("lava"), rng.randf_range(0.6, 0.95)); cnt.lava += 1
		elif roll < 0.80 and d > 40:
			# 빈 동굴 (천장이 넓어서 무너지기 쉬움)
			_liquid_pocket(x, y, rng.randf_range(6, 12), M("air"), 1.0); cnt.cave += 1
		elif roll < 0.86 and d > 150:
			_blob(x, y, rng.randf_range(3, 6), M("gravel")); cnt.sand += 1
	# 깊은 곳 용암 호수 몇 개
	for i in 7:
		var x := rng.randi_range(40, W - 40)
		var y := rng.randi_range(H - 150, H - 40)
		_liquid_pocket(x, y, rng.randf_range(14, 24), M("lava"), 0.7); cnt.lava += 1
	stats["pockets"] = cnt

func _vein(x: float, y: float, len: int, m: int, r0: float) -> int:
	var a := rng.randf() * TAU
	var n := 0
	for i in len:
		n += _blob(int(x), int(y), r0 * rng.randf_range(0.6, 1.1), m)
		a += rng.randf_range(-0.7, 0.7)
		x += cos(a) * r0 * 1.3; y += sin(a) * r0 * 1.0
	return n

func _veins() -> void:
	var ores := [
		["manaore", 10, 260, 150, 2.2],
		["moonore", 140, 460, 110, 2.0],
		["dragonore", 300, 640, 80, 1.8],
		["starore", 470, 700, 45, 1.6],
	]
	var cnt := {}
	for o in ores:
		var made := 0
		var cells := 0
		var tries := 0
		while made < o[3] and tries < o[3] * 8:
			tries += 1
			var x := rng.randi_range(12, W - 12)
			var y := rng.randi_range(SURF + o[1], mini(H - 20, SURF + o[2]))
			# 기지에서 멀수록 광맥이 잘 생김
			if rng.randf() > 0.35 + far(x) * 0.65: continue
			cells += _vein(x, y, rng.randi_range(2, 6), M(o[0]), o[4] + far(x) * 0.8)
			made += 1
		cnt[o[0]] = cells
	# 첫 나들이용: 마을 바로 아래 얕은 곳에 마나석 몇 줄기
	for i in 12:
		var x := rng.randi_range(BASE_X0 - 70, BASE_X1 + 70)
		var y := rng.randi_range(SURF + 18, SURF + 120)
		cnt["manaore"] += _vein(x, y, rng.randi_range(2, 4), M("manaore"), 2.0)
	stats["ore"] = cnt

# 고대 유적: 강철 벽(3단계 드릴이 있어야 뚫림) 안에 별수정·용금이 쌓인 방
func _ruins() -> void:
	var made := 0
	for i in 40:
		if made >= 5: break
		var x := rng.randi_range(40, W - 80)
		if absf(x - 500) < 150: continue
		var y := rng.randi_range(SURF + 380, H - 70)
		var w := rng.randi_range(24, 40); var h := rng.randi_range(14, 20)
		sim.fill_rect(x, y, x + w, y + h, M("steel"))
		sim.fill_rect(x + 3, y + 3, x + w - 3, y + h - 3, M("air"))
		sim.fill_rect(x + 4, y + h - 7, x + w - 4, y + h - 3, M("stardust"))
		sim.fill_rect(x + 4, y + h - 9, x + w - 4, y + h - 8, M("dragondust"), 0.7)
		made += 1
	stats["ruins"] = made

func _bedrock() -> void:
	var B := M("bedrock")
	sim.fill_rect(0, 0, 3, H - 1, B)
	sim.fill_rect(W - 4, 0, W - 1, H - 1, B)
	for x in W:
		var t := 6 + int(3.0 * sin(x * 0.05) + 2.0 * sin(x * 0.13))
		sim.fill_rect(x, H - t, x, H - 1, B)
