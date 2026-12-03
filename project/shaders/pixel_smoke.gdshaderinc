// 도트 연기 (공용): 엔진이 모아 주는 기체 바탕(SandWorld.get_gas_field_texture)으로 뭉게구름을 그린다.
//  - 기체 바탕: 둘레 기체 칸의 밀도(A)와 평균 색(RGB). 앞 프레임과 섞여 있어서 구름 모양이 이어진다
//  - 칸당 pf_dots×pf_dots 점, 위로 흐르는 노이즈로 바탕 읽는 자리를 비틀어 몽글몽글한 가장자리
//  - 밀도를 3단계로 끊고(제한 팔레트), 위가 옅으면 밝게·아래가 옅으면 어둡게 → 부피감
// 쓰는 셰이더에서: pixel_fire.gdshaderinc 다음에 #include. ps_field를 넘기고
// ps_smoke(UV, TEXTURE_PIXEL_SIZE, view_pos, view_size, TIME) → vec4 (rgb = 색, a = 덮는 정도)

uniform sampler2D ps_field : filter_linear;
uniform float ps_thick : hint_range(0.2, 6.0) = 3.2;      // 진하기
uniform float ps_puff : hint_range(0.0, 1.0) = 0.45;      // 몽글몽글함(가장자리 비틀기)
uniform float ps_warp : hint_range(0.0, 4.0) = 1.5;       // 바탕을 비트는 거리(칸)
uniform float ps_drift : hint_range(0.0, 2.0) = 0.6;      // 노이즈가 위로 흐르는 빠르기
uniform float ps_light : hint_range(0.0, 0.6) = 0.22;     // 윗면 밝기·아랫면 어둡기

vec4 ps_smoke(vec2 uv, vec2 px, vec2 view_pos, vec2 view_size, float time) {
	vec2 cell = view_pos + uv * view_size;
	vec2 q = (floor(cell * pf_dots) + 0.5) / pf_dots;
	float t = floor(time * pf_fps) / pf_fps;
	// 비틀기: 위로 흐르는 큰 노이즈 두 개로 읽는 자리를 옮긴다
	vec2 w = vec2(pf_noise(vec2(q.x * 0.18, q.y * 0.18 + t * ps_drift)), pf_noise(vec2(q.x * 0.18 + 17.0, q.y * 0.18 + t * ps_drift + 9.0))) - 0.5;
	vec2 quv = (q + w * ps_warp * 2.0 - view_pos) / view_size;
	vec4 g = textureLod(ps_field, quv, 0.0);
	if (g.a <= 0.003) return vec4(0.0);
	float n = pf_noise(vec2(q.x * 0.28, q.y * 0.28 + t * ps_drift * 2.0)) * 0.7 + pf_noise(vec2(q.x * 0.7, q.y * 0.7 + t * ps_drift * 3.0)) * 0.3;
	float v = g.a * ps_thick + (n - 0.5) * ps_puff;
	if (v < 0.2) return vec4(0.0);
	float up = textureLod(ps_field, quv - vec2(0.0, px.y * 2.0), 0.0).a;
	float dn = textureLod(ps_field, quv + vec2(0.0, px.y * 2.0), 0.0).a;
	float shade = 1.0;
	if (up < g.a * 0.75) shade = 1.0 + ps_light;
	else if (dn < g.a * 0.75) shade = 1.0 - ps_light;
	float a = 0.4;
	if (v > 0.42) a = 0.65;
	if (v > 0.7) a = 0.88;
	return vec4(g.rgb * shade, a);
}
float ps_is_gas_cell(vec2 uv) { return textureLod(ps_field, uv, 0.0).a > 0.0 ? 1.0 : 0.0; }
