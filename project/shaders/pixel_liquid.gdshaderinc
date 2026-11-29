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
uniform int pl_lava_id = -1;
uniform int pl_style[8];              // 그리는 방식: 0 물(깊이 띠·수포), 1 산성(빛 테두리·꼬리 기포), 2 독(소용돌이 줄), 3 피(윤기), 4 점액(큰 방울·두꺼운 테두리), 5 용암(굳은 판·빛나는 틈), 6 기름(윤기·깊이 띠)
uniform vec3 pl_water_col : source_color = vec3(0.17, 0.32, 0.62);   // 녹는 액체가 묽어질 때 섞이는 물색          // 용암 물질 번호 (빛나는 껍질 무늬)
uniform float pl_wave : hint_range(0.0, 2.0) = 0.0;      // 물결 세기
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

// 이 칸에서 좌우로 가장 가까운 벽(액체·공기가 아닌 칸)까지 거리(칸, 3칸 넘으면 9)
float pl_wall_dist(vec2 uv, vec2 px) {
	for (int d = 1; d <= 3; d++) {
		for (int sd = -1; sd <= 1; sd += 2) {
			vec2 o = uv + vec2(px.x * float(d * sd), 0.0);
			int id = int(textureLod(pf_mat, o, 0.0).r * 255.0 + 0.5);
			if (id != pf_air_id && pl_index(o) < 0) return float(d);
		}
	}
	return 9.0;
}
// 보로노이: x = 가장 가까운 점 거리, y = 두 번째와의 차(경계까지 거리), z = 그 칸 난수
vec3 pl_voronoi(vec2 p) {
	vec2 ip = floor(p), fp = fract(p);
	float d1 = 9.0, d2 = 9.0, idv = 0.0;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 g = vec2(float(i), float(j));
		vec2 o = vec2(pf_hash(ip + g), pf_hash(ip + g + 31.7));
		float d = length(g + o - fp);
		if (d < d1) { d2 = d1; d1 = d; idv = pf_hash(ip + g + 7.3); } else if (d < d2) d2 = d;
	}
	return vec3(d1, d2 - d1, idv);
}
// 기포: (가로 칸, 수면에서의 깊이) 좌표에서 떠오르는 방울. 1 = 몸, 2 = 반짝 점, -1 = 꼬리, 0 = 없음
float pl_bubble(vec2 p, float t, float cw, float sp, float rad, float dens, bool tail) {
	float P = 26.0;
	for (int dc = -1; dc <= 1; dc++) {
		float cx = floor(p.x / cw) + float(dc);
		float h = pf_hash(vec2(cx, 5.1));
		if (h > dens) continue;
		float off = t * sp * (0.7 + 0.6 * h) + h * P * 3.0;
		float k = floor((p.y + off) / P + 0.5);
		float by = k * P - off;                       // 이 방울의 깊이(줄어들며 떠오름)
		if (by < rad + 0.5) continue;                 // 수면에 닿으면 터짐
		float bx = cx * cw + cw * 0.5 + (pf_hash(vec2(cx, k)) - 0.5) * cw * 0.6 + sin(by * 0.35 + h * 20.0) * 0.8;
		vec2 d = vec2(p.x - floor(bx) - 0.5, p.y - floor(by) - 0.5);
		float r = length(d);
		if (r <= rad) return (rad > 1.5 && d.x < -0.3 && d.y < -0.3 && r > rad * 0.35 && r < rad * 0.8) ? 2.0 : 1.0;
		if (tail && abs(d.x) < 0.5 && d.y > 1.0 && d.y < 5.0 && mod(d.y, 2.0) < 1.0) return -1.0;
	}
	return 0.0;
}
// 둘레 5×5 액체 칸 중 같은 액체의 비율(1 = 순수). 액체마다 다른 무늬는 이 비율만큼만 그려서,
// 다른 용액과 맞닿은 곳에서 무늬가 칸 경계로 뚝 잘리지 않고 서서히 옅어지게 한다
float pl_purity(vec2 uv, vec2 px, int li) {
	float same = 0.0, n = 0.0;
	for (int dy = -2; dy <= 2; dy++) for (int dx = -2; dx <= 2; dx++) {
		int o = pl_index(uv + vec2(float(dx) * px.x, float(dy) * px.y));
		if (o < 0) continue;
		n += 1.0; if (o == li) same += 1.0;
	}
	return n > 0.0 ? same / n : 1.0;
}
// 섞인 용액(피에 물 등)은 엔진에서 칸마다 피·물이 뒤섞인 점박이다. 둘레 5×5 액체 칸의 색을 평균해서
// 점박이 대신 옅어지는 색 번짐으로 보이게 한다(희석). etex = 엔진이 칠한 색 그림
// → rgb = 섞인 색, a = 묽은 정도(0 = 원액, 1 = 거의 물) — 비침을 늘리는 데 씀
vec4 pl_mix_color(sampler2D etex, vec2 uv, vec2 px) {
	vec3 sum = vec3(0.0); float n = 0.0, dil = 0.0;
	for (int dy = -2; dy <= 2; dy++) for (int dx = -2; dx <= 2; dx++) {
		vec2 o = uv + vec2(float(dx) * px.x, float(dy) * px.y);
		int li = pl_index(o);
		if (li < 0) continue;
		float wgt = 1.0 / (1.0 + float(dx * dx + dy * dy));
		float cc = textureLod(pf_mat, o, 0.0).b;   // 진하기(1 = 원액)
		vec3 thin = mix(min(pl_cols[li] * 1.3 + 0.1, vec3(1.0)), pl_water_col, 0.2);   // 묽어진 색: 같은 색 계열로 밝고 옅게(물색은 조금만)
		sum += mix(thin, pl_cols[li], clamp(cc, 0.0, 1.0)) * wgt; n += wgt; dil += (1.0 - clamp(cc, 0.0, 1.0)) * wgt;
	}
	return n > 0.0 ? vec4(sum / n, dil / n) : vec4(texture(etex, uv).rgb, 0.0);
}
// 액체 속 기포: 엔진이 실제로 만든 기체 칸(산이 녹일 때 생기는 연기 등)이나 빈 칸이 액체 아래에 갇혀 있으면
// 그 칸을 가운데로 둥근 기포를 그린다. 기체 칸이 엔진에서 떠올라 수면 밖으로 나가 연기가 될 때까지 따라가므로
// 중간에 사라지지 않고, 녹이는 게 없으면 기포도 없다.
uniform int pl_gas_n = 0;
uniform int pl_gas_ids[12];
uniform float pl_fizz_size : hint_range(0.5, 3.0) = 0.8;    // 기포 반지름(칸)
uniform float pl_fizz_count : hint_range(0.0, 3.0) = 0.56;   // 기체 칸 하나당 기포 수(1 미만이면 일부만)
bool pl_gas_cell(vec2 c) {   // c = 칸 uv. 기체나 빈 칸이고 바로 위가 액체(= 액체 속에 갇힌 기체)
	int id = int(textureLod(pf_mat, c, 0.0).r * 255.0 + 0.5);
	bool g = false;   // 빈 칸(공기)은 기포로 보지 않는다: 액체가 움직이며 한 프레임 생겼다 메워지는 빈 칸이 기포로 깜빡이지 않게
	for (int i = 0; i < 12; i++) { if (i < pl_gas_n && pl_gas_ids[i] == id) g = true; }
	return g;
}
// 액체 속에 갇힌 기체 칸인가: 위가 액체(또는 위가 기포이고 그 위가 액체)이고, 왼쪽이나 오른쪽도 액체(또는 기포).
// 공중에 떨어지는 물방울 바로 밑의 증기 칸처럼 위만 액체인 칸은 기포가 아니다
bool pl_bubble_cell(vec2 cuv, vec2 px) {
	if (!pl_gas_cell(cuv)) return false;
	vec2 up1 = cuv - vec2(0.0, px.y);
	bool upL = pl_index(up1) >= 0 || (pl_gas_cell(up1) && pl_index(up1 - vec2(0.0, px.y)) >= 0);
	if (!upL) return false;
	vec2 l = cuv - vec2(px.x, 0.0), r = cuv + vec2(px.x, 0.0);
	return pl_index(l) >= 0 || pl_index(r) >= 0 || (pl_gas_cell(l) && pl_index(l - vec2(0.0, px.y)) >= 0) || (pl_gas_cell(r) && pl_index(r - vec2(0.0, px.y)) >= 0);
}
// 돌려주는 값: 0 없음, 1 테두리, 2 속, 3 반짝 점
float pl_gas_bubble(vec2 q, vec2 view_pos, vec2 view_size, vec2 px) {
	if (pl_fizz_count <= 0.0) return 0.0;
	vec2 c0 = floor(q);
	float res = 0.0;
	for (int oy = -3; oy <= 3; oy++) {
		for (int ox = -3; ox <= 3; ox++) {
			vec2 cc = c0 + vec2(float(ox), float(oy));
			vec2 cuv = (cc + 0.5 - view_pos) / view_size;
			if (!pl_gas_cell(cuv)) continue;
			if (!pl_bubble_cell(cuv, px)) continue;
			// 기포마다 엔진이 붙인 고정 번호(물질 그림 B, 1~255). 자리를 옮겨도 따라가므로 크기·보일지가 깜빡이지 않는다
			float tag = textureLod(pf_mat, cuv, 0.0).b;
			float hx = tag > 0.0 ? fract(tag * 255.0 * 0.6180339) : pf_hash(vec2(cc.x, 5.0));
			if (pl_fizz_count < 1.0 && hx > pl_fizz_count) continue;   // 1 미만: 일부 기포만
			for (int k = 0; k < 3; k++) {
				if (float(k) >= ceil(pl_fizz_count)) break;
				vec2 off = k == 0 ? vec2(0.0) : (k == 1 ? vec2(-1.6, 1.3) : vec2(1.5, 2.2));
				float r = pl_fizz_size * (k == 0 ? 1.0 : 0.7) * (0.85 + 0.3 * hx);
				vec2 d = q - (cc + 0.5 + off * pl_fizz_size * 0.8);
				float dist = length(d);
				if (dist < r) {
					float v = dist > r - 0.6 ? 1.0 : 2.0;
					if (d.x < 0.0 && d.y < 0.0 && dist > r * 0.25 && dist < r * 0.6) v = 3.0;
					res = max(res, v);
				}
			}
		}
	}
	return res;
}
vec3 pl_bubble_col(vec3 col, vec3 base, float fz) {
	if (fz > 2.5) return mix(min(base * 2.0 + 0.2, vec3(1.0)), vec3(1.0), 0.4);
	if (fz > 1.5) return mix(col, min(base * 1.25 + 0.05, vec3(1.0)), 0.6);
	if (fz > 0.5) return min(base * 1.9 + 0.12, vec3(1.0));
	return col;
}

