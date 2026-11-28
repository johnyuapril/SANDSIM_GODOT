// 도트 불꽃 (공용): 시뮬레이션이 그린 화면 그림(TEXTURE)에서 불 칸·타는 칸을 읽어
// 그 순간의 모양대로 불꽃을 만든다. 불꽃 그림(스프라이트)은 쓰지 않는다.
//  1) 불의 자리: 엔진은 불 칸과 타는 칸을 주황빛으로 그린다 → 색으로 알아본다 (용암은 색 비율이 일정해서 뺀다)
//  2) 불꽃 모양: 각 점에서 아래쪽 몇 칸을 훑어 불 자리가 있으면 그 위로 불길이 선다.
//     불 자리가 넓을수록 불길이 높고 넓다(좌우 평균). 위로 흐르는 노이즈로 끝을 혀 모양으로 깎는다
//  3) 픽셀아트: 도트 격자(한 칸에 pf_dots점)에 맞추고, 시간도 초당 pf_fps번만 바꾸고, 색은 4단계로만
// 쓰는 셰이더에서: #include 하고, fragment()에서 pf_flame(TEXTURE, UV, TEXTURE_PIXEL_SIZE, view_pos, view_size, TIME)
// → vec4 (rgb = 색, a = 1이면 불꽃). pf_is_fire(c)로 그 칸 자체가 불인지 알 수 있다

uniform float pf_len : hint_range(2.0, 24.0) = 12.0;      // 불길 최대 높이(칸)
uniform float pf_sway : hint_range(0.0, 1.5) = 0.35;      // 좌우 흔들림
uniform float pf_cut : hint_range(0.0, 1.2) = 0.25;       // 가장자리를 노이즈로 깎는 정도(일렁임)
uniform float pf_tongue : hint_range(0.0, 1.0) = 0.75;    // 혀 모양 세기(0이면 평평한 띠, 1이면 뾰족한 혀가 뚜렷)
uniform float pf_twidth : hint_range(1.0, 12.0) = 4.0;    // 혀 하나의 폭(칸)
uniform float pf_gain : hint_range(0.5, 3.0) = 1.15;      // 불 세기
uniform float pf_speed : hint_range(0.0, 3.0) = 1.0;      // 일렁이는 빠르기
uniform float pf_fps : hint_range(4.0, 60.0) = 12.0;      // 초당 바뀌는 횟수(낮을수록 도트 애니메이션 같음)
uniform float pf_dots : hint_range(1.0, 4.0) = 2.0;       // 한 칸에 몇 점
uniform float pf_spread : hint_range(0.0, 1.0) = 0.6;     // 좁은 불 자리일수록 불길을 짧게(0이면 폭과 상관없이 높음)
uniform vec3 pf_band = vec3(0.30, 0.56, 0.84);                  // 색 단계가 바뀌는 세기(주황, 노랑, 속)
uniform vec3 pf_c0 : source_color = vec3(0.62, 0.13, 0.05);   // 가장자리
uniform vec3 pf_c1 : source_color = vec3(0.93, 0.33, 0.07);
uniform vec3 pf_c2 : source_color = vec3(1.0, 0.66, 0.16);
uniform vec3 pf_c3 : source_color = vec3(1.0, 0.93, 0.62);    // 속
uniform vec3 pf_ember : source_color = vec3(0.55, 0.12, 0.04); // 타는 칸 바탕(숯불)

float pf_hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float pf_noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(pf_hash(i), pf_hash(i + vec2(1.0, 0.0)), f.x), mix(pf_hash(i + vec2(0.0, 1.0)), pf_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float pf_lavaish(vec3 c) {
	float gr = c.g / max(c.r, 0.01); float br = c.b / max(c.r, 0.01);
	return step(0.34, gr) * step(gr, 0.45) * step(0.075, br) * step(br, 0.12);
}
float pf_is_fire(vec3 c) {
	float hot = step(0.7, c.r) * step(c.b, 0.42) * step(0.22, c.g) * step(c.g, 0.97);
	return hot * (1.0 - pf_lavaish(c));
}
// 불 자리 세기: 가로 5칸 평균(넓은 불일수록 1에 가깝다)과 세로 3칸 평균 중 큰 것
float pf_src(sampler2D tex, vec2 uv, vec2 px) {
	float s = pf_is_fire(texture(tex, uv).rgb) * 0.3
		+ (pf_is_fire(texture(tex, uv - vec2(px.x, 0.0)).rgb) + pf_is_fire(texture(tex, uv + vec2(px.x, 0.0)).rgb)) * 0.2
		+ (pf_is_fire(texture(tex, uv - vec2(px.x * 2.0, 0.0)).rgb) + pf_is_fire(texture(tex, uv + vec2(px.x * 2.0, 0.0)).rgb)) * 0.15;
	// 세로로 쌓인 불(타는 막대·좁은 틈)도 불 자리로 본다. 혼자 날리는 불 알갱이는 둘 다 낮아서 빠진다
	float v = (pf_is_fire(texture(tex, uv).rgb) + pf_is_fire(texture(tex, uv + vec2(0.0, px.y)).rgb) + pf_is_fire(texture(tex, uv + vec2(0.0, px.y * 2.0)).rgb)) / 3.0;
	return max(s, v * 0.75);
}
vec4 pf_flame(sampler2D tex, vec2 uv, vec2 px, vec2 view_pos, vec2 view_size, float time) {
	vec2 cell = view_pos + uv * view_size;
	vec2 q = (floor(cell * pf_dots) + 0.5) / pf_dots;          // 도트 격자
	vec2 quv = (q - view_pos) / view_size;
	float t = floor(time * pf_fps) / pf_fps * pf_speed;       // 끊기는 시간
	// 혀 모양: 가로 위치마다 불길 높이가 다르다(뾰족한 봉우리가 천천히 움직이며 솟았다 줄었다)
	float tn = pf_noise(vec2(q.x / pf_twidth, t * 1.1)) * 0.7 + pf_noise(vec2(q.x / pf_twidth * 2.3 + 17.0, t * 1.9)) * 0.3;
	float tall = mix(1.0, 0.22 + 0.78 * pow(tn, 1.8) * 1.6, pf_tongue);
	float heat = 0.0;
	for (int k = 0; k <= 24; k++) {
		float h = float(k);
		if (h > pf_len) break;
		float sway = (pf_noise(vec2(q.x * 0.22, q.y * 0.16 + t * 1.6)) - 0.5) * h * pf_sway;
		float s = smoothstep(0.3, 0.7, pf_src(tex, quv + vec2(sway * px.x, h * px.y), px));
		// 좁은 불 자리는 불길이 짧다
		float reach = pf_len * tall * mix(1.0, s, pf_spread);
		heat = max(heat, s * clamp(1.0 - h / max(reach + 0.5, 0.5), 0.0, 1.0));
	}
	if (heat <= 0.0) return vec4(0.0);
	float n = pf_noise(vec2(q.x * 0.42, q.y * 0.30 + t * 5.0)) * 0.65 + pf_noise(vec2(q.x * 1.1, q.y * 0.8 + t * 9.0)) * 0.35;
	float f = heat * pf_gain - (1.0 - n) * pf_cut;
	if (f < 0.10) return vec4(0.0);
	vec3 col = pf_c0;
	if (f > pf_band.x) col = pf_c1;
	if (f > pf_band.y) col = pf_c2;
	if (f > pf_band.z) col = pf_c3;
	return vec4(col, 1.0);
}
