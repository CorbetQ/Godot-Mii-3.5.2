shader_type canvas_item;
render_mode unshaded;
uniform vec2 extent;
uniform bool dark;
uniform float glow;
void fragment() {
	vec2 pos=(UV-0.5)*extent;
	float radius = min(28.0,extent.y*0.09);
	vec2 d=abs(pos)-0.5*extent+radius;
	float alpha=1.0-smoothstep(radius-1.0,radius,length(max(d,vec2(0.0))));
	float light=1.0-smoothstep(0.08,0.72,length(UV-vec2(0.5,0.46)));
	vec3 sky=mix(vec3(0.78,0.90,1.0),vec3(0.99,0.94,0.85),smoothstep(0.18,0.99,UV.y));
	if (dark) sky=mix(vec3(0.09,0.16,0.30),vec3(0.22,0.22,0.37),UV.y);
	vec3 ink=mix(sky,dark ? vec3(0.19,0.38,0.53) : vec3(1.0),light*0.98);
	float dot_grid=length(mod(pos,vec2(16.0))-vec2(8.0));
	ink+=vec3(0.16)*(1.0-smoothstep(1.0,1.85,dot_grid))*(1.0-light);
	ink+=vec3(0.29,0.21,0.12)*glow*light;
	COLOR=vec4(ink,alpha);
}
