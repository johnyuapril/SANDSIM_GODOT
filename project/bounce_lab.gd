extends Node2D
# 반동 실험장(render_lab의 "반동" 탭): 벽 템플릿을 놓고 위치·크기만 잡은 뒤 탄을 쏴서 무기별 반동 값을 맞춘다.
# 조작: 왼쪽 클릭 = 총 자리에서 마우스 쪽으로 쏘기 · Shift+왼쪽 클릭 = 총 자리 옮기기
#       오른쪽 클릭 = 그 자리 벽 고르기, 끌면 옮기기 · Delete = 고른 벽 지우기 · C = 탄 지우기
# 값 저장: 무기 → sandsim/data/weapons_lab.json, 벽 반동 → bounce_lab.json, 벽 배치 → bounce_walls_lab.json
#          (실험장 전용 파일이라 내려받아 덮어쓸 때 지워지지 않는다. 기본 표 weapons.json / bounce.json은 그대로)

const WEAPONS_DEF := "res://sandsim/data/weapons.json"
const WEAPONS_LAB := "res://sandsim/data/weapons_lab.json"
const BOUNCE_DEF := "res://sandsim/data/bounce.json"
const BOUNCE_LAB := "res://sandsim/data/bounce_lab.json"
const WALLS_LAB := "res://sandsim/data/bounce_walls_lab.json"

# 템플릿: 이름, 모양, 기본 값
const TEMPLATES := [
	["평평한 벽", "rect", {"w": 60, "h": 6, "ang": 0, "mat": "rock"}],
	["경사판", "rect", {"w": 70, "h": 5, "ang": 30, "mat": "rock"}],
	["울퉁불퉁 벽", "rough", {"w": 70, "h": 14, "ang": 0, "mat": "rock", "rough": 3}],
	["바위 덩어리", "boulder", {"w": 34, "h": 26, "ang": 0, "mat": "rock", "rough": 4}],
	["나무 판자", "rect", {"w": 50, "h": 4, "ang": 0, "mat": "wood"}],
	["통나무 기둥", "rect", {"w": 6, "h": 50, "ang": 0, "mat": "wood"}],
	["나무(줄기·가지)", "tree", {"w": 40, "h": 60, "ang": 0, "mat": "wood"}],
	["강철판", "rect", {"w": 60, "h": 4, "ang": 0, "mat": "steel"}],
	["얼음판", "rect", {"w": 60, "h": 5, "ang": 0, "mat": "ice"}],
	["유리판", "rect", {"w": 4, "h": 50, "ang": 0, "mat": "glass"}],
	["흙벽", "rough", {"w": 50, "h": 30, "ang": 0, "mat": "dirtwall", "rough": 2}],
	["물웅덩이", "pool", {"w": 70, "h": 24, "ang": 0, "mat": "water"}],
	["모래 더미", "pile", {"w": 50, "h": 18, "ang": 0, "mat": "sand"}],
]
const SOLID_MATS := ["rock", "steel", "metal", "glass", "ice", "wood", "dirtwall", "lavarock"]
const POOL_MATS := ["water", "oil", "acid", "slime", "blood", "poison", "lava"]
const PILE_MATS := ["sand", "gravel", "dirt", "gunpowder"]

