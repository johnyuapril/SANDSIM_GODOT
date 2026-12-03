extends SceneTree
# "나만 시간 밖"(렌더 실험장 16번) 자동 시험·녹화:
#   xvfb-run -a -s "-screen 0 1700x900x24" godot --path . --rendering-driver opengl3 -s res://tools/tether_test.gd -- out=폴더 [frames=1]
# 1) 다리를 태워 몬스터를 용암에 떨어뜨린 뒤 되감으면 몬스터가 다리 위로 살아 돌아옴, 주인공은 그대로
# 2) L로 묶고 되감으면 다리만 돌아오고 몬스터는 쓰러진 채, 주인공은 돌아온 다리를 건넘
var lab
var tl
var oot
var sim: SandWorld
var out := "/tmp"
var frames := false
var fno := 0
var ok_n := 0
var fail_n := 0
var top := 0

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		if a == "frames=1": frames = true
	if frames: DirAccess.make_dir_recursive_absolute(out.path_join("frames"))
	lab = load("res://render_lab.tscn").instantiate()
	root.add_child(lab)
	_run.call_deferred()

func ok(c: bool, m: String) -> void:
	print(("OK   " if c else "FAIL ") + m)
	if c: ok_n += 1
	else: fail_n += 1

func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(n + ".png"))

func wait(n: int) -> void:
	for k in n:
		await physics_frame
		if frames and k % 2 == 0:
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
			img.save_png(out.path_join("frames/f%04d.png" % fno))
			fno += 1

func fabs() -> int: return sim.get_history_dropped() + sim.get_history_index()

func bridge_wood() -> int:
	var w := sim.material_id("wood")
	var n := 0
	for x in range(121, 180):
		for y in range(top, top + 3):
			if sim.get_cell(x, y) == w: n += 1
	return n

# 몬스터가 다리 위에 오면 그 프레임을 돌려주고, 다리에 불을 붙여 몬스터가 쓰러질 때까지
func burn_bridge(m) -> int:
	var g := 0
	while m.pos.x > 160 and g < 600:
		await wait(1); g += 1
	var fa := fabs()
	for x in range(124, 178, 5): sim.ignite(x, top + 1, 3)
	g = 0
	while m.alive and g < 900:
		await wait(1); g += 1
	await wait(60)
	return fa

func rewind_to(f: int) -> void:
	tl.manual = -4
	var g := 0
	while fabs() > f and g < 500:
		await wait(1); g += 1
	tl.manual = 0
	await wait(1)
	await shot_hold()

func shot_hold() -> void:
	await wait(20)   # 멈춘 채 잠깐 보여 줌

func walk(dx: int, to_x: float) -> void:
	oot.in_x = dx
	var g := 0
	while (oot.player.pos.x - to_x) * dx < 0 and g < 600:
		await wait(1); g += 1
	oot.in_x = 0

func _run() -> void:
	sim = lab.sim
	tl = lab.tlab
	oot = lab.oot
	tl.auto_input = false
	oot.auto_input = false
	top = lab.GH - 15 - 30
	# --- 1) 묶지 않고 되감기 ---
	lab.load_scene(16)
	await wait(50)
	var m = oot.monsters[0]
	ok(oot.player.on_ground and m.on_ground, "주인공과 몬스터가 땅에 섬")
	var w0 := bridge_wood()
	var fa: int = await burn_bridge(m)
	await shot("o1_burned")
	ok(not m.alive, "다리가 타서 몬스터가 쓰러짐 (y %.0f)" % m.pos.y)
	ok(bridge_wood() < w0 * 0.7, "다리가 탐 (나무 %d → %d칸)" % [w0, bridge_wood()])
	await walk(1, 100.0)
	var pp: Vector2 = oot.player.pos
	await rewind_to(fa)
	await shot("o2_rewound")
	ok(m.alive and m.pos.y <= top + 0.5, "되감으니 몬스터가 다리 위에 살아 돌아옴 (%.0f, %.0f)" % [m.pos.x, m.pos.y])
	ok(bridge_wood() > w0 * 0.9, "다리도 돌아옴 (%d칸)" % bridge_wood())
	ok(oot.player.pos.distance_to(pp) < 1.0, "주인공은 되감기에 안 따라감")
	tl.resume()
	await wait(30)
	ok(m.alive and not sim.is_time_frozen(), "손을 떼니 몬스터가 다시 걸음")
	# --- 2) 묶고 되감기 ---
	lab.load_scene(16)
	await wait(50)
	m = oot.monsters[0]
	fa = await burn_bridge(m)
	ok(not m.alive, "다리를 또 태워 몬스터가 쓰러짐")
	await walk(1, 116.0)
	oot.toggle_tether()
	ok(m.tethered, "L로 몬스터를 묶음 (거리 %.0f)" % m.pos.distance_to(oot.player.pos))
	await wait(20)
	var mp: Vector2 = m.pos
	await shot("o3_tethered")
	await rewind_to(fa)
	await shot("o4_tethered_rewound")
	ok(bridge_wood() > w0 * 0.9, "다리는 돌아옴 (%d칸)" % bridge_wood())
	ok(not m.alive and m.pos.distance_to(mp) < 2.0, "묶인 몬스터는 쓰러진 채 그 자리 (%.0f, %.0f)" % [m.pos.x, m.pos.y])
	tl.resume()
	await walk(1, 200.0)
	await shot("o5_crossed")
	ok(oot.player.pos.x >= 199.0 and oot.player.pos.y <= top + 0.5, "주인공이 돌아온 다리를 건넘 (%.0f, %.0f)" % [oot.player.pos.x, oot.player.pos.y])
	print("결과: %d 통과, %d 실패" % [ok_n, fail_n])
	quit(1 if fail_n > 0 else 0)
