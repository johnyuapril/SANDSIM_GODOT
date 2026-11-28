extends Node2D
# 모래 시뮬 실험장: 물질 붓기·불·폭발·전기·강체·튕김, 장면 9개
# 휴대폰(터치)용 배치: 왼쪽 = 큰 도구 버튼, 오른쪽 = 물질 고르기(큰 격자 창)·붓 크기·멈춤·장면, 가운데 = 시뮬
# PC: 마우스 왼쪽 = 도구, 오른쪽 = 지우기, 휠 = 붓 크기, 1~9 장면, 스페이스 멈춤, . 한 단계, C 비우기

const PANEL_W := 190.0        # 양옆 버튼 줄 너비(화면 좌표)
const FS := 26                # 버튼 글자 크기
var SCALE := 2.0              # 칸 하나의 화면 크기(화면 크기에 맞춰 바뀜)
var scene_no := 1
var sim: SandWorld
var tool := "paint"
var brush_mat := "sand"
var brush := 6
var info: Label
var status: Label
var paused := false
# 쏘기: 시뮬 화면을 누른 곳이 총구, 손가락을 끈 방향으로 쏜다. 누르고 있는 동안 연사
const SCENES := 10
var aiming := false
var aim_origin := Vector2.ZERO   # 화면 좌표
var aim_dir := Vector2(1, -0.3)
var fire_acc := 0.0
var fired_this_hold := 0
var weapon := "ball"
var shot_size := 1.0
var shot_rate := 2.0
var shot_power := 1.0
var weapons := []
var weapon_button: Button
var shot_labels := {}
var right_normal: Control
var right_shoot: Control
var weapon_picker: Control
var aim_line: Line2D
var mobile := false
var tool_buttons := {}
var mat_button: Button
var size_label: Label
var pause_button: Button
var picker: Control           # 물질 고르기 창
var info2: Label

const TOOLS := [["붓", "paint"], ["지우개", "erase"], ["불", "fire"], ["폭발", "boom"], ["전기", "zap"], ["쏘기", "shoot"],
	["바위", "boulder"], ["기름통", "oilbarrel"], ["가스통", "gasbarrel"], ["폭탄상자", "crate"]]
const PALETTE := ["sand", "dirt", "gravel", "water", "oil", "acid", "lava", "slime", "blood", "poison",
	"rock", "dirtwall", "wood", "ice", "steel", "glass", "gunpowder", "metal", "steam", "smoke", "toxgas", "fgas", "frost", "air"]

func _ready() -> void:
	mobile = OS.has_feature("mobile")
	sim = SandWorld.new()
	add_child(sim)
	if not sim.is_ready_world():
		sim.setup()
	_build_ui()
	get_viewport().size_changed.connect(_layout)
	_layout()
	load_scene(1)

# 화면 크기에 맞춰 시뮬을 가운데에 최대한 크게 놓는다
func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	var room := Vector2(vs.x - PANEL_W * 2 - 16, vs.y - 40)
	SCALE = minf(room.x / sim.get_width(), room.y / sim.get_height())
	sim.cell_size = SCALE
	var w := sim.get_width() * SCALE
	sim.position = Vector2(PANEL_W + 8 + (room.x - w) / 2.0, 4)
	if status:
		status.position = Vector2(sim.position.x + 4, sim.position.y + sim.get_height() * SCALE + 2)
		status.size.x = w

