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
