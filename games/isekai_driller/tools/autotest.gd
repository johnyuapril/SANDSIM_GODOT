extends SceneTree
# 자동 시험: 봇이 아래로 파 내려가며 옆으로도 갈고, 광석을 모으고, 마력이 반쯤 되면 위로 올라와 마을에 판다
# godot --path . -s res://tools/autotest.gd -- [shots=폴더] [frames=N] [god=0|1] [seed=N]
# 출력: 120틱마다 위치·자원·무너짐·성능, 끝에 요약

var game
var f := 0
var args := {}
var phase := "down"
var sum_ms := 0.0
var max_ms := 0.0
var sum_logic := 0.0
var stuck := 0
var last_pos := Vector2.ZERO
var side := 1
var side_t := 0
var trips_done := 0
var collapses := 0
var shot_every := 600

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2: args[kv[0]] = kv[1]
	var scene: PackedScene = load("res://main.tscn")
	game = scene.instantiate()
	root.add_child(game)
	physics_frame.connect(_tick)

func _tick() -> void:
	if game.pod == null: return
	if f == 0 and args.has("seed"):
		game.new_world(int(args.seed))
	f += 1
	var p = game.pod
	var ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	sum_ms += ms; max_ms = maxf(max_ms, ms); sum_logic += game.logic_ms
	collapses += game.col.events
	var c: Vector2 = p.center()
	var depth: float = c.y - 80.0
	var inp := {}
	if game.state == "dead":
		print("f=%d 부서짐 (깊이 %d)" % [f, depth])
		game.respawn(); phase = "down"
	match phase:
		"down":
			# 아래로 파다가 가끔 옆으로 굴을 냄
			side_t -= 1
			if side_t > 0:
				inp[("right" if side > 0 else "left")] = true
			else:
				inp["down"] = true
				if f % 400 == 0:
					side_t = 70; side = -side
			if p.fuel < p.tank() * 0.35 or p.cargo_n >= p.cap() or p.heat > 85 or depth > 400:
				phase = "up"
				print("f=%d 올라감: 마력 %.0f 짐 %d 열 %.0f 깊이 %d" % [f, p.fuel, p.cargo_n, p.heat, depth])
		"up":
			inp["up"] = depth > -4
			if absf(c.x - 500) > 4:
				inp[("right" if c.x < 500 else "left")] = true
			if game.docked and absf(p.vy) < 0.5:
				phase = "shop"
		"shop":
			trips_done += 1
			print("f=%d 마을: 금화 %d (번 돈 %d)" % [f, game.money, game.earned])
			for i in 5:
				game.buy([0, 2, 1, 4, 3][i])
			phase = "wait"
			game.pod.x = 492 + (trips_done % 3 - 1) * 14
		"wait":
			if p.fuel >= p.tank() * 0.5 - 1: phase = "down"
	if f % 600 == 560: game.scan()
	game.test_input = inp
	if args.get("god", "0") == "1":
		p.hp = maxf(p.hp, 50.0)
	# 막힘 검사
	if c.distance_to(last_pos) < 1.0:
		stuck += 1
		if stuck > 300:
			print("f=%d 막힘 x=%d y=%d phase=%s" % [f, c.x, c.y, phase])
			stuck = 0
			if phase == "up": game.start_recall()
	else:
		stuck = 0; last_pos = c
	if f % 120 == 0:
		print("f=%d x=%d 깊이=%d %s 마력=%.0f 선체=%.0f 열=%.0f 짐=%d 금화=%d 무너짐=%d 대기=%d 강체=%d 알갱이=%d 활동칸=%d 평균ms=%.2f 최대ms=%.2f 게임코드ms=%.2f" % [f, c.x, depth, phase, p.fuel, p.hp, p.heat, p.cargo_n, game.money, collapses, game.col.pending.size(), game.sim.get_body_count(), game.sim.get_particle_count(), game.sim.get_active_cells(), sum_ms / 120.0, max_ms, sum_logic / 120.0])
		sum_ms = 0; max_ms = 0; sum_logic = 0
	if args.has("shots") and f % shot_every == 0:
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.save_png("%s/f%05d.png" % [args.shots, f])
	if f >= int(args.get("frames", "6000")):
		print("끝: 왕복 %d 번 돈 %d 최고 깊이 %d 무너진 칸 %d 레벨 %s 사건 %s" % [trips_done, game.earned, game.best_depth, collapses, str(game.pod.lv), str(game.log_events.slice(0, 12))])
		quit()
