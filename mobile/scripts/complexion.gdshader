shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "cel.gdshaderinc"
#include "skin.gdshaderinc"
#include "fibre.gdshaderinc"
uniform vec4 skin : source_color;
uniform vec4 beard : source_color;
uniform sampler2D blush : source_color, repeat_disable;
uniform sampler2D marks : source_color, repeat_disable;
uniform sampler2D stubble : source_color, repeat_disable;
uniform bool has_beard=false;
varying vec3 local;
varying vec3 direction;
void vertex() {
	local=VERTEX;
	direction=NORMAL;
}
void fragment() {
	// Faceline's U coordinate goes from 0 to 2 across the two cheeks.
	vec2 p=vec2(1.0-abs(UV.x-1.0),UV.y);
	vec4 a=texture(blush,p);
	vec4 b=texture(marks,p);
	shape=NORMAL;
	vec2 data;
	vec3 grain=surface_detail(pores,local*0.058,direction,data);
	vec3 rgb=complexion_tone(skin.rgb,data.x,cheeks(local));
	rgb=mix(mix(rgb,a.rgb,a.a),b.rgb,b.a);
	vec3 slope=grain*0.084;
	velvet=0.0;
	if(has_beard) {
		// Single coverage. Beard RGB already includes the alpha mask.
		float cover=texture(stubble,p).a;
		vec4 fibre=comb(local);
		rgb=mix(rgb,fibre_tint(beard.rgb,fibre,0.54),cover);
		data.y=mix(data.y,0.22+fibre.a,cover);
		slope=mix(slope,vec3(fibre.rg-0.5,0.0)*0.18,cover);
		velvet=0.025*cover;
	}
	NORMAL=perturb(shape,mat3(VIEW_MATRIX*MODEL_MATRIX),slope);
	ALBEDO=rgb;
	ROUGHNESS=data.y;
}
