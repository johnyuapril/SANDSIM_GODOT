extends SceneTree
# 불꽃 실험장 자동 사진: 상황 1~5를 차례로 띄우고 정해진 시간마다 찍는다
# godot --path . -s res://tools/fire_lab_shot.gd -- out=폴더
var lab
var f := 0
var out := "/tmp"
var sc := 1
const AT := [40, 120, 240]

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
	lab = load("res://fire_lab.tscn").instantiate()
	root.add_child(lab)
	physics_frame.connect(_tick)

func _tick() -> void:
	f += 1
	if f == 2: lab.load_scene(sc)
	if f in AT:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().get_region(Rect2i(10, 10, 1280, 720)).save_png("%s/s%d_%03d.png" % [out, sc, f])
	if f >= AT[-1] + 2:
		sc += 1; f = 0
		if sc > 5: quit()
