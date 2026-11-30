extends Node2D
# 자연물 실험장: 바닥·절벽·바위·나무·물 생성기(C++ NatureGen)의 값을 슬라이더로 맞춘다.
# 조작: 왼쪽 클릭 = "클릭하면" 고른 동작(고른 것 옮기기 / 나무 심기(자라남) / 바위 떨구기 / 불 / 폭발)
#       오른쪽 클릭 = 불 · 스페이스 = 시뮬 돌리기/멈춤 · R = 다시 그리기 · N = 무작위 장면 · Delete = 고른 것 지우기
# 값 저장: res://naturegen/nature_lab_scene.json (실험장 전용 파일이라 내려받아 덮어써도 지워지지 않음)

const NatureMats := preload("res://naturegen/nature_mats.gd")
const SAVE := "res://naturegen/nature_lab_scene.json"
const GW := 320
const GH := 180
const SC := 4.0
const ORDER := {"ground": 0, "cliff": 1, "rock": 2, "tree": 3, "water": 4}
const CLICK := ["고른 것 옮기기", "나무 심기 (자라남)", "바위 떨구기", "불 붙이기", "폭발"]

var sim: SandWorld
var ng: NatureGen
var items: Array = []        # {kind, on, p: {값}}
var sel := 0
var dirty := true
var running := false
var click_mode := 0
var growing: Array = []      # 실시간으로 자라는 나무 {p, t, dur}
var ms_total := 0.0
var ms_each: Array = []

var list: ItemList
var pbox: VBoxContainer
var info: Label
var run_btn: CheckButton

func _ready() -> void:
	sim = SandWorld.new()
	sim.materials_path = NatureMats.merged_path("res://sandsim/data/materials_lab.json")
	sim.reactions_path = "res://sandsim/data/reactions_lab.json"
	sim.grid_width = GW
	sim.grid_height = GH
	sim.res = 1
	sim.cell_size = SC
	sim.position = Vector2(10, 10)
	sim.running = false
	add_child(sim)
	if not sim.is_ready_world(): sim.setup()
	ng = NatureGen.new()
	ng.attach(sim)
	_load()
	if items.is_empty(): _default_scene()
	_build_ui()
	_refresh_list()

# ---------------- 장면 ----------------
func _item(kind: String, over: Dictionary = {}) -> Dictionary:
	var p: Dictionary = ng.defaults(kind)
	for k in over: p[k] = over[k]
	return {"kind": kind, "on": true, "p": p}

func _default_scene() -> void:
	items = [
		_item("ground", {"seed": 11}),
		_item("cliff", {"x": 230, "height": 55, "width": 40, "face": 0, "seed": 5}),
		_item("rock", {"x": 150, "w": 26, "h": 18, "seed": 8}),
		_item("tree", {"x": 60, "height": 52, "seed": 21}),
		_item("tree", {"x": 290, "kind": 1, "height": 40, "trunk": 3, "leaf": 6, "seed": 9}),
		_item("tree", {"x": 105, "kind": 3, "height": 16, "trunk": 2, "leaf": 5, "seed": 3}),
		_item("water", {}),
	]
	sel = 0

func _random_scene() -> void:
	var r := RandomNumberGenerator.new(); r.randomize()
	items = [_item("ground", {"seed": r.randi() % 99999, "amp": r.randf_range(8, 40), "freq": r.randf_range(0.006, 0.025), "rough": r.randf_range(0.1, 0.8), "soil": r.randi_range(6, 20), "caves": r.randf_range(0, 0.5) if r.randf() < 0.5 else 0.0})]
	if r.randf() < 0.7:
		items.append(_item("cliff", {"x": r.randi_range(60, 260), "height": r.randi_range(30, 80), "width": r.randi_range(20, 70), "face": r.randi() % 2, "overhang": r.randi_range(0, 16), "ledges": r.randi_range(0, 3), "seed": r.randi() % 99999}))
	for i in r.randi_range(1, 3):
		items.append(_item("rock", {"x": r.randi_range(10, 310), "w": r.randi_range(10, 40), "h": r.randi_range(8, 28), "rough": r.randf_range(0.1, 0.45), "tilt": r.randi_range(-20, 20), "mat": r.randi() % 3, "seed": r.randi() % 99999}))
	for i in r.randi_range(2, 6):
		var k := r.randi() % 4
		items.append(_item("tree", {"x": r.randi_range(10, 310), "kind": k, "height": r.randi_range(14, 26) if k == 3 else r.randi_range(28, 70), "trunk": r.randf_range(2, 5), "angle": r.randi_range(18, 45), "lean": r.randi_range(-12, 12), "seed": r.randi() % 99999}))
	items.append(_item("water", {"liquid": 0 if r.randf() < 0.8 else r.randi() % 6, "fill": r.randf_range(0.4, 1.0)}))
	sel = 0

