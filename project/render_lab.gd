extends Node2D
# 렌더 실험장: 시뮬레이션을 매 프레임 읽어 도트로 그리는 셰이더(shaders/pixel_*.gdshaderinc)를 여러 상황에서 맞춰 보는 곳
# 열기: Godot에서 render_lab.tscn을 열고 F6(현재 장면 실행)
# 조작: 1~9·0 상황 바꾸기 · R 다시 · 마우스 왼쪽 = 불 붙이기 · 오른쪽 = 물 붓기 · E = 마우스 자리 폭발
#       Q/W 누르기 = 시간 되감기/빨리감기 · F = 복원 붓 · 아래 막대 = 그 시각으로 (time_lab.gd)
#       G = 셰이더 끄고 켜기(엔진 원래 그림과 비교) · 스페이스 = 멈춤 · 오른쪽 슬라이더로 불꽃 모양 조절

const GW := 320
const GH := 180
const SC := 4.0
const SCENES := ["불", "1 나무 한 조각 → 숲", "2 좁은 틈", "3 폭발로 흩어짐", "4 물로 일부 끄기", "5 기름 웅덩이",
	"액체", "6 물 붓기", "7 여러 액체", "8 용암과 물",
	"연기", "9 모닥불 연기", "10 증기와 독가스",
	"동굴", "11 횃불·화로·모닥불",
	"시간", "12 부수고 태운 뒤 되감기", "16 나만 시간 밖(묶기)"]
const GASES := ["smoke", "soot", "steam", "toxgas", "fgas", "fgas2", "acidgas", "frost", "fizz"]
# 이름, 비침(투명도: 물 가장 맑음 > 산성 > 점액 > 독 > 기름 > 피 > 용암 불투명), 그리는 방식(pl_style)
const LIQUIDS := [["water", 0.5, 0], ["oil", 0.12, 6], ["acid", 0.46, 1], ["slime", 0.26, 4], ["blood", 0.05, 3], ["poison", 0.16, 2], ["lava", 0.0, 5]]
const SLIDERS := [
	["pf_len", "혀 높이(칸)", 2.0, 60.0, 28.0],
	["pf_tsize", "혀 자리 폭(칸)", 1.0, 16.0, 8.0],
	["pf_wide", "넓은 화재 기준 폭(칸)", 4.0, 120.0, 40.0],
	["pf_width", "혀 밑동 폭", 0.2, 1.2, 0.8],
	["pf_vary", "혀마다 높이 차이", 0.0, 1.0, 0.35],
	["pf_peak", "바깥 혀 낮음", 0.0, 1.0, 0.55],
	["pf_core", "흰빛 심 크기", 0.0, 1.5, 0.1],
	["pf_lean", "바깥 혀 기울기", 0.0, 1.5, 0.6],
	["pf_cool", "위로 붉어짐", 0.0, 1.5, 0.35],
	["pf_flare", "물체 밖으로 퍼짐", 0.0, 2.0, 0.45],
	["pf_body", "아래 몸통 높이", 0.0, 1.0, 0.0],
	["pf_nub", "가장자리 돌기", 0.0, 0.5, 0.1],
	["pf_bulge", "아래 볼록함", 0.0, 1.0, 0.35],
	["pf_dig", "연료 속으로 파고듦(칸)", 0.0, 4.0, 1.8],
	["pf_bed", "몸통 높이", 0.0, 12.0, 2.0],
	["pf_min", "작은 불 무시", 0.0, 0.8, 0.4],
	["pf_shape", "작은 불 높이 곡선", 0.0, 2.0, 0.7],
	["pf_sway", "휨", 0.0, 1.0, 0.25],
	["pf_curl", "핥아 오르는 휨", 0.0, 1.5, 0.6],
	["pf_split", "끝 갈라짐", 0.0, 1.5, 0.9],
	["pf_cut", "가장자리 일렁임", 0.0, 0.6, 0.18],
	["pf_inner", "속 색 덩어리", 0.0, 0.8, 0.5],
	["pf_sparks", "불씨", 0.0, 1.0, 0.6],
	["pf_rise", "움직임 빠르기", 0.0, 3.0, 1.0],
	["pf_fps", "초당 바뀜", 6.0, 60.0, 24.0],
	["pf_dots", "한 칸에 점 수", 1.0, 8.0, 1.0],
	["pl_wave", "물결 세기", 0.0, 2.0, 0.0],
	["pl_fizz_size", "산 기포 크기(칸)", 0.5, 3.0, 0.8],
	["pl_fizz_count", "산 기포 수(기체 칸당)", 0.0, 3.0, 0.56],
	["pl_shine", "물속 빛줄기", 0.0, 1.0, 0.3],
	["ps_thick", "연기 진하기", 0.2, 6.0, 3.2],
	["ps_puff", "연기 몽글몽글", 0.0, 1.0, 0.45],
	["ps_warp", "연기 비틀기(칸)", 0.0, 4.0, 1.5],
	["ps_drift", "연기 흐름", 0.0, 2.0, 0.6],
	["ps_light", "연기 윗면 밝기", 0.0, 0.6, 0.22],
]

