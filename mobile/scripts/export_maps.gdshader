shader_type canvas_item;
render_mode unshaded, blend_disabled;

// Flatten colour layers into ordinary UV maps. Lighting stays in the viewer.
uniform bool textile=false;
uniform vec4 tint : source_color;
uniform bool pattern=false;
uniform bool underlayer=false;
uniform sampler2D albedo : source_color, hint_default_white;
uniform sampler2D occlusion : hint_default_white;
uniform sampler2D coverage : hint_default_white;
uniform sampler2D metalness : hint_default_black;
uniform vec4 skin : source_color;
uniform vec4 beard : source_color;
uniform sampler2D blush : source_color, repeat_disable;
uniform sampler2D marks : source_color, repeat_disable;
uniform sampler2D stubble : source_color, repeat_disable;
uniform bool has_beard=false;
#include "eye_paint.gdshaderinc"
uniform bool make_top=false;
uniform sampler2D wrinkle_up : hint_default_black, repeat_disable;
uniform sampler2D wrinkle_low : hint_default_black, repeat_disable;
uniform sampler2D stubble3d : hint_default_black, repeat_disable;
uniform sampler2D makeup3d : hint_default_black, repeat_disable;

float mask(vec3 c) { return max(c.r,max(c.g,c.b)); }
void fragment(){
	vec3 rgb;
	if(textile) {
		vec3 dye=texture(albedo,UV).rgb;
		rgb=pattern ? dye : tint.rgb*(underlayer ? mix(vec3(1.),dye,0.06) : dye);
		rgb*= (0.78+0.22*texture(occlusion,UV).r)*(0.94+0.06*texture(coverage,UV).r)*(1.0-0.18*texture(metalness,UV).r);
	} else {
		vec2 p=vec2(1.0-abs(2.0*UV.x-1.0),UV.y);
		vec4 a=eyelid(texture(blush,p),p);
		vec4 b=texture(marks,p);
		rgb=mix(mix(skin.rgb,a.rgb,a.a),b.rgb,b.a);
		vec2 high=vec2(p.x,p.y*2.);
		vec2 low=vec2(p.x,p.y*2.-1.);
		rgb=blend_makeup(rgb,mask(texture(makeup3d,make_top ? high : low).rgb),make_top);
		rgb*=1.-0.37*(mask(texture(wrinkle_up,high).rgb)+mask(texture(wrinkle_low,low).rgb));
		rgb=mix(rgb,beard.rgb,mask(texture(stubble3d,p).rgb));
		if(has_beard) rgb=mix(rgb,beard.rgb,texture(stubble,p).a);
	}
	COLOR=vec4(rgb,1.);
}
