shader_type spatial;
#include "profile.gdshaderinc"
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec4 tint : source_color;
uniform float opacity=0.05;
varying vec2 point;
void vertex() { point=VERTEX.xy; }
void fragment() {
	float x=point.x-point.y*0.52+0.013*NORMAL.x;
	float edge=1.0-smoothstep(0.001,0.012,abs(fract(x*4.4+0.53)-0.25)*0.23);
	edge*=float(render_tier(CAMERA_VISIBLE_LAYERS))*0.5;
	vec3 dye=mix(tint.rgb*0.35,vec3(0.085,0.12,0.17),0.70);
	ALBEDO=mix(dye,vec3(0.92,0.97,1.),edge*(opacity<0.2 ? 0.96 : 0.22));
	ALPHA=clamp(opacity+0.145*edge,0.,1.);
}
