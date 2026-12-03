extends SceneTree
# 렌더 실험장 자동 사진: 상황들을 차례로 띄우고 정해진 시간마다 찍는다
# godot --path . -s res://tools/render_lab_shot.gd -- out=폴더
var lab
var f := 0
var out := "/tmp"
var sc := 1
var last := 11
var silv := 0.0
var dots := -1.0
var AT := [40, 120, 240]

func _init() -> void:
	Engine.max_physics_steps_per_frame = 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		if a.begins_with("from="): sc = int(a.substr(5))
		if a.begins_with("to="): last = int(a.substr(3))
		if a.begins_with("sil="): silv = float(a.substr(4))
		if a.begins_with("dots="): dots = float(a.substr(5))
		if a == "seq=1": AT = range(200, 260)
		if a == "seq=2": AT = range(60, 360)
		if a.begins_with("at="): AT = [int(a.substr(3))]
		if a.begins_with("rng="):
			var r: PackedStringArray = a.substr(4).split("-")
			AT = range(int(r[0]), int(r[1]) + 1, int(r[2]) if r.size() > 2 else 1)
	lab = load("res://render_lab.tscn").instantiate()
	root.add_child(lab)
	physics_frame.connect(_tick)

func _tick() -> void:
	f += 1
	if f == 2:
		lab.load_scene(sc)
		lab.P("sil", silv)
		if dots > 0.0: lab.P("pf_dots", dots)
		if OS.get_cmdline_user_args().has("frozen=1"): lab.P("pf_rise", 0.0)
		if OS.get_cmdline_user_args().has("raw=1"): lab.P("on", 0.0)
		for a in OS.get_cmdline_user_args():
			if a.begins_with("p:"):
				var kv: PackedStringArray = a.substr(2).split("=")
				lab.P(kv[0], float(kv[1]))
	if f in AT:
		var idx: int = AT.find(f)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().get_region(Rect2i(10, 10, 1280, 720)).save_png("%s/s%d_%d.png" % [out, sc, idx])
		if OS.get_cmdline_user_args().has("tex=1"):
			lab.sim.get_material_texture().get_image().save_png("%s/m%d_%d.png" % [out, sc, idx])
			lab.sim.get_fire_field_texture().get_image().save_png("%s/ff%d_%d.png" % [out, sc, idx])
			lab.sim.get_gas_field_texture().get_image().save_png("%s/gf%d_%d.png" % [out, sc, idx])
	if f >= AT[-1] + 2:
		sc += 1; f = 0
		if sc > last: quit()
