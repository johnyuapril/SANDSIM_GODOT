extends SceneTree
# 불 확인용: 플레이어 앞 나무 더미에 불을 붙이고 몇 장 찍는다. 불 속을 지나갈 때 체력도 기록
# godot --path . -s res://tools/fire_shot.gd -- out=폴더
var game
var f := 0
var out := "/tmp"
var hp0 := 0.0

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	physics_frame.connect(_tick)

func _tick() -> void:
	if game.player == null: return
	f += 1
	var p = game.player
	var gx := int(p.x) + 30
	var gy := int(p.y + p.h)
	if f == 3:
		game.sim.fill_rect(gx, gy - 6, gx + 24, gy - 1, game.sim.material_id("wood"))
		game.sim.ignite(gx + 2, gy - 3, 3)
		game.sim.ignite(gx + 20, gy - 3, 3)
	game.test_input = {"right": true} if f > 150 and f < 260 else {}
	game.test_aim = p.center() + Vector2(30, -5)
	if f == 150: hp0 = p.hp
	if f in [90, 140, 200]:
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var vs := Vector2(img.get_width(), img.get_height())
		var sp: Vector2 = (Vector2(gx + 12, gy - 6)) * game.CELL - game.cam.position + vs * 0.5
		var c := img.get_region(Rect2i(int(sp.x) - 200, int(sp.y) - 130, 400, 200))
		c.save_png("%s/fire%d.png" % [out, f])
	if f == 420:
		print("불 지나가기 전 체력 %.0f, 뒤 %.0f, 살아있음=%s" % [hp0, p.hp, str(p.alive)])
		quit()
