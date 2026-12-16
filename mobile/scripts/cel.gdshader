shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "hat_lining.gdshaderinc"
uniform vec4 tint : source_color;
#include "tuck.gdshaderinc"
#include "skin.gdshaderinc"
uniform sampler2D tile : repeat_enable, filter_linear_mipmap;
uniform sampler2D ink : source_color, filter_nearest, repeat_disable;
uniform bool printed=false;
uniform bool nose_detail=false;
uniform sampler2D height_map : hint_default_white;
uniform sampler2D shade_map : hint_default_black;
uniform sampler2D highlight_map : hint_default_black;
uniform bool torso=false;
uniform sampler2D fabric : source_color, hint_default_white;
// IDs match Palette.Finish. Cotton and denim share the same height scale.
const int SKIN=0;
const int SHOE=3;
const int CAP=4;
const int DENIM=5;
const int WOOL=6;
const int LEATHER=7;
const int METAL=10;
const int RUBBER=11;
const int FACE=12;
uniform int finish = 0;
global uniform float contact_light;
varying vec3 local;
varying vec3 direction;
varying vec2 bend;
#include "cel.gdshaderinc"

// Bend only the sleeve or trouser rings that cross a moving joint.
// Offset and aspect ratio are local to the individual garment.
uniform bool depth_bend=false;
uniform vec2 depth_hinge=vec2(0.,1.);
uniform float flexion=0.0;
uniform vec3 hinge=vec3(0.,0.,1.);
void vertex() {
	local=VERTEX;
	direction=NORMAL;
	VERTEX=under_hat(local);
	float line_y;
	VERTEX=dress_head(VERTEX,false,line_y);
	brim_distance=line_y;
	bend=vec2(1.,0.);
	if (flexion!=0.0) {
		vec2 d=local.xy-hinge.xy;
		float a=flexion*(1.0-smoothstep(-0.049,0.049,d.y));
		mat2 turn=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
		vec2 aspect=vec2(hinge.z,1.);
		if (depth_bend) {
			vec2 pivot=vec2(hinge.y,depth_hinge.x);
			aspect=vec2(1.,depth_hinge.y);
			VERTEX.yz=pivot+turn*((local.yz-pivot)*aspect)/aspect;
			NORMAL.yz=turn*NORMAL.yz;
		} else {
			VERTEX.xy=hinge.xy+turn*(d*aspect)/aspect;
			NORMAL.xy=turn*NORMAL.xy;
		}
		bend=turn[0];
	}
}

void fragment(){
	tier=render_tier(CAMERA_VISIBLE_LAYERS);
	vec3 base=tint.rgb;
	shape=studio_normal(NORMAL,VERTEX);
	velvet=nap;
	if(printed) {
		vec4 design=texture(ink,UV);
		if(design.a<0.5) discard;
		base=design.rgb;
	}
	vec2 data;
	vec3 slope=vec3(0.);
	if(tier<2) {
		ROUGHNESS=0.8;
		if(finish==CAP) base*=texture(fabric,UV).rgb;
		if(nose_detail) base*=1.-0.16*texture(shade_map,UV).r;
		if(tier==1 && torso) base*=1.-contact_light*0.16*smoothstep(0.69,0.98,local.y);
	}else if(finish==SKIN || finish==FACE) {
		bool head=finish==FACE;
		slope=surface_detail(pores,local*(head ? 0.058 : 3.0),direction,data)*0.084;
		base=complexion_tone(base,data.x,head ? cheeks(local) : 0.0);
		ROUGHNESS=data.y;
		if(nose_detail){
			float h=texture(height_map,UV).a;
			base*=0.97+0.03*h-0.09*texture(shade_map,UV).r;
			base+=0.038*texture(highlight_map,UV).r;
		}
	}else if(finish==METAL) {
		ROUGHNESS=0.30;
	}else{
		if(finish==CAP) base*=texture(fabric,UV).rgb;
		float scale=(finish==CAP ? 0.064 : (finish==WOOL ? 1.65 : 2.45));
		vec3 grain=surface_detail(tile,local*scale,direction,data);
		bool leather=finish==SHOE || finish==LEATHER;
		float strength=leather ? 0.18 : (finish==WOOL ? 0.26 : 0.16);
		float dye=leather ? 0.13 : (finish==WOOL ? 0.25 : 0.155);
		slope=grain*strength;
		base*=1.0+data.x*dye;
		if(finish==DENIM) base+=vec3(0.084,0.086,0.091)*max(0.,data.x);
		ROUGHNESS=data.y;
		if(finish==RUBBER) {
			ROUGHNESS=0.88;
			slope*=0.36;
			base*=0.95;
		}
		if(finish==SHOE) base*=mix(0.78,1.04,smoothstep(0.01,0.135,local.y));
		if(torso) {
			float seam=smoothstep(0.69,0.98,local.y);
			float side=smoothstep(0.12,0.22,abs(local.x));
			base*=1.0-contact_light*(0.29*seam+0.12*side);
			base*=0.91+0.09*smoothstep(0.439,0.54,local.y);
		}
	}
	mat2 turn=mat2(bend,vec2(-bend.y,bend.x));
	if (depth_bend) slope.yz=turn*slope.yz;
	else slope.xy=turn*slope.xy;
	NORMAL=perturb(shape,mat3(VIEW_MATRIX*MODEL_MATRIX),slope);
	ALBEDO=tier==0 ? base : base*brim_light(brim_distance);
}
