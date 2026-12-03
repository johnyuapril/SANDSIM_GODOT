extends Node2D
# 어둠과 빛: 동굴을 어둡게 하고 불·용암·전기·헤드램프·폭발만 밝힌다
# 1) 작은 화면 두 장(SubViewport)에 "스스로 빛나는 칸"(불·용암·타는 칸·전기)을 뽑아 번지게 그린다 (가까운 빛 / 넓은 빛)
# 2) 곱하기 덮개: 어두운 바탕빛 + 번진 빛 + 점 빛(폭발·총구·불꽃 무리·적 총알) + 헤드램프(벽에 가려 그림자 짐)
# 3) 더하기 덮개: 빛나는 것 둘레가 은은하게 번쩍이는 번짐(블룸)
# L 키로 켜고 끔. 엔진은 고치지 않음(엔진이 그린 화면 그림을 그대로 읽음)

const MAX_LIGHTS := 32

const EXTRACT := """
float emis(vec3 c) {
	float fire = step(0.7, c.r) * step(c.b, 0.42) * step(0.25, c.g) * step(c.g, 0.97);
	float elec = step(0.85, min(c.r, min(c.g, c.b)));
	return fire + elec;
}
vec3 emis_col(vec3 c) {
	float fire = step(0.7, c.r) * step(c.b, 0.42) * step(0.25, c.g) * step(c.g, 0.97);
	float elec = step(0.85, min(c.r, min(c.g, c.b)));
	return c * fire + vec3(0.55, 0.75, 1.0) * elec;
}
"""

const BLUR_SHADER := """
shader_type canvas_item;
uniform int taps = 3;
uniform float spread = 1.0;
""" + EXTRACT + """
void fragment() {
	vec3 acc = vec3(0.0);
	float n = 0.0;
	for (int y = -taps; y <= taps; y++) {
		for (int x = -taps; x <= taps; x++) {
			vec2 o = vec2(float(x), float(y));
			float w = exp(-dot(o, o) / float(taps * taps + 1));
			acc += emis_col(texture(TEXTURE, UV + o * TEXTURE_PIXEL_SIZE * spread).rgb) * w;
			n += w;
		}
	}
	COLOR = vec4(acc / n, 1.0);
}
"""