const SHADER := """
shader_type canvas_item;
#include "res://shaders/%FIRE%.gdshaderinc"
#include "res://shaders/pixel_light.gdshaderinc"
#include "res://shaders/pixel_liquid.gdshaderinc"
#include "res://shaders/pixel_smoke.gdshaderinc"
uniform vec2 view_pos;
uniform vec2 view_size;
uniform float on = 1.0;
uniform float sil = 0.0;          // 1이면 불꽃 실루엣만(밝은 회색 바탕에 검은 불꽃)
uniform float amb = 0.55;        // 불빛 없는 곳 밝기
uniform float glow = 1.5;        // 불빛 세기(퍼지는 거리)
uniform float glow_max = 1.6;    // 불 바로 옆 최대 밝기
uniform vec3 glow_col : source_color = vec3(1.0, 0.55, 0.22);
uniform float backdrop = 1.0;    // 뒤 바위벽(빈 곳 바탕)
uniform int gas_n = 0;
uniform int gas_ids[12];
float gas_at(vec2 uv) {   // 이 칸이 기체인가(엔진 원래 기체 그림을 지우려고)
	int id = int(texture(pf_mat, uv).r * 255.0 + 0.5);
	for (int i = 0; i < 12; i++) { if (i < gas_n && gas_ids[i] == id) return 1.0; }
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
		// 뒤 바위벽: 칸 단위 노이즈로 어두운 돌 무늬(빛을 받아야 보인다)
		vec2 cellp = floor(view_pos + UV * view_size);
		float rn = pf_noise(cellp * 0.05) * 0.7 + pf_noise(cellp * 0.15 + 9.0) * 0.3;
		vec3 bg = mix(vec3(0.045, 0.045, 0.07), mix(vec3(0.16, 0.11, 0.08), vec3(0.24, 0.16, 0.11), step(0.55, rn)), backdrop);
		vec4 liq = pl_liquid(UV, TEXTURE_PIXEL_SIZE, view_pos, view_size, TIME, bg, TEXTURE);
		float gas = gas_at(UV);
		// 타는 연료(나무 등)는 연료 그대로 그리고 불꽃은 그 위 빈 곳에만 — 타는 가지 전체가 네모난 불덩이로 칠해졌다가
		// 떨어져 나가는 순간 사라지며 번쩍이지 않게. 날리는 불 알갱이 칸만 빈 곳으로 본다
		bool burning = textureLod(pf_mat, UV, 0.0).g > 0.0;
		// 떨어지는 덩어리(강체)는 물질 그림에 없고 엔진 색으로만 그려진다. 타는 덩어리는 엔진이 밝은 불색으로 칠해서
		// 한두 프레임 네모난 불덩이처럼 번쩍이므로, 불색이면 타는 연료처럼(그을린 결 + 빛나는 틈) 그린다
		bool body = int(textureLod(pf_mat, UV, 0.0).r * 255.0 + 0.5) == pf_air_id && air < 0.5;
		if (body && c.r > 0.6 && c.g > 0.2 && c.b < 0.5) { burning = true; c = vec3(0.36, 0.24, 0.14); }
		bool loose = fire > 0.5 && !burning;
		bool open = (air > 0.5 || gas > 0.5 || loose) && !body;
		vec3 base = open ? bg : c * 0.85;
		if (liq.a > 0.5) base = liq.rgb;
		// 액체 속에 갇힌 기체·빈 칸(산이 녹이며 생긴 연기 등)은 회색 연기가 아니라 그 액체 속 기포로 그린다.
		// 기포 모양은 둘레 액체 칸이 그리고(pl_gas_bubble), 이 칸 자체는 위 액체 색에 기포 속 색을 입힌다
		bool fizz = false;
		if ((gas > 0.5 || air > 0.5) && !body && pl_bubble_cell(UV, TEXTURE_PIXEL_SIZE)) {
			// 둘레(위·옆·아래·두 칸 위) 액체 칸의 색을 빌려 온다: 기포끼리 붙어 있어도 엔진 색 덩어리로 보이지 않게
			vec2 px1 = TEXTURE_PIXEL_SIZE;
			vec2 offs[5] = vec2[](vec2(0.0, -px1.y), vec2(-px1.x, 0.0), vec2(px1.x, 0.0), vec2(0.0, px1.y), vec2(0.0, -2.0 * px1.y));
			for (int k = 0; k < 5 && !fizz; k++) {
				if (pl_index(UV + offs[k]) < 0) continue;
				vec4 la = pl_liquid(UV + offs[k], px1, view_pos, view_size, TIME, bg, TEXTURE);
				if (la.a < 0.5) continue;
				fizz = true;
				vec2 qq = (floor((view_pos + UV * view_size) * 2.0) + 0.5) / 2.0;   // 액체와 같은 점 격자(칸당 2점)
				float fz = pl_gas_bubble(qq, view_pos, view_size, px1);
				base = pl_bubble_col(la.rgb, la.rgb, fz < 0.5 ? 2.0 : fz);
			}
		}
		if (open && !fizz) {
			vec4 sm = ps_smoke(UV, TEXTURE_PIXEL_SIZE, view_pos, view_size, TIME);
			base = mix(base, sm.rgb, sm.a);
		}
		if (burning) {   // 타는 연료: 나무 결이 그을리고 빛나는 틈이 천천히 일렁인다
			vec2 cq = floor((view_pos + UV * view_size) * pf_dots);
			float en = pf_noise(cq * vec2(0.35, 0.9) + vec2(0.0, TIME * 0.7)) * 0.7 + pf_noise(cq * 0.8 + TIME * 1.3) * 0.3;
			base = en > 0.74 ? pf_c2 : (en > 0.58 ? pf_ember : c * 0.45);
		}
		// 엔진의 날리는 불 알갱이는 따로 점으로 찍지 않는다(옆·아래로 튀는 잡티처럼 보임). 대신 불 위로 떠오르는 불씨
		if (open && f.a < 0.5) { vec4 em = pf_embers(UV, view_pos, view_size, TIME); if (em.a > 0.5) f = vec4(em.rgb, 1.0); }
		// 불빛: 불 둘레를 넓게 주황으로 밝힌다(지형·뒤 벽·연기 모두)
		float L = pf_light(UV);
		base *= amb + glow_col * glow_max * (1.0 - exp(-L * glow));   // 멀리까지 퍼지되 불 바로 옆이 하얗게 타지 않게
		// 불꽃은 빈 곳·기체·날리는 불 위에만. 막힌 칸(타는 연료 포함)은 윗면만 불꽃이 들쭉날쭉 파고든다
		vec4 fi = open ? vec4(0.0) : pf_flame_into(UV, TEXTURE_PIXEL_SIZE, view_pos, view_size, TIME);   // 불 아래 끝이 연료 속으로
		COLOR = vec4(open ? mix(base, f.rgb, f.a) : mix(base, fi.rgb, fi.a), 1.0);
		if (sil > 0.5) COLOR = vec4(open && f.a > 0.5 ? vec3(0.0) : vec3(0.82), 1.0);
		if (sil > 1.5) {   // 디버그: 불 바탕 덩어리 폭(빨강)·왼쪽 끝 거리(초록)·바탕(파랑)
			vec4 ff = textureLod(pf_field, UV, 0.0);
			COLOR = vec4(ff.b * 255.0 / 64.0, ff.a * 255.0 / 64.0, ff.r, 1.0);
		}
	}
}
"""

