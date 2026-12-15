shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "cel.gdshaderinc"
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform vec4 tint : source_color;
void fragment() {
	shape=NORMAL;
	velvet=0.0;
	vec2 slope=texture(relief,UV).rg*2.0-1.0;
	NORMAL=normalize(NORMAL+vec3(slope,0.0)*0.45);
	ROUGHNESS=0.42;
	ALBEDO=tint.rgb;
}
