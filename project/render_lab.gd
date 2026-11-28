extends Node2D
# 렌더 실험장: 시뮬레이션을 매 프레임 읽어 도트로 그리는 셰이더(shaders/pixel_*.gdshaderinc)를 여러 상황에서 맞춰 보는 곳
# 열기: Godot에서 render_lab.tscn을 열고 F6(현재 장면 실행)
# 조작: 1~9·0 상황 바꾸기 · R 다시 · 마우스 왼쪽 = 불 붙이기 · 오른쪽 = 물 붓기 · E = 마우스 자리 폭발
#       G = 셰이더 끄고 켜기(엔진 원래 그림과 비교) · 스페이스 = 멈춤 · 오른쪽 슬라이더로 불꽃 모양 조절

const GW := 320
const GH := 180
const SC := 4.0
const SCENES := ["불", "1 나무 한 조각 → 숲", "2 좁은 틈", "3 폭발로 흩어짐", "4 물로 일부 끄기", "5 기름 웅덩이",
	"액체", "6 물 붓기", "7 여러 액체", "8 용암과 물",
	"연기", "9 모닥불 연기", "10 증기와 독가스"]
const GASES := ["smoke", "soot", "steam", "toxgas", "fgas", "fgas2", "acidgas", "frost"]
const LIQUIDS := [["water", 0.35], ["oil", 0.1], ["acid", 0.3], ["slime", 0.15], ["blood", 0.1], ["poison", 0.25], ["lava", 0.0]]
const SLIDERS := [
	["pf_len", "불길 높이", 2.0, 40.0, 22.0],
	["pf_taper", "위로 가늘어짐", 0.05, 1.5, 0.35],
	["pf_min", "작은 불 무시", 0.0, 0.8, 0.3],
	["pf_shape", "열기 곡선", 0.2, 2.0, 0.7],
	["pf_lobe", "큰 혀 높낮이", 0.0, 1.0, 0.6],
	["pf_sway", "몸통 휨", 0.0, 1.0, 0.2],
	["pf_wiggle", "가장자리 물결", 0.0, 1.0, 0.35],
	["pf_inner", "속 색 일렁임", 0.0, 0.8, 0.45],
	["pf_split", "끝 갈라짐", 0.0, 1.5, 0.8],
	["pf_tsize", "갈라진 혀 폭(칸)", 0.5, 8.0, 2.5],
	["pf_cut", "가장자리 일렁임", 0.0, 0.6, 0.1],
	["pf_sparks", "불티", 0.0, 1.0, 0.5],
	["pf_rise", "오르는 빠르기", 0.0, 3.0, 1.0],
	["pf_fps", "초당 바뀜", 6.0, 60.0, 24.0],
	["pf_dots", "한 칸에 점 수", 1.0, 8.0, 4.0],
	["pl_wave", "물결 세기", 0.0, 2.0, 1.0],
	["pl_shine", "물속 빛줄기", 0.0, 1.0, 0.3],
	["ps_thick", "연기 진하기", 0.2, 6.0, 3.2],
	["ps_puff", "연기 몽글몽글", 0.0, 1.0, 0.45],
	["ps_warp", "연기 비틀기(칸)", 0.0, 4.0, 1.5],
	["ps_drift", "연기 흐름", 0.0, 2.0, 0.6],
	["ps_light", "연기 윗면 밝기", 0.0, 0.6, 0.22],
]

