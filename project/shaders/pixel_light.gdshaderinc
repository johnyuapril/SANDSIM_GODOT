// 도트 불빛 (공용): pixel_fire(또는 pixel_fire_v2) 다음에 #include. pf_field(불 바탕, 밉맵)를 겹쳐 읽어 넓게 퍼지는 빛
// 불빛: 불 바탕의 작은 그림(밉맵)들을 겹쳐 읽어 넓게 퍼지는 빛(0~1).
// 칸 단위로 끊고, 단계 사이는 4×4 바이어 무늬로 섞어서 동심원 띠 없이 도트답게 번진다
uniform float pf_light_steps : hint_range(0.0, 48.0) = 28.0;
// 밉맵 한 단계를 직접 두 방향 보간으로 읽는다(드라이버가 밉맵을 최근접으로 읽어도 네모 덩어리가 보이지 않게)
float pf_lod(vec2 c, int lod) {
	ivec2 sz = textureSize(pf_field, lod);
	vec2 p = c * vec2(sz) - 0.5;
	ivec2 i = ivec2(floor(p)); vec2 f = fract(p);
	ivec2 mx = sz - 1;
	float a = texelFetch(pf_field, clamp(i, ivec2(0), mx), lod).r;
	float b = texelFetch(pf_field, clamp(i + ivec2(1, 0), ivec2(0), mx), lod).r;
	float d = texelFetch(pf_field, clamp(i + ivec2(0, 1), ivec2(0), mx), lod).r;
	float e = texelFetch(pf_field, clamp(i + ivec2(1, 1), ivec2(0), mx), lod).r;
	return mix(mix(a, b, f.x), mix(d, e, f.x), f.y);
}
float pf_light(vec2 uv) {
	vec2 sz = vec2(textureSize(pf_field, 0));
	vec2 cellp = floor(uv * sz);
	vec2 c = (cellp + 0.5) / sz;
	float l = pf_lod(c, 1) * 0.5 + pf_lod(c, 2) * 1.2 + pf_lod(c, 3) * 2.2 + pf_lod(c, 4) * 3.5 + pf_lod(c, 5) * 4.5;
	// 겹쳐 읽은 값을 여기서 포화시키지 않는다: 작은 불·큰 불이 똑같이 1 가까이 차서 불빛 크기가 같아 보이지 않게
	// (밝기 상한은 쓰는 쪽의 1 - exp(-L·glow) 한 번만)
	if (pf_light_steps > 0.5) {
		int bx = int(mod(cellp.x, 4.0)), by = int(mod(cellp.y, 4.0));
		int idx = by * 4 + bx;
		float bayer[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
		float th = (bayer[idx] + 0.5) / 16.0;
		float v = l * pf_light_steps;
		l = (floor(v) + (fract(v) > th ? 1.0 : 0.0)) / pf_light_steps;
	}
	return l;
}
