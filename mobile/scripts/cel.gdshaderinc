// Studio Rouge. Three broad tones, a cool bounce from below and a warm
// shoulder light. Derivatives widen the steps at thumbnail scale.
uniform float softness : hint_range(0.0,1.0) = 0.0;
uniform float sheen : hint_range(0.0,1.0) = 0.0;

void light() {
	float facing = max(dot(NORMAL, VIEW), 0.0);
	float diffuse = dot(NORMAL, LIGHT);
	vec3 chroma = LIGHT_COLOR / max(0.001, max(LIGHT_COLOR.r, max(LIGHT_COLOR.g, LIGHT_COLOR.b)));
	float width = mix(0.055,0.158,softness) + min(0.20,0.65*fwidth(diffuse));
	if (dot(LIGHT, VIEW)>0.0) {
		float low = smoothstep(-0.09-width,-0.09+width,diffuse);
		float key = smoothstep(0.52-width,0.52+width,diffuse);
		vec3 shade = mix(vec3(0.61,0.64,0.75), vec3(0.86,0.70,0.695), softness);
		vec3 mid = mix(vec3(0.84,0.84,0.94),vec3(0.98,0.893,0.875),softness);
		vec3 tone = mix(mix(shade,mid,low),vec3(1.075,1.06,1.048),key);
		float edge = mix(0.81,1.0,smoothstep(0.03,0.33,facing));
		DIFFUSE_LIGHT += mix(vec3(1.0), chroma, 0.57) * tone * edge * mix(0.68,1.0,ATTENUATION);
		float h = max(0.0,dot(NORMAL,normalize(VIEW+LIGHT)));
		float ribbon = smoothstep(0.73,0.93,h)*(1.0-smoothstep(0.045,0.21,abs(NORMAL.y-0.46)));
		float satin = 0.072*ribbon+0.048*smoothstep(0.87,0.99,h);
		float bounce = 0.028*softness*(1.0-smoothstep(-0.96,-0.24,NORMAL.y));
		SPECULAR_LIGHT += vec3(1.0,0.90,0.80)*(sheen*satin+0.018*softness*smoothstep(0.92,0.995,h))*ATTENUATION + vec3(0.92,0.80,1.0)*bounce;
	} else {
		float rim = smoothstep(0.05,0.47,diffuse) * (1.0-smoothstep(0.07,0.48,facing));
		SPECULAR_LIGHT += mix(vec3(0.13,0.15,0.19),vec3(0.205,0.17,0.125),softness)*rim;
	}
}
