extends SceneTree
# 자연물 생성기 시험: godot --headless --path project -s res://tools/nature_test.gd
# 1) 바닥을 열 범위로 나눠 그려도 한 번에 그린 것과 같다(실시간 이어 붙이기)
# 2) 나무를 grow 0→1로 여러 번 부른 결과 = 한 번에 다 자란 나무
# 3) 걸린 시간
const NatureMats := preload("res://naturegen/nature_mats.gd")
var fails := 0

func _mk() -> SandWorld:
	var s := SandWorld.new()
	s.materials_path = NatureMats.merged_path("res://sandsim/data/materials_lab.json")
	s.reactions_path = "res://sandsim/data/reactions_lab.json"
	s.grid_width = 320; s.grid_height = 180; s.res = 1; s.running = false; s.rigid_bodies = false
	root.add_child(s); s.setup()
	return s

func _same(a: SandWorld, b: SandWorld) -> int:
	var d := 0
	for y in 180:
		for x in 320:
			if a.get_cell(x, y) != b.get_cell(x, y): d += 1
	return d

func _check(name: String, ok: bool, extra := "") -> void:
	print(("통과 " if ok else "실패 ") + name + " " + extra)
	if not ok: fails += 1

func _initialize() -> void:
	var a := _mk(); var b := _mk()
	var ga := NatureGen.new(); ga.attach(a)
	var gb := NatureGen.new(); gb.attach(b)
	var gp := {"seed": 7, "caves": 0.4, "ox": 1234}
	ga.generate("ground", gp)
	for x0 in range(0, 320, 37):
		var p := gp.duplicate(); p["x0"] = x0; p["x1"] = min(319, x0 + 36)
		gb.generate("ground", p)
	_check("바닥 나눠 그리기", _same(a, b) == 0, "다른 칸 %d" % _same(a, b))
	var tp := {"x": 100, "y": gb.surface_y(100), "seed": 5, "grow": 1.0}
	ga.generate("tree", tp)
	var cells := PackedInt32Array()
	for i in 61:
		var p2 := tp.duplicate(); p2["grow"] = i / 60.0
		if cells.size() > 0: gb.erase_cells(cells, int(tp["y"]))
		gb.generate("tree", p2)
		cells = gb.last_cells()
	_check("나무 자라기 ≈ 다 자란 나무 (5칸 이하 차이)", _same(a, b) <= 5, "다른 칸 %d" % _same(a, b))
	var t := {}
	for k in ["ground", "cliff", "rock", "tree", "water"]:
		var p3: Dictionary = {"x": 200}
		var t0 := Time.get_ticks_usec()
		for i in 20: ga.generate(k, p3)
		t[k] = (Time.get_ticks_usec() - t0) / 20000.0
	print("한 번 걸린 시간(ms, 320x180): ", t)
	# 바위 떨구기: 공중에 만든 바위는 떨어진다(강체) — 여기서는 칸이 생기는지만
	var r: Rect2i = ga.generate("rock", {"x": 60, "y": 30, "w": 12, "h": 10})
	_check("공중 바위", r.size.x > 5, str(r))
	print("실패 %d" % fails)
	quit(1 if fails > 0 else 0)
