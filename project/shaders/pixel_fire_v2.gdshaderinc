// 도트 불꽃 v2 (공용, 혀 생성 방식): 물리 격자는 그대로, 불꽃만 칸당 pf_dots×pf_dots 점으로 세밀하게 그린다.
// 불꽃 그림(스프라이트)은 쓰지 않는다. 엔진의 물질 그림(SandWorld.get_material_texture)을 읽는다.
//  1) 불 바탕(엔진의 get_fire_field_texture): 불·타는 칸을 가로로 넓게 모은 값. 가까운 불은 한 덩어리로 합쳐지고
//     멀면 나뉜다. 앞 프레임 값과 섞여 있어서 모양이 프레임마다 튀지 않고 이어진다
//  2) 실루엣: 엔진이 알려 주는 불 덩어리(줄마다 이어진 폭)를 혀 자리로 나누고, 자리마다 눈물방울 혀 하나를 세운다.
//     작은 불 = 가늘고 높은 혀 한두 개, 넓은 화재 = 두꺼운 몸통 + 가운데가 높은 여러 혀.
//     혀 높이 = 그 아래 불 바탕 세기(넓고 센 불일수록 높다) × 시간에 따라 오르내림. 옆 혀와 겹치면 합쳐지고,
//     바닥 불이 혀 사이를 낮게 이어 한 덩어리가 된다
//     - 뿌리: 바탕에 붙어 안정 / 몸통: 위로 갈수록 휨 / 끝: 뾰족하게 가늘어지고 위로 불티
//     - 소멸: 끝 위쪽에서 떨어져 나간 조각이 작은 불티로 올라감
//  3) 픽셀아트: 점 격자에 맞추고, 6색 제한, 색은 혀 안쪽 깊이로(겉 붉은 테 → 속 노란 심, 눈물방울 겹침)
// 쓰는 셰이더에서: #include 하고 pf_mat(물질 그림)·pf_field(불 바탕)·pf_fire_id를 넘긴 뒤
// pf_flame(UV, TEXTURE_PIXEL_SIZE, view_pos, view_size, TIME) → vec4 (rgb = 색, a = 1이면 불꽃)
// 반복문 안에서 읽으므로 texture() 대신 textureLod(…, 0.0) — Windows(ANGLE/D3D)에서 셰이더가 실패하지 않게
// pf_fire_at(UV): 그 칸이 불인지. 불빛은 pixel_light.gdshaderinc(pf_light)
// pixel_fire.gdshaderinc(이전 판)와 이름이 같아서 둘 중 하나만 include 한다

