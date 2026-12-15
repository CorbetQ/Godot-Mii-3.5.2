uniform sampler2D strands : repeat_enable, filter_linear_mipmap;

// A short, soft grain under the chin. Explicit gradients avoid a
// mipmap discontinuity across the circular projection's seam.
vec4 comb(vec3 p) {
	vec2 radial=vec2(p.x,p.z+5.);
	float r2=max(dot(radial,radial),0.02);
	float u=atan(radial.x,radial.y+0.0001)*7.0/TAU;
	float v=(p.y-8.0)/22.0;
	vec2 du=vec2(radial.y,-radial.x)*(7.0/TAU)/r2;
	vec2 dx=vec2(dot(du,dFdx(radial)),dFdx(v));
	vec2 dy=vec2(dot(du,dFdy(radial)),dFdy(v));
	return textureGrad(strands,vec2(u,v),dx,dy);
}

vec3 fibre_tint(vec3 dye,vec4 fibre,float strength) {
	float pigment=2.0*fibre.b-1.0;
	vec3 response=min(dye*0.155+0.021,vec3(0.086));
	return max(vec3(0.0),dye+response*pigment*strength);
}