func _style(color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(6)
	return sb

func _button(parent: Node, text: String, cb: Callable, h := 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", FS)
	b.focus_mode = Control.FOCUS_NONE   # 터치로 누른 뒤 키보드 초점이 남지 않게
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if h > 0: b.custom_minimum_size = Vector2(0, h)
	b.add_theme_stylebox_override("normal", _style(Color(0.22, 0.23, 0.28)))
	b.add_theme_stylebox_override("hover", _style(Color(0.28, 0.29, 0.35)))
	b.add_theme_stylebox_override("pressed", _style(Color(0.35, 0.5, 0.8)))
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _column(x: float) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.anchor_bottom = 1.0
	col.offset_left = x; col.offset_right = x + PANEL_W - 12
	col.offset_top = 6; col.offset_bottom = -6
	return col

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var rootc := Control.new()
	rootc.set_anchors_preset(Control.PRESET_FULL_RECT)
	rootc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rootc)
	# 왼쪽: 도구
	var left := _column(6)
	rootc.add_child(left)
	for t in TOOLS:
		tool_buttons[t[1]] = _button(left, t[0], func(): tool = t[1]; _refresh())
	# 오른쪽: 물질·붓 크기·멈춤·장면
	var right := _column(0)
	right.anchor_left = 1.0; right.anchor_right = 1.0
	right.offset_left = -PANEL_W + 6; right.offset_right = -6
	rootc.add_child(right)
	right_normal = right
	_build_shoot_panel(rootc)
	mat_button = _button(right, "모래", func(): picker.visible = true, 110)
	var sizes := HBoxContainer.new()
	sizes.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(sizes)
	var minus := _button(sizes, "−", func(): brush = maxi(1, brush - 2); _refresh())
	minus.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var plus := _button(sizes, "+", func(): brush = mini(40, brush + 2); _refresh())
	plus.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_label = Label.new()
	size_label.add_theme_font_size_override("font_size", 20)
	size_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right.add_child(size_label)
	pause_button = _button(right, "멈춤", func(): toggle_pause())
	_button(right, "한 단계", func(): sim.step(1))
	_button(right, "비우기", func(): sim.clear())
	var scenes := HBoxContainer.new()
	scenes.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(scenes)
	var prev := _button(scenes, "◀", func(): load_scene((scene_no + SCENES - 2) % SCENES + 1))
	prev.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var next := _button(scenes, "▶", func(): load_scene(scene_no % SCENES + 1))
	next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info = Label.new()
	info.add_theme_font_size_override("font_size", 20)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right.add_child(info)
	# 시뮬 아래 한 줄 상태
	status = Label.new()
	status.add_theme_font_size_override("font_size", 16)
	status.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	rootc.add_child(status)
	_build_picker(rootc)
	_build_weapon_picker(rootc)
	aim_line = Line2D.new()
	aim_line.width = 6
	aim_line.default_color = Color(1, 1, 1, 0.7)
	aim_line.visible = false
	rootc.add_child(aim_line)
	_refresh()

# 오른쪽 줄(쏘기 도구일 때): 무기 고르기, 크기·연사·세기, 멈춤·비우기·장면
func _build_shoot_panel(rootc: Control) -> void:
	weapons = sim.weapon_list()
	var col := _column(0)
	col.anchor_left = 1.0; col.anchor_right = 1.0
	col.offset_left = -PANEL_W + 6; col.offset_right = -6
	rootc.add_child(col)
	right_shoot = col
	weapon_button = _button(col, "무기", func(): weapon_picker.visible = true, 100)
	for row in [["크기", "size"], ["연사", "rate"], ["세기", "power"]]:
		var lb := Label.new()
		lb.add_theme_font_size_override("font_size", 20)
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(lb)
		shot_labels[row[1]] = lb
		var h := HBoxContainer.new()
		h.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(h)
		var a := _button(h, "−", _adjust.bind(row[1], -1))
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b := _button(h, "+", _adjust.bind(row[1], 1))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(col, "비우기", func(): sim.clear())
	var scenes := HBoxContainer.new()
	scenes.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scenes)
	var prev := _button(scenes, "◀", func(): load_scene((scene_no + SCENES - 2) % SCENES + 1))
	prev.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var next := _button(scenes, "▶", func(): load_scene(scene_no % SCENES + 1))
	next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info2 = Label.new()
	info2.add_theme_font_size_override("font_size", 20)
	info2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(info2)

