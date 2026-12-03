extends SceneTree
var lab
var f := 0
var sc := 1
var endf := 900
func _init() -> void:
	Engine.max_physics_steps_per_frame = 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("sc="): sc = int(a.substr(3))
		if a.begins_with("end="): endf = int(a.substr(4))
	lab = load("res://render_lab.tscn").instantiate()
	root.add_child(lab)
	physics_frame.connect(_tick)
func _tick() -> void:
	f += 1
	if f == 2: lab.load_scene(sc)
	if f % 100 == 0:
		print(f, " ", lab.sim.rigid_stats())
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().get_region(Rect2i(10, 10, 1280, 720)).save_png("/tmp/claude-0/lab/wb/s%d_%d.png" % [sc, f])
	if f > endf: quit()
