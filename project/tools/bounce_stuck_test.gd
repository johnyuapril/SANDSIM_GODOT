extends SceneTree
# 끼임 시험: 거친 벽·바위·경사판 위에 탱탱볼 24개를 여러 각도로 쏘고, 남은 탄 수와 위아래 떨림(속도 부호가 매 프레임 뒤집힘)을 센다
# godot --headless --path . -s res://tools/bounce_stuck_test.gd -- [w=ball] [out=DIR]
var lab
var f := 0
var wid := "ball"
var out := ""
var flips := 0
var prev := PackedFloat32Array()
var lastflip := {}
func _init() -> void:
	Engine.max_physics_steps_per_frame = 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("w="): wid = a.substr(2)
		if a.begins_with("out="): out = a.substr(4)
	lab = load("res://render_lab.tscn").instantiate()
	root.add_child(lab)
	physics_frame.connect(_tick)
func _tick() -> void:
	f += 1
	var b = lab.blab
	if f == 3:
		lab.tabs.current_tab = 1
		b.walls.clear()
		b._add_template(2, Vector2(90, 120)); b._add_template(3, Vector2(200, 140)); b._add_template(1, Vector2(260, 70))
		b._add_template(3, Vector2(150, 60)); b.walls[3]["w"] = 20; b.walls[3]["h"] = 16; b.walls[3]["rough"] = 6
		b.wsel = wid
	if f >= 10 and f < 250 and f % 10 == 0:
		var k := f / 10
		b.gun = Vector2(20 + (k % 3) * 100, 20); b.aim = Vector2(cos(0.3 + k * 0.4), sin(0.3 + k * 0.4)); b.fire_once()
	var pr: PackedFloat32Array = lab.sim.get_projectiles()
	if pr.size() == prev.size():
		for i in range(0, pr.size(), 9):
			var a := pr[i + 3]; var c := prev[i + 3]
			if a * c < 0 and absf(a) > 0.2 and absf(c) > 0.2:
				if lastflip.get(i, -10) >= f - 2: flips += 1   # 2프레임 안에 또 뒤집힘 = 떨림
				lastflip[i] = f
	if pr.size() != prev.size(): lastflip.clear()
	prev = pr
	if f in [300, 600, 900]:
		print("frame %d: 남은 탄 %d, 떨림 %d" % [f, pr.size() / 9, flips])
		if out != "":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().get_region(Rect2i(10, 10, 1280, 720)).save_png("%s/st_%d.png" % [out, f])
	if f > 902: quit()