var sim: SandWorld
var mat: ShaderMaterial          # 지금 쓰는 것
var mats: Array = []             # [이전 불꽃, 새 불꽃(v2)]
var use_v2 := true
var sil := false
var scene_no := 1
var paused := false
var help: Label
var on := true
const BounceLab := preload("res://bounce_lab.gd")
const TimeLab := preload("res://time_lab.gd")
const OutOfTime := preload("res://out_of_time.gd")
var oot: Node2D                  # 나만 시간 밖(주인공·몬스터·묶기)
var tlab: Node2D                 # 시간 조작(되감기·복원 붓)
var blab: Node2D                 # 반동 탭
var tabs: TabContainer

func _ready() -> void:
	sim = SandWorld.new()
	sim.materials_path = "res://sandsim/data/materials_lab.json"   # 실험장용 물질표(뜬 용암석 추가)
	if FileAccess.file_exists("res://sandsim/data/weapons_lab.json"): sim.weapons_path = "res://sandsim/data/weapons_lab.json"   # 반동 탭에서 저장한 값
	if FileAccess.file_exists("res://sandsim/data/bounce_lab.json"): sim.bounce_path = "res://sandsim/data/bounce_lab.json"
	sim.reactions_path = "res://sandsim/data/reactions_lab.json"   # 실험장용 반응표(용암+물이 두껍게 굳음). 원본 비교 시험은 reactions.json을 그대로 씀
	sim.grid_width = GW
	sim.grid_height = GH
	sim.res = 1
	sim.position = Vector2(10, 10)
	sim.scale = Vector2(SC, SC)
	add_child(sim)
	if not sim.is_ready_world():
		sim.setup()
	for fire_inc in ["pixel_fire", "pixel_fire_v2"]:
		var m := ShaderMaterial.new()
		var sh := Shader.new(); sh.code = SHADER.replace("%FIRE%", fire_inc); m.shader = sh
		mats.append(m)
	mat = mats[1]
	var air: Color = sim.material_info(sim.material_id("air")).get("color", Color(0.055, 0.059, 0.086))
	P("air_col", Vector3(air.r, air.g, air.b))
	P("view_pos", Vector2.ZERO)
	P("view_size", Vector2(GW, GH))
	sim.material = mat
	sim.material_texture_on = true
	P("pf_fire_id", sim.material_id("fire"))
	P("pf_air_id", sim.material_id("air"))
	sim.fire_field_id = sim.material_id("fire")
	sim.fire_field_min = 0.4
	sim.fire_field_keep = 0.88   # 불 바탕을 여러 프레임에 걸쳐 섞는다: 불 덩어리 모양이 프레임마다 튀지 않게
	var ids := PackedInt32Array(); var cols := PackedVector3Array(); var clr := PackedFloat32Array(); var sty := PackedInt32Array()
	for l in LIQUIDS:
		var id: int = sim.material_id(l[0])
		var col: Color = sim.material_info(id).get("color", Color.WHITE)
		ids.append(id); cols.append(Vector3(col.r, col.g, col.b)); clr.append(l[1]); sty.append(l[2])
	while ids.size() < 8: ids.append(-1); cols.append(Vector3.ZERO); clr.append(0.0); sty.append(0)
	P("pl_n", LIQUIDS.size())
	P("pl_ids", ids)
	P("pl_cols", cols)
	P("pl_clear", clr)
	P("pl_style", sty)
	P("pl_water_col", sim.material_info(sim.material_id("water")).get("color", Color(0.15, 0.36, 0.8)))
	P("pl_lava_id", sim.material_id("lava"))
	var gids := PackedInt32Array(); var gcols := PackedVector3Array()
	for gname in GASES:
		var gid: int = sim.material_id(gname)
		var gc: Color = sim.material_info(gid).get("color", Color.GRAY) if gid >= 0 else Color.GRAY
		gids.append(gid); gcols.append(Vector3(gc.r, gc.g, gc.b))
	P("gas_n", GASES.size())
	P("gas_ids", gids)
	P("pl_gas_n", GASES.size())
	P("pl_gas_ids", gids)
	blab = BounceLab.new()
	add_child(blab)
	blab.setup(self, sim, GW, GH, SC)
	blab.visible = false
	tlab = TimeLab.new()
	add_child(tlab)
	tlab.setup(self, sim, sim.position, SC)
	oot = OutOfTime.new()
	add_child(oot)
	oot.setup(self, sim, tlab)
	_build_ui()
	load_scene(1)