uniform float pf_len : hint_range(2.0, 60.0) = 28.0;      // 센 불의 혀 높이(칸)
uniform float pf_min : hint_range(0.0, 0.8) = 0.4;        // 이보다 옅은 불 바탕은 불길을 세우지 않음(혼자 날리는 알갱이)
uniform float pf_shape : hint_range(0.0, 2.0) = 0.7;      // 바탕 세기 → 혀 높이 곡선(작을수록 작은 불도 높게)
uniform float pf_tsize : hint_range(1.0, 16.0) = 8.0;     // 혀 하나 자리 폭(칸): 덩어리 폭 / 이 값 = 혀 개수
uniform float pf_side : hint_range(0.1, 1.0) = 0.3;     // 좁은 덩어리(옆면·비탈의 한두 칸) 불의 키 비율
uniform float pf_wide : hint_range(4.0, 120.0) = 40.0;    // 이 폭(칸) 이상이면 넓은 화재(가장 높고 둥근 지붕 모양)
uniform float pf_width : hint_range(0.2, 1.2) = 0.8;     // 혀 밑동 반폭(자리 폭에 대한 비율)
uniform float pf_vary : hint_range(0.0, 1.0) = 0.35;      // 혀마다 높이 차이(시간에 따라 오르내림)
uniform float pf_bulge : hint_range(0.0, 1.0) = 0.35;     // 혀 아래쪽 볼록함(눈물방울)
uniform float pf_bed : hint_range(0.0, 12.0) = 2.0;
uniform float pf_peak : hint_range(0.0, 1.0) = 0.55;     // 가운데 혀보다 바깥 혀가 낮은 정도
uniform float pf_core : hint_range(0.0, 1.5) = 0.1;      // 뿌리 쪽 흰빛·노랑 심 크기
uniform float pf_lean : hint_range(0.0, 1.5) = 0.6;      // 바깥 혀가 가운데로 기우는 정도
uniform float pf_cool : hint_range(0.0, 1.5) = 0.35;
uniform float pf_flare : hint_range(0.0, 2.0) = 0.45;    // 타는 물체 밖으로 높이당 퍼지는 폭
uniform float pf_body : hint_range(0.0, 1.0) = 0.0;     // 아래 한 덩어리 몸통 높이(가운데 혀 높이에 대한 비율)
uniform float pf_nub : hint_range(0.0, 0.5) = 0.1;      // 가장자리 짧은 픽셀 돌기      // 위로 갈수록 붉어지는 정도        // 혀 사이를 잇는 몸통 높이(칸, 넓은 불일수록 두껍게)
uniform float pf_sway : hint_range(0.0, 1.0) = 0.25;
uniform float pf_split : hint_range(0.0, 1.5) = 0.9;     // 끝 갈라짐(바깥일수록 깊게 깎음)
uniform float pf_curl : hint_range(0.0, 1.5) = 0.6;      // 핥아 오르는 S자 휨      // 혀가 휘는 정도
uniform float pf_cut : hint_range(0.0, 0.6) = 0.18;       // 가장자리 일렁임
uniform float pf_inner : hint_range(0.0, 0.8) = 0.5;     // 색 경계 맞물림
uniform float pf_sparks : hint_range(0.0, 1.0) = 0.5;     // 끝에서 올라가는 불티 양
uniform float pf_rise : hint_range(0.0, 3.0) = 1.0;       // 움직임 빠르기
uniform float pf_fps : hint_range(6.0, 60.0) = 24.0;      // 초당 바뀌는 횟수
uniform float pf_dots : hint_range(1.0, 8.0) = 1.0;       // 한 칸에 점 수(가로·세로)
uniform vec3 pf_band = vec3(0.06, 0.2, 0.38);            // 색 단계: 붉은 테|주황, 주황|노랑, 노랑|흰 심
uniform vec2 pf_band2 = vec2(0.58, 0.92);                 //          c3|c4, c4|c5
uniform vec3 pf_c0 : source_color = vec3(0.76, 0.18, 0.06);   // 겉 테·끝
uniform vec3 pf_c1 : source_color = vec3(0.93, 0.33, 0.07);
uniform vec3 pf_c2 : source_color = vec3(0.98, 0.45, 0.08);
uniform vec3 pf_c3 : source_color = vec3(1.0, 0.64, 0.14);
uniform vec3 pf_c4 : source_color = vec3(1.0, 0.82, 0.32);
uniform vec3 pf_c5 : source_color = vec3(1.0, 0.96, 0.74);    // 속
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
// 6색: 짙은 붉은 테 → 붉은 주황 → 주황 → 호박색 몸통 → 노랑 → 작은 흰빛 심 (경계는 노이즈로 맞물려 나이테처럼 보이지 않게)
vec3 pf_pal(float h) {
	vec3 col = pf_c0;
	if (h > pf_band.x) col = pf_c1;
	if (h > pf_band.y) col = pf_c2;
	if (h > pf_band.z) col = pf_c3;
	if (h > pf_band2.x) col = pf_c4;
	if (h > pf_band2.y) col = pf_c5;
	return col;
}
uniform int pf_air_id = 0;
bool pf_open_at(vec2 uv) {
	vec4 m = textureLod(pf_mat, uv, 0.0);
	int id = int(m.r * 255.0 + 0.5);
	return id == pf_air_id || (id == pf_fire_id && m.g <= 0.0);   // 타는 연료는 막힌 칸(불꽃은 그 윗면에서 선다)
}
// 아래로 한 칸씩 훑어 불 바탕(뿌리)을 찾는다: 뿌리 칸 윗면까지 높이(점 단위로 이어짐), 바탕 세기(뿌리와 그 아래 두 칸 중 큰 값),
// run = 뿌리 줄의 불 덩어리 (폭, 왼쪽 끝에서 거리) — 엔진이 계산해 준 값
// wmin: 이보다 좁은 덩어리는 건너뛰고 더 아래를 찾는다(혀가 자기 덩어리 위에 선 다른 물체, 예: 바닥 불 위 나무 기둥을 뿌리로 잡지 않게)
float pf_root(vec2 q, vec2 view_pos, vec2 view_size, float maxh, float wmin, out float b, out vec2 run) {
	b = 0.0; run = vec2(0.0);
	float cy = floor(q.y);
	for (int k = 0; k <= 40; k++) {
		float fk = float(k);
		if (fk > maxh + 1.0) break;
		vec2 c = (vec2(floor(q.x) + 0.5, cy + fk + 0.5) - view_pos) / view_size;
		vec4 f = textureLod(pf_field, c, 0.0);
		// 뿌리는 지금 그 자리에 실제로 있는 연료 칸 위에만(엔진이 덩어리로 잡은 곳). 떨어져 나간 가지가 남긴
		// 불 바탕 위에 빈 공중 불덩이가 몇 프레임 떠 있다 사라지며 번쩍이지 않게
		if (f.r > pf_min && f.b > 0.0 && (!pf_open_at(c) || !pf_open_at(c + vec2(0.0, 1.0 / view_size.y)))) {   // 맨 윗칸이 막 타서 비어도 바로 아래 연료가 있으면 뿌리
			if (f.b * 255.0 + 0.5 < wmin) continue;
			vec2 d = vec2(0.0, 1.0 / view_size.y);
			float v = max(f.r, max(textureLod(pf_field, c + d, 0.0).r, textureLod(pf_field, c + d * 2.0, 0.0).r));
			b = (v - pf_min) / (1.0 - pf_min);
			run = floor(f.ba * 255.0 + 0.5);
			return max(cy + fk - q.y, 0.0);
		}
	}
	return -1.0;
}
// 혀 하나: 덩어리(왼쪽 끝 L, 폭 W)를 n 자리로 나눈 j번째 혀가 점 q를 얼마나 깊이 덮는지(1 = 속, 0 = 테두리, 음수 = 밖)
// wm = 1: 넓은 불(기름 웅덩이 등)은 혀 자리를 세상 좌표 격자(pf_tsize)에 고정한다. 덩어리 끝이 매 프레임 한두 칸씩 움직이거나
// 폭이 바뀔 때 덩어리 기준으로 나누면 모든 혀가 한꺼번에 옆으로 미끄러지고 개성(키)이 뒤바뀌어 정신없이 흔들린다
float pf_tongue(float j, float n, float L, float W, vec2 q, vec2 view_pos, vec2 view_size, float t, float wm, out float uo) {
	uo = 1.0;
	float slot = wm > 0.5 ? pf_tsize : W / n;
	float jit = (pf_noise(vec2(j * 1.7, t * 0.35)) - 0.5) * (n > 1.0 ? 0.6 : 0.15);
	float xc = wm > 0.5 ? (j + 0.5 + jit) * slot : L + (j + 0.5 + jit) * slot;
	// 혀 뿌리는 혀 가운데 양옆 두 세로줄에서 찾아 섞는다: 혀가 조금씩 옮겨 가다 연료 끝을 넘을 때
	// 한 줄에서만 찾으면 뿌리가 있다/없다로 바로 바뀌어 큰 혀가 한 프레임에 생겼다 사라진다
	float xa = floor(xc - 0.5) + 0.5;
	float wa = 1.0 - (xc - xa);
	float ba, bb2; vec2 run;
	// 혀 뿌리는 이 혀가 속한 덩어리(폭 W)에서만: 그 위에 선 좁은 물체(기둥)에 뿌리를 두면 기둥 전체를 덮는 큰 불이 한 프레임 솟는다
	float wmin = W * 0.5 - 2.0;
	float ha = pf_root(vec2(xa, q.y), view_pos, view_size, pf_len + 1.0, wmin, ba, run);
	float hb = pf_root(vec2(xa + 1.0, q.y), view_pos, view_size, pf_len + 1.0, wmin, bb2, run);
	if (ha < 0.0 && hb < 0.0) return -1.0;
	float h, b, cover;
	if (ha >= 0.0 && hb >= 0.0) { h = mix(hb, ha, wa); b = mix(bb2, ba, wa); cover = 1.0; }
	else if (ha >= 0.0) { h = ha; b = ba; cover = wa; }
	else { h = hb; b = bb2; cover = 1.0 - wa; }
	b *= smoothstep(0.0, 0.6, cover);   // 연료 끝에 걸친 만큼만 키가 선다
	float size = clamp(W / pf_wide, 0.0, 1.0);                  // 0 = 작은 불, 1 = 넓은 화재
	float rel = wm > 0.5 ? clamp((j + 0.5) * slot - L, 0.0, W) / W : (j + 0.5) / n;
	float env = 1.0 - pf_peak * pow(abs(rel * 2.0 - 1.0), 1.3) * (n > 1.0 ? 1.0 : 0.0);   // 가운데 혀가 가장 높고 바깥 혀는 낮다(전체가 삼각형)
	// 혀마다 키가 다르다: 오래 가는 개성(혀 번호로 정해짐) × 천천히 오르내림
	float pers = 0.55 + 0.55 * pf_hash(vec2(j * 7.3 + 1.0, wm > 0.5 ? 0.0 : n));
	float hv = (1.0 - pf_vary * pf_noise(vec2(j * 3.1 + 7.0, t * 1.4))) * (n > 1.0 && abs(rel - 0.5) > 0.2 ? pers : 1.0);
	// 덩어리가 아주 좁으면(옆면에 한두 칸만 타는 곳) 작은 불: 가는 막대가 높이 솟지 않게
	float thin = mix(pf_side, 1.0, clamp((W - 1.0) / (pf_tsize * 0.6), 0.0, 1.0));
	float H = max(1.5, pf_len * mix(0.6, 1.0, size) * env * hv * thin * pow(b, pf_shape));
	float u = h / H;
	uo = u;
	if (u >= 1.0) return -1.0;
	float sway = (pf_noise(vec2(j * 0.9 + 3.0, t * 0.8 - u * 1.2)) - 0.5) * 2.0 * pf_sway * h;
	float hw = max(1.2, slot * 0.5 * pf_width * (n > 1.0 ? 2.2 : 1.4)) * (0.8 + 0.4 * pf_hash(vec2(j + 0.3, wm > 0.5 ? 0.0 : n)));
	float w = hw * pow(1.0 - u, 1.4) * (1.0 + pf_bulge * sin(u * 3.14159));   // 아래는 넓게 붙고 위로 갈수록 빠르게 뾰족
	float lean = -(rel * 2.0 - 1.0) * u * u * slot * pf_lean * (n > 1.0 ? 1.0 : 0.0);   // 바깥 혀는 가운데로 기울어 오른다
	float dx = abs(q.x - xc - sway - lean) / max(w, 0.01);
	return 1.0 - max(dx, u);
}
uniform float pf_world_n = 4.0;   // 혀가 이 개수 이상인 넓은 불은 혀 자리를 세상 격자에 고정
vec4 pf_flame_top(vec2 uv, vec2 px, vec2 view_pos, vec2 view_size, float time) {
	vec2 cell = view_pos + uv * view_size;
	vec2 q = (floor(cell * pf_dots) + 0.5) / pf_dots;          // 세밀한 점 격자(칸당 pf_dots)
	vec2 quv = (q - view_pos) / view_size;
	if (textureLod(pf_field, quv, 0.0).g <= pf_min * 0.8) return vec4(0.0);   // 아래·옆에 불이 없으면 바로 끝
	float t = floor(time * pf_fps) / pf_fps * pf_rise;
	// 이 점 아래의 불 덩어리: 폭에 따라 혀 개수와 크기가 정해진다
	float b0; vec2 run0;
	float h0 = pf_root(q, view_pos, view_size, pf_len + 1.0, 0.0, b0, run0);
	float ox = 0.0;
	// 바로 아래에 뿌리가 없으면(덩어리 바깥) 옆 칸들에서 찾는다: 덩어리 끝에서 세로로 잘리지 않고
	// 바깥 혀의 둥근 옆면이 그대로 보이게
	for (int k = 1; k <= 8 && h0 < 0.0; k++) {
		ox = float((k + 1) / 2) * (k % 2 == 1 ? 1.0 : -1.0);
		h0 = pf_root(q + vec2(ox, 0.0), view_pos, view_size, pf_len + 1.0, 0.0, b0, run0);
	}
	if (h0 < 0.0) return vec4(0.0);
	float W = max(run0.x, 1.0);
	float L = floor(q.x + ox) - run0.y;
	// 밑동은 타는 물체 폭 안에서만: 덩어리 바깥으로는 높이에 비례해서만 퍼진다(바닥이 공중에 일자로 뜨지 않게)
	float dout = max(max(L - q.x, q.x - (L + W)), 0.0);
	float dclip = max(dout - 0.3 - h0 * pf_flare, 0.0);   // 바깥으로 넘친 만큼 열기를 깎아 둥글게(세로로 자르지 않게)
	if (dclip > 3.0) return vec4(0.0);
	// 혀 개수는 폭에 따라 이어서 바뀐다: 두 개수(n, n+1)의 모양을 섞어서, 폭이 문턱을 넘을 때 혀 배치가 한 프레임에 확 바뀌지 않게
	float nf = W / pf_tsize;
	float n = max(1.0, floor(nf));
	float na = nf < 1.0 ? 0.0 : smoothstep(0.0, 1.0, nf - n);
	// 핥아 오르는 휨: 높이 올라갈수록 좌우로 S자 물결(위로 흘러감)
	float lick = (pf_noise(vec2(q.x * 0.12 + 2.0, q.y * 0.2 + t * 2.6)) - 0.5) * 2.0;
	vec2 qw = vec2(q.x + lick * pf_curl * min(h0, 12.0) * 0.3, q.y);
	float heat = -1.0, u = 1.0;
	float h1 = -1.0, u1 = 1.0, h2 = -1.0, u2 = 1.0;
	float wm = step(pf_world_n, nf);   // 넓은 불은 혀 자리를 세상 격자에 고정
	if (wm > 0.5) na = 0.0;
	for (int c = 0; c < 2; c++) {
		float nn = n + float(c);
		if (c == 1 && na <= 0.0) break;
		if (c == 0 && na >= 1.0) continue;
		float sl = wm > 0.5 ? pf_tsize : W / nn;
		float i = wm > 0.5 ? floor(qw.x / sl) : clamp(floor((qw.x - L) / sl), 0.0, nn - 1.0);
		float hm = -1.0, um = 1.0, ub;
		// 이웃 혀는 둘씩(혀가 넓게 겹치고 휘어서 한 자리 건너까지 닿는다)
		for (int o = -2; o <= 2; o++) {
			float j = i + float(o);
			if (wm < 0.5 && (j < 0.0 || j > nn - 1.0)) continue;
			float hb = pf_tongue(j, nn, L, W, qw, view_pos, view_size, t, wm, ub);
			if (hb > hm) { hm = hb; um = ub; }
		}
		if (c == 0) { h1 = hm; u1 = um; } else { h2 = hm; u2 = um; }
	}
	heat = mix(h1, h2, na);
	u = mix(u1, u2, na);
	// 몸통: 덩어리가 넓을수록 두꺼운 바닥 불이 혀들을 이어 준다
	float rel0 = clamp((q.x - L) / W, 0.0, 1.0);
	float bh = pf_bed * clamp(W / 16.0, 0.3, 1.6) * sqrt(max(1.0 - pow(rel0 * 2.0 - 1.0, 2.0), 0.05))
		* (0.75 + 0.5 * pf_noise(vec2(q.x * 0.35, t * 1.2)));   // 가운데가 두꺼운 둥근 몸통, 윗면은 출렁임
	if (ox == 0.0 && h0 < bh && (1.0 - h0 / bh) * 0.55 > heat) { heat = (1.0 - h0 / bh) * 0.55; u = 0.3; }
	// 큰 몸통: 덩어리 전체를 덮는 넓은 혀 하나. 아래 절반은 양옆으로 볼록하게 부풀어 한 덩어리가 되고,
	// 그 위로 갈라진 혀들이 솟는다(빗살처럼 밑에서부터 따로 서지 않게)
	{
		float bb; vec2 br;
		float xcb = L + W * 0.5;
		// 몸통 높이는 이 점의 뿌리(이 덩어리가 있는 줄)에서 잰다. 가운데 세로줄에서 따로 찾으면 그 줄에 걸린
		// 다른 물체(바닥 불 위의 타는 나무 기둥 등) 높이에서 덩어리 폭만 한 네모 몸통이 공중에 생긴다
		float hb0 = h0; bb = b0;
		float size = clamp(W / pf_wide, 0.0, 1.0);
		float thin = mix(pf_side, 1.0, clamp((W - 1.0) / (pf_tsize * 0.6), 0.0, 1.0));
		float Hc = max(1.5, pf_len * mix(0.6, 1.0, size) * thin * pow(bb, pf_shape));
		float Hb = Hc * pf_body * (0.9 + 0.2 * pf_noise(vec2(3.0, t * 0.9)));
		float ubd = hb0 / Hb;
		float bodyw = clamp(nf - 1.0, 0.0, 1.0);   // 혀가 하나뿐인 작은 불은 그 혀가 곧 몸통(폭이 넓어지며 몸통이 서서히 생김)
		if (ubd < 1.0 && bodyw > 0.0) {
			float swb = (pf_noise(vec2(5.0, t * 0.7 - ubd)) - 0.5) * 2.0 * pf_sway * hb0;
			float hwb = W * 0.5 + 1.0;
			float wb = hwb * pow(1.0 - ubd, 0.7) * (1.0 + pf_bulge * sin(ubd * 3.14159));
			float hbody = (1.0 - max(abs(qw.x - xcb - swb) / max(wb * bodyw, 0.01), ubd)) * 0.8;
			if (hbody > heat) { heat = hbody; u = ubd * pf_body; }
		}
	}
	heat -= dclip * 0.45;
	if (heat <= -0.3) return vec4(0.0);
	// 갈라지는 불길: 세로로 길쭉하고 위로 흐르는 난류로 바깥(열기 낮은 곳)일수록 깊게 깎는다
	//  → 혀 끝이 가늘게 여러 갈래로 갈라지고, 위로 떨어져 나가며 핥아 오른다
	float tb = pf_noise(vec2(q.x * 0.55, q.y * 0.18 + t * 3.2)) * 0.55
		+ pf_noise(vec2(q.x * 1.1 + 7.0, q.y * 0.35 + t * 4.6)) * 0.35
		+ pf_noise(vec2(q.x * 1.6 + 3.0, q.y * 0.5 + t * 6.5)) * 0.1;
	float f = heat * 1.25 - tb * pf_split * 0.5 * smoothstep(0.1, 0.5, u) + (pf_noise(vec2(q.x * 0.9 + 11.0, q.y * 0.7 + t * 5.0)) - 0.5) * pf_cut;
	// 짧은 픽셀 돌기: 가장자리 긴 사선에 1×2칸 조각이 붙었다 떨어지며 위로 흐른다
	f += (pf_noise(vec2(floor(q.x) * 0.9 + 21.0, (q.y + t * 5.0) * 0.5)) - 0.5) * 2.0 * pf_nub;
	if (f > 0.0) {
		// 속 색 덩어리: 위로 흐르는 노이즈로 노랑·흰 심 경계를 불규칙하게(테두리 평행선 방지)
		float nb = pf_noise(vec2(q.x * 0.35 + 51.0, q.y * 0.22 + t * 2.5)) * 0.7 + pf_noise(vec2(q.x * 0.9, q.y * 0.6 + t * 4.0)) * 0.3;
		// 색: 혀 안쪽 깊이 + 높이(뿌리 쪽 흰빛 심, 위로 갈수록 노랑 → 주황 → 붉은 끝)
		float c = f * (1.0 + pf_core) - pf_cool * u + (nb - 0.5) * pf_inner * 0.6 * smoothstep(0.05, 0.3, f);
		return vec4(pf_pal(c), 1.0);
	}
	return vec4(0.0);
}
// 옆면 불: 타는 물체의 옆면(세로 벽)에 붙어 위로 핥아 오르는 얇은 불. 윗면 불(혀)만 있으면 불이 물체 꼭대기에만
// 크게 붙어 어색하므로, 옆면에서 타는 칸마다 바깥쪽 몇 칸 두께로 불이 붙고 그 위로 꼬리가 가늘어지며 올라간다
uniform float pf_side_reach : hint_range(0.0, 6.0) = 2.6;   // 옆면에서 바깥으로 붙는 두께(칸)
uniform float pf_side_tail : hint_range(1.0, 16.0) = 7.0;   // 타는 옆면 위로 올라가는 꼬리 길이(칸)
bool pf_burning_at(vec2 c) { vec4 m = textureLod(pf_mat, c, 0.0); return m.g > 0.0 && int(m.r * 255.0 + 0.5) != pf_air_id && int(m.r * 255.0 + 0.5) != pf_fire_id; }
vec2 pf_side_flame(vec2 q, vec2 view_pos, vec2 view_size, float t) {
	if (pf_side_reach <= 0.0) return vec2(-1.0, 1.0);
	float best = -1.0, ub = 1.0;
	for (int k = 0; k <= 10; k++) {
		float fk = float(k);
		if (fk > pf_side_tail) break;
		float yy = floor(q.y) + fk + 0.5;
		for (int sd = -1; sd <= 1; sd += 2) {
			for (int d = 1; d <= 4; d++) {
				vec2 c = (vec2(floor(q.x) + float(sd * d) + 0.5, yy) - view_pos) / view_size;
				if (pf_open_at(c)) continue;
				if (!pf_burning_at(c)) break;
				// 옆면에서 이 점까지 가로 거리. 위로 갈수록(꼬리) 두께가 줄고, 위로 흐르는 일렁임으로 혀처럼 끊긴다
				float dd = float(d) - 0.5;
				float u = fk / pf_side_tail;
				float lick = 0.55 + 0.9 * pf_noise(vec2(floor(q.x) * 0.3 + float(sd) * 7.0, (q.y + t * 7.0) * 0.28));
				float reach = pf_side_reach * pow(1.0 - u, 1.2) * lick;
				float h = 1.0 - dd / max(reach, 0.01);
				if (h > best) { best = h; ub = mix(0.15, 1.0, u) + dd * 0.08; }
				break;
			}
		}
	}
	return vec2(best, ub);
}
vec4 pf_flame(vec2 uv, vec2 px, vec2 view_pos, vec2 view_size, float time) {
	vec4 top = pf_flame_top(uv, px, view_pos, view_size, time);
	if (top.a > 0.5) return top;
	vec2 cell = view_pos + uv * view_size;
	vec2 q = (floor(cell * pf_dots) + 0.5) / pf_dots;
	float t = floor(time * pf_fps) / pf_fps * pf_rise;
	vec2 sh = pf_side_flame(q, view_pos, view_size, t);
	if (sh.x <= 0.0) return top;
	float f = sh.x * 1.1 + (pf_noise(vec2(q.x * 0.9 + 11.0, q.y * 0.7 + t * 5.0)) - 0.5) * pf_cut;
	if (f <= 0.0) return top;
	float c = f * (1.0 + pf_core) * 0.85 - pf_cool * sh.y;
	return vec4(pf_pal(c), 1.0);
}

