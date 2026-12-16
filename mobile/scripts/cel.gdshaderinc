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

#include "studio_light.gdshaderinc"
void light() {
	if(console_style>0) {
		if(is_key(LIGHT,INV_VIEW_MATRIX)){
			DIFFUSE_LIGHT=console_diffuse(shape,LIGHT,studio_lamp(LIGHT_COLOR,0.32));
			if(console_style==7){
				float edge=1.0-clamp(dot(shape,VIEW),0.,1.);
				SPECULAR_LIGHT+=vec3(0.11,0.093,0.065)*edge*edge;
			}
		}
	}else if(tier==0) {
		DIFFUSE_LIGHT=studio_lamp(LIGHT_COLOR,0.42);
	}else if(tier==1) {
		float nl=dot(shape,LIGHT);
		vec3 hue=studio_lamp(LIGHT_COLOR,0.53);
		if(is_key(LIGHT,INV_VIEW_MATRIX)) {
			float key=smoothstep(-0.45,0.84,nl);
			vec3 shade=mix(vec3(0.65,0.65,0.76),vec3(0.88,0.72,0.68),softness);
			DIFFUSE_LIGHT+=hue*mix(shade,vec3(1.035,1.022,1.),key)*mix(0.76,1.,ATTENUATION);
			float glint=max(0.,dot(shape,normalize(VIEW+LIGHT)));
			SPECULAR_LIGHT+=hue*(0.012+0.12*metal)*pow(glint,12.);
		}else{
			float rim=1.-clamp(dot(shape,VIEW),0.,1.);
			SPECULAR_LIGHT+=hue*0.095*rim*rim*max(0.,nl);
		}
	}else{
		float facing=clamp(dot(shape,VIEW),0.0,1.0);
		float diffuse=dot(shape,LIGHT);
		vec3 lamp=studio_lamp(LIGHT_COLOR,0.55);
		float width=mix(0.095,0.245,softness)+min(0.2,0.65*fwidth(diffuse));
		vec3 illumination=lamp*mix(0.57,1.0,ATTENUATION);
		if(is_key(LIGHT,INV_VIEW_MATRIX)) {
			float low=smoothstep(-0.09-width,-0.09+width,diffuse);
			float key=smoothstep(0.52-width,0.52+width,diffuse);
			vec3 shade=mix(vec3(0.61,0.64,0.75),vec3(0.85,0.66,0.64),softness);
			vec3 mid=mix(vec3(0.84,0.84,0.94),vec3(0.98,0.88,0.86),softness);
			vec3 tone=mix(mix(shade,mid,low),vec3(1.056,1.044,1.033),key);
			// Broad lights keep the face soft. Cloth keeps a more defined break.
			float wrap=smoothstep(-0.68,0.88,diffuse);
			vec3 portrait=mix(vec3(0.79,0.58,0.55),vec3(1.075,1.057,1.036),wrap);
			tone=mix(tone,portrait,0.91*softness);
			float relief=dot(NORMAL-shape,LIGHT)*0.36;
			float edge=mix(0.85,1.0,smoothstep(0.02,0.35,facing));
			DIFFUSE_LIGHT+=illumination*(tone+relief)*edge*(1.0-0.42*metal);
			vec3 f0=mix(vec3(0.045-0.015*softness),ALBEDO,metal);
			vec3 spec=reflection(NORMAL,VIEW,LIGHT,ROUGHNESS,f0);
			float fuzz=velvet*pow(1.0-facing,2.0);
			vec3 bounce=vec3(0.031,0.017,0.016)*softness*(1.0-smoothstep(-0.96,-0.24,shape.y));
			float softbox=pow(max(0.,dot(shape,normalize(VIEW+LIGHT))),13.0);
			SPECULAR_LIGHT+=illumination*(spec*mix(1.34,1.8,metal)+bounce+fuzz+softbox*softness*0.033);
		}else{
			float rim=smoothstep(0.01,0.69,diffuse)*pow(1.0-facing,1.55);
			vec3 light=studio_lamp(LIGHT_COLOR,0.86);
			SPECULAR_LIGHT+=light*rim*(vec3(0.26+velvet)+0.15*ALBEDO);
			SPECULAR_LIGHT+=light*(0.012+0.030*ALBEDO)*max(0.,diffuse);
		}
	}
}
