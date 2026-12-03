shader_type canvas_item;
// 칸 그림에서 공기 칸만 투명하게 (뒤의 하늘·땅속 벽이 보이게)
uniform vec3 air_color;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (distance(c.rgb, air_color) < 0.012) c.a = 0.0;
	COLOR = c;
}