# 무기 값 슬라이더: 키, 이름, 최소, 최대, 칸(1이면 정수), 엔진 기본값
const PARAMS := [
	["e", "탄성(반동계수)", 0.0, 1.5, 0.01, 0.5],
	["f", "마찰", 0.0, 1.0, 0.01, 0.3],
	["bounces", "튕길 수 있는 횟수", 0, 100, 1, 3],
	["life", "수명(프레임, 60 = 1초)", 1, 3000, 1, 300],
	["ricochet", "튕기는 최대 각(도, 90 = 늘)", 0.0, 90.0, 1.0, 90.0],
	["speed", "처음 속도", 0.5, 20.0, 0.1, 6.0],
	["grav", "중력 배수", 0.0, 2.0, 0.01, 1.0],
	["drag", "공기 저항", 0.0, 0.1, 0.001, 0.0],
	["size", "탄 크기(반지름 칸)", 0.5, 6.0, 0.1, 0.5],
	["spread", "퍼짐", 0.0, 0.5, 0.01, 0.03],
	["pellets", "한 번에 나가는 수", 1, 12, 1, 1],
	["stickDur", "박히는 벽 단단함(-1 안 박힘)", -1, 10, 1, -1],
	["stuckLife", "박힌 뒤 수명(프레임)", 0, 3000, 1, 600],
	["fuse", "도화선(프레임, -1 없음)", -1, 900, 1, -1],
	["dig", "파는 단단함(-1 안 팜)", -1, 10, 1, -1],
	["digR", "파는 반지름", 0.0, 5.0, 0.1, 0.0],
	["digLoss", "팔 때 속도 손실", 0.0, 1.0, 0.01, 0.1],
	["explodeR", "폭발 반지름", 0.0, 20.0, 0.5, 0.0],
	["explodeP", "폭발 힘", 0.0, 10.0, 0.1, 0.0],
]
const BEAM_PARAMS := [
	["beamLen", "광선 길이", 10, 1000, 1, 400],
	["reflect", "반사 횟수", 0, 30, 1, 6],
	["heat", "열", 0.0, 1.0, 0.01, 0.5],
]
const GRAIN_PARAMS := ["speed", "spread", "pellets"]

var lab: Node2D            # render_lab
var sim: SandWorld
var GW := 320
var GH := 180
var SC := 4.0

var walls: Array = []      # {kind, name, x, y, w, h, ang, mat, rough, seed}
var sel := -1
var owner_map := PackedInt32Array()   # 칸마다 벽 번호(+1), 0 = 없음
var dirty := false
var gun := Vector2(24, 100)
var aim := Vector2(1, -0.3)
var weapons: Array = []    # 무기 표(사전 목록, 설명 줄 포함)
var bounce: Dictionary = {}
var wsel := ""            # 고른 무기 id
var power := 1.0
var size_mul := 1.0
var auto_fire := false
var auto_every := 60
var show_trail := true
var trail: Array = []      # 프레임마다 PackedFloat32Array(x, y, 무기 번호 …)
var dragging := false
var active := false

# UI
var wall_list: ItemList
var wall_box: VBoxContainer
var weapon_opt: OptionButton
var param_box: VBoxContainer
var bmat_opt: OptionButton
var be_sl: HSlider
var bf_sl: HSlider
var be_lab: Label
var bf_lab: Label
var mix_lab: Label
var info: Label
var msg: Label

func setup(p_lab: Node2D, p_sim: SandWorld, gw: int, gh: int, sc: float) -> void:
	lab = p_lab; sim = p_sim; GW = gw; GH = gh; SC = sc
	position = sim.position
	scale = Vector2(SC, SC)
	weapons = _read_json(WEAPONS_LAB if FileAccess.file_exists(WEAPONS_LAB) else WEAPONS_DEF, [])
	bounce = _read_json(BOUNCE_LAB if FileAccess.file_exists(BOUNCE_LAB) else BOUNCE_DEF, {})
	if FileAccess.file_exists(WALLS_LAB):
		var d = _read_json(WALLS_LAB, {})
		if d is Dictionary:
			walls = d.get("walls", [])
			var g = d.get("gun", [24, 100]); gun = Vector2(g[0], g[1])
	if walls.is_empty():   # 처음: 바닥 위 평평한 벽 하나와 바위 하나
		_add_template(0, Vector2(170, 120)); _add_template(3, Vector2(250, 140))
		_add_template(1, Vector2(110, 60))
		sel = 0
	for w in weapons:
		if w.has("id") and w.get("kind", "proj") == "proj": wsel = w["id"]; break
	for w in weapons:
		if w.get("id", "") == "ball": wsel = "ball"
	_apply_weapons()