// 불 아래 끝: 불꽃을 연료(나무 등) 윗면 속으로 들쭉날쭉하게 끌어내린다. 그 아래 한 칸은 달아오른 숯빛.
// 막힌 칸(빈 곳·불·타는 칸이 아닌 곳)에서 부른다 → vec4 (a = 1이면 그 색으로 덮음). 칸 경계에서 불이 잘려 떠 보이지 않게
uniform float pf_dig : hint_range(0.0, 4.0) = 1.8;       // 불이 연료 속으로 파고드는 깊이(칸)
vec4 pf_flame_into(vec2 uv, vec2 px, vec2 view_pos, vec2 view_size, float time) {
	if (pf_dig <= 0.0) return vec4(0.0);
	vec2 cell = view_pos + uv * view_size;
	vec2 q = (floor(cell * pf_dots) + 0.5) / pf_dots;
	vec2 quv = (q - view_pos) / view_size;
	if (textureLod(pf_field, quv, 0.0).g <= pf_min * 0.8) return vec4(0.0);   // 둘레에 불이 없으면 바로 끝
	// 위로 몇 칸 올라가야 빈 곳인가 = 연료 윗면에서의 깊이(칸)
	float dep = -1.0;
	for (int k = 1; k <= 4; k++) {
		vec2 c = (vec2(floor(q.x) + 0.5, floor(q.y) - float(k) + 0.5) - view_pos) / view_size;
		if (pf_open_at(c)) { dep = fract(q.y) + float(k - 1); break; }
	}
	if (dep < 0.0) return vec4(0.0);
	float t = floor(time * pf_fps) / pf_fps * pf_rise;
	float bite = pf_dig * (0.15 + 0.85 * (pf_noise(vec2(q.x * 0.9 + 17.0, t * 1.7)) * 0.7 + pf_noise(vec2(q.x * 2.2, t * 3.0)) * 0.3));
	if (dep > bite + 1.2) return vec4(0.0);
	// 바로 위 빈 곳에 불꽃이 있는 자리만(혀 사이 틈에서는 파고들지 않음)
	vec4 f = pf_flame(uv - vec2(0.0, (dep + 0.3) * px.y), px, view_pos, view_size, time);
	if (f.a < 0.5) return vec4(0.0);
	if (dep < bite) return vec4(f.rgb, 1.0);
	vec2 cq = floor(q * pf_dots);
	float en = pf_noise(cq * vec2(0.4, 1.0) + vec2(0.0, t * 0.8));
	return vec4(en > 0.62 ? pf_c2 : (en > 0.4 ? pf_c1 : pf_ember), 1.0);
}

