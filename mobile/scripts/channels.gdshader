shader_type canvas_item;
uniform vec4 tint : source_color;
uniform vec4 upper : source_color;
uniform int mode;
uniform vec2 glint = vec2(-1.0);
void fragment() {
	vec4 p = texture(TEXTURE, UV);
	// The eyes store sclera in green and iris in blue. Mouths use
	// red for the lower lip, green for the upper lip and blue for teeth.
	vec3 rgb = mode == 1
		? mix(mix(vec3(0.,1.,1.) * p.r, vec3(1.), p.g), tint.rgb, p.b)
		: mix(mix(tint.rgb * p.r, upper.rgb, p.g), vec3(1.), p.b);
	if (mode == 1 && glint.x > 0.0) {
		vec2 local = (UV - glint) / TEXTURE_PIXEL_SIZE;
		float sparkle = 1.0 - smoothstep(4.0,7.0,length(local));
		rgb = mix(rgb, vec3(1.,0.975,0.93), p.a*sparkle*0.88);
	}
	// Brows and moustaches are single-colour coverage masks.
	COLOR = vec4(mode == 3 ? tint.rgb : rgb, p.a);
}
