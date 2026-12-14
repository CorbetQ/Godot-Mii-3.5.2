shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "cel.gdshaderinc"
uniform vec4 skin : source_color;
uniform vec4 beard : source_color;
uniform sampler2D blush : source_color, repeat_disable;
uniform sampler2D marks : source_color, repeat_disable;
uniform sampler2D stubble : source_color, repeat_disable;
void fragment() {
	// Faceline's U coordinate goes from 0 to 2 across the two cheeks.
	vec2 p = vec2(1.0 - abs(UV.x - 1.0), UV.y);
	vec4 a = texture(blush,p);
	vec4 b = texture(marks,p);
	vec4 c = texture(stubble,p);
	vec3 rgb = mix(skin.rgb,a.rgb,a.a);
	rgb = mix(rgb,b.rgb,b.a);
	// The beard mask stores the same coverage in RGB and alpha.
	ALBEDO = mix(rgb,beard.rgb,c.a);
	ROUGHNESS = 0.93;
}