const MUL_SHADER := """
shader_type canvas_item;
render_mode blend_mul;
uniform sampler2D sim_tex : filter_nearest;
uniform sampler2D glow_near : filter_linear;
uniform sampler2D glow_wide : filter_linear;
uniform vec2 view_pos;
uniform vec2 view_size;
uniform float ambient = 0.42;
uniform float air_ambient = 0.4;
uniform vec4 lights[32];
uniform vec4 light_cols[32];
uniform int n_lights = 0;
uniform vec2 lamp_pos;
uniform vec2 lamp_dir = vec2(1.0, 0.0);
uniform float lamp_on = 1.0;
uniform vec3 air_col = vec3(0.055, 0.059, 0.086);

uniform vec3 gas_cols[8];
float gassy(vec3 c) {
	float g = 0.0;
	for (int i = 0; i < 8; i++) {
		vec3 k = gas_cols[i];
		float t = dot(c, k) / max(dot(k, k), 0.0001);
		g = max(g, step(0.8, t) * step(t, 1.2) * step(distance(c, k * t), 0.05));
	}
	return g;
}
float solid_at(vec2 cell) {
	vec3 c = texture(sim_tex, (cell - view_pos) / view_size).rgb;
	return step(0.03, distance(c, air_col)) * (1.0 - gassy(c));
}

vec3 smooth_tex(sampler2D t, vec2 uv) {
	// 손으로 하는 이중 선형 보간 (뷰포트 그림에 선형 거르기가 안 먹는 경우 대비) + 둘레 4점 평균으로 더 부드럽게
	vec2 sz = vec2(textureSize(t, 0));
	vec3 acc = vec3(0.0);
	for (int k = 0; k < 4; k++) {
		vec2 o = vec2(float(k % 2) - 0.5, float(k / 2) - 0.5) * 0.9;
		vec2 p = (uv * sz) + o - 0.5;
		vec2 i = floor(p); vec2 f = fract(p);
		vec3 a = texelFetch(t, ivec2(clamp(i, vec2(0.0), sz - 1.0)), 0).rgb;
		vec3 b = texelFetch(t, ivec2(clamp(i + vec2(1.0, 0.0), vec2(0.0), sz - 1.0)), 0).rgb;
		vec3 c = texelFetch(t, ivec2(clamp(i + vec2(0.0, 1.0), vec2(0.0), sz - 1.0)), 0).rgb;
		vec3 d = texelFetch(t, ivec2(clamp(i + vec2(1.0, 1.0), vec2(0.0), sz - 1.0)), 0).rgb;
		acc += mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
	}
	return acc * 0.25;
}
void fragment() {
	vec2 cell = view_pos + UV * view_size;
	vec3 here = texture(sim_tex, UV).rgb;
	float is_air = max(1.0 - step(0.03, distance(here, air_col)), gassy(here));
	vec3 L = vec3(mix(ambient, air_ambient, is_air));
	L += smooth_tex(glow_near, UV) * 2.2 + smooth_tex(glow_wide, UV) * 3.5;
	for (int i = 0; i < n_lights; i++) {
		vec4 l = lights[i];
		float d = distance(cell, l.xy);
		float f = clamp(1.0 - d / l.z, 0.0, 1.0);
		L += light_cols[i].rgb * f * f * l.w;
	}
	// 헤드램프: 부채꼴 + 몸 둘레. 벽을 지나면 3~4칸 안에서 꺼진다
	if (lamp_on > 0.5) {
		vec2 v = cell - lamp_pos;
		float d = length(v);
		float cone = smoothstep(0.80, 0.96, dot(v / max(d, 0.001), lamp_dir)) * clamp(1.0 - d / 220.0, 0.0, 1.0);
		float near = clamp(1.0 - d / 28.0, 0.0, 1.0) * 0.45;
		float lit = max(cone * 1.35, near);
		if (lit > 0.01) {
			float block = 0.0;
			for (int s = 1; s <= 14; s++) {
				vec2 p = lamp_pos + v * (float(s) / 15.0);
				block += solid_at(p) * (d / 15.0);
			}
			lit *= clamp(1.0 - block / 4.0, 0.0, 1.0);
			L += vec3(1.0, 0.95, 0.8) * lit;
		}
	}
	COLOR = vec4(min(L, vec3(1.0)), 1.0);
}
"""

# 지형 그림: 엔진이 칸마다 흔든 밝기(자글거림)를 같은 물질끼리 고르게 펴고, 큰 결 무늬와 윗면 밝음·아랫면 그늘을 넣는다
const TILE_MATS := ["rock", "dirtwall", "bedrock", "wood", "steel", "ice", "glass", "lavarock"]

