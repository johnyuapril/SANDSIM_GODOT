class_name Stage
extends RefCounted
# 첫 스테이지 "무너진 갱도": 왼쪽에서 오른쪽 출구까지 2000×360칸
# 바닥은 흙벽(부서짐) 아래 4칸 두께 기반암(절대 안 부서짐)이 깔려 있어 길이 끊기지 않는다
# 구간: 시작 → 흙 언덕(화약 줄기, 모래 천장) → 흙벽 막이 → 물웅덩이 → 흔들다리 낭떠러지 → 나무 갱도(기름·가스, 기둥이 타면 천장이 무너짐) → 용암 구덩이(돌기둥 징검다리, 고드름 바위) → 마지막 광장 → 출구

const W := 2000
const H := 360

var sim: SandWorld
var floor_y := PackedInt32Array()
var ceil_y := PackedInt32Array()
var enemies := []        # [종류, x, y]
var medkits := []        # Vector2
var start := Vector2(40, 270)
var exit_rect := Rect2(1948, 258, 28, 32)
var arena_x := 1560
var signs := []          # [x, y, 글]

const FLOOR_KEYS := [[0, 290], [220, 290], [270, 282], [330, 298], [400, 278], [460, 290], [590, 290],
	[600, 334], [750, 334], [778, 300], [800, 290], [858, 290], [859, 345], [999, 345], [1000, 290],
	[1072, 290], [1075, 344], [1118, 290], [1420, 290], [1428, 330], [1532, 330], [1540, 290],
	[1600, 296], [1890, 296], [1930, 290], [2000, 290]]
const CEIL_KEYS := [[0, 175], [200, 160], [260, 120], [480, 130], [560, 150], [600, 110], [820, 100],
	[1000, 120], [1110, 140], [1400, 140], [1430, 120], [1540, 110], [1580, 70], [1880, 70], [1940, 200], [2000, 200]]
const FLAT := [[575, 815], [845, 1125], [1410, 1550], [1925, 2000], [0, 60]]

func _init(s: SandWorld) -> void:
	sim = s

func M(id: String) -> int:
	return sim.material_id(id)

func box(x0: int, y0: int, x1: int, y1: int, id: String, prob := 1.0) -> void:
	sim.fill_rect(x0, y0, x1, y1, M(id), prob)

static func interp(keys: Array, x: float) -> float:
	for i in range(1, keys.size()):
		if x <= keys[i][0]:
			var a = keys[i - 1]; var b = keys[i]
			var t: float = (x - float(a[0])) / maxf(1.0, float(b[0]) - float(a[0]))
			return lerpf(float(a[1]), float(b[1]), t)
	return float(keys[keys.size() - 1][1])

func build(seed_: int = 7) -> void:
	sim.clear()
	var noise := FastNoiseLite.new()
	noise.seed = seed_
	noise.frequency = 0.02
	var noise2 := FastNoiseLite.new()
	noise2.seed = seed_ + 11
	noise2.frequency = 0.045
	floor_y.resize(W); ceil_y.resize(W)
	for x in W:
		var amp := 6.0
		for r in FLAT:
			if x >= r[0] and x <= r[1]: amp = 0.0
		floor_y[x] = int(round(interp(FLOOR_KEYS, x) + noise.get_noise_1d(x) * amp))
		var camp := 0.0 if (x > 1100 and x < 1410) else 16.0
		ceil_y[x] = int(round(interp(CEIL_KEYS, x) + noise2.get_noise_1d(x) * camp))
	# 1) 전부 바위로 채우고 기둥처럼 한 줄씩 판다
	box(0, 0, W - 1, H - 1, "rock")
	var dirtwall := M("dirtwall"); var air := M("air"); var bed := M("bedrock")
	for x in W:
		var f := floor_y[x]; var c := ceil_y[x]
		sim.fill_rect(x, c - 7, x, c, dirtwall)
		sim.fill_rect(x, c + 1, x, f - 1, air)
		sim.fill_rect(x, f, x, mini(H - 1, f + 5), dirtwall)
		sim.fill_rect(x, mini(H - 1, f + 6), x, mini(H - 1, f + 9), bed)
	# 흙 속 군데군데 바위 덩이와 화약 주머니
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for i in 40:
		var x := rng.randi_range(60, W - 60)
		var c := ceil_y[x]
		sim.paint(x, c - 3, rng.randi_range(2, 4), M("rock"))
	box(0, 0, 5, H - 1, "bedrock")
	box(W - 6, 0, W - 1, H - 1, "bedrock")
	_start_area()
	_hills()
	_barrier()
	_pool()
	_chasm()
	_mine()
	_lava()
	_arena()
	_exit()

