shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "cel.gdshaderinc"
uniform vec4 tint : source_color;
uniform bool pattern=false;
uniform bool underlayer=false;
uniform sampler2D albedo : source_color, hint_default_white, filter_linear_mipmap;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
uniform sampler2D occlusion : hint_default_white, filter_linear_mipmap;
uniform sampler2D metalness : hint_default_black, filter_linear_mipmap;
uniform sampler2D coverage : hint_default_white, filter_linear_mipmap;
uniform sampler2D rough : hint_default_white, filter_linear_mipmap;

void fragment(){
	tier=render_tier(CAMERA_VISIBLE_LAYERS);
	shape=studio_normal(NORMAL,VERTEX);
	velvet=0.072;
	vec2 sample_uv=console_style==4 ? (floor(UV*32.)+0.5)/32. : UV;
	vec3 ink=texture(albedo,sample_uv).rgb;
	vec3 base=pattern ? ink : tint.rgb*(underlayer ? mix(vec3(1.),ink,0.06) : ink);
	if(tier<2){
		ALBEDO=base;
		ROUGHNESS=0.8;
	}else{
		float area=texture(coverage,UV).r;
		float ao=texture(occlusion,UV).r;
		float metal_map=texture(metalness,UV).r;
		vec2 slope=texture(normal_map,UV).rg*2.-1.;
		NORMAL=normalize(NORMAL+vec3(slope,0.)*0.16);
		ROUGHNESS=mix(0.46,0.88,texture(rough,UV).r);
		ALBEDO=base*(0.78+0.22*ao)*(0.94+0.06*area)*(1.0-0.18*metal_map);
	}
}
