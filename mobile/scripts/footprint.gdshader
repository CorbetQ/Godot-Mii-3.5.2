shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment() {
	float r=length(UV-vec2(0.5));
	ALBEDO=vec3(0.115,0.071,0.19);
	ALPHA=0.45*(1.0-smoothstep(0.08,0.50,r));
}
