shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "hat_lining.gdshaderinc"
#include "tuck.gdshaderinc"
#include "fibre.gdshaderinc"
uniform vec4 tint : source_color;
uniform bool beard=false;
uniform int blend_style=0;
uniform vec4 accent : source_color;
uniform bool fringe_piece=false;
uniform bool shorten=false;
uniform bool layered=false;
uniform bool island_locks=false;
uniform bool bump_locks=false;
uniform sampler2D lock_map : filter_linear_mipmap;
uniform sampler2D lock_normal : hint_normal, filter_linear_mipmap;
uniform sampler2D shade_map : hint_default_white;
uniform sampler2D glint_map : hint_default_black;
uniform sampler2D detail_map : hint_default_white;
uniform sampler2D flecks : repeat_enable, filter_linear_mipmap;
varying vec3 direction;
varying float grain;
varying vec3 local;
varying vec3 guide;
varying vec3 axis;
varying float scatter;

// Hair1 has no UVs. The tangent gives the sweep of each lock, vertex
// green softens the highlight near the ends and alpha darkens roots.
void vertex() {
	local=VERTEX;
	direction=NORMAL;
	guide=mat3(MODELVIEW_MATRIX)*TANGENT;
	if(shorten){
		float fringe=smoothstep(12.,24.,local.z)*smoothstep(25.,37.,local.y)*(1.-smoothstep(38.,55.,local.y));
		VERTEX.y+=5.5*fringe;
		VERTEX.z-=1.4*fringe;
	}
	VERTEX=under_hat(VERTEX);
	float line_y;
	VERTEX=dress_head(VERTEX,true,line_y);
	brim_distance=line_y;
}

void fragment() {
	if(bump_locks){
		vec2 tilt=texture(lock_normal,UV).rg*2.-1.;
		NORMAL=normalize(NORMAL+vec3(tilt*0.16,0.));
	}
	vec3 flow=guide-NORMAL*dot(NORMAL,guide);
	vec3 down=normalize(mat3(VIEW_MATRIX*MODEL_MATRIX)*vec3(0.,-1.,0.));
	if(beard || dot(flow,flow)<0.0000001) {
		flow=down-dot(down,NORMAL)*NORMAL;
	}
	axis=normalize(flow+vec3(0.00001,0.,0.));
	float roots=mix(0.82,1.0,smoothstep(0.5,1.0,COLOR.a));
	float pale=smoothstep(0.65,1.0,max(tint.r,max(tint.g,tint.b)));
	vec3 dye=tint.rgb;
	if(blend_style>0) {
		float mask=0.0;
		if(blend_style==1) mask=1.0-smoothstep(12.,51.,local.y);
		if(blend_style==2) mask=fringe_piece ? 1.0 : smoothstep(13.,29.,local.z);
		if(blend_style==3) mask=smoothstep(-1.,1.,local.x);
		if(blend_style==4) mask=smoothstep(39.,63.,local.y);
		if(blend_style==5) mask=1.0-smoothstep(-27.,-10.,local.z);
		dye=mix(dye,accent.rgb,mask);
		pale=smoothstep(0.65,1.0,max(dye.r,max(dye.g,dye.b)));
	}
	grain=0.0;
	if(beard) {
		dye=fibre_tint(dye,comb(local*(layered ? 100.0 : 1.0)),0.60);
		if(layered) {
			float strength=texture(shade_map,UV).r*0.12+texture(detail_map,UV).r*0.08;
			dye=dye*(0.84+strength)+texture(glint_map,UV).r*0.035;
		}
	}else{
		// Isotropic grain in bind space. Mipmaps approach neutral grey in
		// miniatures. No clock or screen-space noise when the head turns.
		vec3 p=local*0.029;
		vec3 w=direction*direction;
		w*=w;
		vec3 taps=vec3(texture(flecks,p.zy).r,texture(flecks,p.xz).r,texture(flecks,p.xy).r);
		grain=dot(taps-0.5,w)/max(length(w),0.001);
	}
	float gloss=1.0;
	if(island_locks) {
		// Red is the ambient mask, green the painted sheen, blue the
		// secondary highlight and alpha the local strand variation.
		vec4 locks=texture(lock_map,UV);
		dye*=0.77+0.23*locks.r;
		dye+=vec3(0.048,0.042,0.038)*locks.g*(1.-0.65*pale);
		gloss=0.76+0.27*locks.b+0.30*locks.g;
		grain+=0.19*(locks.a-0.5);
	}
	ALBEDO=dye*roots*(1.0-0.029*pale)*brim_light(brim_distance);
	ROUGHNESS=beard ? 0.87 : 0.65;
	scatter=gloss*COLOR.g*roots*(1.0-0.66*pale)*(beard ? 0.19 : 1.0);
}

void light() {
	float facing=clamp(dot(NORMAL,VIEW),0.0,1.0);
	float diffuse=dot(NORMAL,LIGHT);
	vec3 chroma=LIGHT_COLOR/max(0.001,max(LIGHT_COLOR.r,max(LIGHT_COLOR.g,LIGHT_COLOR.b)));
	vec3 lamp=mix(vec3(1.0),chroma,0.63)*mix(0.68,1.0,ATTENUATION);
	if(dot(LIGHT,VIEW)>0.0) {
		float low=smoothstep(-0.41,0.17,diffuse);
		float key=smoothstep(0.18,0.92,diffuse);
		vec3 tone=mix(mix(vec3(0.60,0.55,0.62),vec3(0.90,0.84,0.83),low),vec3(1.055,1.030,0.99),key);
		DIFFUSE_LIGHT+=lamp*tone*(0.88+0.12*facing);
		// One soft transverse highlight, tinted by the dye. Its arc moves
		// with the head, not with the vertical coordinate of the screen.
		vec3 h=normalize(VIEW+LIGHT);
		float along=dot(axis,h)-0.115;
		float nh=max(0.0,dot(NORMAL,h));
		float width=0.306*ROUGHNESS+min(0.16,0.45*fwidth(along));
		float t=along/width;
		float arc=exp2(-t*t)*nh*nh*smoothstep(-0.07,0.56,diffuse);
		vec3 glow=0.215*ALBEDO+vec3(0.102,0.108,0.092);
		float wrap=(1.0-smoothstep(0.04,0.55,facing))*smoothstep(-0.02,0.80,diffuse);
		SPECULAR_LIGHT+=lamp*scatter*(glow*arc*(1.0+0.61*grain)+vec3(0.097,0.077,0.047)*wrap);
	}else{
		float rim=smoothstep(0.02,0.64,diffuse)*(1.0-smoothstep(0.0,0.53,facing));
		SPECULAR_LIGHT+=lamp*(vec3(0.036,0.027,0.023)+ALBEDO*vec3(0.24,0.21,0.16))*rim*scatter;
	}
}
