shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
uniform vec4 tint : source_color;
uniform sampler2D fabric : source_color, hint_default_white;
#include "cel.gdshaderinc"

void fragment() {
	ALBEDO = tint.rgb * texture(fabric, UV).rgb;
}
