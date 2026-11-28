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
var aim_from := Vector2i(-1, -1)   # 쏘기: 누른 곳에서 끌어 놓은 방향·길이로 쏜다
var mobile := false
var tool_buttons := {}
var mat_button: Button
var size_label: Label
var pause_button: Button
var picker: Control           # 물질 고르기 창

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
	if picker:
		picker.size = vs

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
	var prev := _button(scenes, "◀", func(): load_scene((scene_no + 7) % 9 + 1))
	prev.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var next := _button(scenes, "▶", func(): load_scene(scene_no % 9 + 1))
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
	_refresh()

# 물질 고르기: 화면을 덮는 큰 격자. 고르면 닫힌다
func _build_picker(rootc: Control) -> void:
	picker = ColorRect.new()
	(picker as ColorRect).color = Color(0, 0, 0, 0.75)
	picker.visible = false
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
	info.text = "장면 %d / 9" % scene_no

func cell_at(p: Vector2) -> Vector2i:
	var q := (p - sim.position) / SCALE
	return Vector2i(floori(q.x), floori(q.y))

func in_sim(p: Vector2) -> bool:
	if picker and picker.visible: return false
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
				picker.visible = false
			_:
				if e.keycode >= KEY_1 and e.keycode <= KEY_9:
					load_scene(e.keycode - KEY_0)
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and tool == "shoot":
		var c := cell_at(e.position)
		if e.pressed and in_sim(e.position):
			aim_from = c
		elif not e.pressed and aim_from.x >= 0:
			var v := Vector2(c - aim_from) / 6.0
			if v.length() < 0.5: v = Vector2(4, -1)
			v = v.limit_length(9.0)
			for k in 6:   # 한 줌(6알)을 조금씩 흩어서
				sim.shoot(aim_from.x, aim_from.y, v.x * randf_range(0.9, 1.1), v.y * randf_range(0.9, 1.1), M(brush_mat))
			aim_from = Vector2i(-1, -1)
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

func _process(_dt: float) -> void:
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
	status.text = "%d fps · 입자 %d · 강체 %d" % [Engine.get_frames_per_second(), sim.get_particle_count(), sim.get_body_count()]
	if not mobile:
		status.text += "   (PC: 1~9 장면 · 스페이스 멈춤 · . 한 단계 · C 비우기 · 휠 붓 크기 · 오른쪽 클릭 지우기)"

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
			brush_mat = "gravel"; tool = "shoot"; _refresh()