# 두 재질(이전·새 불꽃) 모두에 같은 값을 넣는다
func P(name: String, v) -> void:
	for m in mats: m.set_shader_parameter(name, v)

func _swap_fire() -> void:
	use_v2 = not use_v2
	mat = mats[1 if use_v2 else 0]
	sim.material = mat
	_help()

func _help() -> void:
	help.text = "불꽃: %s (V로 바꾸기) · B: 실루엣만 %s\n왼쪽 클릭: 불 · 오른쪽 클릭: 물\nE: 폭발 · R: 다시 · 스페이스: 멈춤\nQ/W: 되감기·빨리감기 · F: 복원 붓 · T: 복원 기준\n16번(] 키): ←→ 이동 · ↑ 점프 · L 몬스터 묶기/풀기" % ["새 판(v2)" if use_v2 else "이전 판", "켜짐" if sil else "꺼짐"]

func _build_ui() -> void:
	var ui := CanvasLayer.new(); add_child(ui)
	# 오른쪽 설정창: 큰 갈래(물질 / 반동)를 탭으로 나누고, 탭마다 마우스 휠로 내려 보는 스크롤 창
	tabs = TabContainer.new()
	tabs.position = Vector2(GW * SC + 30, 10)
	var fit := func() -> void:
		var vs := get_viewport().get_visible_rect().size
		tabs.size = Vector2(max(340.0, vs.x - tabs.position.x - 10.0), max(100.0, vs.y - 20.0))
	fit.call()
	get_viewport().size_changed.connect(fit)
	ui.add_child(tabs)
	var box := _tab_box("물질")
	blab.build_ui(_tab_box("반동"))
	tabs.tab_changed.connect(_on_tab)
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
			P(s[0], v)
			if s[0] == "pf_min": sim.fire_field_min = v
			lab.text = "%s: %.2f" % [s[1], v]
		sl.value_changed.connect(upd)
		upd.call(s[4])
		box.add_child(sl)
	help = Label.new()
	_help()
	box.add_child(help)