const TERRAIN_SHADER := """
shader_type canvas_item;
uniform vec2 view_pos;
uniform vec2 view_size;
uniform vec3 air_col = vec3(0.055, 0.059, 0.086);
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
uniform vec3 gas_cols[8];
// 지형 그림: 8가지 물질 무늬(128x128점씩 가로로 이어 붙인 한 장), 한 칸에 2점
uniform sampler2D tile_tex : filter_nearest, repeat_enable;
uniform vec3 tile_cols[8];
uniform float tile_gain[8];
uniform sampler2D moss_tex : filter_nearest, repeat_enable;   // 56x7점, 바위·흙 윗면
uniform sampler2D back_tex : filter_nearest;                  // 뒷배경
uniform float back_gain = 1.0;
float near_col(vec3 c, vec3 k) {
	float t = dot(c, k) / max(dot(k, k), 0.0001);
	return step(0.8, t) * step(t, 1.2) * step(distance(c, k * t), 0.04);
}
float airy(vec3 c) { return 1.0 - step(0.03, distance(c, air_col)); }
// 기체(연기·그을음·증기·가스): 엔진 그림에서 색으로 알아본다. 밝기를 ±14% 흔들어 그리므로 너그럽게 비교
float gassy(vec3 c) {
	float g = 0.0;
	for (int i = 0; i < 8; i++) {
		vec3 k = gas_cols[i];
		float t = dot(c, k) / max(dot(k, k), 0.0001);
		g = max(g, step(0.8, t) * step(t, 1.2) * step(distance(c, k * t), 0.05));
	}
	return g;
}
// ---- 불꽃: 시뮬레이션의 불 칸·타는 칸을 매 프레임 읽어 도트 불꽃을 만든다 ----
// 불 칸과 타는 칸은 엔진이 주황빛으로 그린다. 용암(색 비율이 일정)은 뺀다
float lavaish(vec3 c) {
	float gr = c.g / max(c.r, 0.01); float br = c.b / max(c.r, 0.01);
	return step(0.34, gr) * step(gr, 0.45) * step(0.075, br) * step(br, 0.12);
}
float flame_src(vec3 c) {
	float hot = step(0.7, c.r) * step(c.b, 0.42) * step(0.22, c.g) * step(c.g, 0.97);
	return hot * (1.0 - lavaish(c));
}
// 불 세기 0~1 (도트 격자 위치 q, 화면 그림 좌표 quv)
float flame_heat(sampler2D tex, vec2 q, vec2 quv, vec2 px, float t) {
	float heat = 0.0;
	for (int k = 0; k <= 11; k++) {
		float h = float(k);
		float sway = (vnoise(vec2(q.x * 0.25, q.y * 0.18 + t * 1.6)) - 0.5) * h * 0.45;
		vec2 b = quv + vec2(sway * px.x, h * px.y);
		float s = flame_src(texture(tex, b).rgb) * 0.5
			+ flame_src(texture(tex, b - vec2(px.x, 0.0)).rgb) * 0.25
			+ flame_src(texture(tex, b + vec2(px.x, 0.0)).rgb) * 0.25;
		heat = max(heat, s * (1.0 - h / 12.5));
	}
	return heat;
}
// 혀 모양 끝: 위로 흘러가는 노이즈로 깎는다. 단계 색(제한 팔레트)으로 돌려준다. a=0이면 불 없음
vec4 flame_color(vec2 q, float heat, float t) {
	if (heat <= 0.0) return vec4(0.0);
	float n = vnoise(vec2(q.x * 0.42, q.y * 0.30 + t * 5.0)) * 0.65 + vnoise(vec2(q.x * 1.1, q.y * 0.8 + t * 9.0)) * 0.35;
	float f = heat * 1.35 - (1.0 - n) * 0.62;
	if (f < 0.10) return vec4(0.0);
	vec3 col = vec3(0.62, 0.13, 0.05);                 // 가장자리: 검붉은
	if (f > 0.26) col = vec3(0.93, 0.33, 0.07);        // 주황
	if (f > 0.46) col = vec3(1.0, 0.66, 0.16);         // 노랑
	if (f > 0.68) col = vec3(1.0, 0.93, 0.62);         // 속: 흰빛 노랑
	return vec4(col, 1.0);
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec3 c = texture(TEXTURE, UV).rgb;
	vec2 cell = view_pos + UV * view_size;
	// 도트 격자(한 칸에 2점)에 맞춘 위치와 끊어지는 시간(초당 12번) → 픽셀아트처럼
	vec2 q = (floor(cell * 2.0) + 0.5) / 2.0;
	vec2 quv = (q - view_pos) / view_size;
	float tq = floor(TIME * 12.0) / 12.0;
	vec4 flame = flame_color(q, flame_heat(TEXTURE, q, quv, px, tq), tq);
	float is_gas = gassy(c);
	// 불 칸·타는 칸은 빈 곳처럼 깔고 그 위에 불꽃을 그린다. 용암은 그대로
	float firecell = flame_src(c);
	if (airy(c) > 0.5 || is_gas > 0.5 || firecell > 0.5) {
		// 빈 곳: 아주 어두운 뒷벽 무늬 + 기체는 둘레로 흐린 안개처럼
		// 뒷배경 그림: 천천히 따라오는 먼 동굴 벽 (좌우는 거울처럼 이어 붙임)
		float bu = cell.x * 0.45 / 418.0;
		float bm = mod(bu, 2.0); bu = bm < 1.0 ? bm : 2.0 - bm;
		vec3 bg = texture(back_tex, vec2(bu, clamp(cell.y / 380.0, 0.0, 1.0))).rgb * back_gain;
		vec3 fog = vec3(0.0); float fw = 0.0;
		for (int y = -3; y <= 3; y++) {
			for (int x = -3; x <= 3; x++) {
				vec3 s = texture(TEXTURE, UV + vec2(float(x), float(y)) * px * 1.5).rgb;
				float g = gassy(s);
				fog += s * g; fw += g;
			}
		}
		float dens = fw / 49.0;
		vec3 gc = fw > 0.0 ? fog / fw : bg;
		float wisp = 0.7 + 0.6 * vnoise(cell / 5.0 + vec2(TIME * 0.3, -TIME * 0.2));
		gc = mix(gc, vec3(0.30, 0.28, 0.30), 0.45);   // 연기·그을음은 잿빛 뭉게구름처럼
		vec3 outc = mix(bg, gc * 0.8, clamp(dens * 0.85 * wisp, 0.0, 0.8));
		if (firecell > 0.5 && flame.a < 0.5) flame = vec4(0.55, 0.12, 0.04, 1.0);   // 타는 칸은 최소한 숯불빛
		COLOR = vec4(mix(outc, flame.rgb, flame.a), 1.0);
	} else {
		float hot = step(0.7, c.r) * step(c.b, 0.42) * step(0.25, c.g) * step(c.g, 0.97);
		vec3 acc = c; float w = 1.0;
		for (int y = -2; y <= 2; y++) {
			for (int x = -2; x <= 2; x++) {
				if (x == 0 && y == 0) continue;
				vec3 s = texture(TEXTURE, UV + vec2(float(x), float(y)) * px).rgb;
				float ok = step(distance(s, c), 0.17) * (1.0 - airy(s));
				acc += s * ok; w += ok;
			}
		}
		vec3 base = acc / w;
		float n = vnoise(cell / 10.0) * 0.5 + vnoise(cell / 3.5) * 0.3 + vnoise(cell / 30.0) * 0.2;
		base *= 0.86 + n * 0.28;
		// 물질별 그림 무늬
		int ti = -1; float best = 0.016;
		for (int i = 0; i < 8; i++) {
			vec3 k = tile_cols[i];
			float t = dot(c, k) / max(dot(k, k), 0.0001);
			float d = distance(c, k * t);
			if (t > 0.8 && t < 1.2 && d < best) { best = d; ti = i; }
		}
		if (ti >= 0) {
			vec2 tc = fract(cell / 64.0);
			base = texture(tile_tex, vec2((float(ti) + tc.x) / 8.0, tc.y)).rgb * tile_gain[ti];
			// 바위(0)·흙벽(1) 윗면엔 이끼
			if (ti <= 1) {
				float depth = -1.0;
				for (int k = 1; k <= 4; k++) {
					if (depth < 0.0 && airy(texture(TEXTURE, UV - vec2(0.0, px.y * float(k))).rgb) > 0.5) depth = float(k - 1);
				}
				if (depth >= 0.0) {
					float dy = (depth + fract(cell.y)) * 2.0 / 7.0;
					vec4 mc = texture(moss_tex, vec2(cell.x * 2.0 / 56.0, dy));
					if (dy < 1.0 && mc.a > 0.5) base = mc.rgb * 0.8;
				}
			}
		}
		float up1 = airy(texture(TEXTURE, UV - vec2(0.0, px.y)).rgb);
		float up2 = airy(texture(TEXTURE, UV - vec2(0.0, px.y * 2.0)).rgb);
		float dn1 = airy(texture(TEXTURE, UV + vec2(0.0, px.y)).rgb);
		float sd = max(airy(texture(TEXTURE, UV - vec2(px.x, 0.0)).rgb), airy(texture(TEXTURE, UV + vec2(px.x, 0.0)).rgb));
		base *= 1.0 + up1 * 0.28 + up2 * 0.1;
		base *= 1.0 - dn1 * 0.3 - sd * 0.1;
		// 불 칸 자체는 그리지 않는다 (게임이 불꽃 그림을 얹음). 용암은 그대로
		COLOR = vec4(mix(base, c, hot), 1.0);
	}
}
"""