func _adjust(what: String, d: int) -> void:
	match what:
		"size": shot_size = clampf(snappedf(shot_size + d * 0.25, 0.25), 0.25, 4.0)
		"rate": shot_rate = clampf(shot_rate + d * (1.0 if shot_rate < 10 or (shot_rate == 10 and d < 0) else 5.0), 1.0, 60.0)
		"power": shot_power = clampf(snappedf(shot_power + d * 0.1, 0.1), 0.2, 3.0)
	_refresh()

func _weapon_info(id: String) -> Dictionary:
	for w in weapons:
		if w.id == id: return w
	return {}

func _pick_weapon(id: String) -> void:
	weapon = id
	var w := _weapon_info(id)
	shot_rate = float(w.get("rate", 4)); shot_size = 1.0; shot_power = 1.0
	tool = "shoot"
	weapon_picker.visible = false
	_refresh()

# 무기 고르기: 화면을 덮는 큰 격자
func _build_weapon_picker(rootc: Control) -> void:
	weapon_picker = ColorRect.new()
	(weapon_picker as ColorRect).color = Color(0, 0, 0, 0.8)
	weapon_picker.visible = false
	weapon_picker.set_anchors_preset(Control.PRESET_FULL_RECT)
	rootc.add_child(weapon_picker)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.set_anchors_preset(Control.PRESET_FULL_RECT)
	grid.offset_left = 40; grid.offset_right = -40; grid.offset_top = 40; grid.offset_bottom = -40
	weapon_picker.add_child(grid)
	for w in weapons:
		var c: Color = w.color
		var b := _button(grid, w.name, _pick_weapon.bind(w.id))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_stylebox_override("normal", _style(c.darkened(0.45)))
		b.add_theme_stylebox_override("hover", _style(c.darkened(0.3)))
		b.add_theme_stylebox_override("pressed", _style(c))
	_button(grid, "닫기", func(): weapon_picker.visible = false)

# 물질 고르기: 화면을 덮는 큰 격자. 고르면 닫힌다
func _build_picker(rootc: Control) -> void:
	picker = ColorRect.new()
	(picker as ColorRect).color = Color(0, 0, 0, 0.75)
	picker.visible = false
	picker.set_anchors_preset(Control.PRESET_FULL_RECT)
	rootc.add_child(picker)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.set_anchors_preset(Control.PRESET_FULL_RECT)
	grid.offset_left = 30; grid.offset_right = -30; grid.offset_top = 30; grid.offset_bottom = -30
	picker.add_child(grid)
	for id in PALETTE:
		var m := sim.material_id(id)
		if m < 0:
			continue
		var inf := sim.material_info(m)
		var c: Color = inf.color
		var b := _button(grid, inf.name, _pick_mat.bind(id))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_stylebox_override("normal", _style(c.darkened(0.15)))
		b.add_theme_stylebox_override("hover", _style(c))
		b.add_theme_stylebox_override("pressed", _style(c.lightened(0.3)))
		var dark := c.get_luminance() > 0.5
		b.add_theme_color_override("font_color", Color.BLACK if dark else Color.WHITE)
		b.add_theme_color_override("font_hover_color", Color.BLACK if dark else Color.WHITE)
		b.add_theme_color_override("font_pressed_color", Color.BLACK if dark else Color.WHITE)
	_button(grid, "닫기", func(): picker.visible = false)

func _pick_mat(id: String) -> void:
	brush_mat = id
	if tool != "shoot": tool = "paint"
	picker.visible = false
	_refresh()

func toggle_pause() -> void:
	paused = not paused
	sim.running = not paused
	_refresh()