func _read_json(path: String, fallback):
	var s := FileAccess.get_file_as_string(path)
	if s.is_empty(): return fallback
	var v = JSON.parse_string(s)
	return v if v != null else fallback

# ---------------- 벽 ----------------
func _add_template(i: int, at: Vector2) -> void:
	var t = TEMPLATES[i]
	var w: Dictionary = (t[2] as Dictionary).duplicate()
	w["kind"] = t[1]; w["name"] = t[0]; w["x"] = at.x; w["y"] = at.y
	if not w.has("rough"): w["rough"] = 3
	w["seed"] = randi() % 1000
	walls.append(w)
	sel = walls.size() - 1
	dirty = true

func rebuild() -> void:
	dirty = false
	sim.clear()
	var rock := sim.material_id("rock")
	sim.fill_rect(0, GH - 14, GW - 1, GH - 1, rock)
	sim.fill_rect(0, 0, 3, GH - 1, rock)
	sim.fill_rect(GW - 4, 0, GW - 1, GH - 1, rock)
	owner_map = PackedInt32Array(); owner_map.resize(GW * GH)
	for i in walls.size(): _raster(walls[i], i + 1)
	trail.clear()

func _raster(w: Dictionary, tag: int) -> void:
	var kind: String = w["kind"]
	var cx: float = w["x"]; var cy: float = w["y"]
	var hw: float = float(w["w"]) * 0.5; var hh: float = float(w["h"]) * 0.5
	var rough: float = w.get("rough", 3)
	var a := deg_to_rad(float(w.get("ang", 0)))
	if kind == "pool" or kind == "pile": a = 0.0
	var ca := cos(a); var sa := sin(a)
	var R := int(ceil(sqrt(hw * hw + hh * hh) + rough + 2))
	var m := sim.material_id(w["mat"])
	if m < 0: m = sim.material_id("rock")
	var rock := sim.material_id("rock")
	var wood := sim.material_id("wood")
	var n1 := FastNoiseLite.new(); n1.seed = int(w.get("seed", 1)); n1.frequency = 0.12
	var n2 := FastNoiseLite.new(); n2.seed = int(w.get("seed", 1)) + 77; n2.frequency = 0.12
	for y in range(max(0, int(cy) - R), min(GH, int(cy) + R + 1)):
		for x in range(max(0, int(cx) - R), min(GW, int(cx) + R + 1)):
			var dx := x + 0.5 - cx; var dy := y + 0.5 - cy
			var u := dx * ca + dy * sa; var v := -dx * sa + dy * ca
			var put := -1
			match kind:
				"rect":
					if absf(u) <= hw and absf(v) <= hh: put = m
				"rough":
					var top := hh + rough * n1.get_noise_1d(u + (0.0 if v < 0 else 500.0))
					var side := hw + rough * n2.get_noise_1d(v + (0.0 if u < 0 else 500.0))
					if absf(v) <= top and absf(u) <= side: put = m
				"boulder":
					var ang := atan2(v / maxf(hh, 1.0), u / maxf(hw, 1.0))
					var r := sqrt(pow(u / maxf(hw, 1.0), 2) + pow(v / maxf(hh, 1.0), 2))
					var k := rough / maxf(1.0, minf(hw, hh))
					if r <= 1.0 + k * n1.get_noise_2d(cos(ang) * 8.0, sin(ang) * 8.0): put = m
				"pool":   # 둘레 2칸 바위 그릇, 위 1/4은 비우고 아래에 액체
					if absf(u) <= hw and absf(v) <= hh:
						if absf(u) > hw - 2 or v > hh - 2: put = rock
						elif v > -hh + float(w["h"]) * 0.25: put = m
				"pile":   # 세모 더미(가루라 조금 흘러내린다)
					if absf(v) <= hh and absf(u) <= hw * (v + hh) / maxf(1.0, 2.0 * hh): put = m
				"tree":   # 줄기(폭 1/6)와 좌우 가지 세 단
					var tw := maxf(2.0, hw / 3.0)
					if absf(u) <= tw * 0.5 and absf(v) <= hh: put = m
					for b in 3:
						var by := -hh + (b + 1) * float(w["h"]) / 4.5
						var blen := hw * (1.0 - b * 0.2)
						if absf(v - by + u * 0.25 * signf(u)) <= 1.2 and absf(u) <= blen: put = m
			if put >= 0:
				sim.set_cell(x, y, put)
				owner_map[y * GW + x] = tag

