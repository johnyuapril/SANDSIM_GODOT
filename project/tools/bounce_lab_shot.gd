extends SceneTree
# 반동 탭 자동 사진: 반동 탭을 열고 탱탱볼·표창을 쏜 뒤 화면 전체를 찍는다
# godot --path . -s res://tools/bounce_lab_shot.gd -- out=폴더
var lab
var f := 0
var out := "/tmp"
func _init() -> void:
	Engine.max_physics_steps_per_frame = 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
	lab = load("res://render_lab.tscn").instantiate()
	root.add_child(lab)
	physics_frame.connect(_tick)
func _tick() -> void:
	f += 1
	var b = lab.blab
	if f == 3:
		lab.tabs.current_tab = 1
		b._add_template(11, Vector2(250, 150)); b._add_template(2, Vector2(120, 135)); b._add_template(6, Vector2(60, 125))
		b._refresh_walls()
	if f == 8:
		b.gun = Vector2(30, 40); b.aim = Vector2(1, 0.4); b.fire_once()
	if f == 20: b.aim = Vector2(1, 0.1); b.fire_once()
	if f == 40:
		b.wsel = "star"; b.aim = Vector2(1, 0.7); b.fire_once()
	if f == 200: lab.tabs.get_child(1).scroll_vertical = 700
	if f in [60, 150, 260]:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/b_%d.png" % [out, f])
	if f > 262: quit()
