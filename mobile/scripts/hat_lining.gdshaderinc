// Object -> fitted hat. y = 0 at the inner band, y = 1 at the crown.
// Keep this profile in sync with the static GLB export.
uniform bool fitted_hat=false;
uniform float lining_radius=0.938;
uniform mat4 to_lining;
uniform mat4 from_lining;
varying float brim_distance;
vec3 dress_head(vec3 point,bool is_hair,out float distance_to_brim) {
	distance_to_brim=-1.0;
	if (!fitted_hat) return point;
	vec3 q=(to_lining*vec4(point,1.)).xyz;
	// Extend the cut edge of the nape into the lining of a raised cap.
	if (is_hair) q.y+=0.20*smoothstep(-0.56,-0.10,q.y)*smoothstep(0.20,0.81,-q.z);
	distance_to_brim=q.y;
	float t=smoothstep(-0.25,-0.025,q.y);
	q.y=min(q.y,0.82);
	float r=lining_radius-0.60*pow(max(q.y,0.),2.0);
	q.xz*=mix(1.,min(1.,r/max(length(q.xz),0.001)),t);
	return (from_lining*vec4(q,1.)).xyz;
}
float brim_light(float height) {
	return 1.0-0.37*smoothstep(-0.22,0.014,height);
}
