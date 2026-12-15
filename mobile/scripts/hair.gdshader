shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "tuck.gdshaderinc"
#include "fibre.gdshaderinc"
uniform vec4 tint : source_color;
uniform bool beard=false;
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
	VERTEX=under_hat(VERTEX);
}

void fragment() {
	vec3 flow=guide-NORMAL*dot(NORMAL,guide);
	vec3 down=normalize(mat3(VIEW_MATRIX*MODEL_MATRIX)*vec3(0.,-1.,0.));
	if(beard || dot(flow,flow)<0.0000001) {
		flow=down-dot(down,NORMAL)*NORMAL;
	}
	axis=normalize(flow+vec3(0.00001,0.,0.));
	float roots=mix(0.82,1.0,smoothstep(0.5,1.0,COLOR.a));
	float pale=smoothstep(0.65,1.0,max(tint.r,max(tint.g,tint.b)));
	vec3 dye=tint.rgb;
	grain=0.0;
	if(beard) {
		dye=fibre_tint(dye,comb(local),0.60);
	}else{
		// Isotropic grain in bind space. Mipmaps approach neutral grey in
		// miniatures. No clock or screen-space noise when the head turns.
		vec3 p=local*0.029;
		vec3 w=direction*direction;
		w*=w;
		vec3 taps=vec3(texture(flecks,p.zy).r,texture(flecks,p.xz).r,texture(flecks,p.xy).r);
		grain=dot(taps-0.5,w)/max(length(w),0.001);
	}
	ALBEDO=dye*roots*(1.0-0.029*pale);
	ROUGHNESS=beard ? 0.87 : 0.65;
	scatter=COLOR.g*roots*(1.0-0.66*pale)*(beard ? 0.19 : 1.0);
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