func _wall_at(c: Vector2i) -> int:
	if c.x < 0 or c.y < 0 or c.x >= GW or c.y >= GH or owner_map.size() != GW * GH: return -1
	return owner_map[c.y * GW + c.x] - 1

# ---------------- 무기 ----------------
func _weapon() -> Dictionary:
	for w in weapons:
		if w.get("id", "") == wsel: return w
	return {}

func _weapon_index(id: String) -> int:
	var n := 0
	for w in weapons:
		if not w.has("id"): continue
		if w["id"] == id: return n
		n += 1
	return -1

func _clean(v):   # 정수 값은 정수로(저장 파일이 7.0이 아니라 7로 보이게)
	if v is float and v == floor(v) and absf(v) < 1e9: return int(v)
	if v is Array: return v.map(func(e): return _clean(e))
	return v

func _weapons_text() -> String:
	var lines := PackedStringArray()
	for w in weapons:
		var o := {}
		for k in w: o[k] = _clean(w[k])
		lines.append("  " + JSON.stringify(o))
	return "[\n" + ",\n".join(lines) + "\n]\n"

func _apply_weapons() -> void:
	var err := sim.set_weapons_json(_weapons_text())
	if err != "": _say("무기 표 오류: " + err)

func _apply_bounce() -> void:
	var err := sim.set_bounce_json(JSON.stringify(bounce))
	if err != "": _say("튕김 표 오류: " + err)

func fire_once() -> void:
	if wsel == "": return
	var d := aim.normalized()
	sim.fire(wsel, gun.x, gun.y, d.x, d.y, power, size_mul)