const ADD_SHADER := """
shader_type canvas_item;
render_mode blend_add;
uniform sampler2D glow_near : filter_linear;
uniform sampler2D glow_wide : filter_linear;
uniform float strength = 1.0;
uniform sampler2D sim_tex : filter_nearest;
uniform vec2 view_pos;
uniform vec2 view_size;
uniform vec2 lamp_pos;
uniform vec2 lamp_dir = vec2(1.0, 0.0);
uniform float lamp_on = 1.0;
uniform vec3 air_col = vec3(0.055, 0.059, 0.086);
uniform vec3 gas_cols[8];
float gassy(vec3 c) {
	float g = 0.0;
	for (int i = 0; i < 8; i++) {
		vec3 k = gas_cols[i];
		float t = dot(c, k) / max(dot(k, k), 0.0001);
		g = max(g, step(0.8, t) * step(t, 1.2) * step(distance(c, k * t), 0.05));
	}
	return g;
}
vec3 smooth_tex(sampler2D t, vec2 uv) {
	// 손으로 하는 이중 선형 보간 (뷰포트 그림에 선형 거르기가 안 먹는 경우 대비) + 둘레 4점 평균으로 더 부드럽게
	vec2 sz = vec2(textureSize(t, 0));
	vec3 acc = vec3(0.0);
	for (int k = 0; k < 4; k++) {
		vec2 o = vec2(float(k % 2) - 0.5, float(k / 2) - 0.5) * 0.9;
		vec2 p = (uv * sz) + o - 0.5;
		vec2 i = floor(p); vec2 f = fract(p);
		vec3 a = texelFetch(t, ivec2(clamp(i, vec2(0.0), sz - 1.0)), 0).rgb;
		vec3 b = texelFetch(t, ivec2(clamp(i + vec2(1.0, 0.0), vec2(0.0), sz - 1.0)), 0).rgb;
		vec3 c = texelFetch(t, ivec2(clamp(i + vec2(0.0, 1.0), vec2(0.0), sz - 1.0)), 0).rgb;
		vec3 d = texelFetch(t, ivec2(clamp(i + vec2(1.0, 1.0), vec2(0.0), sz - 1.0)), 0).rgb;
		acc += mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
	}
	return acc * 0.25;
}
void fragment() {
	vec3 g = smooth_tex(glow_near, UV) * 0.30 + smooth_tex(glow_wide, UV) * 0.45;
	// 헤드램프 빛줄기: 공기 중에 희미하게 보이는 빛기둥 (벽에서 끊김)
	if (lamp_on > 0.5) {
		vec2 cell = view_pos + UV * view_size;
		vec2 v = cell - lamp_pos;
		float d = length(v);
		float cone = smoothstep(0.86, 0.985, dot(v / max(d, 0.001), lamp_dir)) * clamp(1.0 - d / 200.0, 0.0, 1.0) * smoothstep(2.0, 12.0, d);
		if (cone > 0.01) {
			float hits = 0.0;
			for (int s = 1; s <= 9; s++) {
				vec3 c = texture(sim_tex, (lamp_pos + v * (float(s) / 10.0) - view_pos) / view_size).rgb;
				hits += step(0.03, distance(c, air_col)) * (1.0 - gassy(c));
			}
			float open = clamp(1.0 - (hits - 0.5) / 2.0, 0.0, 1.0);
			g += vec3(1.0, 0.93, 0.75) * cone * 0.07 * open;
		}
	}
	COLOR = vec4(g * strength, 1.0);
}
"""

