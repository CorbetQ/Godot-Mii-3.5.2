shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "hat_lining.gdshaderinc"
#include "cel.gdshaderinc"
#include "skin.gdshaderinc"
#include "fibre.gdshaderinc"
uniform sampler2D flecks : repeat_enable, filter_linear_mipmap;
uniform vec4 skin : source_color;
uniform vec4 beard : source_color;
uniform sampler2D blush : source_color, repeat_disable;
uniform sampler2D marks : source_color, repeat_disable;
uniform sampler2D stubble : source_color, repeat_disable;
uniform bool has_beard=false;
uniform bool new_head=false;
#include "eye_paint.gdshaderinc"
uniform bool make_top=false;
uniform sampler2D face_map : hint_normal, filter_linear_mipmap;
uniform sampler2D wrinkle_up : hint_default_black, repeat_disable;
uniform sampler2D wrinkle_low : hint_default_black, repeat_disable;
uniform sampler2D stubble3d : hint_default_black, repeat_disable;
uniform sampler2D makeup3d : hint_default_black, repeat_disable;
float coverage(vec3 c){return max(c.r,max(c.g,c.b));}
varying vec3 local;
varying vec3 direction;
void vertex() {
	local=VERTEX;
	direction=NORMAL;
	float line_y;
	VERTEX=dress_head(VERTEX,false,line_y);
	brim_distance=line_y;
}
void fragment(){
	tier=render_tier(CAMERA_VISIBLE_LAYERS);
	// Faceline's U coordinate goes from 0 to 2 across the two cheeks.
	vec2 p=vec2(1.0-abs(UV.x-1.0),UV.y);
	vec4 a=eyelid(texture(blush,p),p);
	vec4 b=texture(marks,p);
	shape=studio_normal(NORMAL,VERTEX);
	vec2 data=vec2(0.,0.8);
	vec3 slope=vec3(0.);
	vec3 rgb=skin.rgb;
	if(tier==2){
		slope=surface_detail(pores,local*0.058,direction,data)*0.084;
		rgb=complexion_tone(rgb,data.x,cheeks(local));
		if(new_head) slope.xy+=(texture(face_map,UV2).rg*2.-1.)*0.21;
	}
	rgb=mix(mix(rgb,a.rgb,a.a),b.rgb,b.a);
	vec2 high=vec2(p.x,p.y*2.);
	vec2 low=vec2(p.x,p.y*2.-1.);
	vec3 rouge=texture(makeup3d,make_top ? high : low).rgb;
	rgb=blend_makeup(rgb,coverage(rouge),make_top);
	rgb*=1.-0.37*(coverage(texture(wrinkle_up,high).rgb)+coverage(texture(wrinkle_low,low).rgb));
	float beard_mask=coverage(texture(stubble3d,p).rgb);
	rgb=mix(rgb,beard.rgb,beard_mask);
	velvet=0.0;
	if(has_beard) {
		// Single coverage. Beard RGB already includes the alpha mask.
		float cover=texture(stubble,p).a;
		if(tier<2){
			rgb=mix(rgb,beard.rgb,cover);
		}else{
			vec4 fibre=comb(local);
			rgb=mix(rgb,fibre_tint(beard.rgb,fibre,0.54),cover);
			data.y=mix(data.y,0.22+fibre.a,cover);
			slope=mix(slope,vec3(fibre.rg-0.5,0.0)*0.18,cover);
		}
		beard_mask=max(beard_mask,cover);
	}
	// Single coverage. The grain must never darken the edge of a mask.
	if(tier==2 && (has_beard || new_head)) {
		float speck=texture(flecks,local.xy*0.028).r-0.5;
		rgb+=min(vec3(0.10),0.04+beard.rgb*0.14)*speck*beard_mask;
		velvet=0.032*beard_mask;
	}
	NORMAL=perturb(shape,mat3(VIEW_MATRIX*MODEL_MATRIX),slope);
	ALBEDO=tier==0 ? rgb : rgb*brim_light(brim_distance);
	ROUGHNESS=data.y;
}