# ---------------- UI ----------------
func build_ui(box: VBoxContainer) -> void:
	_head(box, "조작")
	var hl := Label.new()
	hl.text = "왼쪽 클릭: 마우스 쪽으로 쏘기\nShift+왼쪽 클릭: 총 자리 옮기기\n오른쪽 클릭: 벽 고르기 · 끌어서 옮기기\nDelete: 고른 벽 지우기 · C: 탄 지우기"
	box.add_child(hl)

	_head(box, "벽 템플릿 (누르면 가운데에 놓임)")
	var grid := GridContainer.new(); grid.columns = 3; box.add_child(grid)
	for i in TEMPLATES.size():
		var b := Button.new(); b.text = TEMPLATES[i][0]
		b.pressed.connect(func() -> void: _add_template(i, Vector2(GW * 0.5, GH * 0.5)); _refresh_walls())
		grid.add_child(b)
	wall_list = ItemList.new(); wall_list.custom_minimum_size = Vector2(300, 150)
	wall_list.item_selected.connect(func(i: int) -> void: sel = i; _refresh_wall_box())
	box.add_child(wall_list)
	var row := HBoxContainer.new(); box.add_child(row)
	_btn(row, "고른 벽 지우기", _del_wall)
	_btn(row, "복사", func() -> void:
		if sel < 0: return
		var w: Dictionary = walls[sel].duplicate(); w["x"] = w["x"] + 10; w["y"] = w["y"] - 10
		walls.append(w); sel = walls.size() - 1; dirty = true; _refresh_walls())
	_btn(row, "모두 지우기", func() -> void: walls.clear(); sel = -1; dirty = true; _refresh_walls())
	wall_box = VBoxContainer.new(); box.add_child(wall_box)

	_head(box, "무기")
	weapon_opt = OptionButton.new(); box.add_child(weapon_opt)
	for w in weapons:
		if w.has("id"): weapon_opt.add_item("%s (%s)" % [w.get("name", w["id"]), w["id"]]); weapon_opt.set_item_metadata(weapon_opt.item_count - 1, w["id"])
	for i in weapon_opt.item_count:
		if weapon_opt.get_item_metadata(i) == wsel: weapon_opt.select(i)
	weapon_opt.item_selected.connect(func(i: int) -> void: wsel = weapon_opt.get_item_metadata(i); _refresh_params(); _refresh_mix())
	row = HBoxContainer.new(); box.add_child(row)
	_btn(row, "쏘기", fire_once)
	_btn(row, "탄 지우기 (C)", func() -> void: sim.clear_projectiles(); trail.clear())
	var af := CheckBox.new(); af.text = "자동 쏘기"; af.toggled.connect(func(v: bool) -> void: auto_fire = v); row.add_child(af)
	_slider(box, "자동 쏘기 간격(프레임)", 5, 300, 1, auto_every, func(v: float) -> void: auto_every = int(v))
	_slider(box, "쏘는 힘(속도 배수)", 0.1, 2.5, 0.01, power, func(v: float) -> void: power = v)
	_slider(box, "탄 크기 배수", 0.2, 3.0, 0.01, size_mul, func(v: float) -> void: size_mul = v)
	var tr := CheckBox.new(); tr.text = "궤적 보기"; tr.button_pressed = true
	tr.toggled.connect(func(v: bool) -> void: show_trail = v; trail.clear()); box.add_child(tr)
	param_box = VBoxContainer.new(); box.add_child(param_box)

	_head(box, "벽 물질 반동 (무기 탄성 × 벽 탄성)")
	bmat_opt = OptionButton.new(); box.add_child(bmat_opt)
	var mats: Array = SOLID_MATS.duplicate()
	for k in bounce.get("materials", {}):
		if not k.begins_with("_") and not mats.has(k): mats.append(k)
	for k in mats: bmat_opt.add_item(k); bmat_opt.set_item_metadata(bmat_opt.item_count - 1, k)
	bmat_opt.item_selected.connect(func(_i: int) -> void: _refresh_bmat())
	be_lab = Label.new(); box.add_child(be_lab)
	be_sl = HSlider.new(); be_sl.min_value = 0; be_sl.max_value = 1.5; be_sl.step = 0.01; be_sl.custom_minimum_size = Vector2(300, 18); box.add_child(be_sl)
	bf_lab = Label.new(); box.add_child(bf_lab)
	bf_sl = HSlider.new(); bf_sl.min_value = 0; bf_sl.max_value = 2.0; bf_sl.step = 0.01; bf_sl.custom_minimum_size = Vector2(300, 18); box.add_child(bf_sl)
	be_sl.value_changed.connect(func(_v: float) -> void: _set_bmat())
	bf_sl.value_changed.connect(func(_v: float) -> void: _set_bmat())
	mix_lab = Label.new(); mix_lab.autowrap_mode = TextServer.AUTOWRAP_WORD; mix_lab.custom_minimum_size = Vector2(300, 0); box.add_child(mix_lab)

	_head(box, "저장")
	row = HBoxContainer.new(); box.add_child(row)
	_btn(row, "값 저장", _save)
	_btn(row, "기본 값으로", _reset_defaults)
	msg = Label.new(); msg.autowrap_mode = TextServer.AUTOWRAP_WORD; msg.custom_minimum_size = Vector2(300, 0); box.add_child(msg)
	info = Label.new(); box.add_child(info)
	_refresh_walls(); _refresh_params(); _refresh_bmat()

func _head(box: Control, t: String) -> void:
	var l := Label.new(); l.text = "— " + t + " —"; l.add_theme_color_override("font_color", Color(1.0, 0.8, 0.4)); box.add_child(l)

func _btn(row: Control, t: String, f: Callable) -> Button:
	var b := Button.new(); b.text = t; b.pressed.connect(f); row.add_child(b); return b