func _sorted() -> Array:
	var idx := range(items.size())
	idx.sort_custom(func(a, b): return ORDER[items[a]["kind"]] < ORDER[items[b]["kind"]] or (ORDER[items[a]["kind"]] == ORDER[items[b]["kind"]] and a < b))
	return idx

func rebuild() -> void:
	dirty = false
	growing.clear()
	sim.clear()
	ms_total = 0.0
	ms_each = []; ms_each.resize(items.size())
	for i in _sorted():
		var it: Dictionary = items[i]
		if not it["on"]: ms_each[i] = 0.0; continue
		ng.generate(it["kind"], it["p"])
		ms_each[i] = ng.last_ms(); ms_total += ng.last_ms()
	_info()

# ---------------- 실시간 ----------------
func _physics_process(_dt: float) -> void:
	if dirty: rebuild()
	for g in growing.duplicate():
		g["t"] += 1.0
		var p: Dictionary = g["p"]
		p["grow"] = clampf(g["t"] / g["dur"], 0.0, 1.0)
		# 나무 전체가 커지므로 앞 모습을 지우고 다시 그린다(지운 칸 = 지난번에 그린 칸 중 아직 나무·풀인 것)
		if g.has("cells"): ng.erase_cells(g["cells"], int(p["y"]))
		ng.generate("tree", p)
		g["cells"] = ng.last_cells()
		g["ms"] = ng.last_ms()
		if p["grow"] >= 1.0: growing.erase(g)
	if growing.size() > 0 or Engine.get_physics_frames() % 30 == 0: _info()

func _info() -> void:
	if info == null: return
	var t := "장면 전체 생성: %.2f ms (%d개)\n" % [ms_total, items.size()]
	if sel >= 0 and sel < ms_each.size() and ms_each[sel] != null: t += "고른 것: %.2f ms\n" % ms_each[sel]
	if growing.size() > 0: t += "자라는 나무 %d그루 (한 번 부르기 %.2f ms)\n" % [growing.size(), growing[0].get("ms", 0.0)]
	t += "시뮬: %s · 활성 칸 %d" % ["돌아감" if running else "멈춤", sim.get_active_cells()]
	info.text = t

func _cell(pos: Vector2) -> Vector2i:
	var c := (pos - sim.position) / SC
	return Vector2i(int(floor(c.x)), int(floor(c.y)))

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed:
		var c := _cell(ev.position)
		if c.x < 0 or c.y < 0 or c.x >= GW or c.y >= GH: return
		if ev.button_index == MOUSE_BUTTON_RIGHT: sim.ignite(c.x, c.y, 3); return
		if ev.button_index != MOUSE_BUTTON_LEFT: return
		match click_mode:
			0: _move_sel(c)
			1:
				var p: Dictionary = ng.defaults("tree")
				if sel < items.size() and items[sel]["kind"] == "tree": p = (items[sel]["p"] as Dictionary).duplicate()
				p["x"] = c.x; p["y"] = ng.surface_y(c.x); p["seed"] = randi() % 99999; p["grow"] = 0.0   # 밑동 높이를 고정(뿌리가 땅을 바꿔도 같은 자리에서 자람)
				growing.append({"p": p, "t": 0.0, "dur": 720.0})   # 12초 동안 자람
			2:
				var p2: Dictionary = ng.defaults("rock")
				if sel < items.size() and items[sel]["kind"] == "rock": p2 = (items[sel]["p"] as Dictionary).duplicate()
				p2["x"] = c.x; p2["y"] = c.y; p2["seed"] = randi() % 99999
				ng.generate("rock", p2)
				if not running: _set_run(true)   # 떨어지는 걸 보이게
				_info()
			3: sim.ignite(c.x, c.y, 3)
			4: sim.explode(c.x, c.y, 10, 4.0)
	if ev is InputEventMouseMotion and click_mode == 0 and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT):
		var c2 := _cell(ev.position)
		if c2.x >= 0 and c2.x < GW: _move_sel(c2)
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_SPACE: _set_run(not running)
			KEY_R: dirty = true
			KEY_N: _random_scene(); _refresh_list(); dirty = true
			KEY_DELETE: _del_sel()

