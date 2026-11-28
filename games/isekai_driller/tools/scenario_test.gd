extends SceneTree
# 위험 상황 시험: 빈 시험장에 상황을 하나씩 만들고 기체를 움직여 결과를 확인한다
# godot --headless --path . -s res://tools/scenario_test.gd -- [shots=폴더]
# 1 마기석 갈기 → 가스 → 드릴 불꽃 → 폭발로 선체가 다침
# 2 물 주머니 아래에서 위로 파면 물이 굴로 밀려듦
# 3 흙 동굴 천장이 넓으면 무너져 흙가루가 쏟아짐
# 4 용암에 닿으면 선체가 녹고 열이 오름
# 5 광맥을 갈면 가루를 빨아들이고, 마을에 오면 팔림
# 6 드릴 단계가 모자라면 흑요암이 안 뚫림, 올리면 뚫림

var game
var f := 0
var t := 0
var cur := 0
var args := {}
var results := []
var data := {}

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2: args[kv[0]] = kv[1]
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	physics_frame.connect(_tick)

func M(id: String) -> int: return game.sim.material_id(id)

func arena(fill_id: String) -> void:
	# 기체 둘레 120×120을 한 물질로 채우고 기체 자리만 비움
	var s: SandWorld = game.sim
	s.fill_rect(380, 200, 620, 420, M(fill_id))
	game.col.clear()

func place(x: float, y: float) -> void:
	var p = game.pod
	p.x = x; p.y = y; p.vx = 0; p.vy = 0
	p.reset_full(); p.alive = true
	game.state = "play"
	game.sim.fill_rect(int(x), int(y), int(x) + p.w - 1, int(y) + p.h - 1, M("air"))

func check(name: String, ok: bool, note: String) -> void:
	results.append([name, ok, note])
	print(("통과  " if ok else "실패  ") + name + " — " + note)

func _tick() -> void:
	if game.pod == null: return
	f += 1; t += 1
	var p = game.pod
	var s: SandWorld = game.sim
	var inp := {}
	match cur:
		0:
			if t == 1:
				arena("rock")
				place(500, 300)
				# 오른쪽에 마기석 덩어리
				s.fill_rect(507, 296, 520, 308, M("gasrock"))
				game.log_events.clear()
				data.hp0 = p.hp
			inp["right"] = true
			if t == 240 or p.hp < data.hp0 - 5:
				var booms := 0
				for e in game.log_events: if e[0] == "boom_hit": booms += 1
				check("마기 가스 폭발", p.hp < data.hp0 - 5 and booms > 0, "선체 %d→%d, 폭발에 맞은 횟수 %d" % [data.hp0, p.hp, booms])
				_shot("1_gas"); _next()
		1:
			if t == 1:
				arena("dirtwall")
				place(500, 330)
				# 기체 위 굴과 그 위 물 주머니
				s.fill_rect(495, 250, 515, 290, M("water"))
				s.fill_rect(500, 300, 506, 329, M("air"))
				data.w0 = 0
			if t == 2:
				p.y = 296
			if t < 120:
				inp["up"] = true
			if t == 300:
				var wn := 0
				for yy in range(300, 340):
					for xx in range(495, 512):
						if s.get_cell(xx, yy) == M("water"): wn += 1
				check("물이 굴로 밀려듦", wn > 40, "굴 안 물 칸 %d, 기체 잠김 %.2f" % [wn, p.swim])
				_shot("2_flood"); _next()
		2:
			if t == 1:
				arena("dirtwall")
				# 폭 40 넓은 흙 동굴, 바닥에 기체
				s.fill_rect(470, 280, 530, 320, M("air"))
				place(496, 314)
				data.dirt0 = int(s.counts().get("dirt", 0))
				game.col.note_area(500, 285, 30)
			if t % 30 == 0: game.col.note_area(500, 280, 30)
			if t == 420:
				var dn: int = int(s.counts().get("dirt", 0)) - int(data.dirt0)
				check("넓은 흙 천장 무너짐", dn > 30, "쏟아진 흙가루 %d칸, 대기 중 %d" % [dn, game.col.pending.size()])
				_shot("3_collapse"); _next()
		3:
			if t == 1:
				arena("rock")
				place(500, 300)
				s.fill_rect(495, 306, 515, 320, M("lava"))
				s.fill_rect(500, 306, 506, 306, M("rock"))
				data.hp0 = p.hp
			inp["down"] = true
			if t == 200:
				check("용암에 닿으면 녹음", p.hp < data.hp0 - 10 and p.heat > 20, "선체 %d→%d, 열 %d" % [data.hp0, p.hp, p.heat])
				_shot("4_lava"); _next()
		4:
			if t == 1:
				arena("dirtwall")
				place(500, 300)
				s.fill_rect(495, 306, 515, 330, M("moonore"))
				p.cargo.clear(); p.cargo_n = 0
			inp["down"] = true
			if t == 300:
				var n: int = p.cargo_n
				var v: int = p.cargo_value()
				var m0: int = game.money
				# 마을로 옮겨서 팔기
				p.x = 492; p.y = 80 - p.h - 1; p.vy = 0
				data.n = n; data.v = v; data.m0 = m0
			if t == 330:
				check("광석 모아 팔기", data.n > 50 and game.money >= data.m0 + data.v - 60 and p.cargo_n == 0, "모은 월은 가루 %d칸, 짐 값 %d, 금화 %d→%d" % [data.n, data.v, data.m0, game.money])
				_next()
		5:
			if t == 1:
				arena("darkstone")
				place(500, 300)
				p.lv.drill = 0
			inp["down"] = true
			if t == 120:
				data.y1 = p.y
				data.too = p.too_hard
				p.lv.drill = 1
			if t == 360:
				check("드릴 단계", data.too and data.y1 < 301 and p.y > data.y1 + 8, "1단계: 막힘=%s, 2단계로 %.0f칸 내려감" % [str(data.too), p.y - data.y1])
				_shot("6_tier"); _next()
		6:
			var ok := 0
			for r in results: if r[1]: ok += 1
			print("끝: %d / %d 통과" % [ok, results.size()])
			quit()
	game.test_input = inp

func _next() -> void:
	cur += 1; t = 0

func _shot(name: String) -> void:
	if not args.has("shots"): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [args.shots, name])