func _slider(box: Control, label: String, lo: float, hi: float, st: float, v: float, f: Callable) -> HSlider:
	var l := Label.new(); box.add_child(l)
	var s := HSlider.new(); s.min_value = lo; s.max_value = hi; s.step = st; s.custom_minimum_size = Vector2(300, 18)
	s.value = v
	var upd := func(x: float) -> void:
		l.text = "%s: %s" % [label, str(int(x)) if st >= 1.0 else ("%.3f" % x if st < 0.01 else "%.2f" % x)]
		f.call(x)
	s.value_changed.connect(upd)
	l.text = "%s: %s" % [label, str(int(v)) if st >= 1.0 else ("%.3f" % v if st < 0.01 else "%.2f" % v)]
	box.add_child(s)
	return s

func _refresh_walls() -> void:
	if wall_list == null: return
	wall_list.clear()
	for w in walls: wall_list.add_item("%s · %s" % [w["name"], w["mat"]])
	if sel >= 0 and sel < walls.size(): wall_list.select(sel)
	_refresh_wall_box()

func _refresh_wall_box() -> void:
	for c in wall_box.get_children(): c.queue_free()
	if sel < 0 or sel >= walls.size(): return
	var w: Dictionary = walls[sel]
	var kind: String = w["kind"]
	var mats: Array = POOL_MATS if kind == "pool" else (PILE_MATS if kind == "pile" else SOLID_MATS)
	var mo := OptionButton.new()
	for k in mats: mo.add_item(k)
	mo.select(max(0, mats.find(w["mat"])))
	mo.item_selected.connect(func(i: int) -> void:
		w["mat"] = mats[i]; dirty = true
		wall_list.set_item_text(sel, "%s · %s" % [w["name"], w["mat"]]); _sel_bmat(w["mat"]))
	wall_box.add_child(mo)
	var setv := func(key: String) -> Callable:
		return func(v: float) -> void: w[key] = v; dirty = true
	_slider(wall_box, "가로 위치", 0, GW, 1, w["x"], setv.call("x"))
	_slider(wall_box, "세로 위치", 0, GH, 1, w["y"], setv.call("y"))
	_slider(wall_box, "폭(칸)", 1, 300, 1, w["w"], setv.call("w"))
	_slider(wall_box, "높이(칸)", 1, 160, 1, w["h"], setv.call("h"))
	if kind != "pool" and kind != "pile":
		_slider(wall_box, "기울기(도)", -90, 90, 1, w.get("ang", 0), setv.call("ang"))
	if kind == "rough" or kind == "boulder":
		_slider(wall_box, "울퉁불퉁함(칸)", 0, 12, 0.5, w.get("rough", 3), setv.call("rough"))
		var b := Button.new(); b.text = "다른 모양(무늬 바꾸기)"
		b.pressed.connect(func() -> void: w["seed"] = randi() % 1000; dirty = true)
		wall_box.add_child(b)
	_sel_bmat(w["mat"])

func _del_wall() -> void:
	if sel < 0 or sel >= walls.size(): return
	walls.remove_at(sel); sel = min(sel, walls.size() - 1); dirty = true; _refresh_walls()

func _refresh_params() -> void:
	if param_box == null: return
	for c in param_box.get_children(): c.queue_free()
	var w := _weapon()
	if w.is_empty(): return
	var kind: String = w.get("kind", "proj")
	var list: Array = BEAM_PARAMS if kind == "beam" else PARAMS
	for p in list:
		if kind == "grain" and not GRAIN_PARAMS.has(p[0]): continue
		var key: String = p[0]
		var cur: float = float(w.get(key, p[5]))
		var lab_t: String = p[1]
		_slider(param_box, lab_t, p[2], p[3], p[4], cur, func(v: float) -> void:
			w[key] = int(v) if p[4] >= 1 else v
			_apply_weapons(); _refresh_mix())
	if kind == "proj":
		var t := Label.new(); t.autowrap_mode = TextServer.AUTOWRAP_WORD; t.custom_minimum_size = Vector2(300, 0)
		t.text = "튕길 때 속도 = 무기 탄성 × 벽 탄성(최대 0.98). 튕기는 최대 각보다 수직으로 맞으면 튕기지 않고 멈춤."
		param_box.add_child(t)

