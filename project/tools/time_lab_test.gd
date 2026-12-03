extends SceneTree
# 시간 실험(렌더 실험장 12번) 자동 시험·녹화:
#   xvfb-run -a -s "-screen 0 1700x900x24" godot --path . --rendering-driver opengl3 -s res://tools/time_lab_test.gd -- out=폴더 [frames=1]
#   (--fixed-fps를 주면 빨리 흐름(time_scale) 시험이 안 맞음: 한 화면 프레임에 물리 1번으로 고정되기 때문)
# 부수고 태운 뒤 Q로 되감으면 칸이 그대로 돌아오는지, 갈래, 복원 붓. frames=1 이면 GIF용 연속 사진(반 크기)
var lab
var tl
var sim: SandWorld
var out := "/tmp"
var frames := false
var fno := 0
var ok_n := 0
var fail_n := 0

func _init() -> void:
	Engine.max_physics_steps_per_frame = 1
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
		await process_frame
		if frames and k % 2 == 0:
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
			img.save_png(out.path_join("frames/f%04d.png" % fno))
			fno += 1

func _run() -> void:
	sim = lab.sim
	tl = lab.tlab
	tl.auto_input = false
	lab.load_scene(12)
	await wait(70)
	ok(tl.settle == 0, "복원 기준이 찍힘")
	await shot("t1_start")
	var i0: int = sim.get_history_index() + sim.get_history_dropped()
	var before := sim.get_material_bytes()
	var b0 := sim.get_body_count()
	# 오두막에 불, 다리·메사·오두막 옆에 폭발
	for k in 6: sim.ignite(32 + k * 4, 140, 3)
	await wait(50)
	sim.explode(123, 103, 16, 9)
	await wait(30)
	sim.explode(220, 90, 16, 9)
	await wait(25)
	sim.explode(70, 150, 14, 9)
	await wait(150)
	await shot("t2_destroyed")
	var after := sim.get_material_bytes()
	var ch := 0
	for i in range(0, before.size(), 3):
		if before[i] != after[i]: ch += 1
	ok(ch > 300, "지형이 부서지고 탐 (표본 %d칸)" % ch)
	var end_i: int = sim.get_history_index()
	# Q 누르기 (녹화 땐 프레임마다 4틱)
	tl.manual = -4
	var guard := 0
	var mid := false
	while sim.get_history_index() + sim.get_history_dropped() > i0 and guard < 400:
		await wait(1)
		guard += 1
		if not mid and sim.get_history_index() < (end_i + i0) / 2:
			mid = true
			await shot("t3_rewinding")
	tl.manual = 0
	sim.history_seek(i0 - sim.get_history_dropped())
	await wait(20)
	await shot("t4_restored")
	ok(sim.get_material_bytes() == before, "되감으면 부서지고 탄 지형이 그대로 돌아옴")
	ok(sim.get_body_count() == b0, "날아간 몸체도 제자리 (%d)" % b0)
	# 조금 앞으로 가서 갈래
	tl.manual = 1
	await wait(10)
	tl.manual = 0
	tl.resume()
	await wait(30)
	ok(sim.get_history_length() < end_i + 1, "갈래: 미래 기록이 잘리고 새로 흐름")
	# 다시 부수고 복원 붓
	sim.explode(123, 103, 16, 9)
	await wait(60)
	await shot("t5_broken_again")
	var n := 0
	for k in 60:
		n += sim.restore_area(110 + (k % 6) * 5, 102, 14, 0.35)
		await wait(1)
	await wait(20)
	await shot("t6_brush")
	var now := sim.get_material_bytes()
	var W := sim.get_width()
	var diff := 0
	for y in range(96, 110):
		for x in range(100, 148):
			if now[y * W + x] != before[y * W + x]: diff += 1
	ok(diff < 150, "복원 붓으로 돌다리가 다시 생김 (%d칸 되돌림, 남은 차이 %d)" % [n, diff])
	# Q를 누르다 떼면 그 시점부터 바로 다시 흐름
	tl.hold_dir = -1
	await wait(30)
	var at_release: int = sim.get_history_index()
	ok(sim.is_time_frozen(), "Q 누르는 동안은 멈춰서 되감김")
	tl.hold_dir = 0
	await wait(20)
	ok(not sim.is_time_frozen() and sim.get_history_index() > at_release, "Q를 떼면 그 시점부터 다시 흐름")
	# 지금에서 W: 세상이 빨리 흐름
	var len0: int = sim.get_history_length() + sim.get_history_dropped()
	tl.hold_dir = 1
	await wait(60)
	var flowed: int = sim.get_history_length() + sim.get_history_dropped() - len0
	ok(tl.flowing and flowed > 120, "지금에서 W를 누르면 빨리 흐름 (화면 60프레임에 %d틱, x%.1f)" % [flowed, Engine.time_scale])
	tl.hold_dir = 0
	await wait(5)
	ok(Engine.time_scale == 1.0 and not sim.is_time_frozen(), "떼면 보통 속도로")
	print("TIMELAB %d ok %d fail" % [ok_n, fail_n])
	quit(1 if fail_n else 0)
