class_name Terrain
extends RefCounted
# 칸 지형 묻기: 단단함(밟을 수 있나)·액체·위험(불·용암·산)·총알에 깨지기
# 종류 번호: 0 기체, 1 가루, 2 액체, 3 고정(벽), 4 불. 맵 밖은 벽으로 본다

const K_GAS := 0
const K_POWDER := 1
const K_LIQUID := 2
const K_STATIC := 3
const K_FIRE := 4

var sim: SandWorld
var kind := PackedByteArray()
var dur := PackedFloat32Array()
var loose := PackedInt32Array()
var AIR := 0
var FIRE := -1
var LAVA := -1
var ACID := -1
var WATER := -1
var BLOOD := -1
var BEDROCK := -1
var GUNPOWDER := -1
var OIL := -1
var STEAM := -1
var SMOKE := -1

func _init(s: SandWorld) -> void:
	sim = s
	var ids := sim.material_ids()
	var table := {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(sim.materials_path))
	if parsed is Array:
		for d in parsed:
			if d is Dictionary and d.has("id"):
				table[d.id] = d
	kind.resize(ids.size()); dur.resize(ids.size()); loose.resize(ids.size())
	var kinds := {"gas": 0, "powder": 1, "liquid": 2, "static": 3, "fire": 4}
	for m in ids.size():
		var info := sim.material_info(m)
		kind[m] = kinds.get(info.get("kind", "gas"), 0)
		var d: Dictionary = table.get(ids[m], {})
		dur[m] = float(d.get("dur", 1))
		loose[m] = sim.material_id(d["loose"]) if d.has("loose") else -1
	AIR = sim.material_id("air")
	FIRE = sim.material_id("fire")
	LAVA = sim.material_id("lava")
	ACID = sim.material_id("acid")
	WATER = sim.material_id("water")
	BLOOD = sim.material_id("blood")
	BEDROCK = sim.material_id("bedrock")
	GUNPOWDER = sim.material_id("gunpowder")
	OIL = sim.material_id("oil")
	STEAM = sim.material_id("steam")
	SMOKE = sim.material_id("smoke")

func mat(x: int, y: int) -> int:
	return sim.get_cell(x, y)

func kind_at(x: int, y: int) -> int:
	var m := sim.get_cell(x, y)
	return K_STATIC if m < 0 else kind[m]

# 밟을 수 있는 칸: 벽과 가루(모래 더미 위를 걷는다). 강체(통·다리·떨어진 덩어리)도 get_cell이 그 물질을 돌려줌
func solid(x: int, y: int) -> bool:
	var m := sim.get_cell(x, y)
	if m < 0: return true
	var k := kind[m]
	return k == K_STATIC or k == K_POWDER

func liquid(x: int, y: int) -> bool:
	var m := sim.get_cell(x, y)
	return m >= 0 and kind[m] == K_LIQUID

# 총알이 지형을 맞혔을 때: 무른 벽은 부서져 가루·파편이 튀고, 단단한 벽은 거의 안 깨짐. 기반암은 절대 안 깨짐
func chip(x: int, y: int, power: float, vx: float, vy: float) -> void:
	var m := sim.get_cell(x, y)
	if m < 0 or m == BEDROCK: return
	if sim.body_id_at(x, y) != 0:
		return
	var k := kind[m]
	if k == K_POWDER:
		if randf() < 0.7:
			sim.set_cell(x, y, AIR)
			sim.shoot(x + 0.5, y + 0.5, -vx * 0.15 + randf_range(-0.8, 0.8), -absf(vy) * 0.1 - randf_range(0.5, 1.6), m)
		if m == GUNPOWDER and randf() < 0.25:
			sim.ignite(x, y, 1)
		return
	if k != K_STATIC: return
	var d := dur[m]
	if d >= 6.0 and randf() > 0.04 * power: return
	if randf() > power / maxf(1.0, d * 1.6): return
	var lm := loose[m]
	sim.set_cell(x, y, AIR)
	if lm >= 0 and lm != AIR:
		sim.shoot(x + 0.5, y + 0.5, -vx * 0.2 + randf_range(-0.8, 0.8), -absf(vy) * 0.1 - randf_range(0.6, 1.8), lm)
	# 둘레 한 칸도 조금 깨짐 (총알 자국이 동그랗게)
	if d <= 3.0:
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var mm := sim.get_cell(x + o.x, y + o.y)
			if mm == m and randf() < 0.35:
				sim.set_cell(x + o.x, y + o.y, lm if lm >= 0 else AIR)

func hardness(m: int) -> float:
	return 99.0 if m < 0 else dur[m]

# 두 점 사이가 막혔나 (적의 시야)
func line_clear(ax: float, ay: float, bx: float, by: float) -> bool:
	var d := Vector2(bx - ax, by - ay)
	var n := int(d.length() / 2.0)
	for i in range(1, n):
		var p := Vector2(ax, ay) + d * (float(i) / n)
		var k := kind_at(int(p.x), int(p.y))
		if k == K_STATIC or k == K_POWDER:
			return false
	return true
