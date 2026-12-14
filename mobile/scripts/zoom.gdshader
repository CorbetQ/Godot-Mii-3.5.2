shader_type canvas_item;
// Sample the rendered plaza only. Keep the HUD and the selected face sharp.
uniform float velocity = 0.0;
uniform vec2 focus = vec2(0.5);
uniform vec2 pan = vec2(0.0);
void fragment(){
	vec2 r = UV-focus;
	vec2 stride_uv = (r*velocity + pan)*smoothstep(0.065,0.36,length(r));
	vec4 sum = texture(TEXTURE,UV)*5.0;
	for(int i=1;i<=4;i++){
		vec2 shift = stride_uv*(float(i)*0.125);
		sum += (texture(TEXTURE,clamp(UV-shift,vec2(0.0),vec2(1.0)))+
			texture(TEXTURE,clamp(UV+shift,vec2(0.0),vec2(1.0))))*(5.0-float(i));
	}
	COLOR=sum/25.0;
}
