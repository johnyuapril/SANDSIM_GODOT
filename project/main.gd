extends Node2D
# 모래 시뮬 실험장: 물질 붓기·불·폭발·전기, 장면 8개, 멈춤·한 단계·속도 보기
# 마우스 왼쪽(터치) = 도구, 오른쪽 = 지우기, 휠 = 붓 크기. 키보드로 하던 것은 모두 위쪽 버튼으로도 된다(휴대폰용)
# 숫자 1~9 = 장면, 스페이스 = 멈춤, . = 한 단계, C = 비우기
# 강체 도구: 바위(구르는 돌), 기름통·가스통(맞거나 불붙으면 터짐), 폭탄 상자

const SCALE := 2.0
const TOP := 84.0             # 위쪽 버튼 두 줄 아래부터 시뮬 화면
var scene_no := 1
var sim: SandWorld
var tool := "paint"          # paint / fire / boom / zap / boulder / oilbarrel / gasbarrel / crate
var brush_mat := "sand"
var brush := 6
var info: Label
var status: Label
var paused := false
var aim_from := Vector2i(-1, -1)   # 쏘기: 누른 곳에서 끌어 놓은 방향·길이로 쏜다

const PALETTE := ["sand", "dirt", "gravel", "water", "oil", "acid", "lava", "slime", "blood", "poison",
	"rock", "dirtwall", "wood", "ice", "steel", "glass", "gunpowder", "metal", "steam", "smoke", "toxgas", "fgas", "frost", "air"]

func _ready() -> void:
	sim = SandWorld.new()
	sim.cell_size = SCALE
	sim.position = Vector2(0, TOP)
	add_child(sim)
	if not sim.is_ready_world():
		sim.setup()
	_build_ui()
	load_scene(1)

func _button(parent: Node, text: String, fs: int, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", fs)
	b.custom_minimum_size = Vector2(0, 34)
	b.focus_mode = Control.FOCUS_NONE   # 터치로 누른 뒤 키보드 초점이 남지 않게
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _build_ui() -> void:
	# 휴대폰(터치)에서도 쓰도록 키보드·휠·오른쪽 클릭으로만 되던 것을 모두 버튼으로도 둔다
	var layer := CanvasLayer.new()
	add_child(layer)
	var bar := HBoxContainer.new()
	bar.position = Vector2(4, 4)
	bar.add_theme_constant_override("separation", 2)
	layer.add_child(bar)
	for t in [["붓", "paint"], ["지우개", "erase"], ["불", "fire"], ["폭발", "boom"], ["전기", "zap"], ["바위", "boulder"], ["기름통", "oilbarrel"], ["가스통", "gasbarrel"], ["폭탄상자", "crate"], ["쏘기", "shoot"]]:
		_button(bar, t[0], 15, func(): tool = t[1]; _refresh())
	bar.add_child(VSeparator.new())
	_button(bar, " 붓 − ", 15, func(): brush = maxi(1, brush - 2); _refresh())
	_button(bar, " 붓 + ", 15, func(): brush = mini(40, brush + 2); _refresh())
	bar.add_child(VSeparator.new())
	_button(bar, "멈춤", 15, func(): toggle_pause())
	_button(bar, "한 단계", 15, func(): sim.step(1))
	_button(bar, "비우기", 15, func(): sim.clear())
	bar.add_child(VSeparator.new())
	_button(bar, " ◀ ", 15, func(): load_scene((scene_no + 7) % 9 + 1))
	_button(bar, " ▶ ", 15, func(): load_scene(scene_no % 9 + 1))
	# 물질 줄: 화면보다 길면 손가락으로 옆으로 밀어서 본다
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(4, 42)
	scroll.size = Vector2(1192, 40)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layer.add_child(scroll)
	var mats := HBoxContainer.new()
	mats.add_theme_constant_override("separation", 2)
	scroll.add_child(mats)
	for id in PALETTE:
		var m := sim.material_id(id)
		if m < 0:
			continue
		var inf := sim.material_info(m)
		var b := _button(mats, inf.name, 14, _pick_mat.bind(id))
		b.add_theme_color_override("font_color", (inf.color as Color).lightened(0.3))
	info = Label.new()
	info.position = Vector2(6, TOP + 340 * SCALE + 4)
	layer.add_child(info)
	status = Label.new()
	status.position = Vector2(6, TOP + 340 * SCALE - 24)
	status.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
	layer.add_child(status)
	_refresh()

func _pick_mat(id: String) -> void:
	brush_mat = id
	if tool != "shoot": tool = "paint"
	_refresh()

func toggle_pause() -> void:
	paused = not paused
	sim.running = not paused

func _refresh() -> void:
	var mname: String = sim.material_info(sim.material_id(brush_mat)).get("name", brush_mat)
	var tname: String = {"paint": "붓: " + mname, "erase": "지우개", "fire": "불", "boom": "폭발", "zap": "전기", "boulder": "바위", "oilbarrel": "기름통", "gasbarrel": "가스통", "crate": "폭탄 상자", "shoot": "쏘기(끌어서 놓기): " + mname}[tool]
	info.text = "%s  · 붓 크기 %d  · 장면 %d  (PC: 1~9 장면, 스페이스 멈춤, . 한 단계, C 비우기, 휠 붓 크기, 오른쪽 클릭 지우기)" % [tname, brush, scene_no]

func cell_at(p: Vector2) -> Vector2i:
	var q := (p - sim.position) / SCALE
	return Vector2i(int(q.x), int(q.y))

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_SPACE:
				toggle_pause()
			KEY_PERIOD:
				sim.step(1)
			KEY_C:
				sim.clear()
			_:
				if e.keycode >= KEY_1 and e.keycode <= KEY_9:
					load_scene(e.keycode - KEY_0)
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and tool == "shoot":
		var c := cell_at(e.position)
		if e.pressed and c.y >= 0:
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
			var c := cell_at(e.position)
			if c.y < 0: return
			match tool:
				"fire": sim.ignite(c.x, c.y, brush)
				"boom": sim.explode(c.x, c.y, maxi(4, brush), 4.0)
				"zap": sim.zap(c.x, c.y)
				"boulder": sim.add_boulder(c.x, c.y, maxi(3, brush))
				"oilbarrel": sim.add_barrel(c.x, c.y, M("oil"))
				"gasbarrel": sim.add_barrel(c.x, c.y, M("fgas"))
				"crate": sim.add_crate(c.x, c.y)

func _process(_dt: float) -> void:
	var c := cell_at(get_viewport().get_mouse_position())
	if c.y < 0:
		pass   # 버튼 줄을 누르는 중
	elif Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and tool == "paint":
		var m := sim.material_id(brush_mat)
		var kind: String = sim.material_info(m).kind
		sim.paint(c.x, c.y, brush, m, 1.0 if kind == "static" else 0.5)
	elif Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and tool == "erase"):
		sim.paint(c.x, c.y, brush, sim.material_id("air"))
	status.text = "%d fps · 단계 %d · 움직이는 칸 %d · 청크 %d · 입자 %d · 강체 %d%s" % [Engine.get_frames_per_second(), sim.get_frame(), sim.get_active_cells(), sim.get_active_chunks(), sim.get_particle_count(), sim.get_body_count(), "  (멈춤)" if paused else ""]

# ---- 장면 ----
func M(id: String) -> int:
	return sim.material_id(id)

func box(x0: int, y0: int, x1: int, y1: int, id: String, prob := 1.0) -> void:
	sim.fill_rect(x0, y0, x1, y1, M(id), prob)

func load_scene(n: int) -> void:
	scene_no = n
	if info: _refresh()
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
