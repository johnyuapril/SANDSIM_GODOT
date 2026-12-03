extends SceneTree
# 성능 나눠 재기: 시뮬 한 걸음 / 그리기 / 강체 틱
func _init() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var sim = game.sim
	sim.running = true
	for i in 3: await physics_frame
	var t0 := Time.get_ticks_usec()
	for i in 60: sim.step(1)
	var t1 := Time.get_ticks_usec()
	for i in 60: sim.render_image()
	var t2 := Time.get_ticks_usec()
	print("시뮬 한 걸음 %.2fms, 그리기 %.2fms, 강체 %d개, 활동칸 %d" % [(t1 - t0) / 60000.0, (t2 - t1) / 60000.0, sim.get_body_count(), sim.get_active_cells()])
	var acc := 0.0
	for i in 120:
		await physics_frame
		acc += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	print("물리 프레임 전체 평균 %.2fms" % (acc / 120.0))
	quit()