func _ground(x: int) -> int:
	return floor_y[clampi(x, 0, W - 1)]

func _start_area() -> void:
	start = Vector2(36, _ground(36) - 15)
	signs.append([30, 200, "A/D 달리기 · W/스페이스 점프\n마우스 조준 · 왼쪽 클릭 사격\n1~4 / 휠 무기 바꾸기"])
	signs.append([150, 210, "통을 쏴 보세요"])
	for i in 3:
		sim.add_crate(110, _ground(110) - 4 - i * 7, 6)
	sim.add_barrel(160, _ground(160) - 5, M("oil"))
	sim.add_barrel(178, _ground(178) - 5, M("fgas"))

func _hills() -> void:
	# 화약 줄기: 바닥 흙 속. 총알이 닿으면 불붙어 길게 터진다
	for x in range(320, 385):
		var f := _ground(x)
		sim.fill_rect(x, f + 1, x, f + 3, M("gunpowder"))
	# 모래 천장: 얇은 흙벽 아래에 모래가 고여 있다. 흙벽을 쏘면 쏟아진다
	for x in range(235, 300):
		var c := ceil_y[x]
		sim.fill_rect(x, c - 22, x, c - 3, M("sand"))
		sim.fill_rect(x, c - 2, x, c, M("dirtwall"))
		sim.fill_rect(x, c - 26, x, c - 23, M("rock"))
	for e in [["crawler", 300], ["crawler", 360], ["crawler", 430], ["flyer", 400], ["crawler", 455]]:
		enemies.append([e[0], e[1], _ground(e[1]) - 20])
	medkits.append(Vector2(470, _ground(470) - 4))

func _barrier() -> void:
	# 흙벽 막이: 쏴서 뚫거나 옆의 폭탄상자로 날린다
	for x in range(522, 536):
		sim.fill_rect(x, ceil_y[x], x, _ground(x) - 1, M("dirtwall"))
	sim.add_crate(512, _ground(512) - 4, 6)
	sim.add_barrel(498, _ground(498) - 5, M("oil"))
	signs.append([470, 200, "흙벽은 쏘면 부서져요\n접착폭탄(5)을 붙이고 오른쪽 클릭!"])
	enemies.append(["gunner", 560, _ground(560) - 16])

func _pool() -> void:
	# 물웅덩이: 기반암 바닥, 오른쪽은 완만하게 올라와 헤엄쳐 나올 수 있다
	box(600, 300, 752, 333, "water")
	for e in [["flyer", 640, 230], ["flyer", 690, 215], ["flyer", 735, 235], ["flyer", 770, 220]]:
		enemies.append(e)
	# 오른쪽 기슭의 나무 비계와 기름통
	# 낮은 나무 무대: 뛰어올라 넘는다
	box(800, 272, 846, 274, "wood")
	box(800, 275, 803, _ground(801) - 1, "wood")
	box(843, 275, 846, _ground(844) - 1, "wood")
	sim.add_barrel(815, 266, M("oil"))
	sim.add_barrel(832, 266, M("oil"))
	medkits.append(Vector2(822, _ground(822) - 4))

func _chasm() -> void:
	# 낭떠러지 위 흔들다리. 다리가 끊기면 바닥의 물로 떨어지고, 오른쪽 굴로 빠져나와 비탈을 올라간다
	box(860, 330, 998, 344, "water")
	# 오른쪽 받침(기반암 판)과 그 아래 굴
	box(1000, 290, 1074, 296, "bedrock")
	box(1000, 297, 1072, 312, "rock")
	box(1000, 313, 1074, 344, "air")
	box(1000, 345, 1074, 350, "bedrock")
	box(1066, 297, 1072, 312, "bedrock")
	sim.add_bridge(859, 999, 290)
	enemies.append(["gunner", 1035, 274])
	enemies.append(["gunner", 1058, 274])
	enemies.append(["flyer", 930, 220])
	signs.append([835, 200, "다리가 타 버리면\n아래 굴로 돌아가요"])

