shader_type spatial;
render_mode unshaded;
uniform sampler2D portrait : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 coral : source_color = vec3(0.94,0.12,0.24);
uniform float sweep = -1.0;
varying vec3 local;
void vertex() {
	// Project each face grid onto a rounded box. UVs stay planar on the print.
	vec3 half_size = vec3(0.76,0.72,0.69);
	vec3 p = VERTEX * (half_size * 2.0);
	vec3 edge = half_size - vec3(0.095);
	vec3 n = clamp(p,-edge,edge);
	NORMAL = normalize(p-n);
	VERTEX = n + NORMAL*0.095;
	local = VERTEX;
}
float panel(vec2 p,float width,float r) {
	vec2 d=abs(p)-vec2(width-r);
	return 1.0-smoothstep(r-0.007,r+0.006,length(max(d,vec2(0.0))));
}
void fragment() {
	vec3 base = coral;
	float paper=0.0;
	if (local.z>0.62) {
		vec2 p=local.xy;
		float rim=panel(p,0.616,0.108);
		base=mix(base,vec3(1.0,0.97,0.925),rim);
		paper=panel(p,0.532,0.064);
		vec2 coord=p*vec2(0.94,-0.94)+0.5;
		vec3 tex=texture(portrait,coord).rgb;
		tex+=vec3(0.17,0.28,0.29)*(1.0-smoothstep(0.0,0.045,abs(p.y-sweep)));
		base=mix(base,tex,paper);
	} else if (abs(local.x)>0.735) {
		vec2 p=local.zy;
		float stripe=1.0-smoothstep(0.15,0.16,abs(p.x));
		base=mix(base,vec3(1.0,0.5,0.21),stripe);
	}
	float key=0.62+0.46*max(0.0,dot(NORMAL,normalize(vec3(-0.45,0.65,0.78))));
	ALBEDO=base*mix(key,1.0,paper)+vec3(0.22)*pow(max(0.0,dot(NORMAL,normalize(vec3(-0.28,0.72,0.55)))),20.0);
}