func _refresh() -> void:
	if not info: return
	var inf := sim.material_info(sim.material_id(brush_mat))
	var c: Color = inf.get("color", Color.GRAY)
	mat_button.text = "물질\n" + str(inf.get("name", brush_mat))
	mat_button.add_theme_stylebox_override("normal", _style(c.darkened(0.2)))
	var dark := c.get_luminance() > 0.5
	mat_button.add_theme_color_override("font_color", Color.BLACK if dark else Color.WHITE)
	for k in tool_buttons:
		var on: bool = k == tool
		tool_buttons[k].add_theme_stylebox_override("normal", _style(Color(0.3, 0.45, 0.75) if on else Color(0.22, 0.23, 0.28)))
	size_label.text = "붓 크기 %d" % brush
	pause_button.text = "계속" if paused else "멈춤"
	info.text = "장면 %d / %d" % [scene_no, SCENES]
	if right_shoot:
		right_shoot.visible = tool == "shoot"
		right_normal.visible = tool != "shoot"
		var w := _weapon_info(weapon)
		weapon_button.text = "무기\n" + str(w.get("name", weapon))
		weapon_button.add_theme_stylebox_override("normal", _style((w.get("color", Color.GRAY) as Color).darkened(0.45)))
		shot_labels["size"].text = "크기 ×%.2f" % shot_size
		shot_labels["rate"].text = "연사 %d발/초" % int(shot_rate)
		shot_labels["power"].text = "세기 ×%.1f" % shot_power
		info2.text = info.text

func cell_at(p: Vector2) -> Vector2i:
	var q := (p - sim.position) / SCALE
	return Vector2i(floori(q.x), floori(q.y))

func in_sim(p: Vector2) -> bool:
	if (picker and picker.visible) or (weapon_picker and weapon_picker.visible): return false
	var c := cell_at(p)
	return c.x >= 0 and c.y >= 0 and c.x < sim.get_width() and c.y < sim.get_height()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_SPACE:
				toggle_pause()
			KEY_PERIOD:
				sim.step(1)
			KEY_C:
				sim.clear()
			KEY_ESCAPE:
				picker.visible = false; weapon_picker.visible = false
			_:
				if e.keycode >= KEY_1 and e.keycode <= KEY_9:
					load_scene(e.keycode - KEY_0)
				elif e.keycode == KEY_0:
					load_scene(10)
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and tool == "shoot":
		if e.pressed and in_sim(e.position):
			aiming = true; aim_origin = e.position; fire_acc = 0.0; fired_this_hold = 0
		elif not e.pressed and aiming:
			aiming = false; aim_line.visible = false
			if fired_this_hold == 0: _fire_once()   # 끌지 않고 톡 누르면 마지막 방향으로 한 발
		return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			brush = mini(40, brush + 1); _refresh()
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			brush = maxi(1, brush - 1); _refresh()
		elif e.button_index == MOUSE_BUTTON_LEFT and tool != "paint" and tool != "erase":
			if not in_sim(e.position): return
			var c := cell_at(e.position)
			match tool:
				"fire": sim.ignite(c.x, c.y, brush)
				"boom": sim.explode(c.x, c.y, maxi(4, brush), 4.0)
				"zap": sim.zap(c.x, c.y)
				"boulder": sim.add_boulder(c.x, c.y, maxi(3, brush))
				"oilbarrel": sim.add_barrel(c.x, c.y, M("oil"))
				"gasbarrel": sim.add_barrel(c.x, c.y, M("fgas"))
				"crate": sim.add_crate(c.x, c.y)

func _fire_once() -> void:
	var c := (aim_origin - sim.position) / SCALE
	var w := _weapon_info(weapon)
	if w.get("kind", "") == "grain":
		var m := M(brush_mat)
		var n := maxi(1, int(round(6 * shot_size)))
		for k in n:
			var d := aim_dir.rotated(randf_range(-0.08, 0.08))
			sim.shoot(c.x, c.y, d.x * 5.0 * shot_power * randf_range(0.9, 1.1), d.y * 5.0 * shot_power * randf_range(0.9, 1.1), m)
	else:
		sim.fire(weapon, c.x, c.y, aim_dir.x, aim_dir.y, shot_power, shot_size)
	fired_this_hold += 1