var game
var near_vp: SubViewport
var wide_vp: SubViewport
var near_rect: TextureRect
var wide_rect: TextureRect
var mul_rect: ColorRect
var add_rect: ColorRect
var mul_mat: ShaderMaterial
var add_mat: ShaderMaterial
var on := true
var terrain_mat: ShaderMaterial
var flashes: Array = []     # [위치, 반지름, 세기, 남은 프레임, 처음 프레임, 색]

func setup(g) -> void:
	game = g
	near_vp = _make_vp(3, 1.0)
	wide_vp = _make_vp(10, 1.6)
	near_rect = near_vp.get_child(0)
	wide_rect = wide_vp.get_child(0)
	mul_mat = ShaderMaterial.new()
	var sh := Shader.new(); sh.code = MUL_SHADER; mul_mat.shader = sh
	add_mat = ShaderMaterial.new()
	var sh2 := Shader.new(); sh2.code = ADD_SHADER; add_mat.shader = sh2
	mul_rect = ColorRect.new(); mul_rect.material = mul_mat; mul_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_rect = ColorRect.new(); add_rect.material = add_mat; add_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mul_rect)
	add_child(add_rect)
	terrain_mat = ShaderMaterial.new()
	var sh3 := Shader.new(); sh3.code = TERRAIN_SHADER; terrain_mat.shader = sh3
	game.sim.material = terrain_mat
	var gc := PackedVector3Array()
	for id in ["steam", "smoke", "toxgas", "frost", "fgas", "fgas2", "soot", "acidgas"]:
		var mid: int = game.sim.material_id(id)
		var col: Color = game.sim.material_info(mid).get("color", Color(0, 0, 0)) if mid >= 0 else Color(-9, -9, -9)
		gc.append(Vector3(col.r, col.g, col.b))
	terrain_mat.set_shader_parameter("gas_cols", gc)
	# 지형 그림: 물질 색과 그림 평균 밝기를 맞춘다
	var atlas: Texture2D = load("res://art/terrain.png")
	var aimg := atlas.get_image()
	var cols := PackedVector3Array(); var gains := PackedFloat32Array()
	for i in TILE_MATS.size():
		var mid: int = game.sim.material_id(TILE_MATS[i])
		var mc: Color = game.sim.material_info(mid).get("color", Color(0, 0, 0)) if mid >= 0 else Color(-9, -9, -9)
		cols.append(Vector3(mc.r, mc.g, mc.b))
		var sum := 0.0; var n := 0
		for yy in range(0, 128, 4):
			for xx in range(0, 128, 4):
				sum += aimg.get_pixel(i * 128 + xx, yy).get_luminance(); n += 1
		gains.append(clampf(mc.get_luminance() / maxf(sum / n, 0.01), 0.3, 1.6) * 0.95)
	terrain_mat.set_shader_parameter("tile_tex", atlas)
	terrain_mat.set_shader_parameter("tile_cols", cols)
	terrain_mat.set_shader_parameter("tile_gain", gains)
	terrain_mat.set_shader_parameter("moss_tex", load("res://art/moss.png"))
	var back: Texture2D = load("res://art/backdrop.png")
	var bimg := back.get_image(); var bs := 0.0
	for yy in range(0, bimg.get_height(), 5):
		for xx in range(0, bimg.get_width(), 5): bs += bimg.get_pixel(xx, yy).get_luminance()
	bs /= float(ceili(bimg.get_height() / 5.0) * ceili(bimg.get_width() / 5.0))
	terrain_mat.set_shader_parameter("back_tex", back)
	terrain_mat.set_shader_parameter("back_gain", 0.085 / maxf(bs, 0.01))
	mul_mat.set_shader_parameter("gas_cols", gc)
	add_mat.set_shader_parameter("gas_cols", gc)
	for m in [mul_mat, add_mat]:
		m.set_shader_parameter("glow_near", near_vp.get_texture())
		m.set_shader_parameter("glow_wide", wide_vp.get_texture())

