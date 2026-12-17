shader_type spatial;
#include "studio_light.gdshaderinc"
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

void fragment(){
	tier=render_tier(CAMERA_VISIBLE_LAYERS);
	NORMAL=studio_normal(NORMAL,VERTEX);
	if(bump_locks && tier==2){
		vec2 tilt=texture(lock_normal,UV).rg*2.-1.;
		NORMAL=normalize(NORMAL+vec3(tilt*0.16,0.));
	}
	axis=vec3(0.);
	if(tier>0) {
		vec3 flow=guide-NORMAL*dot(NORMAL,guide);
		vec3 down=normalize(mat3(VIEW_MATRIX*MODEL_MATRIX)*vec3(0.,-1.,0.));
		if(beard || dot(flow,flow)<0.0000001) {
			flow=down-dot(down,NORMAL)*NORMAL;
		}
		axis=normalize(flow+vec3(0.00001,0.,0.));
	}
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
	if(beard && tier==2) {
		vec3 chin=local*(layered ? 100.0 : 1.0);
		dye=fibre_tint(dye,comb(chin),0.60);
		grain=texture(flecks,chin.xy*0.028).r-0.5;
		dye+=min(vec3(0.10),0.04+dye*0.14)*grain;
		if(layered) {
			float strength=texture(shade_map,UV).r*0.12+texture(detail_map,UV).r*0.08;
			dye=dye*(0.84+strength)+texture(glint_map,UV).r*0.035;
		}
	}else if(tier==2){
		// Isotropic grain in bind space. Mipmaps approach neutral grey in
		// miniatures. No clock or screen-space noise when the head turns.
		vec3 p=local*0.029;
		vec3 w=direction*direction;
		w*=w;
		vec3 taps=vec3(texture(flecks,p.zy).r,texture(flecks,p.xz).r,texture(flecks,p.xy).r);
		grain=dot(taps-0.5,w)/max(length(w),0.001);
	}
	float gloss=1.0;
	if(island_locks && tier==2) {
		// Red is the ambient mask, green the painted sheen, blue the
		// secondary highlight and alpha the local strand variation.
		vec4 locks=texture(lock_map,UV);
		dye*=0.77+0.23*locks.r;
		dye+=vec3(0.048,0.042,0.038)*locks.g*(1.-0.65*pale);
		gloss=0.76+0.27*locks.b+0.30*locks.g;
		grain+=0.19*(locks.a-0.5);
	}
	ALBEDO=tier==0 ? dye : dye*roots*(1.0-0.029*pale)*brim_light(brim_distance);
	ROUGHNESS=beard ? 0.87 : 0.65;
	scatter=gloss*COLOR.g*roots*(1.0-0.66*pale)*(beard ? 0.19 : 1.0);
}

void light() {
	if(console_style>0){
		if(is_key(LIGHT,INV_VIEW_MATRIX)){
			DIFFUSE_LIGHT=console_diffuse(NORMAL,LIGHT,studio_lamp(LIGHT_COLOR,0.32));
			float spot=max(dot(NORMAL,normalize(VIEW+LIGHT)),0.);
			if(console_style==2) SPECULAR_LIGHT=vec3(.12,.082,.135)*step(.92,spot);
			if(console_style==8) SPECULAR_LIGHT=vec3(.29)*step(.89,spot);
			if(console_style==9) SPECULAR_LIGHT=vec3(.12,.12,.13)*pow(spot,8.);
			if(console_style==5) SPECULAR_LIGHT=vec3(.24,.175,.12)*pow(spot,11.);
			if(console_style==6) SPECULAR_LIGHT=vec3(.079)*smoothstep(.885,.975,spot);
			if(console_style==7){
				float ribbon=dot(NORMAL,vec3(-0.2,0.88,0.43))-0.72;
				float fleck=texture(flecks,local.xy*0.036).r;
				SPECULAR_LIGHT=vec3(.32,.23,.17)*(.78+.44*fleck)*exp(-32.*ribbon*ribbon)*max(0.,dot(NORMAL,VIEW));
			}
			if(beard) SPECULAR_LIGHT*=0.22;
		}
	}else if(tier==0) {
		DIFFUSE_LIGHT=studio_lamp(LIGHT_COLOR,0.42);
	}else if(tier==1) {
		float nl=dot(NORMAL,LIGHT);
		vec3 light=studio_lamp(LIGHT_COLOR,0.64);
		float facing=clamp(dot(NORMAL,VIEW),0.,1.);
		if(is_key(LIGHT,INV_VIEW_MATRIX)) {
			float tone=smoothstep(-0.45,0.85,nl);
			DIFFUSE_LIGHT+=light*mix(vec3(0.66,0.60,0.63),vec3(1.02,1.01,1.),tone)*mix(0.71,1.,ATTENUATION);
			vec3 h=normalize(LIGHT+VIEW);
			float strength=max(0.,dot(NORMAL,h));
			float arc=1.-smoothstep(0.0,0.40,abs(dot(axis,h)-0.115));
			SPECULAR_LIGHT+=light*(vec3(0.082)+0.14*ALBEDO)*arc*strength*strength*scatter;
		}else{
			SPECULAR_LIGHT+=light*0.14*(1.-facing)*max(0.,nl)*scatter;
		}
	}else{
		float facing=clamp(dot(NORMAL,VIEW),0.0,1.0);
		float diffuse=dot(NORMAL,LIGHT);
		vec3 lamp=studio_lamp(LIGHT_COLOR,0.68)*mix(0.52,1.0,ATTENUATION);
		if(is_key(LIGHT,INV_VIEW_MATRIX)) {
			float low=smoothstep(-0.41,0.17,diffuse);
			float key=smoothstep(0.18,0.92,diffuse);
			vec3 tone=mix(mix(vec3(0.60,0.55,0.62),vec3(0.90,0.84,0.83),low),vec3(1.055,1.030,0.99),key);
			tone=mix(tone,mix(vec3(0.48,0.41,0.48),vec3(1.05,1.02,0.995),smoothstep(-0.55,0.92,diffuse)),0.72);
			DIFFUSE_LIGHT+=lamp*tone*(0.86+0.14*facing);
			// One soft transverse highlight, tinted by the dye. Its arc moves
			// with the head, not with the vertical coordinate of the screen.
			vec3 h=normalize(VIEW+LIGHT);
			float along=dot(axis,h)-0.115;
			float nh=max(0.0,dot(NORMAL,h));
			float width=0.306*ROUGHNESS+min(0.16,0.45*fwidth(along));
			float t=along/width;
			float arc=exp2(-t*t)*nh*nh*smoothstep(-0.07,0.56,diffuse);
			// One satin lobe, a tighter soft centre and grain fixed to the lock.
			arc*=0.84+0.49*exp2(-3.2*t*t);
			vec3 glow=0.226*ALBEDO+vec3(0.112,0.107,0.099);
			float wrap=(1.0-smoothstep(0.04,0.55,facing))*smoothstep(-0.02,0.80,diffuse);
			SPECULAR_LIGHT+=lamp*scatter*(glow*arc*(1.0+0.80*grain)+vec3(0.097,0.077,0.047)*wrap);
		}else{
			float rim=smoothstep(0.01,0.75,diffuse)*pow(1.0-facing,1.4);
			float glint=pow(max(dot(NORMAL,normalize(LIGHT+VIEW)),0.),8.0);
			vec3 edge=vec3(0.20)+ALBEDO*0.30;
			SPECULAR_LIGHT+=studio_lamp(LIGHT_COLOR,0.93)*edge*(rim+0.22*glint)*scatter*(1.+0.39*grain);
		}
	}
}
