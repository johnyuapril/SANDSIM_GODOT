extends SceneTree
# 자동 시험: 봇이 오른쪽으로 달리며 점프·사격해서 스테이지를 끝까지 지나가 본다
# godot --path . -s res://tools/autotest.gd -- [shots=폴더] [frames=N] [god=1]
# 막혀서 4초 넘게 못 가면 "막힘"으로 기록하고 30칸 앞으로 옮긴다

var game
var f := 0
var args := {}
var last_x := 0.0
var stuck_t := 0
var stucks := []
var max_ms := 0.0
var sum_ms := 0.0
var sum_logic := 0.0
var shot_frames := [200, 450, 700, 950, 1150, 1350]

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2: args[kv[0]] = kv[1]
	var scene: PackedScene = load("res://main.tscn")
	game = scene.instantiate()
	root.add_child(game)
	physics_frame.connect(_tick)

func _tick() -> void:
	if game.player == null: return
	f += 1
	if f == 1 and args.get("gfx", "1") == "0":
		game.lighting.set_on(false)
	var p = game.player
	var ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	sum_ms += ms; max_ms = maxf(max_ms, ms); sum_logic += game.logic_ms
	# 봇 입력
	var target: Vector2 = p.center() + Vector2(40, 4)
	var best := 260.0
	for e in game.enemies:
		if e.alive and e.awake:
			var d: float = (e.center() - p.center()).length()
			if d < best: best = d; target = e.center()
	var inp := {"right": true, "fire": true}
	if p.blocked_x or f % 50 == 0: inp["jump"] = true
	if p.swim > 0.3: inp["up"] = true
	game.test_input = inp
	game.test_aim = target
	if f % 360 == 0: p.weapon = (p.weapon + 1) % game.WEAPONS.size()
	if args.get("god", "1") == "1":
		p.hp = maxf(p.hp, 60); p.alive = true; p.burn = 0
		if game.state == "dead": game.state = "play"
	# 막힘 검사
	if p.x > last_x + 3:
		last_x = p.x; stuck_t = 0
	else:
		stuck_t += 1
		if stuck_t > 240:
			stucks.append(int(p.x))
			p.x += 30; p.y -= 30; stuck_t = 0; last_x = p.x
	if f % 120 == 0:
		var alive := 0
		for e in game.enemies: if e.alive: alive += 1
		print("f=%d x=%d y=%d hp=%d 무기=%d 처치=%d 남은적=%d 탄=%d 알갱이=%d 강체=%d 활동칸=%d 평균ms=%.2f 최대ms=%.2f 게임코드ms=%.2f" % [f, p.x, p.y, p.hp, p.weapon, game.kills, alive, game.shots.list.size(), game.sim.get_particle_count(), game.sim.get_body_count(), game.sim.get_active_cells(), sum_ms / 120.0, max_ms, sum_logic / 120.0])
		sum_ms = 0; max_ms = 0; sum_logic = 0
	if args.has("shots") and f in shot_frames:
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.save_png("%s/f%05d.png" % [args.shots, f])
		game.sim.get_texture().get_image().save_png("%s/raw%05d.png" % [args.shots, f])
		print("view ", game.sim.view_rect)
	if game.state == "win" or f >= int(args.get("frames", "7000")):
		var cn: Dictionary = game.sim.counts()
		print("기체: ", {"smoke": cn.get("smoke", 0), "soot": cn.get("soot", 0), "steam": cn.get("steam", 0), "fgas": cn.get("fgas", 0), "fgas2": cn.get("fgas2", 0), "toxgas": cn.get("toxgas", 0), "air": cn.get("air", 0)})
		print("끝: state=%s f=%d 시간=%.1f 처치=%d 막힘=%s" % [game.state, f, game.time, game.kills, str(stucks)])
		quit()

