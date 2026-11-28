extends SceneTree
# 무기 시험: godot --headless --path project -s res://tests/weapon_test.gd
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
	sim = SandWorld.new(); sim.auto_draw = false; sim.rigid_bodies = false
	root.add_child(sim); await process_frame
	sim.fill_rect(0, 300, 599, 339, M("rock"))
	sim.fill_rect(0, 0, 7, 339, M("rock")); sim.fill_rect(592, 0, 599, 339, M("rock"))
	sim.set_record_events(true)
func _init() -> void: run.call_deferred()
func run() -> void:
	await fresh()
	ok(sim.weapon_list().size() >= 12, "무기 표를 읽음 (%d종)" % sim.weapon_list().size())
	# 탱탱볼: 바닥에서 여러 번 튐
	sim.fire("ball", 300, 100, 0, 1, 1.0, 1.0)
	await ticks(700)
	var ev := sim.take_events()
	ok(int(ev.get("도탄", 0)) >= 4, "탱탱볼이 바닥에서 여러 번 튐 (%d번)" % int(ev.get("도탄", 0)))
	# 표창: 나무벽에 박힘, 강철벽에서는 튕김
	await fresh()
	sim.fill_rect(400, 200, 409, 299, M("wood"))
	sim.fire("star", 300, 250, 1, 0, 1.0, 1.0)
	await ticks(60)
	ev = sim.take_events()
	ok(int(ev.get("박힘", 0)) >= 1, "표창이 나무벽에 박힘")
	await fresh()
	sim.fill_rect(400, 200, 409, 299, M("steel"))
	sim.fire("star", 300, 250, 1, 0, 1.0, 1.0)
	await ticks(60)
	ev = sim.take_events()
	ok(int(ev.get("박힘", 0)) == 0 and int(ev.get("도탄", 0)) >= 1, "표창이 강철벽에서는 튕김")
	# 기관총: 얕은 각도면 도탄, 수직이면 안 튐
	await fresh()
	sim.fire("mg", 100, 280, 1, 0.12, 1.0, 1.0)
	await ticks(60)
	ev = sim.take_events()
	ok(int(ev.get("도탄", 0)) >= 1, "기관총 총알이 바닥에 얕게 맞으면 도탄")
	await fresh()
	sim.fire("mg", 300, 250, 0, 1, 1.0, 1.0)
	await ticks(60)
	ev = sim.take_events()
	ok(int(ev.get("도탄", 0)) == 0, "기관총 총알이 수직으로 맞으면 도탄 없음")
	# 레이저: 강철에 반사
	await fresh()
	sim.fill_rect(400, 100, 409, 299, M("steel"))
	sim.fire("laser", 300, 200, 1, 0.3, 1.0, 1.0)
	await ticks(2)
	ev = sim.take_events()
	ok(int(ev.get("광선 반사", 0)) >= 1, "레이저가 강철벽에 반사됨")
	# 끈끈이: 벽에 점액을 바름
	await fresh()
	sim.fill_rect(400, 100, 409, 299, M("steel"))
	sim.fire("glob", 300, 250, 1, 0, 1.0, 1.0)
	await ticks(60)
	var slime := 0
	for y in range(150, 300):
		for x in range(360, 400):
			if sim.get_cell(x, y) == M("slime"): slime += 1
	ok(slime > 3, "끈끈이탄이 벽에 점액을 남김 (%d칸)" % slime)
	# 굴착탄: 흙벽을 파고 지나감
	await fresh()
	sim.fill_rect(350, 200, 380, 299, M("dirtwall"))
	sim.fire("drill", 300, 250, 1, 0, 1.0, 1.0)
	await ticks(60)
	var holes := 0
	for x in range(350, 381):
		if sim.get_cell(x, 250) != M("dirtwall"): holes += 1
	ok(holes > 10, "굴착탄이 흙벽을 파고 지나감 (%d칸)" % holes)
	print("결과: %d 통과, %d 실패" % [pass_n, fail_n])
	quit(1 if fail_n else 0)
