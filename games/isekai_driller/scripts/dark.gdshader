shader_type canvas_item;
// 땅속 어둠: 지표에서 내려갈수록 어두워지고, 기체 둘레와 드릴 쪽 전조등만 밝다
uniform vec2 rect_pos;
uniform vec2 rect_size;
uniform vec2 light_pos;
uniform vec2 light_dir = vec2(1.0, 0.0);
uniform float surf_y = 80.0;

void fragment() {
	vec2 w = rect_pos + UV * rect_size;
	float depth = w.y - surf_y;
	float dark = smoothstep(-4.0, 30.0, depth) * mix(0.955, 0.99, clamp(depth / 400.0, 0.0, 1.0));
	vec2 v = w - light_pos;
	float d = length(v);
	float l = 1.0 - smoothstep(8.0, 26.0, d);
	float cs = dot(v, light_dir) / max(d, 0.001);
	float cone = smoothstep(0.72, 0.93, cs) * (1.0 - smoothstep(22.0, 62.0, d));
	float light = max(l, cone * 0.85);
	COLOR = vec4(0.015, 0.005, 0.035, dark * (1.0 - light));
}
