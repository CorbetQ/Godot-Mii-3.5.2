uniform sampler2D pores : repeat_enable, filter_linear_mipmap;

// Object-space projections blend across the sides and underside.
// RG encode slopes, B carries pigment, A encodes roughness.
vec3 surface_detail(sampler2D tile,vec3 p,vec3 n,out vec2 pigment_rough) {
	vec3 w=n*n;
	w*=w;
	w/=max(dot(w,vec3(1.0)),0.0001);
	vec4 side=texture(tile,p.zy);
	vec4 top=texture(tile,p.xz);
	vec4 front=texture(tile,p.xy);
	pigment_rough=(w.x*side.ba+w.y*top.ba+w.z*front.ba);
	pigment_rough.x=2.0*pigment_rough.x-1.0;
	vec3 slopes=w.x*vec3(0.5,side.g,side.r)+w.y*vec3(top.r,0.5,top.g)+w.z*vec3(front.rg,0.5);
	return 2.0*slopes-1.0;
}

vec3 perturb(vec3 n,mat3 basis,vec3 slope) {
	vec3 offset=normalize(basis[0])*slope.x+normalize(basis[1])*slope.y+normalize(basis[2])*slope.z;
	return normalize(n+offset-n*dot(n,offset));
}

vec3 complexion_tone(vec3 rgb,float grain,float cheek) {
	// Keep the original swatch visible through a very light flush.
	return rgb*vec3(1.0,1.0-0.042*cheek,1.0-0.039*cheek)*(1.0+grain*0.046);
}

float cheeks(vec3 p) {
	vec2 dist=(vec2(abs(p.x),p.y)-vec2(14.,19.))/vec2(9.,6.5);
	return smoothstep(13.,21.,p.z)*(1.0-smoothstep(0.0,1.2,dot(dist,dist)));
}