func _move_sel(c: Vector2i) -> void:
	if sel < 0 or sel >= items.size(): return
	var p: Dictionary = items[sel]["p"]
	if p.has("x"):
		p["x"] = c.x
		if items[sel]["kind"] == "rock" and float(p.get("y", -1)) >= 0: p["y"] = c.y
		dirty = true
		_refresh_params()

func _set_run(v: bool) -> void:
	running = v
	sim.running = v
	if run_btn: run_btn.set_pressed_no_signal(v)
	_info()

# ---------------- 저장 ----------------
func _save() -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f == null: info.text = "저장 못 함: " + SAVE; return
	f.store_string(JSON.stringify({"items": items}, "  "))
	info.text = "저장함: " + SAVE

func _load() -> void:
	if not FileAccess.file_exists(SAVE): return
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if d is Dictionary and d.get("items") is Array:
		items = []
		for it in d["items"]:
			if it is Dictionary and ORDER.has(it.get("kind", "")):
				var x := _item(it["kind"], it.get("p", {}))
				x["on"] = it.get("on", true)
				items.append(x)

# ---------------- UI ----------------
func _build_ui() -> void:
	var ui := CanvasLayer.new(); add_child(ui)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(GW * SC + 30, 10)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var fit := func() -> void:
		var vs := get_viewport().get_visible_rect().size
		scroll.size = Vector2(max(340.0, vs.x - scroll.position.x - 10.0), max(100.0, vs.y - 20.0))
	fit.call()
	get_viewport().size_changed.connect(fit)
	ui.add_child(scroll)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(320, 0)
	box.add_theme_constant_override("separation", 4)
	scroll.add_child(box)
	_head(box, "자연물 실험장")
	var row := HBoxContainer.new(); box.add_child(row)
	for k in ["cliff", "rock", "tree"]:
		_btn(row, "+" + ng.kind_name(k), func() -> void: items.append(_item(k, {"x": GW / 2, "seed": randi() % 99999})); sel = items.size() - 1; _refresh_list(); dirty = true)
	if not _has("water"): _btn(row, "+물", func() -> void: items.append(_item("water")); sel = items.size() - 1; _refresh_list(); dirty = true)
	row = HBoxContainer.new(); box.add_child(row)
	_btn(row, "무작위 장면 (N)", func() -> void: _random_scene(); _refresh_list(); dirty = true)
	_btn(row, "처음 장면", func() -> void: _default_scene(); _refresh_list(); dirty = true)
	_btn(row, "저장", _save)
	row = HBoxContainer.new(); box.add_child(row)
	run_btn = CheckButton.new(); run_btn.text = "시뮬 돌리기 (스페이스)"
	run_btn.toggled.connect(func(v: bool) -> void: _set_run(v))
	row.add_child(run_btn)
	_btn(row, "다시 그리기 (R)", func() -> void: dirty = true)
	var crow := HBoxContainer.new(); box.add_child(crow)
	var cl := Label.new(); cl.text = "클릭하면:"; crow.add_child(cl)
	var opt := OptionButton.new()
	for t in CLICK: opt.add_item(t)
	opt.item_selected.connect(func(i: int) -> void: click_mode = i)
	crow.add_child(opt)
	info = Label.new(); box.add_child(info)
	_head(box, "놓인 것 (고르면 아래에 값)")
	list = ItemList.new(); list.custom_minimum_size = Vector2(320, 150)
	list.item_selected.connect(func(i: int) -> void: sel = i; _refresh_params(); _info())
	box.add_child(list)
	row = HBoxContainer.new(); box.add_child(row)
	_btn(row, "켜기/끄기", func() -> void:
		if sel < items.size(): items[sel]["on"] = not items[sel]["on"]; _refresh_list(); dirty = true)
	_btn(row, "씨앗 바꾸기", func() -> void:
		if sel < items.size() and items[sel]["p"].has("seed"): items[sel]["p"]["seed"] = randi() % 99999; _refresh_params(); dirty = true)
	_btn(row, "복사", func() -> void:
		if sel < items.size():
			var c: Dictionary = items[sel].duplicate(true); c["p"]["x"] = float(c["p"].get("x", 0)) + 30; c["p"]["seed"] = randi() % 99999
			items.append(c); sel = items.size() - 1; _refresh_list(); dirty = true)
	_btn(row, "지우기", _del_sel)
	pbox = VBoxContainer.new(); box.add_child(pbox)

