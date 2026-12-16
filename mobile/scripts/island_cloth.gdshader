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

// The RDP interpolates the nearest triangle of texels, not all four.
// Sample a mip of the source atlas as a 32 x 32 RGBA16-equivalent tile.
vec3 tile(vec2 uv) {
	vec2 cell=uv*32.-.5;
	vec2 f=fract(cell);
	vec2 corner=floor(cell)+.5;
	float side=1.;
	if(f.x+f.y>1.) {
		f=1.-f;
		corner+=1.;
		side=-1.;
	}
	float lod=max(0.,log2(float(textureSize(albedo,0).x)/32.));
	vec3 a=textureLod(albedo,corner/32.,lod).rgb;
	vec3 b=textureLod(albedo,(corner+vec2(side,0.))/32.,lod).rgb;
	vec3 c=textureLod(albedo,(corner+vec2(0.,side))/32.,lod).rgb;
	return a+(b-a)*f.x+(c-a)*f.y;
}

void fragment(){
	tier=render_tier(CAMERA_VISIBLE_LAYERS);
	shape=studio_normal(NORMAL,VERTEX);
	velvet=0.072;
	vec3 ink=console_style==4 ? tile(UV) : texture(albedo,UV).rgb;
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
