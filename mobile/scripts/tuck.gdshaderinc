uniform bool tucked=false;
vec3 under_hat(vec3 p) {
	if(tucked) {
		float t=smoothstep(42.0,54.0,p.y);
		p.xz*=mix(1.0,min(1.0,25.0/max(length(p.xz),0.1)),t);
		p.y=min(p.y,52.0);
	}
	return p;
}
