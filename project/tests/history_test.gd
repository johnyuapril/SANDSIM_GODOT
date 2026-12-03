extends SceneTree
# 시간 기록 시험: godot --headless --path . -s res://tests/history_test.gd
# 부수고 태운 뒤 되감으면 칸·몸체가 정확히 그때로 돌아오는지, 갈래·복원 붓이 되는지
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

func _initialize() -> void:
	_run()

func _run() -> void:
	sim = SandWorld.new()
	sim.auto_draw = false
	root.add_child(sim)
	await process_frame
	var W := sim.get_width(); var H := sim.get_height()
	sim.fill_rect(0, H - 60, W - 1, H - 1, M("rock"))
	sim.fill_rect(200, H - 120, 260, H - 61, M("dirtwall"))
	sim.fill_rect(300, H - 110, 340, H - 61, M("wood"))
	sim.fill_rect(380, H - 100, 420, H - 61, M("sand"))
	var crate := sim.add_crate(230, H - 140)
	sim.add_boulder(320, H - 140)
	sim.history_max_mb = 512
	sim.history_enabled = true
	await ticks(60)
	var t0 := Time.get_ticks_usec()
	ok(sim.get_history_length() >= 59, "기록이 쌓임: %d 프레임, %.1f MB" % [sim.get_history_length(), sim.get_history_bytes() / 1048576.0])
	var mark := sim.get_history_index()
	var before := sim.get_material_bytes()
	var bodies_before := sim.get_bodies()
	sim.history_mark_origin()
	# 부수고 태우기
	sim.explode(230, H - 100, 30, 6.0)
	sim.ignite(320, H - 100, 25)
	await ticks(150)
	var after := sim.get_material_bytes()
	ok(after != before, "폭발·불로 지형이 바뀜")
	print("  기록 %d 프레임, %.1f MB (프레임당 %.1f KB)" % [sim.get_history_length(), sim.get_history_bytes() / 1048576.0, sim.get_history_bytes() / 1024.0 / sim.get_history_length()])
	var end_i := sim.get_history_index()
	# 되감기
	var t1 := Time.get_ticks_usec()
	sim.history_seek(mark)
	var seek_ms := (Time.get_ticks_usec() - t1) / 1000.0
	ok(sim.is_time_frozen(), "되감는 동안 시간이 멈춤")
	ok(sim.get_material_bytes() == before, "되감으면 칸이 정확히 돌아옴 (%.1f ms)" % seek_ms)
	var bb := sim.get_bodies()
	ok(bb.size() == bodies_before.size(), "몸체 수 복원 %d == %d" % [bb.size(), bodies_before.size()])
	# 멈춘 동안 틱이 돌아도 그대로
	await ticks(10)
	ok(sim.get_material_bytes() == before, "멈춘 동안 바뀌지 않음")
	# 앞으로
	sim.history_seek(end_i)
	ok(sim.get_material_bytes() == after, "다시 앞으로 가면 부서진 모습")
	# 한 칸씩
	for k in 30: sim.history_step(-1)
	ok(sim.get_history_index() == end_i - 30, "한 프레임씩 되감기")
	# 갈래: 과거에서 다시 흐르면 그 뒤 기록은 버려짐
	sim.history_seek(mark + 5)
	sim.history_resume()
	await ticks(20)
	ok(sim.get_history_length() < end_i + 1 and sim.get_history_index() == sim.get_history_length() - 1, "갈래: 과거에서 이어 감 (길이 %d)" % sim.get_history_length())
	# 다시 부수고, 복원 붓
	sim.explode(230, H - 100, 30, 6.0)
	await ticks(30)
	var n := 0
	for k in 6:
		n += sim.restore_area(230, H - 100, 40)
		await ticks(1)
	var diff := 0
	var now := sim.get_material_bytes()
	for y in range(H - 120, H - 61):
		for x in range(200, 261):
			if now[y * W + x] != before[y * W + x]: diff += 1
	ok(n > 100 and diff < 120, "복원 붓: %d칸 되돌림, 남은 차이 %d" % [n, diff])
	# 몸체 상태 되감기
	sim.history_seek(0)
	ok(sim.get_bodies().size() == 2, "처음으로 되감으면 상자·바위 둘 다 있음")
	sim.history_resume()
	await ticks(5)
	ok(sim.get_body_count() == 2, "되감은 뒤 다시 흘러도 몸체 유지")
	# 용량 제한
	sim.history_max_mb = 8
	await ticks(30)
	ok(sim.get_history_bytes() <= 8 * 1048576 + 6 * 1048576, "용량 제한 지킴 (%.1f MB, 버린 프레임 %d)" % [sim.get_history_bytes() / 1048576.0, sim.get_history_dropped()])
	print("RESULT %d pass %d fail (%.0f ms)" % [pass_n, fail_n, (Time.get_ticks_usec() - t0) / 1000.0])
	quit(1 if fail_n else 0)
