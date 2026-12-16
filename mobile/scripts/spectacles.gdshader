shader_type spatial;
#include "profile.gdshaderinc"
render_mode cull_disabled, unshaded;
uniform sampler2D pair : source_color, repeat_disable;
uniform vec4 tint : source_color;
void fragment() {
	vec2 p=vec2(0.5*UV.x,UV.y);
	vec4 frame=texture(pair,p);
	float x=p.x+0.23*p.y+0.24*NORMAL.x;
	float glint=1.0-smoothstep(0.0,0.055,abs(fract(x*2.0)-0.58));
	vec3 edge=vec3(0.076,0.087,0.10)*(1.0-smoothstep(0.1,0.6,p.y));
	int tier=render_tier(CAMERA_VISIBLE_LAYERS);
	ALBEDO=tint.rgb*frame.rgb+float(tier)*0.5*(edge+vec3(0.124,0.127,0.138)*glint);
	ALPHA=frame.a;
}
