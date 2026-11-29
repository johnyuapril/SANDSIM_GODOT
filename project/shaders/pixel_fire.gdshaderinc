// 도트 불꽃 (공용, 이전 판: 침식으로 가늘어지는 한 덩어리 — 비교용으로 보존. 새 판은 pixel_fire_v2): 물리 격자는 그대로, 불꽃만 칸당 pf_dots×pf_dots 점으로 세밀하게 그린다.
// 불꽃 그림(스프라이트)은 쓰지 않는다. 엔진의 물질 그림(SandWorld.get_material_texture)을 읽는다.
//  1) 불 바탕(엔진의 get_fire_field_texture): 불·타는 칸을 가로로 넓게 모은 값. 가까운 불은 한 덩어리로 합쳐지고
//     멀면 나뉜다. 앞 프레임 값과 섞여 있어서 모양이 프레임마다 튀지 않고 이어진다
//  2) 실루엣: 각 점에서 아래로 훑어 불 바탕을 찾는다. 높이 h에서는 바탕을 좌우 h×pf_taper만큼 깎아서(침식) 본다
//     → 넓은 불일수록 높이 솟고, 위로 갈수록 가늘어지는 하나의 큰 혀(눈물방울 모양)가 된다
//     - 뿌리: 바탕에 붙어 안정 / 몸통: 위로 갈수록 천천히 휘는 물결 / 끝: 위로 흐르는 노이즈로 가늘게 갈라짐
//     - 소멸: 끝 위쪽에서 떨어져 나간 조각이 작은 불티로 올라감
//  3) 픽셀아트: 점 격자에 맞추고, 6색 제한, 색 경계는 실루엣과 같은 모양(안쪽으로 겹친 혀)
// 쓰는 셰이더에서: #include 하고 pf_mat(물질 그림)·pf_field(불 바탕)·pf_fire_id를 넘긴 뒤
// pf_flame(UV, TEXTURE_PIXEL_SIZE, view_pos, view_size, TIME) → vec4 (rgb = 색, a = 1이면 불꽃)
// 반복문 안에서 읽으므로 texture() 대신 textureLod(…, 0.0) — Windows(ANGLE/D3D)에서 셰이더가 실패하지 않게
// pf_fire_at(UV): 그 칸이 불인지 / pf_glow(UV, px): 둘레 불빛 세기(지형을 주황으로 물들일 때)

uniform float pf_len : hint_range(2.0, 40.0) = 22.0;      // 가장 큰 불의 불길 높이(칸)
uniform float pf_min : hint_range(0.0, 0.8) = 0.3;        // 이보다 옅은 불 바탕은 불길을 세우지 않음(혼자 날리는 알갱이)
uniform float pf_taper : hint_range(0.05, 1.5) = 0.35;    // 위로 갈수록 가늘어지는 정도(클수록 뾰족·낮음)
uniform float pf_shape : hint_range(0.2, 2.0) = 0.7;      // 바탕 세기 → 열기 곡선
uniform float pf_lobe : hint_range(0.0, 1.0) = 0.6;      // 큰 혀 사이 높낮이 차이
uniform float pf_sway : hint_range(0.0, 1.0) = 0.2;       // 몸통이 휘는 정도(불 전체가 같이)
uniform float pf_wiggle : hint_range(0.0, 1.0) = 0.35;    // 몸통 가장자리가 물결치는 정도(작은 굽이)
uniform float pf_inner : hint_range(0.0, 0.8) = 0.45;     // 안쪽 색 경계도 혀 모양으로 일렁이는 정도
uniform float pf_split : hint_range(0.0, 1.5) = 0.8;      // 끝이 갈라지는 정도
uniform float pf_cut : hint_range(0.0, 0.6) = 0.1;        // 가장자리 일렁임
uniform float pf_tsize : hint_range(0.5, 8.0) = 2.5;      // 갈라진 혀 하나의 폭(칸)
uniform float pf_sparks : hint_range(0.0, 1.0) = 0.5;     // 끝에서 떨어져 나가는 불티 양
uniform float pf_rise : hint_range(0.0, 3.0) = 1.0;       // 위로 흐르는 빠르기
uniform float pf_fps : hint_range(6.0, 60.0) = 24.0;      // 초당 바뀌는 횟수
uniform float pf_dots : hint_range(1.0, 8.0) = 4.0;       // 한 칸에 점 수(가로·세로)
uniform vec3 pf_band = vec3(0.10, 0.22, 0.36);            // 색 단계: c0|c1, c1|c2, c2|c3
uniform vec2 pf_band2 = vec2(0.52, 0.70);                 //          c3|c4, c4|c5
uniform vec3 pf_c0 : source_color = vec3(0.55, 0.10, 0.06);   // 끝·가장자리
uniform vec3 pf_c1 : source_color = vec3(0.80, 0.22, 0.06);
uniform vec3 pf_c2 : source_color = vec3(0.95, 0.40, 0.08);
uniform vec3 pf_c3 : source_color = vec3(1.0, 0.60, 0.14);
uniform vec3 pf_c4 : source_color = vec3(1.0, 0.80, 0.30);
uniform vec3 pf_c5 : source_color = vec3(1.0, 0.95, 0.70);    // 속
uniform vec3 pf_ember : source_color = vec3(0.55, 0.12, 0.04); // 타는 칸 바탕(숯불)