// 불씨: 불 위로 드문드문 날아오르는 점. 세로 줄(칸 4개 폭)마다 몇 개가 일정 간격으로 떠오르며,
// 살랑살랑 좌우로 흔들리고, 올라갈수록 노랑 → 주황 → 붉은색으로 식다가 깜빡이며 꺼진다.
// 아래에 타는 연료(불 덩어리)가 있는 곳에서만 보인다. 불꽃이 없는 빈 칸에서 부른다 → vec4 (a = 1이면 그 색)
uniform float pf_ember_rise : hint_range(2.0, 40.0) = 11.0;   // 올라가는 빠르기(칸/초)
uniform float pf_ember_life : hint_range(0.5, 3.0) = 1.6;     // 불꽃 키의 몇 배까지 올라가나
vec4 pf_embers(vec2 uv, vec2 view_pos, vec2 view_size, float time) {
	if (pf_sparks <= 0.0) return vec4(0.0);
	vec2 cell = view_pos + uv * view_size;
	vec2 q = floor(cell) + 0.5;
	if (textureLod(pf_field, (q - view_pos) / view_size, 0.0).g <= pf_min * 0.8) return vec4(0.0);
	float t = floor(time * pf_fps) / pf_fps * pf_rise;
	const float CW = 3.0, P = 30.0;
	float cx0 = floor(q.x / CW);
	for (int dc = -1; dc <= 1; dc++) {
		float cx = cx0 + float(dc);
		for (int sl = 0; sl < 3; sl++) {
			float fs = float(sl);
			float sd = pf_hash(vec2(cx * 1.37 + fs * 9.1, 4.2));
			float spd = pf_ember_rise * (0.7 + 0.6 * pf_hash(vec2(cx, fs + 7.0)));
			// 이 줄의 불씨들: y_k = k·P − (t·spd + sd·P). 이 점 높이에 가장 가까운 것 하나만 본다
			float off = t * spd + sd * P;
			float k = floor((q.y + off) / P + 0.5);
			float ey = k * P - off;
			if (abs(ey - q.y) > 0.75) continue;
			float hk = pf_hash(vec2(cx * 3.1 + fs, k * 1.7));
			if (hk > pf_sparks) continue;                         // 드문드문
			float wob = sin(ey * 0.21 + hk * 40.0 + t * 1.3) * (0.6 + 1.4 * hk / max(pf_sparks, 0.01));
			float ex = cx * CW + 0.5 + floor(pf_hash(vec2(cx, k + fs * 3.0)) * CW) + wob;
			if (abs(floor(ex) + 0.5 - q.x) > 0.25) continue;
			// 아래 불 덩어리에서 얼마나 올라왔나 → 수명
			float bb; vec2 rn;
			float h = pf_root(vec2(floor(ex) + 0.5, q.y), view_pos, view_size, 40.0, 2.0, bb, rn);
			if (h < 0.0) continue;
			float life = pf_len * pf_ember_life * (0.5 + 0.6 * pf_hash(vec2(k, cx + 1.0))) * mix(0.5, 1.0, clamp(bb, 0.0, 1.0));
			float a = h / life;
			if (a >= 1.0 || h < 3.0) continue;
			if (a > 0.6 && pf_hash(vec2(k + cx, floor(time * 10.0))) < (a - 0.6) * 1.6) continue;   // 꺼져 가며 깜빡임
			vec3 col = a < 0.25 ? pf_c4 : (a < 0.55 ? pf_c2 : (a < 0.8 ? pf_c1 : pf_c0));
			return vec4(col, 1.0);
		}
	}
	return vec4(0.0);
}
