shader_type canvas_item;
uniform vec4 tint : source_color;
uniform int mode;
void fragment() {
	vec4 p=texture(TEXTURE,UV);
	vec3 rgb = mode==1 ? mix(tint.rgb*p.g,vec3(1.),p.b) : mix(tint.rgb*p.r,vec3(1.),p.g);
	COLOR=vec4(rgb,p.a);
}
