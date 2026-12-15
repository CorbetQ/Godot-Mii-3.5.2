// Studio Rouge. Retain the three broad values on silhouettes. Use the
// unperturbed normal for their boundaries, the fine normal for highlights.
uniform float softness : hint_range(0.0,1.0) = 0.0;
uniform float metal = 0.0;
uniform float nap = 0.0;
varying vec3 shape;
varying float velvet;

// GGX distribution with Schlick-Smith visibility and Schlick Fresnel.
// The returned BRDF includes N.L. Compress peaks for the LDR renderer.
vec3 reflection(vec3 n,vec3 v,vec3 l,float r,vec3 f0) {
	float nl=max(dot(n,l),0.0);
	float nv=max(dot(n,v),0.035);
	vec3 h=normalize(l+v);
	float nh=max(dot(n,h),0.0);
	float vh=clamp(dot(v,h),0.0,1.0);
	float a2=r*r*r*r;
	float d=1.0+(a2-1.0)*nh*nh;
	float k=(r+1.0)*(r+1.0)*0.125;
	float g=nl/(mix(nv,1.0,k)*mix(nl,1.0,k));
	vec3 f=mix(f0,vec3(1.),pow(1.0-vh,5.0));
	vec3 spec=f*(a2*g/(4.0*PI*d*d));
	return spec/(1.0+spec*2.7);
}

void light() {
	float facing=clamp(dot(shape,VIEW),0.0,1.0);
	float diffuse=dot(shape,LIGHT);
	vec3 chroma=LIGHT_COLOR/max(0.001,max(LIGHT_COLOR.r,max(LIGHT_COLOR.g,LIGHT_COLOR.b)));
	float width=mix(0.095,0.245,softness)+min(0.2,0.65*fwidth(diffuse));
	vec3 illumination=mix(vec3(1.),chroma,0.57)*mix(0.68,1.0,ATTENUATION);
	if(dot(LIGHT,VIEW)>0.0) {
		float low=smoothstep(-0.09-width,-0.09+width,diffuse);
		float key=smoothstep(0.52-width,0.52+width,diffuse);
		vec3 shade=mix(vec3(0.61,0.64,0.75),vec3(0.85,0.66,0.64),softness);
		vec3 mid=mix(vec3(0.84,0.84,0.94),vec3(0.98,0.88,0.86),softness);
		vec3 tone=mix(mix(shade,mid,low),vec3(1.056,1.044,1.033),key);
		float relief=dot(NORMAL-shape,LIGHT)*0.42;
		float edge=mix(0.85,1.0,smoothstep(0.02,0.35,facing));
		DIFFUSE_LIGHT+=illumination*(tone+relief)*edge*(1.0-0.42*metal);
		vec3 f0=mix(vec3(0.045-0.015*softness),ALBEDO,metal);
		vec3 spec=reflection(NORMAL,VIEW,LIGHT,ROUGHNESS,f0);
		float fuzz=velvet*pow(1.0-facing,2.0);
		vec3 bounce=vec3(0.031,0.017,0.016)*softness*(1.0-smoothstep(-0.96,-0.24,shape.y));
		SPECULAR_LIGHT+=illumination*(spec*mix(1.32,1.8,metal)+bounce+fuzz);
	}else{
		float rim=smoothstep(0.05,0.47,diffuse)*(1.0-smoothstep(0.07,0.48,facing));
		SPECULAR_LIGHT+=illumination*mix(vec3(0.094,0.113,0.14),vec3(0.158,0.11,0.077),softness)*rim;
	}
}
