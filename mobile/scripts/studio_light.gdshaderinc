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
	if(console_style==1) return k<0.03 ? vec3(0.63,0.53,0.56) : vec3(1.05,1.,0.975);
	if(console_style==2) return k<-.17 ? vec3(.49,.43,.70) :
		(k<.29 ? vec3(.78,.66,.82) : (k<.83 ? vec3(1.,.96,.98) : vec3(1.13,1.08,1.04)));
	if(console_style==3) return vec3(k<0.08 ? .54 : 1.14);
	if(console_style==4) {
		// One hard normal per triangle. A soft ambient term keeps the
		// unlit side readable without adding another light or specular.
		float level=floor(clamp(.21+.82*k,.0,1.)*12.+.5)/12.;
		return mix(vec3(.43,.48,.64),vec3(1.29,1.22,1.13),level);
	}
	if(console_style==8) return vec3(k<-.16 ? .42 : (k<.32 ? .76 : 1.22));
	float rim=pow(1.-clamp(n.z,0.,1.),3.);
	if(console_style==9) return lamp*mix(vec3(.68,.72,.77),vec3(1.09,1.08,1.07),smoothstep(-.68,.74,k))+vec3(.12,.15,.17)*rim;
	if(console_style==5) return lamp*mix(vec3(0.65,0.52,0.44),vec3(1.11,1.065,1.02),smoothstep(-0.54,0.81,k));
	if(console_style==6) return lamp*mix(vec3(.63,.67,.71),vec3(1.065),.74*smoothstep(-.31,.64,k)+.26*smoothstep(.03,.13,k));
	return lamp*mix(vec3(0.56,0.47,0.53),vec3(1.095,1.04,1.0),smoothstep(-0.62,0.8,k))+vec3(.18,.13,.11)*rim;
}
