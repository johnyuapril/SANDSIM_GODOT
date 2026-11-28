// 도트 불빛 (공용): pixel_fire(또는 pixel_fire_v2) 다음에 #include. pf_field(불 바탕, 밉맵)를 겹쳐 읽어 넓게 퍼지는 빛
// 불빛: 불 바탕의 작은 그림(밉맵)들을 겹쳐 읽어 넓게 퍼지는 빛. 0~1, pf_light_steps 단계로 끊는다(도트 느낌)
uniform float pf_light_steps : hint_range(0.0, 16.0) = 7.0;
float pf_light(vec2 uv) {
	float l = textureLod(pf_field, uv, 1.0).r * 0.5 + textureLod(pf_field, uv, 2.0).r * 1.2
		+ textureLod(pf_field, uv, 3.0).r * 2.2 + textureLod(pf_field, uv, 4.0).r * 3.5 + textureLod(pf_field, uv, 5.0).r * 4.5;
	l = 1.0 - exp(-l * 3.0);
	if (pf_light_steps > 0.5) l = floor(l * pf_light_steps + 0.5) / pf_light_steps;
	return l;
}
