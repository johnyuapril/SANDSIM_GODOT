extends SceneTree
# 머리 없는 Godot에서 확장이 불러와지고 시뮬이 도는지 확인: godot --headless -s res://tests/smoke.gd
func _init() -> void:
	var ok := true
	var sim := SandWorld.new()
	if not sim.setup():
		print("FAIL setup"); quit(1); return
	var W := sim.get_width(); var H := sim.get_height()
	sim.fill_rect(0, H - 20, W - 1, H - 1, sim.material_id("rock"))
	sim.paint(150, 150, 30, sim.material_id("water"))
	sim.paint(400, 150, 20, sim.material_id("sand"))
	var w0: int = sim.counts().get("water", 0)
	var t0 := Time.get_ticks_usec()
	sim.step(300)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / 300.0
	var c := sim.counts()
	print("water ", w0, " -> ", c.get("water", 0), ", sand ", c.get("sand", 0), ", ", "%.2f ms/step" % ms)
	# 물이 바닥까지 내려와 퍼졌는지
	var bottom := 0
	for x in range(W):
		if sim.get_cell(x, H - 21) == sim.material_id("water"): bottom += 1
	print("water cells on floor row: ", bottom)
	if bottom < 100: ok = false
	sim.explode(400, H - 25, 10, 4.0)
	sim.ignite(150, H - 30, 5)
	sim.step(60)
	var img := sim.render_image()
	print("image ", img.get_width(), "x", img.get_height())
	img.save_png("/tmp/smoke.png")
	print("PASS" if ok else "FAIL")
	sim.free()
	quit(0 if ok else 1)