func _update_aim(dt: float) -> void:
	if not aiming:
		return
	var p := get_viewport().get_mouse_position()
	var v := p - aim_origin
	if v.length() > 14:   # 손가락을 끈 방향 = 쏘는 방향
		aim_dir = v.normalized()
		fire_acc += dt * shot_rate
		while fire_acc >= 1.0:
			fire_acc -= 1.0
			_fire_once()
	aim_line.visible = true
	aim_line.points = PackedVector2Array([aim_origin, aim_origin + aim_dir * (60 + 50 * shot_power)])
	aim_line.default_color = (_weapon_info(weapon).get("color", Color.WHITE) as Color).lightened(0.3)

func _process(_dt: float) -> void:
	_update_aim(_dt)
	var p := get_viewport().get_mouse_position()
	var c := cell_at(p)
	if not in_sim(p):
		pass   # 버튼을 누르는 중
	elif Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and tool == "paint":
		var m := sim.material_id(brush_mat)
		var kind: String = sim.material_info(m).kind
		sim.paint(c.x, c.y, brush, m, 1.0 if kind == "static" else 0.5)
	elif Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and tool == "erase"):
		sim.paint(c.x, c.y, brush, sim.material_id("air"))
	status.text = "%d fps · 입자 %d · 탄 %d · 강체 %d" % [Engine.get_frames_per_second(), sim.get_particle_count(), sim.get_projectile_count(), sim.get_body_count()]
	if not mobile:
		status.text += "   (PC: 1~9·0 장면 · 스페이스 멈춤 · . 한 단계 · C 비우기 · 휠 붓 크기 · 오른쪽 클릭 지우기)"

# ---- 장면 ----
func M(id: String) -> int:
	return sim.material_id(id)

func box(x0: int, y0: int, x1: int, y1: int, id: String, prob := 1.0) -> void:
	sim.fill_rect(x0, y0, x1, y1, M(id), prob)

