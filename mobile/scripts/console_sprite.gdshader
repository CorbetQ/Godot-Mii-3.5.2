shader_type canvas_item;
render_mode unshaded;
global uniform int console_style;
uniform vec2 cells;
varying vec4 tint;
void vertex() { tint=COLOR; }
void fragment() {
	vec2 uv=(floor(UV*cells)+.5)/cells;
	vec4 pixel=textureLod(TEXTURE,uv,0.)*tint;
	if(console_style<=3 || console_style==8) pixel.a=step(.49,pixel.a)*tint.a;
	if(console_style==4) pixel.rgb=floor(pixel.rgb*31.+.5)/31.;
	if(console_style==5) pixel.rgb*=vec3(1.06,1.03,1.);
	if(console_style==6) pixel.rgb=floor(pixel.rgb*63.+.5)/63.;
	if(console_style==7) pixel.rgb*=1.08-.15*UV.y;
	if(console_style==9) pixel=texture(TEXTURE,UV)*tint;
	COLOR=pixel;
}
