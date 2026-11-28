extends SceneTree
# 강체 시험 (원본 cave_test의 무너짐 시험 등): godot --headless --path . -s res://tests/rigid_test.gd
var sim: SandWorld
var pass_n := 0
var fail_n := 0

func ok(c: bool, msg: String) -> void:
	print(("PASS " if c else "FAIL ") + msg)
	if c: pass_n += 1
	else: fail_n += 1

func M(id: String) -> int: return sim.material_id(id)

func ticks(n: int) -> void:
	for k in n: await physics_frame

func fresh() -> void:
	if sim: sim.queue_free(); await process_frame
	sim = SandWorld.new()
	sim.auto_draw = false
	root.add_child(sim)
	await process_frame
	var W := sim.get_width(); var H := sim.get_height()
	sim.fill_rect(0, H - 40, W - 1, H - 1, M("rock"))

func count(id: String, x0: int, y0: int, x1: int, y1: int) -> int:
	var n := 0; var m := M(id)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if sim.get_cell(x, y) == m: n += 1
	return n

func _init() -> void:
	run.call_deferred()

func run() -> void:
	var H := 340
	# 1) 받침 기둥이 끊기면 다리가 덩어리째 떨어져 바닥에 내려앉음
	await fresh()
	var g := H - 41
	sim.fill_rect(400, g - 60, 479, g - 57, M("wood"))
	sim.fill_rect(404, g - 56, 407, g, M("wood"))
	await ticks(30)
	sim.fill_rect(404, g - 56, 407, g, M("air"))
	await ticks(10)
	var falling := sim.get_body_count()
	await ticks(240)
	var low := count("wood", 380, g - 12, 500, g)
	ok(falling >= 1, "기둥이 끊기면 다리가 덩어리가 됨 (덩어리 %d)" % falling)
	ok(low > 100, "떨어진 다리가 바닥에 내려앉음 (바닥 근처 나무 %d칸, 통계 %s)" % [low, sim.rigid_stats()])
	# 2) 물에 떨어진 나무 덩어리는 뜬다
	await fresh()
	sim.fill_rect(200, 200, 260, g, M("water"))
	sim.fill_rect(180, 120, 199, g, M("rock")); sim.fill_rect(261, 120, 280, g, M("rock"))
	await ticks(60)
	sim.fill_rect(220, 150, 240, 157, M("wood"))
	sim.set_cell(230, 158, M("wood"))   # 붙은 칸 하나를 지우면 무너짐 검사가 떠 있는 나무를 덩어리로 만든다
	await ticks(2)
	sim.set_cell(230, 158, M("air"))
	await ticks(300)
	var top := H; var bot := 0
	for y in range(120, g + 1):
		for x in range(200, 261):
			if sim.get_cell(x, y) == M("wood"): top = mini(top, y); bot = maxi(bot, y)
	var surf := H
	for y in range(120, g + 1):
		if sim.get_cell(230, y) == M("water") or sim.get_cell(205, y) == M("water"): surf = y; break
	ok(top < H and bot < g - 10, "나무 덩어리가 물에 뜸 (나무 %d~%d줄, 수면 %d줄, 바닥 %d줄)" % [top, bot, surf, g])
	# 3) 바위는 비탈을 굴러 내려감
	await fresh()
	for k in range(120):
		sim.fill_rect(100 + k, g - 120 + k, 100 + k, g, M("rock"))
	var id := sim.add_boulder(120, g - 140, 6)
	await ticks(240)
	var bx := -1.0
	for d in sim.get_bodies():
		if d.id == id: bx = d.cell.x
	ok(bx > 230 or sim.get_body_count() == 0, "바위가 비탈을 굴러 내려감 (지금 x=%.0f, 처음 x=120)" % bx)
	# 4) 기름통: 불에 닿으면 터짐
	await fresh()
	sim.add_barrel(300, g - 6, M("oil"))
	await ticks(60)
	sim.ignite(300, g - 6, 9)
	await ticks(120)
	ok(int(sim.rigid_stats().get("booms", 0)) >= 1, "불붙은 기름통이 터짐 (%s)" % sim.rigid_stats())
	# 5) 흔들다리: 바위를 받치고, 벽을 폭파하면 끊김
	await fresh()
	sim.fill_rect(150, 150, 165, g, M("rock")); sim.fill_rect(365, 150, 380, g, M("rock"))
	var planks := sim.add_bridge(166, 364, 150)
	await ticks(60)
	sim.add_boulder(260, 130, 4)
	await ticks(120)
	var j0: int = sim.rigid_stats().get("joints", 0)
	var held := count("rock", 166, 100, 364, 165)
	ok(planks > 5 and j0 > planks and held > 30, "흔들다리가 바위를 받침 (판자 %d, 이음 %d, 다리 위 바위 %d칸)" % [planks, j0, held])
	sim.explode(160, 152, 14, 8.0)
	await ticks(120)
	ok(int(sim.rigid_stats().get("jointsBroken", 0)) >= 1, "벽을 폭파하면 다리 이음이 끊김 (%s)" % sim.rigid_stats())
	print("결과: %d 통과, %d 실패" % [pass_n, fail_n])
	quit(1 if fail_n else 0)
