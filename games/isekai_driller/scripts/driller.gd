class_name Driller
extends Mover
# 드릴 기체: 칸 지형 위를 움직이고(Mover), 누른 방향의 칸을 드릴로 갈아 낸다
# 단단함(hard)이 클수록 느리고, 드릴 단계(tier)보다 높은 물질은 불꽃만 튀고 안 뚫린다
# 광맥을 갈면 그 자리가 광석 가루가 되어 떨어지고, 기체 둘레 2칸 안의 가루는 빨아들여 짐칸에 담는다

const POWER := [26.0, 38.0, 54.0, 76.0]
const TIER := [1, 2, 3, 3]
const TANK := [100.0, 150.0, 220.0, 320.0]
const COOLER := [1.0, 0.72, 0.52, 0.36]
const HULL := [100.0, 150.0, 220.0, 320.0]
const CARGO := [120, 200, 320, 500]

var lv := {"drill": 0, "tank": 0, "cooler": 0, "hull": 0, "cargo": 0}
var fuel := 100.0
var heat := 0.0
var cargo := {}            # 가루 물질 번호 -> 칸 수
var cargo_n := 0
var drill_dir := Vector2i.ZERO
var drill_hard := 0.0      # 이번 틱에 갈고 있는 칸들의 단단함 (0이면 안 갈고 있음)
var too_hard := false      # 드릴 단계가 모자라 막힘
var thrusting := false
var moving := false
var prog := {}             # 칸 번호 -> 갈린 정도 0~1
var cargo_full_t := 0
var spark_t := 0

# 물질별 [단단함, 필요한 드릴 단계]. 없으면 못 뚫음(공기·액체·기체)
static var HARD := {}
static var DUST := {}      # 가루 물질 번호 -> [이름, 값, 색]

static func setup_tables(sim: SandWorld) -> void:
	HARD.clear(); DUST.clear()
	var t := {
		"dirtwall": [1.6, 1], "clay": [2.2, 1], "sand": [0.35, 1], "dirt": [0.35, 1], "gravel": [0.5, 1],
		"gasrock": [1.8, 1], "manaore": [2.6, 1], "rock": [4.0, 1], "moonore": [5.0, 1], "lavarock": [5.0, 1],
		"ice": [2.0, 1], "iceshard": [0.3, 1], "wood": [1.2, 1], "glass": [1.0, 1], "glassshard": [0.3, 1],
		"dragonore": [7.0, 2], "darkstone": [9.0, 2], "starore": [11.0, 3], "steel": [13.0, 3], "metal": [0.5, 1],
		"manadust": [0.3, 1], "moondust": [0.3, 1], "dragondust": [0.3, 1], "stardust": [0.3, 1], "gunpowder": [0.3, 1],
	}
	for k in t:
		var m := sim.material_id(k)
		if m >= 0: HARD[m] = t[k]
	var d := {
		"manadust": ["마나석", 2, Color(0.43, 0.75, 1.0)],
		"moondust": ["월은", 5, Color(0.88, 0.91, 0.98)],
		"dragondust": ["용금", 12, Color(1.0, 0.8, 0.28)],
		"stardust": ["별수정", 30, Color(1.0, 0.63, 1.0)],
	}
	for k in d:
		DUST[sim.material_id(k)] = d[k]

func _init(t: Terrain, px: float, py: float) -> void:
	super(t, px, py, 7, 6)
	step_h = 2
	gravity = 0.2
	max_fall = 5.0
	reset_full()

func reset_full() -> void:
	max_hp = HULL[lv.hull]; hp = max_hp
	fuel = TANK[lv.tank]
	heat = 0.0
	alive = true

func tank() -> float: return TANK[lv.tank]
func cap() -> int: return CARGO[lv.cargo]
func fill() -> float: return float(cargo_n) / cap()
func cargo_value() -> int:
	var v := 0
	for m in cargo: v += cargo[m] * int(DUST[m][1])
	return v

