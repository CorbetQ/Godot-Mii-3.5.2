shader_type canvas_item;
void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 edge = abs(UV - vec2(0.5)) - vec2(0.39);
	float dist = length(max(edge, vec2(0.0))) - 0.11;
	tex.a *= 1.0 - smoothstep(-0.012, 0.0, dist);
	COLOR = tex;
}