vec4 pl_liquid(vec2 uv, vec2 px, vec2 view_pos, vec2 view_size, float time, vec3 bg, sampler2D etex) {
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
		{   // 아래가 떨어지는 물방울이면 물결·반짝 점을 얹지 않는다(방울이 + 모양으로 보이지 않게)
			vec2 bu = uv + vec2(0.0, px.y);
			if (pl_index(bu - vec2(px.x, 0.0)) != below && pl_index(bu + vec2(px.x, 0.0)) != below && pl_index(bu + vec2(0.0, px.y)) < 0) {
				// 큰 방울이면 위로 꼬리 한 점(떨어지며 늘어진 모양)
				vec2 cb = view_pos + bu * view_size;
				float hs = pf_hash(vec2(floor(cb.x), 3.1));
				int col1 = int(step(0.5, pf_hash(vec2(floor(cb.x), 8.3))));
				int dx = fract(cell.x) < 0.5 ? 0 : 1;
				if (hs >= 0.75 && dx == col1 && pl_style[below] != 5) return vec4(mix(min(pl_cols[below] * 1.6 + 0.1, vec3(1.0)), bg, 0.45), 1.0);
				return vec4(0.0);
			}
		}
		// 수면 위로 한 점 솟은 반짝 토막(가끔)
		if (pf_noise(vec2(floor(cell.x) * 0.22 + t * 0.5, 3.0)) > 0.8 && pf_noise(vec2(floor(cell.x) * 0.7 - t * 0.3, 9.0)) > 0.55) return vec4(mix(pl_cols[below] * 1.8, vec3(1.0), 0.45), 1.0);
		float wb = pl_wave_at(q.x, pl_surf_run(uv + vec2(0.0, px.y), px), t);
		if (wb > 0.55) {
			return vec4(mix(pl_cols[below] * 1.45, vec3(1.0), 0.25), 1.0);
		}
		return vec4(0.0);
	}
	// 떨어지는 물방울(위가 빈 칸이고 좌우에 같은 액체가 없는 칸): 네모 칸 대신 크기가 제각각인 방울 모양.
	// 크기는 세로 줄마다 정해져(방울은 곧게 떨어지므로) 떨어지는 동안 바뀌지 않는다
	{
		int upid = int(textureLod(pf_mat, uv - vec2(0.0, px.y), 0.0).r * 255.0 + 0.5);
		bool airUp = upid == pf_air_id;
		bool sideL = pl_index(uv - vec2(px.x, 0.0)) == li, sideR = pl_index(uv + vec2(px.x, 0.0)) == li;
		bool below = pl_index(uv + vec2(0.0, px.y)) >= 0;
		if (airUp && !sideL && !sideR && !below && pl_style[li] != 5) {
			float hs = pf_hash(vec2(floor(cell.x), 3.1));
			int dx = fract(cell.x) < 0.5 ? 0 : 1;
			int dy = upper ? 0 : 1;
			bool on;
			int col1 = int(step(0.5, pf_hash(vec2(floor(cell.x), 8.3))));
			if (hs < 0.4) on = dy == 1 && dx == col1;          // 작은 방울: 한 점
			else if (hs < 0.75) on = dx == col1;               // 보통: 세로로 길쭉한 두 점
			else on = true;                                    // 큰 방울: 한 칸 가득 + 위 칸에 꼬리 한 점
			if (!on) return vec4(bg, 1.0);
			vec3 dc = min(pl_cols[li] * 1.6 + 0.1, vec3(1.0));
			if (dy == 0 && (hs < 0.75 || dx == col1)) dc = min(pl_cols[li] * 2.0 + 0.25, vec3(1.0));   // 윗점이 반짝
			return vec4(mix(dc, bg, pl_clear[li] * 0.3), 1.0);
		}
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
	vec4 mixc = pl_mix_color(etex, uv, px); float pl_dil = mixc.a;
	vec3 base = mixc.rgb;   // 섞인 용액은 둘레 색과 섞여 옅어진다
	vec3 col;
	int st = pl_style[li];
	float x = floor(cell.x) + 0.5;
	float wd = pl_wall_dist(uv, px);
	if (st == 5) {
		// 용암: 밝은 주황 바탕에 크고 둥근 어두운 덩이가 천천히 움직임(수면에서의 깊이 기준이라 용암과 같이 오르내림).
		// 검게 뜬 판은 그리지 않는다: 물이 닿아 생긴 '뜬 용암석'(엔진 물질)이 진짜로 떠다닌다
		vec3 hot = vec3(1.0, 0.5, 0.1), deep = vec3(0.78, 0.2, 0.05), glow = vec3(1.0, 0.85, 0.35);
		vec3 vi = pl_voronoi(vec2(x * 0.09 - t * 0.04, depth * 0.11 + t * 0.03));
		col = mix(hot, deep, smoothstep(0.25, 0.6, vi.y));
		col *= mix(1.0, 0.85, smoothstep(8.0, 34.0, depth));
		if (depth < 2.5) col = mix(col, glow, 0.45);             // 수면 쪽은 달아올라 밝음
		if (wd < 1.5) col = mix(col, glow, 0.5);               // 벽에 닿은 쪽이 빛남
		return vec4(col, 1.0);
	}
	// 깊이 띠: 무늬 없이 수면에서 깊어질수록 한 단계씩 어두워지는 가로 띠(도트 그림처럼 계단 색)
	float band = depth < 1.5 ? 1.12 : depth < 4.5 ? 1.0 : depth < 9.5 ? 0.88 : depth < 16.5 ? 0.77 : depth < 26.5 ? 0.67 : 0.58;
	col = base * band;
	vec3 plain = col;                                     // 무늬 없는 색(경계에서 이쪽으로 섞음)
	float pur = smoothstep(0.55, 0.95, pl_purity(uv, px, li));
	if (st == 1) {   // 산성: 무늬·테두리 없이 맑게 비침(뒤 바위가 흐리게 보임). 녹이는 곳은 엔진이 만든 기체 방울이 올라온다
	} else if (st == 2) {   // 독: 연기처럼 휘는 밝은 소용돌이 줄이 천천히 흐른다
		float sw = sin(x * 0.09 + 2.2 * sin(depth * 0.16 + t * 0.25) + t * 0.15);
		float sw2 = sin(x * 0.05 - 1.6 * sin(depth * 0.11 - t * 0.2) + 2.0);
		if (abs(sw) < 0.07 || abs(sw2) < 0.05) col = base * (band + 0.35);
		else col = base * band * 0.92;
	} else if (st == 3 || st == 6) {   // 피·기름: 짙고 매끈함. 세로로 아주 옅은 결, 수면 아래 한 줄 윤기
		col *= 0.94 + 0.08 * pf_noise(vec2(x * 0.35, depth * 0.04 + t * 0.05));
		if (depth > 0.5 && depth < 1.5) col = mix(col, base * 1.5, 0.35);
	} else if (st == 4) {   // 점액: 무늬 없이 두꺼운 밝은 테두리
		if (wd < 1.5 || depth < 1.5) col = mix(col, min(base * 1.55, vec3(1.0)), 0.6);
	}
	col = mix(plain, col, pur);
	// 기포(수포): 깊은 곳에서 떠올라 수면에서 터진다. 물은 작은 점, 산성은 꼬리 달린 작은 기포, 점액은 큰 둥근 방울
	if (st == 4 && pur > 0.5) {   // 점액만 큰 방울 무늬(물의 지어낸 수포는 뺌: 기포는 엔진 기체 칸으로만)
		float rad = st == 4 ? 2.6 : 0.6;
		float cw = st == 4 ? 22.0 : 9.0;
		float sp = st == 4 ? 2.5 : (st == 1 ? 6.0 : 4.0);
		float bb = pl_bubble(vec2(x, depth), t, cw, sp, rad, st == 4 ? 0.45 : 0.5, false);
		if (bb > 1.5) col = min(base * 2.0 + 0.15, vec3(1.0));       // 반짝 점
		else if (bb > 0.5) col = st == 4 ? base * (band + 0.25) : min(base * 1.7 + 0.08, vec3(1.0));
			}
	// 비침
	col = mix(col, bg, min(0.85, (pl_clear[li] + pl_dil * 0.3) * clamp(1.0 - depth * 0.08, 0.3, 1.0)));
	col = pl_bubble_col(col, base, pl_gas_bubble(q, view_pos, view_size, px));   // 액체 속 기포(엔진 기체 칸을 따라감)
	// 수면 선: 맨 위 칸의 윗점 줄. 물은 얇게 빛나고 짧은 반짝 토막, 산성은 강하게 빛남, 피는 윤기 한 줄
	if (top && upper) {
		col = mix(base * 1.5, vec3(1.0), 0.2);
		if (st == 1) col = min(base * 2.1 + 0.15, vec3(1.0));
		if (st == 3 || st == 6) col = mix(base * 1.9, vec3(1.0), 0.15);
		if (st == 4) col = min(base * 1.8 + 0.05, vec3(1.0));
		if (pf_noise(vec2(floor(cell.x) * 0.22 + t * 0.5, 3.0)) > 0.7) col = mix(col, vec3(1.0), 0.35);
	}
	return vec4(col, 1.0);
}
