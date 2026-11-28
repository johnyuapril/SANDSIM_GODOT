extends SceneTree
# 캐릭터 컨트롤러·엔진 고침 시험 (godot --headless --path . -s res://tools/controller_test.gd)

var sim: SandWorld
var T: Terrain
var ok := 0
var bad := 0

func check(name: String, cond: bool, info := "") -> void:
	if cond: ok += 1; print("  통과  ", name, "  ", info)
	else: bad += 1; print("  실패  ", name, "  ", info)

func fresh() -> void:
	sim.clear()
	sim.fill_rect(0, 120, 299, 149, sim.material_id("bedrock"))
	sim.fill_rect(0, 0, 3, 149, sim.material_id("bedrock"))
	sim.fill_rect(296, 0, 299, 149, sim.material_id("bedrock"))

func run(p: Player, frames: int, inp := {}) -> void:
	for i in frames:
		var jd: bool = inp.get("jump", false)
		p.control(inp.get("left", false), inp.get("right", false), inp.get("up", false), false, jd and i % 20 == 0, jd)
		p.physics()
		await physics_frame

func _init() -> void:
	sim = SandWorld.new()
	sim.grid_width = 300; sim.grid_height = 150
	sim.materials_path = "res://data/materials.json"; sim.reactions_path = "res://data/reactions.json"
	sim.bounce_path = "res://data/bounce.json"; sim.weapons_path = "res://data/weapons.json"
	root.add_child(sim)
	if not sim.is_ready_world(): sim.setup()
	T = Terrain.new(sim)
	await physics_frame

	fresh()
	var p := Player.new(T, 20, 105)
	await run(p, 60, {"right": true})
	check("평지 달리기", p.x > 125 and p.on_ground, "x=%.1f" % p.x)

	fresh()
	sim.fill_rect(60, 119, 299, 119, sim.material_id("rock"))       # 1칸 턱
	sim.fill_rect(100, 116, 299, 118, sim.material_id("dirtwall"))  # 3칸 턱
	p = Player.new(T, 20, 105)
	await run(p, 80, {"right": true})
	check("1칸·3칸 턱 올라타기", p.x > 140 and p.y < 103, "x=%.1f y=%.1f" % [p.x, p.y])

	fresh()
	for k in 60: sim.fill_rect(80 + k, 119 - k, 80 + k, 119, sim.material_id("rock"))   # 45도 비탈
	sim.fill_rect(140, 60, 295, 119, sim.material_id("rock"))
	p = Player.new(T, 20, 105)
	await run(p, 120, {"right": true})
	check("45도 비탈 오르기", p.x > 150 and p.y < 50, "x=%.1f y=%.1f" % [p.x, p.y])
	p = Player.new(T, 180, 45)
	await run(p, 120, {"left": true})
	check("비탈 내려오기(붙어서)", p.x < 70 and p.on_ground, "x=%.1f y=%.1f" % [p.x, p.y])

	fresh()
	sim.fill_rect(100, 95, 106, 119, sim.material_id("rock"))  # 25칸 벽
	p = Player.new(T, 20, 105)
	await run(p, 60, {"right": true})
	check("높은 벽은 막힘", p.x < 100 and p.x > 85, "x=%.1f" % p.x)
	await run(p, 60, {"right": true, "jump": true})
	check("점프로 넘기", p.x > 107, "x=%.1f" % p.x)

	fresh()
	sim.fill_rect(80, 100, 200, 119, sim.material_id("air"))
	sim.fill_rect(80, 130, 200, 135, sim.material_id("bedrock"))
	sim.fill_rect(4, 100, 79, 119, sim.material_id("bedrock"))
	sim.fill_rect(201, 100, 295, 119, sim.material_id("bedrock"))
	sim.fill_rect(80, 120, 200, 129, sim.material_id("air"))
	sim.fill_rect(80, 105, 200, 129, sim.material_id("water"))
	p = Player.new(T, 120, 80)
	await run(p, 40)
	check("물에 빠지면 잠김", p.swim > 0.3, "swim=%.2f" % p.swim)
	await run(p, 200, {"right": true, "up": true, "jump": true})
	check("헤엄쳐 기슭으로 나오기", p.x > 201 and p.y < 100, "x=%.1f y=%.1f" % [p.x, p.y])

	fresh()
	p = Player.new(T, 100, 105)
	sim.fill_rect(95, 60, 115, 104, sim.material_id("sand"))
	await run(p, 30)
	await run(p, 90, {"right": true, "jump": true})
	check("모래에 묻혀도 빠져나옴", p.x > 120, "x=%.1f y=%.1f" % [p.x, p.y])

	fresh()
	sim.fill_rect(4, 80, 99, 119, sim.material_id("bedrock"))
	sim.fill_rect(200, 80, 295, 119, sim.material_id("bedrock"))
	sim.fill_rect(100, 80, 199, 119, sim.material_id("air"))
	sim.add_bridge(100, 199, 80)
	for i in 30: await physics_frame
	p = Player.new(T, 60, 65)
	await run(p, 100, {"right": true})
	check("흔들다리 위를 건넘", p.x > 200 and p.y < 75, "x=%.1f y=%.1f" % [p.x, p.y])

	fresh()
	sim.fill_rect(140, 100, 160, 119, sim.material_id("bedrock"))
	sim.explode(150, 105, 14, 9.0)
	var left := 0
	for yy in range(100, 120):
		for xx in range(140, 161):
			if sim.get_cell(xx, yy) == sim.material_id("bedrock"): left += 1
	check("기반암은 폭발에 안 깨짐", left == 21 * 20, "%d/420" % left)

	fresh()
	var booms := [0]
	sim.exploded.connect(func(_x, _y, _r, _p): booms[0] += 1)
	sim.add_barrel(150, 114, sim.material_id("oil"))
	for i in 10: await physics_frame
	for i in 20: sim.hit(150, 114, 1, 0, 3)   # 틱 사이에 GDScript에서 쏨
	for i in 20: await physics_frame
	check("틱 사이 hit()로 통이 터짐(엔진 고침)", booms[0] > 0, "폭발 %d" % booms[0])

	print("결과: 통과 %d, 실패 %d" % [ok, bad])
	quit(1 if bad > 0 else 0)
