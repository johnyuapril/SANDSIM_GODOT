// 도트 액체 (공용): 물질 그림(pf_mat)에서 액체 칸을 읽어 그 순간의 모양대로 그린다.
//  - 수면: 맨 위 액체 칸을 찾아 밝은 테두리 한 줄, 시간에 따라 1점 높이로 출렁이는 물결
//  - 깊이: 수면에서 멀수록 어두운 색 3단계(제한 팔레트)
//  - 비침: 물·산 같은 맑은 액체는 뒤 배경이 조금 비친다. 속에 천천히 흐르는 빛줄기
//  - 용암: 굳은 껍질과 빛나는 틈이 천천히 흐른다
// 쓰는 셰이더에서: pixel_fire.gdshaderinc 다음에 #include (pf_mat, pf_noise를 같이 씀).
// pl_ids/pl_cols/pl_clear/pl_n을 넘기고 fragment()에서 pl_liquid(UV, TEXTURE_PIXEL_SIZE, view_pos, view_size, TIME, 배경색)
// → vec4 (a = 1이면 액체가 그린 점)

uniform int pl_n = 0;                 // 액체 종류 수 (최대 8)
uniform int pl_ids[8];                // 물질 번호
uniform vec3 pl_cols[8];              // 기본 색
uniform float pl_clear[8];            // 비침 정도 0~1 (물 0.35, 기름 0.1, 용암 0)
uniform int pl_lava_id = -1;          // 용암 물질 번호 (빛나는 껍질 무늬)
uniform float pl_wave : hint_range(0.0, 2.0) = 1.0;      // 물결 세기
uniform float pl_shine : hint_range(0.0, 1.0) = 0.3;     // 속 빛줄기

int pl_index(vec2 uv) {
	int id = int(textureLod(pf_mat, uv, 0.0).r * 255.0 + 0.5);
	for (int i = 0; i < 8; i++) { if (i < pl_n && pl_ids[i] == id) return i; }
	return -1;
}

// 수면 한 줄(액체 칸이고 바로 위가 공기)이 이 칸에서 좌우로 몇 칸 이어지나 → (왼쪽 끝까지 거리, 폭)
bool pl_is_surface(vec2 uv, vec2 px) {
	return pl_index(uv) >= 0 && int(textureLod(pf_mat, uv - vec2(0.0, px.y), 0.0).r * 255.0 + 0.5) == pf_air_id;
}
vec2 pl_surf_run(vec2 uv, vec2 px) {
	float l = 0.0, r = 0.0;
	for (int k = 1; k <= 24; k++) { if (!pl_is_surface(uv - vec2(px.x * float(k), 0.0), px)) break; l += 1.0; }
	for (int k = 1; k <= 24; k++) { if (!pl_is_surface(uv + vec2(px.x * float(k), 0.0), px)) break; r += 1.0; }
	return vec2(l, l + r + 1.0);
}
// 이 줄에서 액체(아무 액체)가 좌우로 몇 칸 이어지나(가는 물줄기·물방울 판별)
float pl_row_width(vec2 uv, vec2 px) {
	float n = 1.0;
	for (int k = 1; k <= 8; k++) { if (pl_index(uv - vec2(px.x * float(k), 0.0)) < 0) break; n += 1.0; }
	for (int k = 1; k <= 8; k++) { if (pl_index(uv + vec2(px.x * float(k), 0.0)) < 0) break; n += 1.0; }
	return n;
}
// 물결: 고인 물의 수면 폭에 맞춘 출렁임. 좁은 웅덩이·물줄기는 잔잔하고, 넓을수록 크고 길게 출렁인다.
// 물결 마디가 수면 양 끝에 붙어서(벽에 부딪혀 되돌아오는 출렁임) 물 양·모양이 바뀌면 무늬도 같이 바뀐다
float pl_wave_at(float x, vec2 run, float t) {
	float W = run.y;
	float amp = pl_wave * smoothstep(4.0, 20.0, W);
	if (amp <= 0.0) return 0.0;
	float l = run.x, r = W - 1.0 - run.x;
	float edge = smoothstep(0.0, 6.0, min(l, r));          // 벽·웅덩이 끝에서는 잔잔하게(물결이 물 모양에 붙어 보이게)
	float ripple = sin(x * 0.35 + t * 2.2) * 0.6 + sin(x * 0.9 - t * 1.7) * 0.4;
	if (W >= 49.0) return ripple * amp * mix(0.35, 1.0, edge);   // 아주 넓은 물: 잔물결이 지나감(끝 쪽은 약하게)
	float u = (l + 0.5) / W;                               // 수면 안 위치 0~1
	float m = max(1.0, floor(W / 14.0 + 0.5));             // 넓을수록 마디 수가 늘어남
	float slosh = sin(3.14159 * m * u) * cos(t * (2.2 + 4.0 / sqrt(W)));
	return (slosh * 0.8 + ripple * 0.3 * edge) * amp;
}