func _tab_box(title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(310, 0)
	box.add_theme_constant_override("separation", 4)
	scroll.add_child(box)
	return box

func _on_tab(t: int) -> void:
	var bounce := t == 1
	tlab.enabled = not bounce
	if bounce: sim.history_clear()
	if bounce: keepers = []
	if bounce: oot.stop()
	blab.activate(bounce)
	if not bounce: load_scene(scene_no)
	P("amb", 0.75 if bounce else 0.55)   # 반동 탭은 불빛 없이도 잘 보이게
	P("backdrop", 0.45 if bounce else 1.0)   # 뒤 바위벽 무늬를 옅게: 벽과 탄이 잘 보이게

func _set_on(v: bool) -> void:
	on = v
	P("on", 1.0 if v else 0.0)

func M(n: String) -> int: return sim.material_id(n)
func box(x0: int, y0: int, x1: int, y1: int, m: String) -> void: sim.fill_rect(x0, y0, x1, y1, M(m))

var keepers: Array = []   # [x0, y0, x1, y1]: 계속 타도록 나무를 채우고 불을 붙이는 자리

func load_scene(n: int) -> void:
	scene_no = n
	keepers = []
	P("amb", 0.32 if n in [11, 13, 15] else 0.55)
	P("glow", 2.0 if n in [11, 13] else 1.5)
	P("glow_max", 1.9 if n in [11, 13] else 1.6)
	sim.clear()
	tlab.reset()
	if n != 16: oot.stop()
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
		11: # 동굴 불빛: 왼쪽 화로, 가운데 벽 횃불, 오른쪽 돌 둘레 모닥불. 연료를 계속 채워 꺼지지 않음
			box(50, g - 24, 51, g - 17, "rock"); box(69, g - 24, 70, g - 17, "rock")
			box(50, g - 18, 70, g - 16, "rock")
			box(53, g - 15, 54, g, "rock"); box(66, g - 15, 67, g, "rock")
			keepers.append([52, g - 21, 68, g - 19])
			box(158, g - 66, 162, g - 64, "rock")
			box(159, g - 80, 161, g, "rock")   # 횃불 기둥은 바닥까지(떠 있는 돌은 엔진이 떨어지는 덩어리로 바꿔 한 프레임씩 사라진다)
			keepers.append([158, g - 84, 162, g - 81])
			box(232, g - 4, 239, g, "rock"); box(261, g - 4, 268, g, "rock")
			keepers.append([240, g - 5, 260, g - 1])
			box(110, g - 7, 128, g, "rock"); box(185, g - 5, 196, g, "rock"); box(290, g - 10, 315, g, "rock")
			for k in keepers:
				box(k[0], k[1], k[2], k[3], "wood")
				sim.ignite((k[0] + k[2]) / 2, k[1], 2)
		13: # 불 크기 비교: 폭 2·6·16·40칸 불(연료를 계속 채움) — 불빛이 불 크기에 맞게 퍼지는지 보기
			for w in [[20, 2], [60, 6], [110, 16], [200, 40]]:
				keepers.append([w[0], g - 3, w[0] + w[1] - 1, g - 1])
			for k in keepers:
				box(k[0], k[1], k[2], k[3], "wood")
				sim.ignite((k[0] + k[2]) / 2, k[1], 2)
		14: # 피에 물 붓기: 피 웅덩이 위로 물이 쏟아져 옅어짐(희석 색), 오른쪽은 산에 물
			box(40, g - 30, 43, g, "rock"); box(150, g - 30, 153, g, "rock"); box(260, g - 30, 263, g, "rock")
			box(44, g - 18, 149, g, "blood")
			box(80, 20, 110, 50, "water")
			box(154, g - 18, 259, g, "acid")
			box(190, 20, 220, 50, "water")
		12: # 시간 복원: 오두막·돌다리·화약 든 메사·연못·나무, 폭탄상자·기름통·바위. 부수고 태운 뒤 Q로 되감거나 F로 복원
			box(4, g - 8, GW - 5, g, "dirtwall")
			for x in range(4, GW - 4):   # 완만한 언덕
				var h := int(4 + 4 * sin(x * 0.045) + 3 * sin(x * 0.11 + 1.3))
				if h > 0: box(x, g - 8 - h, x, g - 9, "dirtwall")
			var gy := func(x: int) -> int:
				return g - 8 - int(4 + 4 * sin(x * 0.045) + 3 * sin(x * 0.11 + 1.3))
			# 나무 오두막
			var hg: int = gy.call(42)
			box(28, hg - 22, 30, hg, "wood")
			box(54, hg - 22, 56, hg, "wood")
			for i in 8:
				box(25 + i * 2, hg - 24 - i * 2, 59 - i * 2, hg - 23 - i * 2, "wood")
			# 돌다리
			for x in range(96, 151):
				var k := (x - 123.0) / 27.0
				var top := 100 + int(k * k * 10)
				box(x, top, x, top + 5, "rock")
			box(92, 100, 98, gy.call(95), "rock")
			box(148, 100, 154, gy.call(151), "rock")
			# 메사: 흙벽 윗면, 속에 화약 줄기
			box(190, 78, 250, g - 8, "rock")
			box(190, 74, 250, 79, "dirtwall")
			box(200, 98, 240, 103, "gunpowder")
			# 연못
			box(268, gy.call(268) - 2, 272, g - 8, "rock")
			box(306, gy.call(306) - 2, 310, g - 8, "rock")
			box(273, g - 30, 305, g - 9, "air")
			box(273, g - 26, 305, g - 9, "water")
			# 나무 두 그루
			for x in [76, 172]:
				var b: int = gy.call(x)
				box(x, b - 30, x + 2, b, "wood")
				box(x - 10, b - 40, x + 12, b - 30, "wood")
				box(x - 5, b - 46, x + 7, b - 40, "wood")
			# 몸체
			sim.add_crate(225, 64)
			sim.add_barrel(66, hg - 6, M("oil"))
			sim.add_boulder(165, gy.call(165) - 6, 5)
		16: # 나만 시간 밖: 왼쪽 언덕(주인공)과 오른쪽 언덕(몬스터) 사이 나무 다리, 아래는 용암.
			# 다리를 태워 몬스터를 떨어뜨린 뒤 Q로 되감으면 몬스터도 같이 돌아옴. L로 묶어 두면 몬스터는 그대로, 다리만 돌아옴
			var top := g - 30
			box(4, top, 120, g, "rock")
			box(4, top, 120, top + 3, "dirtwall")
			box(180, top, GW - 5, g, "rock")
			box(180, top, GW - 5, top + 3, "dirtwall")
			box(121, g - 8, 179, g, "lava")
			box(148, top + 3, 152, g - 9, "rock")   # 다리 가운데 기둥
			box(121, top, 179, top + 2, "wood")
			box(30, top - 40, 32, top - 1, "wood")   # 왼쪽 나무 한 그루
			box(20, top - 50, 42, top - 40, "wood")
			oot.spawn(Vector2(50, top), [Vector2(250, top)])
		15: # 액체 모양 비교: 물·산성·독·피·점액·용암 웅덩이(깊이 40칸)
			var names := ["water", "acid", "poison", "blood", "slime", "lava"]
			for i in 6:
				var x0 := 8 + i * 52
				box(x0, g - 50, x0 + 3, g, "rock")
				box(x0 + 4, g - 40, x0 + 47, g, names[i])
			box(320 - 8, g - 50, 320 - 5, g, "rock")
		10: # 증기와 독가스: 왼쪽은 용암에 물이 떨어져 증기, 오른쪽은 독가스 덩어리
			box(30, g - 10, 130, g, "lava")
			box(60, 30, 100, 45, "water")
			box(190, g - 50, 280, g - 20, "toxgas")
			box(200, 20, 260, 40, "steam")

func _cell_at_mouse() -> Vector2i:
	var p := (get_global_mouse_position() - sim.position) / SC
	return Vector2i(int(p.x), int(p.y))

func _physics_process(_dt: float) -> void:
	if keepers.size() > 0 and Engine.get_physics_frames() % 6 == 0 and not sim.is_time_frozen():   # 연료를 자주 채워 횃불·모닥불이 꺼졌다 켜지며 번쩍이지 않게
		var wood := M("wood")
		for k in keepers:
			for y in range(k[1], k[3] + 1):
				for x in range(k[0], k[2] + 1):
					if sim.get_cell(x, y) != wood: sim.set_cell(x, y, wood)
			sim.ignite((k[0] + k[2]) / 2, k[1], 2)
	var mt := sim.get_material_texture()
	P("pf_mat", mt)
	P("pf_field", sim.get_fire_field_texture())
	P("ps_field", sim.get_gas_field_texture())
	if blab.active:
		blab.physics()
		return
	var c := _cell_at_mouse()
	var inside := c.x >= 0 and c.y >= 0 and c.x < GW and c.y < GH
	if inside and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and (tlab.hold_dir == 0 or tlab.flowing) and not tlab.dragging: sim.ignite(c.x, c.y, 3)
	if inside and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT): sim.paint(c.x, c.y, 3, M("water"))

func _unhandled_input(ev: InputEvent) -> void:
	if blab.active:
		var p := (get_global_mouse_position() - sim.position) / SC
		if blab.handle_input(ev, Vector2(floor(p.x), floor(p.y))): return
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_SPACE: paused = not paused; sim.running = not paused
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_G: _set_on(not on)
		return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9: load_scene(ev.keycode - KEY_0)
			KEY_0: load_scene(10)
			KEY_MINUS: load_scene(11)
			KEY_EQUAL: load_scene(12)
			KEY_BRACKETRIGHT: load_scene(16)
			KEY_R: load_scene(scene_no)
			KEY_G: _set_on(not on)
			KEY_V: _swap_fire()
			KEY_B:
				sil = not sil; P("sil", 1.0 if sil else 0.0); _help()
			KEY_SPACE:
				if tlab.is_past() or sim.is_time_frozen():
					tlab.resume(); paused = false; sim.running = true
				else:
					paused = not paused; sim.running = not paused
			KEY_E:
				var c := _cell_at_mouse(); sim.explode(c.x, c.y, 8, 5)