const SHADER := """
shader_type canvas_item;
#include "res://shaders/pixel_fire.gdshaderinc"
#include "res://shaders/pixel_liquid.gdshaderinc"
#include "res://shaders/pixel_smoke.gdshaderinc"
uniform vec2 view_pos;
uniform vec2 view_size;
uniform float on = 1.0;
uniform float glow = 0.35;
uniform int gas_n = 0;
uniform int gas_ids[8];
float gas_at(vec2 uv) {   // 이 칸이 기체인가(엔진 원래 기체 그림을 지우려고)
	int id = int(texture(pf_mat, uv).r * 255.0 + 0.5);
	for (int i = 0; i < 8; i++) { if (i < gas_n && gas_ids[i] == id) return 1.0; }
	return 0.0;
}
uniform vec3 air_col = vec3(0.055, 0.059, 0.086);
void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	if (on < 0.5) { COLOR = vec4(c, 1.0); }
	else {
		vec4 f = pf_flame(UV, TEXTURE_PIXEL_SIZE, view_pos, view_size, TIME);
		float fire = pf_fire_at(UV);
		float air = 1.0 - step(0.03, distance(c, air_col));
		vec3 bg = vec3(0.045, 0.045, 0.07);
		vec4 liq = pl_liquid(UV, TEXTURE_PIXEL_SIZE, view_pos, view_size, TIME, bg);
		float gas = gas_at(UV);
		vec3 base = (air > 0.5 || fire > 0.5 || gas > 0.5) ? bg : c * 0.85;
		if (liq.a > 0.5) base = liq.rgb;
		if (air > 0.5 || gas > 0.5 || fire > 0.5) {
			vec4 sm = ps_smoke(UV, TEXTURE_PIXEL_SIZE, view_pos, view_size, TIME);
			base = mix(base, sm.rgb, sm.a);
		}
		if (fire > 0.5 && f.a < 0.5) base = pf_c1;   // 혼자 날리는 불 알갱이는 작은 불씨 점
		if (air < 0.5 && fire < 0.5 && gas < 0.5) base += vec3(1.0, 0.45, 0.12) * pf_glow(UV, TEXTURE_PIXEL_SIZE) * glow;   // 둘레 지형에 약한 주황빛
		// 불꽃은 빈 곳·기체·타는 칸 위에만(타지 않는 벽·나무는 가리지 않음)
		bool open = air > 0.5 || gas > 0.5 || fire > 0.5;
		COLOR = vec4(open ? mix(base, f.rgb, f.a) : base, 1.0);
	}
}
"""

var sim: SandWorld
var mat: ShaderMaterial
var scene_no := 1
var paused := false
var help: Label
var on := true

func _ready() -> void:
	sim = SandWorld.new()
	sim.grid_width = GW
	sim.grid_height = GH
	sim.res = 1
	sim.position = Vector2(10, 10)
	sim.scale = Vector2(SC, SC)
	add_child(sim)
	if not sim.is_ready_world():
		sim.setup()
	mat = ShaderMaterial.new()
	var sh := Shader.new(); sh.code = SHADER; mat.shader = sh
	var air: Color = sim.material_info(sim.material_id("air")).get("color", Color(0.055, 0.059, 0.086))
	mat.set_shader_parameter("air_col", Vector3(air.r, air.g, air.b))
	mat.set_shader_parameter("view_pos", Vector2.ZERO)
	mat.set_shader_parameter("view_size", Vector2(GW, GH))
	sim.material = mat
	sim.material_texture_on = true
	mat.set_shader_parameter("pf_fire_id", sim.material_id("fire"))
	sim.fire_field_id = sim.material_id("fire")
	var ids := PackedInt32Array(); var cols := PackedVector3Array(); var clr := PackedFloat32Array()
	for l in LIQUIDS:
		var id: int = sim.material_id(l[0])
		var col: Color = sim.material_info(id).get("color", Color.WHITE)
		ids.append(id); cols.append(Vector3(col.r, col.g, col.b)); clr.append(l[1])
	while ids.size() < 8: ids.append(-1); cols.append(Vector3.ZERO); clr.append(0.0)
	mat.set_shader_parameter("pl_n", LIQUIDS.size())
	mat.set_shader_parameter("pl_ids", ids)
	mat.set_shader_parameter("pl_cols", cols)
	mat.set_shader_parameter("pl_clear", clr)
	mat.set_shader_parameter("pl_lava_id", sim.material_id("lava"))
	var gids := PackedInt32Array(); var gcols := PackedVector3Array()
	for gname in GASES:
		var gid: int = sim.material_id(gname)
		var gc: Color = sim.material_info(gid).get("color", Color.GRAY) if gid >= 0 else Color.GRAY
		gids.append(gid); gcols.append(Vector3(gc.r, gc.g, gc.b))
	mat.set_shader_parameter("gas_n", GASES.size())
	mat.set_shader_parameter("gas_ids", gids)
	_build_ui()
	load_scene(1)

