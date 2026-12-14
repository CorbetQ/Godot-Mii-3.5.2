shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "cel.gdshaderinc"
uniform vec4 tint : source_color;

// Keep long strands below the brim. Tuck the upper part inside the crown.
void vertex() {
	float t = smoothstep(42.0, 54.0, VERTEX.y);
	VERTEX.xz *= mix(1.0, min(1.0, 25.0 / max(length(VERTEX.xz), 0.1)), t);
	VERTEX.y = min(VERTEX.y, 52.0);
}
void fragment() {
	ALBEDO = tint.rgb;
	ROUGHNESS = 0.93;
}
