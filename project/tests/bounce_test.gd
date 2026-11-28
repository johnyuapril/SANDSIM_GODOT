extends SceneTree
# 튕김(반동) 시험: godot --headless --path project -s res://tests/bounce_test.gd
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
func fresh(bounce := true) -> void:
	if sim: sim.queue_free(); await process_frame
	sim = SandWorld.new(); sim.auto_draw = false; sim.rigid_bodies = false
	if not bounce: sim.bounce_path = ""
	root.add_child(sim); await process_frame
	sim.fill_rect(0, 300, 599, 339, M("rock"))
	sim.set_record_events(true)
# 벽(x=300~309)을 향해 왼쪽에서 알갱이 하나를 수평으로 쏘고, 떨어진 곳의 x를 돌려줌(벽에서 멀수록 많이 튐)
func shot(proj: String, wall: String, setup := Callable()) -> Array:
	await fresh()
	sim.fill_rect(300, 200, 309, 299, M(wall))
	if setup.is_valid(): setup.call()
	await ticks(2)
	sim.shoot(240, 260, 5.0, -0.5, M(proj))
	await ticks(150)
	var ev := sim.take_events()
	var xs := []
	for y in range(200, 300):
		for x in range(150, 300):
			if sim.get_cell(x, y) == M(proj): xs.append(x)
	var landed: int = xs.min() if xs.size() else -1
	return [landed, int(ev.get("튕김", 0)), int(ev.get("물수제비", 0))]

func _init() -> void: run.call_deferred()
func run() -> void:
	var steel := await shot("gravel", "steel")
	var dirt := await shot("gravel", "dirtwall")
	var sand := await shot("sand", "steel")
	var slimy := await shot("gravel", "steel", func(): sim.stain(300, 260, 30, M("slime")))
	var oily := await shot("gravel", "steel", func(): sim.stain(300, 260, 30, M("oil")))
	print("떨어진 x / 튕김 수:  강철벽 ", steel, "  흙벽 ", dirt, "  모래→강철 ", sand, "  점액 묻은 강철 ", slimy, "  기름 묻은 강철 ", oily)
	ok(steel[1] >= 1 and steel[0] < 290, "자갈이 강철벽에 맞고 튕겨 나옴")
	ok(steel[0] < dirt[0], "흙벽보다 강철벽에서 더 멀리 튐")
	ok(sand[1] == 0 and sand[0] >= 295, "모래는 튀지 않고 벽에 쌓임")
	ok(slimy[0] > steel[0], "점액 묻은 벽은 덜 튐")
	# 물수제비
	await fresh()
	sim.fill_rect(100, 280, 599, 299, M("water"))
	await ticks(30)
	sim.shoot(100, 270, 6.0, 0.8, M("gravel"))
	await ticks(80)
	var ev := sim.take_events()
	ok(int(ev.get("물수제비", 0)) >= 1, "얕게 던진 자갈이 물 위에서 튐 (물수제비 %d번)" % int(ev.get("물수제비", 0)))
	# 끄면 원래대로
	await fresh(false)
	sim.fill_rect(300, 200, 309, 299, M("steel"))
	sim.shoot(240, 260, 5.0, -0.5, M("gravel"))
	await ticks(150)
	ok(not sim.is_bounce_enabled() and int(sim.take_events().get("튕김", 0)) == 0, "튕김 표를 비우면 원본처럼 안 튐")
	print("결과: %d 통과, %d 실패" % [pass_n, fail_n])
	quit(1 if fail_n else 0)