func _build_ui() -> void:
	var ui := CanvasLayer.new(); add_child(ui)
	var box := VBoxContainer.new()
	box.position = Vector2(GW * SC + 30, 10)
	box.custom_minimum_size = Vector2(310, 0)
	box.add_theme_constant_override("separation", 4)
	ui.add_child(box)
	var row: HBoxContainer
	for name in SCENES:
		if not name[0].is_valid_int():
			var h := Label.new(); h.text = name; box.add_child(h)
			row = HBoxContainer.new(); box.add_child(row)
			continue
		var b := Button.new(); b.text = name
		b.pressed.connect(load_scene.bind(int(name.split(" ")[0])))
		row.add_child(b)
	var tg := CheckButton.new(); tg.text = "도트 불꽃 셰이더 (G)"; tg.button_pressed = true
	tg.toggled.connect(func(v: bool) -> void: _set_on(v))
	box.add_child(tg)
	for s in SLIDERS:
		var lab := Label.new(); box.add_child(lab)
		var sl := HSlider.new()
		sl.min_value = s[2]; sl.max_value = s[3]; sl.step = 0.01; sl.value = s[4]
		sl.custom_minimum_size = Vector2(300, 18)
		var upd := func(v: float) -> void:
			mat.set_shader_parameter(s[0], v)
			lab.text = "%s: %.2f" % [s[1], v]
		sl.value_changed.connect(upd)
		upd.call(s[4])
		box.add_child(sl)
	help = Label.new()
	help.text = "왼쪽 클릭: 불 · 오른쪽 클릭: 물\nE: 폭발 · R: 다시 · 스페이스: 멈춤"
	box.add_child(help)

func _set_on(v: bool) -> void:
	on = v
	mat.set_shader_parameter("on", 1.0 if v else 0.0)

func M(n: String) -> int: return sim.material_id(n)
func box(x0: int, y0: int, x1: int, y1: int, m: String) -> void: sim.fill_rect(x0, y0, x1, y1, M(m))