float pf_hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float pf_noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(pf_hash(i), pf_hash(i + vec2(1.0, 0.0)), f.x), mix(pf_hash(i + vec2(0.0, 1.0)), pf_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
uniform sampler2D pf_mat : filter_nearest;    // R = 물질 번호, G = 타는 세기, B = 수명
uniform sampler2D pf_field : filter_linear_mipmap;   // 불 바탕(SandWorld.get_fire_field_texture): R = 바탕, G = 아래·옆 가까운 가장 센 바탕
uniform int pf_fire_id = -1;
float pf_fire_at(vec2 uv) {
	vec4 m = textureLod(pf_mat, uv, 0.0);
	return (int(m.r * 255.0 + 0.5) == pf_fire_id || m.g > 0.0) ? 1.0 : 0.0;
}
float pf_glow(vec2 uv, vec2 px) {
	float g = 0.0;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.785398;
		vec2 d = vec2(cos(a), sin(a));
		g += textureLod(pf_field, uv + d * px * 4.0, 0.0).r + textureLod(pf_field, uv + d * px * 9.0, 0.0).r * 0.6;
	}
	return clamp(g / 8.0, 0.0, 1.0);
}
vec3 pf_pal(float h) {
	vec3 col = pf_c0;
	if (h > pf_band.x) col = pf_c1;
	if (h > pf_band.y) col = pf_c2;
	if (h > pf_band.z) col = pf_c3;
	if (h > pf_band2.x) col = pf_c4;
	if (h > pf_band2.y) col = pf_c5;
	return col;
}
vec4 pf_flame(vec2 uv, vec2 px, vec2 view_pos, vec2 view_size, float time) {
	vec2 cell = view_pos + uv * view_size;
	vec2 q = (floor(cell * pf_dots) + 0.5) / pf_dots;          // 세밀한 점 격자(칸당 pf_dots)
	vec2 quv = (q - view_pos) / view_size;
	if (textureLod(pf_field, quv, 0.0).g <= pf_min * 0.8) return vec4(0.0);   // 아래·옆에 불이 없으면 바로 끝
	float t = floor(time * pf_fps) / pf_fps * pf_rise;
	// 큰 혀: 가로로 크게 출렁이는 높이(불길 높이 정도의 폭)
	float lobe = 1.0 - pf_lobe * pf_noise(vec2(q.x / (pf_len * 0.45), t * 0.5));
	float heat = 0.0;
	for (int k = 0; k <= 160; k++) {
		float h = float(k) * 0.25;
		float fall = 1.0 - h / (pf_len * lobe);
		if (fall <= heat || fall <= 0.0) break;                    // 더 내려가도 더 뜨거운 곳은 없다
		// 몸통 휨: 높을수록 크게, 물결이 위로 타고 올라감(옆 불길과 같이 휨)
		float sway = (pf_noise(vec2(q.x * 0.04 + 7.0, t * 0.9 - (q.y + h) * 0.07)) - 0.5) * 2.0 * pf_sway * h
			+ (pf_noise(vec2(q.x * 0.25 + 3.0, (q.y + h * 0.5) * 0.22 + t * 2.2)) - 0.5) * pf_wiggle * min(h, 8.0);
		vec2 p = quv + vec2(-sway * px.x, h * px.y);
		float e = h * pf_taper * px.x;                              // 침식 폭: 높을수록 바탕 가장자리를 더 깎는다
		float m = min(textureLod(pf_field, p, 0.0).r, min(textureLod(pf_field, p - vec2(e, 0.0), 0.0).r, textureLod(pf_field, p + vec2(e, 0.0), 0.0).r));
		if (m > pf_min) heat = max(heat, pow((m - pf_min) / (1.0 - pf_min), pf_shape) * fall);
	}
	if (heat <= 0.0) return vec4(0.0);
	// 위로 흐르는 노이즈: 열기가 낮은 끝일수록 세게 깎아 가늘게 갈라지게
	float ts = pf_tsize;
	float n1 = pf_noise(vec2(q.x / ts, q.y / (ts * 1.8) + t * 2.4));
	float n2 = pf_noise(vec2(q.x / ts * 1.9 + 31.0, q.y / (ts * 1.5) + t * 4.0));
	float n = n1 * 0.7 + n2 * 0.3;
	float tip = 1.0 - smoothstep(0.0, 0.45, heat);
	float nb = pf_noise(vec2(q.x / (ts * 3.2) + 51.0, q.y / (ts * 2.0) + t * 1.8));
	float f = heat - (0.5 - n) * (pf_cut + pf_split * tip * tip) * 0.5 - (0.5 - nb) * pf_inner * heat;
	if (f > 0.03) return vec4(pf_pal(f), 1.0);
	// 떨어져 나간 불티: 끝 위쪽에서 작은 조각이 올라간다
	if (pf_sparks > 0.0 && heat < 0.12) {
		float s = pf_noise(vec2(q.x * 0.9 + 5.0, q.y * 0.9 + t * 6.0));
		if (s > 1.0 - pf_sparks * 0.12) return vec4(s > 0.97 ? pf_c2 : pf_c1, 1.0);
	}
	return vec4(0.0);
}
// (v2와 같은 이름 맞추기용) 이전 판은 불을 연료 속으로 끌어내리지 않는다
uniform int pf_air_id = 0;
vec4 pf_flame_into(vec2 uv, vec2 px, vec2 view_pos, vec2 view_size, float time) { return vec4(0.0); }
vec4 pf_embers(vec2 uv, vec2 view_pos, vec2 view_size, float time) { return vec4(0.0); }
