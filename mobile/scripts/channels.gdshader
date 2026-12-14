shader_type canvas_item;
uniform vec4 tint : source_color;
uniform vec4 upper : source_color;
uniform int mode;
void fragment() {
	vec4 p = texture(TEXTURE, UV);
	// The eyes store sclera in green and iris in blue. Mouths use
	// red for the lower lip, green for the upper lip and blue for teeth.
	vec3 rgb = mode == 1
		? mix(mix(vec3(0.,1.,1.) * p.r, vec3(1.), p.g), tint.rgb, p.b)
		: mix(mix(tint.rgb * p.r, upper.rgb, p.g), vec3(1.), p.b);
	COLOR = vec4(rgb, p.a);
}