func load_scene(n: int) -> void:
	scene_no = n
	_refresh()
	sim.clear()
	var W := sim.get_width()
	var H := sim.get_height()
	box(0, H - 20, W - 1, H - 1, "rock")
	box(0, 0, 7, H - 1, "rock")
	box(W - 8, 0, W - 1, H - 1, "rock")
	match n:
		1: # 물 붓기: U자관과 그릇
			box(200, 180, 210, H - 33, "rock")
			box(200, H - 32, 400, H - 21, "rock")
			box(390, 220, 400, H - 33, "rock")
			box(60, 60, 180, 150, "water")
			box(430, 260, 560, H - 21, "sand")
		2: # 모래 언덕과 흙
			box(100, 40, 250, 120, "sand")
			box(330, 60, 480, 110, "dirt")
			box(270, 200, 320, 205, "rock")
			box(500, 20, 560, 60, "gravel")
		3: # 나무집 불
			box(180, 200, 420, 205, "wood")
			box(180, 205, 186, H - 21, "wood")
			box(414, 205, 420, H - 21, "wood")
			for k in range(0, 60, 2):
				box(180 + k * 2, 199 - k, 420 - k * 2, 199 - k, "wood")
			box(240, H - 40, 360, H - 21, "oil")
			sim.ignite(300, H - 42, 4)
		4: # 폭발물 연쇄
			box(60, H - 60, 540, H - 21, "dirtwall")
			for k in range(6):
				box(90 + k * 80, H - 80, 110 + k * 80, H - 61, "gunpowder")
			box(60, 120, 540, 150, "fgas")
			sim.ignite(100, H - 82, 3)
		5: # 기체: 증기·연기·독 연기·가연성 가스·냉기
			box(80, 230, 140, H - 21, "steam")
			box(200, 230, 260, H - 21, "smoke")
			box(320, 230, 380, H - 21, "toxgas")
			box(440, 230, 500, H - 21, "fgas")
			box(150, 60, 450, 70, "rock")
			box(260, 100, 340, 130, "frost")
		6: # 용암과 물
			box(80, 40, 200, 100, "lava")
			box(60, 240, 300, H - 21, "water")
			box(360, 140, 540, 150, "ice")
			box(380, 60, 520, 139, "steam")
		7: # 점액·꿀
			box(150, 60, 450, 70, "rock")
			box(200, 71, 400, 100, "slime")
			box(470, 200, 560, H - 21, "slime")
			box(40, 200, 140, 250, "glass")
		8: # 무너지는 다리와 흔들다리: 기둥을 폭발로 끊으면 다리가 덩어리째 떨어진다
			box(100, 200, 280, 206, "wood")
			box(110, 207, 116, H - 21, "wood")
			box(264, 207, 270, H - 21, "wood")
			box(40, 240, 90, H - 21, "water")
			box(330, 150, 345, H - 21, "rock")
			box(545, 150, 560, H - 21, "rock")
			sim.add_bridge(346, 544, 150)
			sim.add_boulder(420, 120, 6)
			sim.add_barrel(480, 130, M("oil"))
			box(360, H - 60, 530, H - 21, "water")
		9: # 튕김 벽: 재질·상태별로 튀는 정도가 다르다 ("쏘기"로 자갈·쇳가루를 끌어서 던져 보기)
			var walls := ["steel", "glass", "rock", "wood", "dirtwall", "ice", "steel", "steel"]
			for k in walls.size():
				box(120 + k * 56, 120, 140 + k * 56, H - 21, walls[k])
			sim.stain(130 + 6 * 56, 200, 80, M("slime"))   # 점액 묻은 강철
			sim.stain(130 + 7 * 56, 200, 80, M("oil"))     # 기름 묻은 강철
			box(20, H - 50, 110, H - 21, "water")
			brush_mat = "gravel"; weapon = "grain"; tool = "shoot"; _refresh()
		10: # 시험장: 여러 물질로 만든 벽·발판·구조물. 무기·튕김·탱탱볼·끈끈이를 한곳에서 시험
			box(20, H - 60, 110, H - 21, "water")                 # 물웅덩이(물수제비·광선)
			box(120, 150, 134, H - 21, "rock")                    # 바위 기둥
			box(150, 200, 270, 205, "wood")                       # 나무 발판과 기둥
			box(155, 206, 160, H - 21, "wood"); box(260, 206, 265, H - 21, "wood")
			box(175, 186, 245, 199, "sand")                       # 발판 위 모래 더미
			box(290, 110, 293, H - 21, "glass")                   # 유리판(광선 반사, 총알에 깨짐)
			for k in range(100):                                  # 강철 비탈(도탄): 아래 기둥으로 받침
				box(310 + k, 250 - k / 2, 310 + k, 253 - k / 2, "steel")
			box(310, 250, 314, H - 41, "steel"); box(405, 202, 409, H - 41, "steel")
			box(8, 60, W - 9, 63, "steel")                        # 강철 천장(양옆 벽에 붙음, 위로 쏘면 튕김)
			box(330, H - 40, 420, H - 21, "lavarock")             # 용암석 바닥
			box(440, 240, 480, H - 21, "ice")                     # 얼음 덩어리(미끄럽고 잘 튐)
			box(490, 270, 580, H - 21, "dirtwall")                # 흙벽 둔덕(표창이 박힘, 톱날이 팜)
			box(520, 110, 527, 269, "steel")                      # 점액 묻은 강철판(달라붙음, 흙벽 위에 섬)
			sim.stain(523, 170, 70, M("slime"))
			box(555, 110, 562, 269, "steel")                      # 기름 묻은 강철판(미끄러짐)
			sim.stain(558, 170, 70, M("oil"))
			box(8, 120, 100, 126, "glass")                        # 왼벽에 붙은 유리 선반과 나무 상자
			box(40, 100, 70, 119, "wood")
			weapon = "ball"; shot_rate = 2; tool = "shoot"; _refresh()
