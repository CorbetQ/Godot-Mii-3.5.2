#include "profile.gdshaderinc"
varying flat int tier;

// The camera can orbit the island. Identify the two directional lights in
// world space, not by whether they happen to be facing the camera this frame.
bool is_key(vec3 incident_dir,mat4 camera_basis) {
	return (mat3(camera_basis)*incident_dir).z>0.;
}

// Godot supplies the incident colour multiplied by energy and PI. Preserve
// its magnitude as well as its hue in the stylised lighting ramps.
vec3 studio_lamp(vec3 lamp_rgb,float lamp_saturation) {
	float lamp_flux=max(lamp_rgb.r,max(lamp_rgb.g,lamp_rgb.b));
	vec3 lamp_chroma=lamp_rgb/max(lamp_flux,0.0001);
	return sqrt(clamp(lamp_flux/PI,0.,1.4))*mix(vec3(1.),lamp_chroma,lamp_saturation);
}

// A single diffuse key on N64. The three portrait studios instead use
// distinct wrap angles and highlights, independent of the scene's key pose.
vec3 studio_normal(vec3 n,vec3 p) {
	if(console_style!=4) return n;
	vec3 face=cross(dFdx(p),dFdy(p));
	if(dot(face,face)<1e-14) return n;
	return normalize(face)*(dot(face,n)<0. ? -1. : 1.);
}
vec3 console_diffuse(vec3 n,vec3 l,vec3 lamp) {
	float k=dot(n,l);
	// Keep a stable ink/shadow edge even in animated sets.
	if(console_style==1) return k<0.03 ? vec3(0.73,0.61,0.61) : vec3(1.05,1.,0.975);
	if(console_style==2) return k<-.17 ? vec3(.56,.49,.67) :
		(k<.29 ? vec3(.78,.69,.79) : (k<.83 ? vec3(1.,.96,.98) : vec3(1.13,1.08,1.04)));
	if(console_style==3) return vec3(k<0.01 ? .62 : 1.07);
	if(console_style==4) {
		// One hard normal per triangle. A soft ambient term keeps the
		// unlit side readable without adding another light or specular.
		float level=clamp(.24+.78*k,.0,1.);
		return mix(vec3(.48,.49,.63),vec3(1.29,1.22,1.13),level);
	}
	if(console_style==8) return vec3(k<-.16 ? .42 : (k<.32 ? .76 : 1.22));
	if(console_style==9) return lamp*mix(vec3(.64,.67,.72),vec3(1.13,1.11,1.08),smoothstep(-.68,.74,k));
	if(console_style==5) return lamp*mix(vec3(0.61,0.51,0.47),vec3(1.11,1.065,1.02),smoothstep(-0.54,0.81,k));
	if(console_style==6) return lamp*mix(vec3(0.62,0.65,0.7),vec3(1.08),smoothstep(-0.3,0.72,k));
	return lamp*mix(vec3(0.56,0.47,0.53),vec3(1.095,1.04,1.0),smoothstep(-0.62,0.8,k));
}
