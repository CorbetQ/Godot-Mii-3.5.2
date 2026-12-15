shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
uniform vec4 tint : source_color;
uniform sampler2D fabric : source_color, hint_default_white;
uniform int finish = 0;
global uniform float contact_light;
varying vec3 local;
#include "cel.gdshaderinc"

// Bend only the sleeve or trouser rings that cross a moving joint.
// Offset and aspect ratio are local to the individual garment.
uniform float flexion=0.0;
uniform vec3 hinge=vec3(0.,0.,1.);
void vertex() {
	local=VERTEX;
	if (flexion!=0.0) {
		vec2 d=local.xy-hinge.xy;
		float a=flexion*(1.0-smoothstep(-0.049,0.049,d.y));
		mat2 turn=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
		vec2 aspect=vec2(hinge.z,1.);
		VERTEX.xy=hinge.xy+turn*(d*aspect)/aspect;
		NORMAL.xy=turn*NORMAL.xy;
	}
}

void fragment() {
	vec3 base=tint.rgb;
	if (finish==1 || finish==2 || finish>=5) {
		// Knit follows the garment in object space. Fade rather than shimmer
		// when a single stitch would cover less than two screen pixels.
		vec2 uv=vec2(local.x+local.z*0.52,local.y)*53.0;
		float detail=1.0-smoothstep(0.22,0.51,max(fwidth(uv.x),fwidth(uv.y)));
		float thread=sin(6.283*uv.x)*cos(6.283*uv.y);
		base*=1.0+0.043*detail*thread;
		if(finish==5) {
			base*=0.96+0.058*detail*sin(3.14*(uv.x+uv.y));
		}else if(finish==6){
			base*=1.0+0.12*detail*thread;
			base+=0.038*pow(1.0-abs(dot(NORMAL,VIEW)),2.0);
		}else if(finish==7){
			float shine=max(0.0,dot(NORMAL,normalize(vec3(-0.4,0.6,0.7))));
			base+=vec3(0.115,0.102,0.09)*smoothstep(0.75,0.99,shine);
		}
		if (finish>=2) {
			float collar=smoothstep(0.78,1.0,local.y);
			base*=1.0-0.18*collar*contact_light;
			base*=0.91+0.09*smoothstep(0.439,0.54,local.y);
		}
	} else if (finish==3) {
		base*=mix(0.78,1.06,smoothstep(0.01,0.135,local.y));
	} else if (finish==4) {
		base*=texture(fabric,UV).rgb;
	}
	float occlusion=1.0;
	if (finish==2 || finish>=5) {
		float seam=smoothstep(0.69,0.98,local.y);
		float side=smoothstep(0.12,0.22,abs(local.x));
		occlusion-=contact_light*(0.22*seam+0.12*side);
	}
	ALBEDO=base*occlusion;
}
