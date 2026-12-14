// All stages have a front key and a rear fill. Use the actual light direction,
// colour and shadow map, with a palette that stays legible at thumbnail size.
uniform float softness : hint_range(0.0,1.0) = 0.0;
uniform float sheen : hint_range(0.0,1.0) = 0.0;

void light() {
	float facing = max(dot(NORMAL, VIEW), 0.0);
	float diffuse = dot(NORMAL, LIGHT);
	vec3 chroma = LIGHT_COLOR / max(0.001, max(LIGHT_COLOR.r, max(LIGHT_COLOR.g, LIGHT_COLOR.b)));
	if (dot(LIGHT, VIEW) > 0.0) {
		float width = mix(0.04, 0.145, softness);
		float mid = smoothstep(-0.02-width, -0.02+width, diffuse);
		float bright = smoothstep(0.51-width, 0.51+width, diffuse);
		vec3 shade = mix(vec3(0.68,0.64,0.73), vec3(0.88,0.73,0.72), softness);
		vec3 ramp = mix(shade, mix(vec3(0.87,0.86,0.92),vec3(0.99,0.922,0.918),softness),mid);
		ramp = mix(ramp,vec3(1.055,1.045,1.035),bright);
		float edge = smoothstep(0.045,0.21,facing);
		DIFFUSE_LIGHT += mix(vec3(1.0), chroma, 0.65) * ramp * mix(0.73,1.0,edge) * mix(0.73,1.0,ATTENUATION);
		float h = dot(NORMAL,normalize(VIEW + LIGHT));
		SPECULAR_LIGHT += vec3(1.0,0.87,0.77) * sheen * (0.053*smoothstep(0.78,0.84,h)*(1.0-smoothstep(0.1,0.24,abs(NORMAL.y-0.44))));
	} else {
		float rim = smoothstep(0.18,0.53,diffuse) * (1.0-smoothstep(0.13,0.34,facing));
		SPECULAR_LIGHT += vec3(0.095,0.10,0.12) * rim;
	}
}
