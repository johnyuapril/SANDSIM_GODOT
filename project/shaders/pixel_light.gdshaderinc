// 도트 불빛 (공용): pixel_fire(또는 pixel_fire_v2) 다음에 #include. pf_field(불 바탕, 밉맵)를 겹쳐 읽어 넓게 퍼지는 빛
// 불빛: 불 바탕의 작은 그림(밉맵)들을 겹쳐 읽어 넓게 퍼지는 빛(0~1).
// 칸 단위로 끊고, 단계 사이는 4×4 바이어 무늬로 섞어서 동심원 띠 없이 도트답게 번진다
uniform float pf_light_steps : hint_range(0.0, 24.0) = 10.0;
float pf_light(vec2 uv) {
	vec2 sz = vec2(textureSize(pf_field, 0));
	vec2 cellp = floor(uv * sz);
	vec2 c = (cellp + 0.5) / sz;
	float l = textureLod(pf_field, c, 1.0).r * 0.5 + textureLod(pf_field, c, 2.0).r * 1.2
		+ textureLod(pf_field, c, 3.0).r * 2.2 + textureLod(pf_field, c, 4.0).r * 3.5 + textureLod(pf_field, c, 5.0).r * 4.5;
	l = 1.0 - exp(-l * 3.0);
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
