shader_type canvas_item;
uniform vec4 tint : source_color;
void fragment() {
	vec3 mask=texture(TEXTURE,UV).rgb;
	COLOR=vec4(tint.rgb,tint.a*max(mask.r,max(mask.g,mask.b)));
}
