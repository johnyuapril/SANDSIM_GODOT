extends SceneTree
# 스프라이트 확인용: 시작 지점에서 몇 가지 동작을 하며 플레이어 주변을 찍는다
# godot --path . -s res://tools/sprite_shot.gd -- out=폴더
var game
var f := 0
var out := "/tmp"
var plan := [[30, {}], [40, {"right": true}], [20, {"right": true, "jump": true}], [16, {"right": true}], [30, {"left": true}], [90, {}], [40, {}]]
var step := 0
var left := 0

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	physics_frame.connect(_tick)

func _tick() -> void:
	if game.player == null: return
	f += 1
	if f == 2:
		var e = Enemy.make(game.T, "crawler", game.player.x + 40, game.player.y)
		game.enemies.append(e)
		for t in [["flyer", 60, -20], ["gunner", 80, -6]]:
			var e2 = Enemy.make(game.T, t[0], game.player.x + t[1], game.player.y + t[2])
			game.enemies.append(e2)
		game.medkits.append(game.player.center() + Vector2(20, 3))
	if step == plan.size() - 1 and left == 89:
		var ex: Rect2 = game.stage.exit_rect
		game.player.x = ex.position.x - 30; game.player.y = ex.end.y - 14
	if left <= 0:
		if step >= plan.size(): quit(); return
		left = plan[step][0]; game.test_input = plan[step][1]; step += 1
	left -= 1
	game.test_aim = game.player.center() + Vector2(30 if step % 2 == 0 else -30, -8)
	if left == 0:
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var vs := Vector2(img.get_width(), img.get_height())
		var sp: Vector2 = game.player.center() * game.CELL - game.cam.position + vs * 0.5
		var r := Rect2i(int(sp.x) - 120, int(sp.y) - 70, 240, 140)
		var c := img.get_region(r)
		c.resize(720, 420, Image.INTERPOLATE_NEAREST)
		c.save_png("%s/s%d.png" % [out, step])
		img.save_png("%s/full%d.png" % [out, step])
