extends SceneTree
# 자연물 실험장을 머리 없이 찍는다: -- out=DIR [frames=N] [rand=K] [run=1]
#  rand=K: 무작위 장면 K개를 하나씩 찍음(씨앗 고정), grow=1: 나무 자라기 단계별로 찍기
var lab: Node
var out := "/tmp/nl"
var args := {}
var frame := 0
var stage := 0

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2: args[kv[0]] = kv[1]
	out = args.get("out", out)
	DirAccess.make_dir_recursive_absolute(out)
	lab = load("res://nature_lab.tscn").instantiate()
	root.add_child(lab)

func _snap(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(out + "/" + name + ".png")
	print("찍음 ", name, "  ", lab.info.text.replace("\n", " | "))

func _process(_d: float) -> bool:
	frame += 1
	var rand := int(args.get("rand", "0"))
	if args.has("forest"):
		if frame == 3:
			var it: Array = [lab._item("ground", {"seed": 4, "amp": 3, "base": 0.86})]
			var xs := [22, 62, 100, 140, 182, 222, 262, 300]
			for i in xs.size():
				it.append(lab._item("tree", {"x": xs[i], "seed": int(args.get("forest")) * 100 + i, "height": 46}))
			lab.items = it
			lab.rebuild()
		if frame == 6: _snap("forest"); return true
		return false
	if args.has("solo"):
		if frame == 3:
			lab.items = [lab._item("ground", {"seed": 4, "amp": 3, "base": 0.8}),
				lab._item("tree", {"x": 60, "seed": 21}), lab._item("tree", {"x": 150, "seed": 5, "height": 60, "trunk": 6}),
				lab._item("tree", {"x": 235, "kind": 1, "height": 50, "trunk": 3, "leaf": 6, "seed": 9}),
				lab._item("tree", {"x": 295, "kind": 3, "height": 18, "trunk": 2, "leaf": 5, "seed": 3}),
				lab._item("rock", {"x": 110, "w": 22, "h": 16, "seed": 8})]
			lab.rebuild()
		if frame == 6: _snap("solo"); return true
		return false
	if args.has("grow"):
		if frame == 3:
			lab.click_mode = 1
			lab.items = [lab._item("ground", {"seed": 4, "amp": 6})]; lab.rebuild()
			for spec in [[60, 1, 50, 3.0, 6.0], [165, 0, 78, 6.5, 9.0], [275, 3, 20, 2.0, 5.0]]:
				var x: int = spec[0]
				var p: Dictionary = lab.ng.defaults("tree"); p["x"] = x; p["y"] = lab.ng.surface_y(x); p["seed"] = x; p["grow"] = 0.0
				p["kind"] = spec[1]; p["height"] = spec[2]; p["trunk"] = spec[3]; p["leaf"] = spec[4]
				lab.growing.append({"p": p, "t": 0.0, "dur": 720.0})
		if frame in [20, 45, 70, 110, 170, 260, 400, 730] or (args.has("gif") and frame % 8 == 0): _snap("grow_%03d" % frame)
		return frame > 732
	if rand > 0:
		if frame % 6 == 1:
			seed(1000 + stage)
			lab._random_scene(); lab._refresh_list(); lab.rebuild()
		if frame % 6 == 4:
			_snap("rand_%02d" % stage); stage += 1
		return stage >= rand
	if frame == int(args.get("frames", "5")):
		_snap("lab")
		if args.get("run", "0") == "1": lab._set_run(true)
		else: return true
	if frame == int(args.get("frames", "5")) + 240:
		_snap("lab_run"); return true
	return false
