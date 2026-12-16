shader_type spatial;
#include "studio_light.gdshaderinc"
render_mode cull_back, ambient_light_disabled;
uniform float night = 0.0;
uniform float cut_distance = 0.0;
uniform float flow = 0.0;
varying vec3 world_pos;
varying vec3 world_normal;
varying float material_id;
void vertex(){
	world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	world_normal=normalize(MODEL_NORMAL_MATRIX * NORMAL);
	material_id=floor(COLOR.a*16.0+0.5);
}
float hash(vec2 p){
	vec3 p3=fract(p.xyx*vec3(0.1031,0.1030,0.0973));
	p3+=dot(p3,p3.yzx+33.33);
	return fract((p3.x+p3.y)*p3.z);
}
float noise2(vec2 uv){
	vec2 i=floor(uv);
	vec2 f=fract(uv);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void fragment(){
	tier=render_tier(CAMERA_VISIBLE_LAYERS);
	NORMAL=studio_normal(NORMAL,VERTEX);
	// Dither geometry between the lens and its subject. Leave the paving intact.
	if (cut_distance>0.0 && world_pos.y>0.14 && -VERTEX.z<cut_distance) {
		float coverage=smoothstep(cut_distance-0.8,cut_distance,-VERTEX.z);
		if(coverage<=hash(floor(FRAGCOORD.xy))) discard;
	}
	if(tier<2) {
		vec3 dye=COLOR.rgb;
		bool lamp=material_id==5.;
		bool water=material_id==6.;
		if(lamp) dye*=vec3(1.,0.91,0.66);
		if(water) dye=mix(dye,vec3(0.10,0.72,1.),0.36);
		if(tier==1 && material_id==1.) {
			vec2 uv=world_pos.xz/vec2(0.88,0.73);
			uv.x-=mod(floor(uv.y+0.5),2.)*0.5;
			vec2 edge=abs(fract(uv+0.5)-0.5);
			float joint=smoothstep(0.45,0.50,max(edge.x,edge.y));
			dye*=1.-0.13*joint*(1.-smoothstep(0.03,0.2,length(fwidth(uv))));
		}
		ALBEDO=dye;
		EMISSION=dye*(lamp ? 0.70 : (water ? 0.19 : 0.));
		ROUGHNESS=0.95;
	}else{
		vec3 n=world_normal;
		vec3 p=world_pos;
		vec2 coord=abs(n.y)>0.66?p.xz:(abs(n.x)>0.66?p.zy:p.xy);
		float grain=mix(noise2(coord*42.0),0.50,smoothstep(0.009,0.043,length(fwidth(coord))));
		float patch=noise2(coord*3.4);
		vec3 dye=COLOR.rgb;
		float gloss=0.05;
		float emit=0.0;
		if(material_id==1.0){
			// Terracotta setts, with a different cut on every alternating row.
			vec2 uv=vec2(p.x/0.88,p.z/0.73);
			uv.x-=mod(floor(uv.y+0.5),2.0)*0.5;
			vec2 tile=fract(uv+0.5)-0.5;
			vec2 edge=abs(tile);
			float fade=smoothstep(0.03,0.20,length(fwidth(uv)));
			float bevel=(1.0-fade)*smoothstep(0.443,0.506,max(edge.x,edge.y)+0.012*(grain-0.5));
			float stone=hash(floor(uv+0.5));
			dye*=mix(vec3(0.95,0.89,0.84),vec3(1.0,1.01,1.05),stone);
			dye*=1.0-bevel*0.13;
			dye*=0.9+0.1*patch+0.068*grain;
			dye*=1.0+bevel*(tile.x+tile.y-0.3)*0.27;
			float dist=length(p.xz-vec2(0.0,-3.95));
			dye*=mix(0.65,1.0,smoothstep(1.7,2.38,dist));
			gloss=0.12;
		}else if(material_id==2.0){
			// Varnished wood with arched grain.
			float wave=noise2(vec2(coord.x*2.7,coord.y*37.0+patch*3.0));
			dye*=0.76+wave*0.35+0.09*grain;
			gloss=0.25;
		}else if(material_id==3.0){
			// Ceramic, brass and painted iron.
			dye*=0.935+grain*0.08;
			gloss=0.74;
		}else if(material_id==4.0){
			float stripe=fract((p.x-p.y*0.51)*1.6);
			float streak=smoothstep(0.33,0.39,stripe)*(1.0-smoothstep(0.54,0.60,stripe));
			dye=mix(dye,vec3(0.52,0.81,0.96),0.24*smoothstep(-0.2,0.8,n.z));
			dye=mix(dye,vec3(1.0,0.69,0.30),0.13+0.08*night);
			dye+=0.17*streak;
			emit=0.13;
			gloss=0.56;
		}else if(material_id==5.0){
			dye*=vec3(1.0,0.91,0.69);
			dye+=vec3(0.16,0.09,0.015)*smoothstep(0.1,0.8,fract(p.y));
			emit=0.68;
			gloss=0.27;
		}else if(material_id==6.0){
			float ripple=noise2(vec2(coord.x*6.0+flow,coord.y*13.0+flow*1.7));
			dye*=mix(vec3(0.49,0.84,0.98),vec3(0.87,1.0,1.0),ripple);
			dye=mix(dye,vec3(0.84,1.0,1.0),smoothstep(0.70,0.81,ripple)*0.67);
			gloss=0.89;
			emit=0.23;
		}else{
			dye*=0.94+grain*0.05+patch*0.07;
		}
		// Warm pools from the four lamps, shopfronts and the illuminated basin.
		vec3 near_lamp=vec3(abs(p.x)-4.93,p.y-2.82,p.z-0.34);
		vec3 far_lamp=vec3(abs(p.x)-4.7,p.y-2.82,p.z+4.6);
		float lamps=2.3/(0.85+dot(near_lamp,near_lamp))+2.3/(0.85+dot(far_lamp,far_lamp));
		float shop=smoothstep(5.2,9.1,-p.z)*(1.0-smoothstep(2.1,4.0,p.y));
		float fountain=1.0-smoothstep(0.0,3.8,length(p-vec3(0,1.2,-3.95)));
		ALBEDO=dye;
		ROUGHNESS=1.0-gloss;
		EMISSION=dye*emit+vec3(1.0,0.62,0.24)*(0.032+0.235*night*night)*(min(lamps*lamps,1.3)+0.71*shop)*dye+vec3(0.025,0.081,0.105)*fountain*(1.0+0.67*night);
	}
}
void light(){
	if(console_style==4) {
		DIFFUSE_LIGHT=console_diffuse(NORMAL,LIGHT,vec3(1.))*mix(vec3(1.),vec3(.51,.61,.8),night);
	}else if(tier==0) {
		DIFFUSE_LIGHT=studio_lamp(LIGHT_COLOR,0.52)*mix(vec3(1.),vec3(0.64,0.69,0.82),night)*(material_id==5.0?0.34:1.);
	}else if(tier==1) {
		if(is_key(LIGHT,INV_VIEW_MATRIX)){
			float direct=smoothstep(-0.3,0.8,dot(NORMAL,LIGHT));
			vec3 sky=mix(vec3(0.69,0.68,0.76),vec3(0.26,0.33,0.53),night);
			vec3 sun=studio_lamp(LIGHT_COLOR,0.65)*(0.07+0.30*direct)*ATTENUATION;
			DIFFUSE_LIGHT=(sky+sun)*(material_id==5.0?0.34:1.);
		}
	}else{
		float diffuse=dot(NORMAL,LIGHT);
		float facing=max(0.0,dot(NORMAL,VIEW));
		if(is_key(LIGHT,INV_VIEW_MATRIX)){
			float cel=0.15*smoothstep(-0.2,0.04,diffuse)+0.23*smoothstep(0.44,0.59,diffuse);
			vec3 shade=mix(vec3(0.62,0.60,0.69),vec3(0.13,0.20,0.42),night);
			vec3 sun=vec3(0.94,0.77,0.55)*(cel+0.11)*(1.0-night*0.73);
			DIFFUSE_LIGHT+=(shade+sun*ATTENUATION*studio_lamp(LIGHT_COLOR,0.47))*mix(0.78,1.0,smoothstep(0.035,0.23,facing))*(material_id==5.0?0.34:1.0);
			float spec=pow(max(0.0,dot(NORMAL,normalize(LIGHT+VIEW))),mix(58.0,9.0,ROUGHNESS));
			SPECULAR_LIGHT+=vec3(1.0,0.90,0.63)*spec*(1.0-ROUGHNESS)*ATTENUATION*0.7;
		}else{
			SPECULAR_LIGHT+=studio_lamp(LIGHT_COLOR,0.85)*vec3(0.13,0.12,0.11)*smoothstep(0.05,0.54,diffuse)*(1.0-smoothstep(0.1,0.38,facing));
		}
	}
}