func _sel_bmat(m: String) -> void:
	if bmat_opt == null: return
	for i in bmat_opt.item_count:
		if bmat_opt.get_item_metadata(i) == m: bmat_opt.select(i); _refresh_bmat(); return

var _bmat_lock := false
func _refresh_bmat() -> void:
	if bmat_opt == null or bmat_opt.selected < 0: return
	var m: String = bmat_opt.get_item_metadata(bmat_opt.selected)
	var e: Dictionary = bounce.get("materials", {}).get(m, {})
	var kindv: int = int(sim.material_info(sim.material_id(m)).get("kind", 3)) if sim.material_id(m) >= 0 else 3
	_bmat_lock = true
	be_sl.value = float(e.get("e", 0.3 if kindv == 3 else 0.08))
	bf_sl.value = float(e.get("f", 0.0))
	_bmat_lock = false
	_bmat_labels()
	_refresh_mix()

func _bmat_labels() -> void:
	be_lab.text = "벽 탄성 e: %.2f" % be_sl.value
	bf_lab.text = "벽 마찰 f: %.2f" % bf_sl.value

func _set_bmat() -> void:
	_bmat_labels()
	if _bmat_lock: return
	var m: String = bmat_opt.get_item_metadata(bmat_opt.selected)
	if not bounce.has("materials"): bounce["materials"] = {}
	bounce["materials"][m] = {"e": snappedf(be_sl.value, 0.01), "f": snappedf(bf_sl.value, 0.01)}
	var id := sim.material_id(m)
	if id >= 0: sim.set_bounce(id, be_sl.value, bf_sl.value)
	_refresh_mix()

func _refresh_mix() -> void:
	if mix_lab == null or bmat_opt == null or bmat_opt.selected < 0: return
	var w := _weapon()
	var we: float = float(w.get("e", 0.5)); var wf: float = float(w.get("f", 0.3))
	mix_lab.text = "%s에 맞으면: 튕김 %.2f × %.2f = %.2f · 마찰 (%.2f + %.2f) / 2 = %.2f" % [bmat_opt.get_item_metadata(bmat_opt.selected), we, be_sl.value, minf(0.98, we * be_sl.value), wf, bf_sl.value, (wf + bf_sl.value) * 0.5]

func _say(t: String) -> void:
	if msg: msg.text = t
	print(t)

func _save() -> void:
	var ok := _write(WEAPONS_LAB, _weapons_text())
	ok = _write(BOUNCE_LAB, JSON.stringify(bounce, "  ", false)) and ok
	ok = _write(WALLS_LAB, JSON.stringify({"gun": [gun.x, gun.y], "walls": walls}, "  ", false)) and ok
	_say(("저장함: weapons_lab.json, bounce_lab.json, bounce_walls_lab.json (%s)" % Time.get_time_string_from_system()) if ok else "저장 못 함(폴더 쓰기 권한 확인)")