func load_scene(n: int) -> void:
	scene_no = n
	sim.clear()
	box(0, GH - 14, GW - 1, GH - 1, "rock")
	box(0, 0, 3, GH - 1, "rock")
	box(GW - 4, 0, GW - 1, GH - 1, "rock")
	var g := GH - 15
	match n:
		1: # 나무 한 조각에서 숲으로: 가지가 서로 닿은 나무 여섯 그루, 맨 왼쪽 나무 밑동에 불씨
			for i in 6:
				var x := 30 + i * 46
				box(x, g - 38, x + 3, g, "wood")
				box(x - 14, g - 50, x + 17, g - 38, "wood")
				box(x - 8, g - 58, x + 11, g - 50, "wood")
				box(x + 17, g - 44, x + 32, g - 42, "wood")
			box(20, g - 6, 40, g, "oil")
			sim.ignite(30, g - 6, 4)
		2: # 좁은 틈: 바위 사이 3칸 틈에 나무 기둥과 기름, 오른쪽엔 가는 나무 막대 두 개
			box(60, 40, 140, g, "rock")
			box(144, 40, 230, g, "rock")
			box(141, g - 50, 143, g, "wood")
			box(141, g - 10, 143, g, "oil")
			box(252, g - 40, 253, g, "wood")
			box(262, g - 40, 264, g, "wood")
			sim.ignite(142, g - 8, 2)
			sim.ignite(253, g - 2, 3)
			sim.ignite(263, g - 2, 3)
		3: # 폭발로 흩어짐: 기름 먹은 화약 더미 위로 나무 판들, 터지면 불붙은 조각이 흩어짐
			box(130, g - 12, 190, g, "gunpowder")
			box(130, g - 14, 190, g - 13, "oil")
			for i in 5:
				box(60 + i * 50, g - 60 - (i % 2) * 20, 90 + i * 50, g - 56 - (i % 2) * 20, "wood")
			box(40, g - 30, 44, g, "wood"); box(276, g - 30, 280, g, "wood")
			sim.explode(160, g - 6, 10, 6)
			sim.ignite(160, g - 20, 12)
		4: # 물로 일부 끄기: 둘레가 막힌 넓은 나무 바닥이 타는 중, 왼쪽 위에서 물이 쏟아짐
			box(26, g - 30, 29, g, "rock"); box(291, g - 30, 294, g, "rock")
			box(30, g - 10, 290, g, "wood")
			for x in range(34, 290, 10): sim.ignite(x, g - 10, 3)
			box(40, 30, 110, 45, "water")
		5: # 기름 웅덩이: 넓은 불판
			box(40, g - 16, 44, g, "rock"); box(276, g - 16, 280, g, "rock")
			box(45, g - 10, 275, g, "oil")
			sim.ignite(60, g - 10, 3)
			sim.ignite(200, g - 10, 3)
		6: # 물 붓기: 계단 그릇에 위에서 물이 쏟아짐
			box(60, g - 40, 64, g, "rock"); box(260, g - 40, 264, g, "rock")
			box(64, g - 12, 140, g, "rock")
			box(180, g - 24, 260, g - 20, "rock")
			box(90, 10, 150, 40, "water")
			box(200, 20, 240, 40, "water")
		7: # 여러 액체: 칸막이 그릇마다 다른 액체
			var names := ["water", "oil", "acid", "slime", "blood", "poison"]
			for i in 6:
				var x0 := 20 + i * 48
				box(x0, g - 40, x0 + 3, g, "rock")
				box(x0 + 4, g - 30, x0 + 43, g, names[i])
			box(308, g - 40, 311, g, "rock")
		8: # 용암과 물: 비탈을 흐르는 용암, 웅덩이 위로 떨어지는 물
			for i in 60: box(20 + i * 2, g - 60 + i, 22 + i * 2, g, "rock")
			box(24, g - 80, 60, g - 62, "lava")
			box(140, g - 20, 300, g, "lava")
			box(220, 20, 260, 40, "water")
		9: # 모닥불 연기: 나무 더미 세 개가 타며 연기를 피움
			for i in 3:
				var x := 60 + i * 90
				box(x, g - 8, x + 24, g, "wood")
				box(x + 4, g - 14, x + 20, g - 9, "wood")
				box(x + 2, g - 16, x + 22, g - 15, "oil")
				sim.ignite(x + 12, g - 16, 4)
		10: # 증기와 독가스: 왼쪽은 용암에 물이 떨어져 증기, 오른쪽은 독가스 덩어리
			box(30, g - 10, 130, g, "lava")
			box(60, 30, 100, 45, "water")
			box(190, g - 50, 280, g - 20, "toxgas")
			box(200, 20, 260, 40, "steam")

func _cell_at_mouse() -> Vector2i:
	var p := (get_global_mouse_position() - sim.position) / SC
	return Vector2i(int(p.x), int(p.y))

func _physics_process(_dt: float) -> void:
	var mt := sim.get_material_texture()
	mat.set_shader_parameter("pf_mat", mt)
	mat.set_shader_parameter("pf_field", sim.get_fire_field_texture())
	mat.set_shader_parameter("ps_field", sim.get_gas_field_texture())
	var c := _cell_at_mouse()
	var inside := c.x >= 0 and c.y >= 0 and c.x < GW and c.y < GH
	if inside and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): sim.ignite(c.x, c.y, 3)
	if inside and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT): sim.paint(c.x, c.y, 3, M("water"))

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9: load_scene(ev.keycode - KEY_0)
			KEY_0: load_scene(10)
			KEY_R: load_scene(scene_no)
			KEY_G: _set_on(not on)
			KEY_SPACE: paused = not paused; sim.running = not paused
			KEY_E:
				var c := _cell_at_mouse(); sim.explode(c.x, c.y, 8, 5)
