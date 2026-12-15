shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
uniform vec4 tint : source_color;
uniform sampler2D fabric : source_color, hint_default_white;
uniform int finish = 0;
varying vec3 local;
#include "cel.gdshaderinc"

void vertex() { local=VERTEX; }

void fragment() {
	vec3 base=tint.rgb;
	if (finish==1 || finish==2) {
		// Knit follows the garment in object space. Fade rather than shimmer
		// when a single stitch would cover less than two screen pixels.
		vec2 uv=vec2(local.x+local.z*0.52,local.y)*53.0;
		float detail=1.0-smoothstep(0.22,0.51,max(fwidth(uv.x),fwidth(uv.y)));
		float thread=sin(6.283*uv.x)*cos(6.283*uv.y);
		base*=1.0+0.043*detail*thread;
		if (finish==2) {
			float collar=smoothstep(0.78,1.0,local.y);
			base*=1.0-0.18*collar;
			base*=0.91+0.09*smoothstep(0.439,0.54,local.y);
		}
	} else if (finish==3) {
		base*=mix(0.78,1.06,smoothstep(0.01,0.135,local.y));
	} else if (finish==4) {
		base*=texture(fabric,UV).rgb;
	}
	ALBEDO=base;
}