func _make_vp(div: int, spread: float) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(64, 64)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = false
	vp.disable_3d = true
	vp.set_meta("div", div)
	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var m := ShaderMaterial.new()
	var sh := Shader.new(); sh.code = BLUR_SHADER; m.shader = sh
	m.set_shader_parameter("taps", 2 if div <= 3 else 3)
	m.set_shader_parameter("spread", spread * div * 0.5)
	tr.material = m
	vp.add_child(tr)
	add_child(vp)
	return vp

func flash(pos: Vector2, radius: float, strength: float, frames: int, col := Color(1, 0.75, 0.45)) -> void:
	flashes.append([pos, radius, strength, frames, frames, col])

func set_on(v: bool) -> void:
	on = v
	mul_rect.visible = v
	add_rect.visible = v
	game.sim.material = terrain_mat if v else null

# 매 프레임: 그려진 영역을 엔진과 똑같이 잘라 맞추고, 빛 목록을 넘긴다
func update_view(view: Rect2i) -> void:
	var sim: SandWorld = game.sim
	var x0 := maxi(0, view.position.x); var y0 := maxi(0, view.position.y)
	var x1 := mini(sim.get_width(), view.position.x + view.size.x); var y1 := mini(sim.get_height(), view.position.y + view.size.y)
	var r := Rect2(x0, y0, maxi(1, x1 - x0), maxi(1, y1 - y0))
	mul_rect.position = r.position; mul_rect.size = r.size
	add_rect.position = r.position; add_rect.size = r.size
	var tex := sim.get_texture()
	for pair in [[near_vp, near_rect], [wide_vp, wide_rect]]:
		var vp: SubViewport = pair[0]
		var div: int = vp.get_meta("div")
		var want := Vector2i(maxi(8, int(r.size.x) / div), maxi(8, int(r.size.y) / div))
		if vp.size != want: vp.size = want
		var tr: TextureRect = pair[1]
		tr.size = Vector2(want)
		tr.texture = tex
	if not on: return
	terrain_mat.set_shader_parameter("view_pos", r.position)
	terrain_mat.set_shader_parameter("view_size", r.size)
	mul_mat.set_shader_parameter("sim_tex", tex)
	mul_mat.set_shader_parameter("view_pos", r.position)
	mul_mat.set_shader_parameter("view_size", r.size)
	var p = game.player
	mul_mat.set_shader_parameter("lamp_on", 1.0 if p.alive else 0.0)
	mul_mat.set_shader_parameter("lamp_pos", Vector2(p.x + 3 + p.facing * 2.2, p.y + 1.0))
	mul_mat.set_shader_parameter("lamp_dir", p.aim)
	for k in ["sim_tex", "view_pos", "view_size", "lamp_pos", "lamp_dir", "lamp_on"]:
		add_mat.set_shader_parameter(k, mul_mat.get_shader_parameter(k))
	# 점 빛 모으기
	var L := PackedVector4Array(); var C := PackedVector4Array()
	var add := func(pos: Vector2, radius: float, strength: float, col: Color) -> void:
		if L.size() >= MAX_LIGHTS: return
		if not r.grow(radius).has_point(pos): return
		L.append(Vector4(pos.x, pos.y, radius, strength)); C.append(Vector4(col.r, col.g, col.b, 1))
	var keep := []
	for f in flashes:
		var t: float = float(f[3]) / float(f[4])
		add.call(f[0], f[1] * (0.6 + 0.4 * t), f[2] * t, f[5])
		f[3] -= 1
		if f[3] > 0: keep.append(f)
	flashes = keep
	add.call(stage_exit_center(), 55.0, 0.9, Color(0.4, 0.95, 1.0))
	# 타는 불꽃: 20칸 네모마다 하나로 모아 주황빛 (일렁임)
	var groups := {}
	for fs in game.flame_spots:
		var key := Vector2i(int(fs[0].x) / 20, int(fs[0].y) / 20)
		var gg: Array = groups.get(key, [Vector2.ZERO, 0.0])
		gg[0] += fs[0] * (1.0 + fs[1]); gg[1] += 1.0 + fs[1]
		groups[key] = gg
	var gl := groups.values()
	gl.sort_custom(func(a, b): return a[1] > b[1])
	var t_now := Time.get_ticks_msec() * 0.001
	for i in mini(gl.size(), 12):
		var c: Vector2 = gl[i][0] / gl[i][1] + Vector2(0, -5)
		var flick := 0.85 + 0.15 * sin(t_now * 13.0 + c.x * 0.7) * sin(t_now * 7.3 + c.y)
		add.call(c, minf(26.0 + gl[i][1] * 2.5, 70.0), 1.1 * flick, Color(1, 0.5, 0.16))
	# 불꽃 무리는 무게중심 하나로
	var fsum := Vector2.ZERO; var fn := 0
	for s in game.shots.list:
		if s.kind == game.shots.FLAME: fsum += s.pos; fn += 1
	if fn > 0: add.call(fsum / fn, 30.0 + minf(fn, 60) * 0.8, 0.9, Color(1, 0.55, 0.2))
	for s in game.shots.list:
		match s.kind:
			game.shots.EBULLET: add.call(s.pos, 14.0, 0.7, Color(1, 0.3, 0.2))
			game.shots.GRENADE: add.call(s.pos, 10.0, 0.5 if (s.life / 6) % 2 == 0 else 0.15, Color(1, 0.25, 0.15))
			game.shots.BULLET: add.call(s.pos, 8.0, 0.35, Color(1, 0.9, 0.5))
			game.shots.STICKY: add.call(s.pos, 12.0, 0.6 if (s.life / 5) % 2 == 0 else 0.2, Color(1, 0.35, 0.2))
	for m in game.medkits:
		add.call(m, 12.0, 0.5, Color(0.5, 1, 0.6))
	for e in game.enemies:
		if e.alive and e.burn > 0: add.call(e.center(), 22.0, 0.7, Color(1, 0.55, 0.2))
	if p.alive and p.burn > 0: add.call(p.center(), 22.0, 0.7, Color(1, 0.55, 0.2))
	mul_mat.set_shader_parameter("lights", L)
	mul_mat.set_shader_parameter("light_cols", C)
	mul_mat.set_shader_parameter("n_lights", L.size())

func stage_exit_center() -> Vector2:
	var e: Rect2 = game.stage.exit_rect
	return e.get_center()
