uniform vec4 eye_paint : source_color;
uniform bool classic_shadow=false;
uniform bool original_paint=true;

// Faces 6–8 also have blush. On #8 the two masks share some rows,
// but the cheek pigment has R=255, whereas lid pigments have R<=221.
vec4 eyelid(vec4 pigment, vec2 uv) {
	if (classic_shadow && uv.y < 0.34 && pigment.r < 0.94) {
		if (!original_paint) pigment.rgb = eye_paint.rgb;
		pigment.a *= eye_paint.a;
	}
	return pigment;
}

vec3 blend_makeup(vec3 base, float opacity, bool top) {
	vec3 dye = top && !original_paint ? eye_paint.rgb : vec3(0.94,0.24,0.21);
	return mix(base, dye, 0.35 * opacity * (top ? eye_paint.a : 1.0));
}
