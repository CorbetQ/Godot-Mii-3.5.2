shader_type spatial;
#include "profile.gdshaderinc"
render_mode cull_disabled, unshaded;
uniform vec3 sunlight : source_color = vec3(1.);
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz; }
float hash(vec2 p) { return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453); }
void fragment(){
	float x=world.x;
	float z=world.z;
	float shore=-z-2.12+0.32*sin(x*2.35+0.6)+0.1*sin(x*5.2);
	if(shore<0.) discard;
	if(render_tier(CAMERA_VISIBLE_LAYERS)==0) {
		vec3 water=shore<0.12 ? vec3(0.94,1.,1.) : (shore<1.6 ? vec3(0.31,0.89,0.81) : vec3(0.04,0.65,0.78));
		ALBEDO=water*sunlight;
	}else{
		float distance_fade=smoothstep(0.,6.,shore);
		vec3 water=mix(vec3(.32,.93,.84),vec3(.01,.65,.78),smoothstep(.0,2.,shore));
		water=mix(water, vec3(.05,.46,.74),distance_fade);
		float foam=1.-smoothstep(.02,.19,shore+0.042*sin(34.*x)+.027*sin(x*19.));
		foam+=.54*(1.-smoothstep(.02,.06,abs(shore-.29+.055*sin(12.*x))));
		vec2 p=vec2(2.4*x+.6*sin(8.*z),5.*z+.15*cos(9.*x));
		float glint=hash(floor(p));
		vec2 f=fract(p)-.5;
		float line=1.-smoothstep(.064,.12,length(vec2(f.x*.32,f.y)));
		float sun=1.-smoothstep(0.,.78,abs(x-1.11+.18*sin(12.*z)));
		water+=vec3(.05,.25,.23)*line*glint+vec3(.46,.3,.14)*line*sun;
		ALBEDO=mix(water,vec3(.98,1.,.98),clamp(foam,0.,1.))*sunlight;
	}
}
