shader_type spatial;
#include "studio_light.gdshaderinc"
render_mode ambient_light_disabled;
uniform int finish=0;
varying vec3 world;

void vertex() { world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }
void fragment(){
	tier=render_tier(CAMERA_VISIBLE_LAYERS);
	NORMAL=studio_normal(NORMAL,VERTEX);
	vec3 base=COLOR.rgb;
	if(tier==2 && finish==2){
		// Subtle flecks anchored to the floor, filtered at wide angles.
		vec2 uv=world.xz*87.0;
		float detail=1.0-smoothstep(0.45,1.3,length(fwidth(uv)));
		vec3 cell=fract(floor(uv).xyx*vec3(0.1031,0.1030,0.0973));
		cell+=dot(cell,cell.yzx+33.33);
		float grain=fract((cell.x+cell.y)*cell.z);
		base*=0.97+0.095*(grain-0.5)*detail;
	}
	ALBEDO=base;
}
void light(){
	if(console_style==4){
		DIFFUSE_LIGHT=console_diffuse(NORMAL,LIGHT,vec3(1.));
	}else if(tier==0){
		DIFFUSE_LIGHT=studio_lamp(LIGHT_COLOR,0.42);
	}else if(tier==1) {
		if(is_key(LIGHT,INV_VIEW_MATRIX)){
			float diffuse=smoothstep(-0.32,0.79,dot(NORMAL,LIGHT));
			DIFFUSE_LIGHT=studio_lamp(LIGHT_COLOR,0.59)*mix(vec3(0.71,0.73,0.84),vec3(1.04),diffuse)*mix(0.71,1.,ATTENUATION);
		}
	}else{
		float n=dot(NORMAL,LIGHT);
		float w=0.09+min(0.18,0.5*fwidth(n));
		vec3 hue=studio_lamp(LIGHT_COLOR,0.79);
		if(is_key(LIGHT,INV_VIEW_MATRIX)) {
			float low=smoothstep(-w,w,n);
			float high=smoothstep(0.53-w,0.53+w,n);
			vec3 ramp=mix(mix(vec3(0.56,0.62,0.78),vec3(0.86,0.89,0.96),low),vec3(1.06,1.05,1.03),high);
			DIFFUSE_LIGHT+=ramp*mix(vec3(1.0),hue,0.75)*mix(0.59,1.0,ATTENUATION);
			float gloss=finish==1?0.065:0.02;
			SPECULAR_LIGHT+=hue*gloss*smoothstep(0.90,0.99,dot(NORMAL,normalize(VIEW+LIGHT)))*ATTENUATION;
		}else{
			SPECULAR_LIGHT+=hue*vec3(0.16,0.17,0.20)*smoothstep(0.1,0.6,n)*(1.0-smoothstep(0.0,0.46,dot(NORMAL,VIEW)));
		}
	}
}