func _write(path: String, text: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null: return false
	f.store_string(text); f.close()
	return true

func _reset_defaults() -> void:
	weapons = _read_json(WEAPONS_DEF, weapons)
	bounce = _read_json(BOUNCE_DEF, bounce)
	_apply_weapons(); _apply_bounce()
	_refresh_params(); _refresh_bmat()
	_say("기본 표(weapons.json, bounce.json) 값으로 돌림. '값 저장'을 눌러야 실험장 파일도 바뀜")

# ---------------- 매 프레임 ----------------
func activate(on: bool) -> void:
	active = on
	visible = on
	sim.collapse_enabled = not on   # 떠 있는 벽이 무너져 떨어지지 않게
	if on: rebuild()

func physics() -> void:
	if not active: return
	if dirty: rebuild()
	if auto_fire and Engine.get_physics_frames() % max(1, auto_every) == 0: fire_once()
	var pr := sim.get_projectiles()
	if show_trail and pr.size() > 0:
		var pts := PackedFloat32Array()
		for i in range(0, pr.size(), 9):
			if pr[i + 7] < 0.5: pts.append(pr[i]); pts.append(pr[i + 1]); pts.append(pr[i + 8])
		trail.append(pts)
	while trail.size() > 600: trail.pop_front()
	if info:
		var t := "날아가는 탄 %d개" % (pr.size() / 9)
		if pr.size() >= 9:
			var k := pr.size() - 9
			t += "\n마지막 탄: 속도 %.2f · 남은 튕김 %d · 남은 수명 %d프레임%s" % [Vector2(pr[k + 2], pr[k + 3]).length(), int(pr[k + 5]), int(pr[k + 6]), " · 멈춤" if pr[k + 7] > 0.5 else ""]
		info.text = t
	queue_redraw()

func _wcolor(n: int) -> Color:
	var i := 0
	for w in weapons:
		if not w.has("id"): continue
		if i == n:
			var c = w.get("color", [255, 255, 255])
			return Color8(int(c[0]), int(c[1]), int(c[2]))
		i += 1
	return Color.WHITE

func _draw() -> void:
	if not active: return
	if show_trail:
		var n := trail.size()
		for f in n:
			var pts: PackedFloat32Array = trail[f]
			var al := 0.15 + 0.5 * float(f) / n
			for i in range(0, pts.size(), 3):
				var c := _wcolor(int(pts[i + 2])); c.a = al
				draw_rect(Rect2(pts[i] - 0.25, pts[i + 1] - 0.25, 0.5, 0.5), c)
	var pr := sim.get_projectiles()
	for i in range(0, pr.size(), 9):
		var c := _wcolor(int(pr[i + 8]))
		draw_circle(Vector2(pr[i], pr[i + 1]), maxf(0.6, pr[i + 4]), c)
		draw_arc(Vector2(pr[i], pr[i + 1]), maxf(0.6, pr[i + 4]) + 0.3, 0, TAU, 12, Color(0, 0, 0, 0.6), 0.25)
	# 총 자리와 조준선
	draw_circle(gun, 1.6, Color(1, 0.85, 0.3))
	draw_line(gun, gun + aim.normalized() * 14.0, Color(1, 0.85, 0.3, 0.8), 0.4)
	# 고른 벽 테두리
	if sel >= 0 and sel < walls.size():
		var w: Dictionary = walls[sel]
		var a := 0.0 if w["kind"] in ["pool", "pile"] else deg_to_rad(float(w.get("ang", 0)))
		var hw: float = float(w["w"]) * 0.5 + 1.0; var hh: float = float(w["h"]) * 0.5 + 1.0
		var c := Vector2(w["x"], w["y"])
		var pts := PackedVector2Array()
		for p in [Vector2(-hw, -hh), Vector2(hw, -hh), Vector2(hw, hh), Vector2(-hw, hh), Vector2(-hw, -hh)]:
			pts.append(c + p.rotated(a))
		draw_polyline(pts, Color(0.4, 0.9, 1.0, 0.9), 0.35)

func handle_input(ev: InputEvent, cell: Vector2) -> bool:
	if not active: return false
	var inside := cell.x >= 0 and cell.y >= 0 and cell.x < GW and cell.y < GH
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and inside:
			if mb.shift_pressed: gun = cell
			else:
				aim = cell - gun
				if aim.length() < 0.5: aim = Vector2(1, 0)
				fire_once()
			return true
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed and inside:
				var k := _wall_at(Vector2i(int(cell.x), int(cell.y)))
				if k >= 0: sel = k; dragging = true; _refresh_walls()
			elif not mb.pressed:
				if dragging: _refresh_wall_box()
				dragging = false
			return true
	if ev is InputEventMouseMotion and dragging and sel >= 0 and inside:
		walls[sel]["x"] = round(cell.x); walls[sel]["y"] = round(cell.y); dirty = true
		return true
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_DELETE: _del_wall(); return true
			KEY_C: sim.clear_projectiles(); trail.clear(); return true
			KEY_R: rebuild(); return true
	return false
