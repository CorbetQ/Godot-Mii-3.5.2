shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix;
void vertex(){
	VERTEX=vec3(VERTEX.x*1.28,0.036,VERTEX.y*0.74);
}
void fragment(){
	ALBEDO=vec3(0.17,0.1,0.3);
	ALPHA=0.38*(1.0-smoothstep(0.08,0.49,length(UV-0.5)));
}