func _has(kind: String) -> bool:
	for it in items:
		if it["kind"] == kind: return true
	return false

func _del_sel() -> void:
	if sel < 0 or sel >= items.size() or items[sel]["kind"] == "ground": return
	items.remove_at(sel); sel = clampi(sel, 0, items.size() - 1); _refresh_list(); dirty = true

func _refresh_list() -> void:
	if list == null: return
	list.clear()
	var n := {}
	for it in items:
		var k: String = it["kind"]; n[k] = n.get(k, 0) + 1
		var name := ng.kind_name(k) + ("" if k == "ground" or k == "water" else " %d" % n[k])
		if k == "tree": name += " (" + ["활엽수", "침엽수", "죽은 나무", "덤불"][int(it["p"].get("kind", 0))] + ")"
		if not it["on"]: name += " - 꺼짐"
		list.add_item(name)
	sel = clampi(sel, 0, items.size() - 1)
	if items.size() > 0: list.select(sel)
	_refresh_params()

const HIDE := {"ground": ["x0", "x1"], "water": ["x0", "x1"]}

func _refresh_params() -> void:
	if pbox == null: return
	for c in pbox.get_children(): c.queue_free()
	if sel < 0 or sel >= items.size(): return
	var it: Dictionary = items[sel]
	var p: Dictionary = it["p"]
	_head(pbox, ng.kind_name(it["kind"]) + " 값")
	for d in ng.params_info(it["kind"]):
		var key: String = d["key"]
		if key in HIDE.get(it["kind"], []): continue
		var lab := Label.new(); pbox.add_child(lab)
		if d.has("options"):
			var o := OptionButton.new()
			for t in d["options"]: o.add_item(t)
			o.selected = int(p.get(key, d["default"]))
			o.item_selected.connect(func(i: int) -> void: p[key] = i; dirty = true; if key == "kind": _refresh_list())
			lab.text = d["label"]
			pbox.add_child(o)
			continue
		var sl := HSlider.new()
		var hi: float = d["max"]
		if key == "x": hi = GW - 1
		if key == "y": hi = GH - 1
		if key == "ox": sl.min_value = -2000; hi = 2000
		else: sl.min_value = d["min"]
		sl.max_value = hi; sl.step = d["step"]
		sl.custom_minimum_size = Vector2(300, 18)
		sl.value = float(p.get(key, d["default"]))
		var st: float = d["step"]
		var upd := func(v: float) -> void:
			lab.text = "%s: %s" % [d["label"], str(int(v)) if st >= 1.0 else ("%.3f" % v if st < 0.01 else "%.2f" % v)]
		upd.call(sl.value)
		sl.value_changed.connect(func(v: float) -> void: p[key] = v; upd.call(v); dirty = true)
		pbox.add_child(sl)

func _head(b: Control, t: String) -> void:
	var l := Label.new(); l.text = t; l.add_theme_color_override("font_color", Color(1, 0.85, 0.5)); b.add_child(l)

func _btn(row: Control, t: String, f: Callable) -> Button:
	var b := Button.new(); b.text = t; b.pressed.connect(f); row.add_child(b); return b