func _mine() -> void:
	# 나무 갱도: 천장 흙 덩이를 나무 기둥이 받친다. 기둥이 타거나 부서지면 덩이째 무너진다
	# 덩이 위 틈에는 가연성 가스가 고여 있다
	for i in 4:
		var x0 := 1128 + i * 68
		var x1 := x0 + 58
		box(x0, 141, x1, 145, "fgas")
		box(x0, 146, x1, 168, "dirtwall")
		box(x0 + 8, 150, x1 - 8, 160, "rock", 0.5)
		box(x0, 169, x1, 172, "wood")
		# 천장에 매단 나무 기둥(덩이 양 끝을 꿰뚫음). 이게 타거나 끊기면 덩이가 떨어진다
		box(x0, 139, x0 + 4, 172, "wood")
		box(x1 - 4, 139, x1, 172, "wood")
	for i in 3:
		var gx := 1128 + i * 68 + 59
		box(gx, 141, gx + 8, 172, "air")
	# 바닥의 기름 고랑
	for r in [[1175, 1230], [1295, 1350]]:
		for x in range(r[0], r[1]):
			sim.fill_rect(x, _ground(x), x, _ground(x) + 3, M("oil"))
	sim.add_barrel(1205, _ground(1205) - 9, M("oil"))
	sim.add_barrel(1262, _ground(1262) - 5, M("fgas"))
	sim.add_barrel(1338, _ground(1338) - 9, M("oil"))
	for e in [["crawler", 1160], ["crawler", 1240], ["gunner", 1285], ["crawler", 1320], ["gunner", 1380]]:
		enemies.append([e[0], e[1], _ground(e[1]) - 18])
	medkits.append(Vector2(1110, _ground(1110) - 4))
	signs.append([1120, 230, "천장 덩이를 매단 나무 기둥을\n태우면 무너져요"])

func _lava() -> void:
	box(1430, 312, 1530, 329, "lava")
	box(1455, 292, 1465, 336, "bedrock")
	box(1490, 292, 1500, 336, "bedrock")
	# 고드름 바위: 흙 목을 쏘면 떨어진다
	for sx in [1445, 1478, 1512]:
		var c := ceil_y[sx]
		box(sx - 4, c + 1, sx + 4, c + 3, "dirtwall")
		for k in range(28):
			var hw := int(round(5.0 * (1.0 - k / 28.0)))
			box(sx - hw, c + 4 + k, sx + hw, c + 4 + k, "rock")
	for e in [["flyer", 1450, 210], ["flyer", 1485, 190], ["flyer", 1520, 215]]:
		enemies.append(e)
	medkits.append(Vector2(1404, _ground(1404) - 4))

func _arena() -> void:
	# 마지막 광장: 왼쪽 위 선반에 굴러 떨어질 바위, 화약 무더기, 적이 몰려온다
	box(1556, 176, 1680, 183, "rock")
	box(1556, ceil_y[1560] - 2, 1566, 176, "rock")
	for k in range(30):
		box(1681 + k, 176 + k, 1688 + k, 183 + k, "rock")
	for bx in [1585, 1615, 1645]:
		sim.add_boulder(bx, 166, 7)
	box(1700, _ground(1700) - 6, 1725, _ground(1700) - 1, "gunpowder")
	box(1790, _ground(1790) - 6, 1810, _ground(1790) - 1, "gunpowder")
	for k in 3:
		sim.add_crate(1760, _ground(1760) - 4 - k * 7, 6)
	sim.add_barrel(1835, _ground(1835) - 5, M("fgas"))
	sim.add_barrel(1855, _ground(1855) - 5, M("oil"))
	# 출구 앞 나무 바리케이드
	box(1900, _ground(1900) - 40, 1907, _ground(1900) - 1, "wood")
	for e in [["crawler", 1650], ["crawler", 1700], ["crawler", 1750], ["crawler", 1800], ["gunner", 1720], ["gunner", 1845]]:
		enemies.append([e[0], e[1], _ground(e[1]) - 18])
	for e in [["flyer", 1680, 120], ["flyer", 1760, 110], ["flyer", 1820, 130]]:
		enemies.append(e)
	medkits.append(Vector2(1600, _ground(1600) - 4))
	medkits.append(Vector2(1770, 160))

func _exit() -> void:
	var g := _ground(1962)
	exit_rect = Rect2(1950, g - 30, 24, 30)
	box(1940, g - 40, 1985, g - 1, "air")