func control(left: bool, right: bool, up: bool, down: bool) -> void:
	var has_fuel := fuel > 0.0
	var tv := 0.0
	if left: tv -= 0.8
	if right: tv += 0.8
	if not has_fuel: tv *= 0.35
	if tv != 0.0:
		facing = 1 if tv > 0 else -1
		vx = move_toward(vx, tv, 0.12)
	else:
		vx = move_toward(vx, 0.0, 0.2 if on_ground else 0.03)
	moving = absf(vx) > 0.1
	thrusting = up and has_fuel
	if thrusting:
		var pw := 0.43 - 0.13 * fill()
		vy = maxf(vy - pw, -2.3)
	drill_dir = Vector2i.ZERO
	if has_fuel:
		if down: drill_dir = Vector2i(0, 1)
		elif left: drill_dir = Vector2i(-1, 0)
		elif right: drill_dir = Vector2i(1, 0)
		elif up: drill_dir = Vector2i(0, -1)

# 드릴 앞쪽 칸들. 굴이 기체보다 1칸 넉넉하게 파이도록 옆·위로 한 줄 더
func front_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var bx := ix(); var by := iy()
	match drill_dir:
		Vector2i(0, 1):
			for x in range(bx - 1, bx + w + 1): out.append(Vector2i(x, by + h))
		Vector2i(0, -1):
			for x in range(bx - 1, bx + w + 1): out.append(Vector2i(x, by - 1))
		Vector2i(1, 0):
			for y in range(by - 1, by + h): out.append(Vector2i(bx + w, y))
		Vector2i(-1, 0):
			for y in range(by - 1, by + h): out.append(Vector2i(bx - 1, y))
	return out

# 드릴 한 틱. 부서진 칸을 돌려줌 [Vector2i, 물질]
func drill_step(dt: float) -> Array:
	drill_hard = 0.0
	too_hard = false
	var broke := []
	if drill_dir == Vector2i.ZERO or not alive:
		prog.clear()
		return broke
	# 옆으로 갈 때는 바닥에 붙어 있거나 떠 있을 때만 (떨어지는 중에도 옆벽은 갈 수 있음)
	var cells := front_cells()
	var keep := {}
	var power: float = POWER[lv.drill]
	var tier: int = TIER[lv.drill]
	var W := T.sim.get_width()
	for c in cells:
		var m := T.mat(c.x, c.y)
		if m < 0 or not HARD.has(m): continue
		if T.sim.body_id_at(c.x, c.y) != 0:
			# 떨어진 바위 덩어리: 드릴로 때려 부숨
			T.sim.hit(c.x + 0.5, c.y + 0.5, drill_dir.x * 0.5, drill_dir.y * 0.5, power * dt * 0.6)
			drill_hard = maxf(drill_hard, 3.0)
			continue
		var hd: Array = HARD[m]
		if int(hd[1]) > tier:
			too_hard = true
			drill_hard = maxf(drill_hard, 0.5)
			continue
		var key := c.y * W + c.x
		var p: float = prog.get(key, 0.0) + power * dt / float(hd[0])
		drill_hard = maxf(drill_hard, float(hd[0]))
		if p >= 1.0:
			broke.append([c, m])
		else:
			keep[key] = p
	prog = keep
	return broke

# 둘레의 광석 가루 빨아들이기
func vacuum() -> int:
	var got := 0
	var bx := ix(); var by := iy()
	for y in range(by - 2, by + h + 2):
		for x in range(bx - 2, bx + w + 2):
			var m := T.mat(x, y)
			if m < 0 or not DUST.has(m): continue
			if cargo_n >= cap():
				cargo_full_t = 30
				return got
			T.sim.set_cell(x, y, T.AIR)
			cargo[m] = cargo.get(m, 0) + 1
			cargo_n += 1
			got += 1
	return got