vec4 pl_liquid(vec2 uv, vec2 px, vec2 view_pos, vec2 view_size, float time, vec3 bg) {
	vec2 cell = view_pos + uv * view_size;
	float dots = 2.0;
	vec2 q = (floor(cell * dots) + 0.5) / dots;
	float t = floor(time * 10.0) / 10.0;
	bool upper = fract(cell.y) < 0.5;     // 칸의 윗점 줄
	int li = pl_index(uv);
	if (li < 0) {
		if (int(textureLod(pf_mat, uv, 0.0).r * 255.0 + 0.5) != pf_air_id) return vec4(0.0);   // 물결은 공기 칸에만
		// 바로 아래가 액체 수면이면, 물결이 솟을 때 아랫점 줄을 액체로 채운다
		int below = pl_index(uv + vec2(0.0, px.y));
		if (below < 0 || upper) return vec4(0.0);
		float wb = pl_wave_at(q.x, pl_surf_run(uv + vec2(0.0, px.y), px), t);
		if (wb > 0.55) {
			return vec4(mix(pl_cols[below] * 1.45, vec3(1.0), 0.25), 1.0);
		}
		return vec4(0.0);
	}
	// 수면에서 몇 칸 아래인가
	float depth = 0.0;
	// 위로 빈 곳(공기)이 나올 때까지 센다: 액체 속에 섞인 다른 액체·알갱이 한 칸을 수면으로 착각하면
	// 그 아래로 밝은 수면 줄과 세로 막대(올챙이 모양)가 생기므로, 공기가 아닌 칸은 모두 물 속으로 본다
	for (int k = 1; k <= 48; k++) {   // 얼룩이 수면을 따라 움직이도록 깊게까지 센다
		int id = int(textureLod(pf_mat, uv - vec2(0.0, px.y * float(k)), 0.0).r * 255.0 + 0.5);
		if (id != pf_air_id) depth += 1.0; else break;
	}
	bool top = depth < 0.5;
	if (top && upper && pl_wave_at(q.x, pl_surf_run(uv, px), t) < -0.55) return vec4(bg, 1.0);   // 물결이 꺼질 때 윗점 줄은 빈 곳
	vec3 base = pl_cols[li];
	vec3 col;
	if (li >= 0 && pl_ids[li] == pl_lava_id) {
		// 용암: 굳은 껍질(어두움) / 붉은 몸 / 빛나는 틈
		float n = pf_noise(vec2(q.x * 0.16 + t * 0.25, q.y * 0.2 - t * 0.08));
		float n2 = pf_noise(vec2(q.x * 0.45 - t * 0.2, q.y * 0.45));
		col = vec3(0.85, 0.22, 0.06);
		if (n < 0.38) col = vec3(0.32, 0.09, 0.06);
		if (abs(n - 0.45) < 0.03 || n2 > 0.9) col = vec3(1.0, 0.78, 0.25);
		if (top && (upper || depth < 0.5)) col = mix(col, vec3(1.0, 0.6, 0.15), 0.35);
		return vec4(col, 1.0);
	}
	// 깊이 3단계
	if (depth < 1.5) col = base * 1.12;
	else if (depth < 6.0) col = base * 0.92;
	else col = base * 0.68;
	// 속 결: 비스듬한 줄무늬 대신 크고 느린 얼룩 두 단계(칸 단위, 어색한 선이 생기지 않게)
	// 얼룩은 수면에서의 깊이를 기준으로(물이 줄거나 늘면 무늬도 같이 내려가고 올라감), 넓고 깊은 물에서만
	if (depth > 2.5) {
		float rw = pl_row_width(uv, px);
		float blob = pf_noise(vec2(floor(cell.x) * 0.09 + t * 0.12, depth * 0.12 - t * 0.05));
		if (blob > 0.62 + 0.3 * (1.0 - smoothstep(5.0, 14.0, rw))) col = mix(col, base * 1.25, pl_shine);
	}
	// 비침
	col = mix(col, bg, pl_clear[li] * clamp(1.0 - depth * 0.08, 0.3, 1.0));
	// 수면 테두리: 맨 위 칸의 윗점 줄은 밝게, 가끔 반짝
	if (top && upper) {
		col = mix(base * 1.6, vec3(1.0), 0.3);
		if (pf_hash(vec2(floor(q.x * 2.0), floor(t * 3.0))) > 0.93) col = vec3(1.0);
	}
	return vec4(col, 1.0);
}
