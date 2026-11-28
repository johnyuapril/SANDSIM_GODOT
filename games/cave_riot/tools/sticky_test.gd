extends SceneTree
# 접착폭탄 시험: 흙벽 막이에 붙여 터뜨리면 사람이 지나갈 구멍이 나는지
func _init() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await physics_frame
	var p = game.player
	p.x = 500; p.y = game.stage.floor_y[503] - 15
	for e in game.enemies: e.alive = false
	var dw: int = game.sim.material_id("dirtwall")
	var count := func() -> int:
		var n := 0
		for y in range(200, 300):
			for x in range(522, 536):
				if game.sim.get_cell(x, y) == dw: n += 1
		return n
	var before: int = count.call()
	p.weapon = 4
	for i in 40: await physics_frame
	game.test_aim = Vector2(530, p.y + 6)
	game.test_input = {"fire": true}
	await physics_frame
	await physics_frame
	print("탄 ", game.shots.list.size(), " 무기 ", p.weapon, " state ", game.state)
	game.test_input = {"none": true}
	var stuck := false
	for i in 30:
		await physics_frame
		for s in game.shots.list:
			if s.kind == game.shots.STICKY and s.stuck: stuck = true
	var booms := [0]
	game.sim.exploded.connect(func(_a, _b, _c, _d): booms[0] += 1)
	game.shots.detonate_sticky()
	for i in 20: await physics_frame
	var after: int = count.call()
	print("붙음=%s 폭발=%d 흙벽 %d → %d" % [stuck, booms[0], before, after])
	# 구멍으로 지나갈 수 있나
	game.test_input = {"right": true}
	for i in 120: await physics_frame
	var f0: int = game.stage.floor_y[525]
	for y in range(f0 - 30, f0 + 2):
		var row := ""
		for x in range(512, 545):
			var m: int = game.sim.get_cell(x, y)
			var k: int = game.T.kind[m] if m >= 0 else 3
			row += "@" if (p.rect().has_point(Vector2(x + 0.5, y + 0.5))) else (".#~*f"[k] if k < 5 else "?")
		print(row)
	print("지나감=%s x=%d" % [p.x > 540, p.x])
	quit()
