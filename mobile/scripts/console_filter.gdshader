shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D frame : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D palette : filter_nearest, repeat_disable;
uniform int style;
uniform float columns;
uniform bool controls;
// QR modules and photo input must retain their exact pixel spacing.
uniform vec4 untouched=vec4(-1.0);

float value(vec3 rgb) {
	return dot(rgb,vec3(.265,.64,.095));
}
vec3 console_color(vec3 rgb,vec2 cell) {
	if(style==8) {
		// Red-only pixels from a nested stage are already quantized.
		float brightness=rgb.r;
		if(rgb.b+rgb.g>.001) {
			brightness=.78*value(rgb)+.22*max(max(rgb.r,rgb.b),rgb.g);
			vec2 bit=mod(cell,2.);
			float threshold=(2.*abs(bit.x-bit.y)+bit.y-1.5)/4.;
			if(!controls) brightness+=threshold*.24;
		}
		return vec3(floor(clamp(brightness,0.,1.)*3.+.5)/3.,0.,0.);
	}
	if(style==9) return clamp(mix(vec3(value(rgb)),rgb,1.025)*.985+.012,0.,1.);
	// Ordered thresholds are applied once on the actor layer. A second
	// dither on the text or the finished frame would damage fine strokes.
	vec2 bit=mod(cell,2.);
	float grain=controls ? 0. : (2.*abs(bit.x-bit.y)+bit.y-1.5)/4.;
	if(style==3) {
		float y=value(rgb)+grain*.19;
		return (y<0.205 ? vec3(15,56,15) : (y<0.506 ? vec3(48,98,48) :
			(y<0.735 ? vec3(139,172,15) : vec3(188,211,60))))/255.;
	}
	if(style==1 || style==2) {
		if(style==2) rgb+=grain*vec3(.026,.023,.028);
		vec3 sample5=floor(clamp(rgb,0.,1.)*31.+0.5);
		return textureLod(palette,(vec2(sample5.x+32.*sample5.y,sample5.z)+0.5)/vec2(1024,32),0.).rgb;
	}
	if(style==4) {
		// RDP magic square. The threshold is fixed in framebuffer space.
		const float magic[16]=float[16](0.,6.,1.,7.,4.,2.,5.,3.,3.,5.,2.,4.,7.,1.,6.,0.);
		ivec2 d=ivec2(mod(cell,4.));
		float threshold=(magic[d.y*4+d.x]+.5)/8.;
		return floor(clamp(rgb,0.,1.)*31.+threshold)/31.;
	}
	if(style==5) return clamp((rgb-0.5)*1.055+vec3(0.524,0.508,0.483),0.,1.);
	if(style==6) return floor(clamp(rgb*vec3(1.035,1.,0.972),0.,1.)*vec3(31.,63.,31.)+0.5)/vec3(31.,63.,31.);
	return mix(vec3(value(rgb)),rgb,1.08);
}
void fragment() {
	vec2 resolution=1./SCREEN_PIXEL_SIZE;
	float pitch=max(1.,min(resolution.x,resolution.y)/columns);
	vec2 cell=floor(SCREEN_UV*resolution/pitch);
	vec2 delta=pitch*SCREEN_PIXEL_SIZE;
	vec2 st=(cell+0.5)*delta;
	vec4 source=textureLod(frame,st,0.);
	vec3 rgb=source.rgb/max(source.a,0.001);
	if(!controls && (style<=3 || style==8)){
		// Stroke outside the silhouette. The transparent backing of a Stage
		// keeps the outline exactly one sprite pixel wide, even over scenery.
		vec4 a=textureLod(frame,st+vec2(delta.x,0.),0.);
		vec4 b=textureLod(frame,st-vec2(delta.x,0.),0.);
		vec4 c=textureLod(frame,st+vec2(0.,delta.y),0.);
		vec4 d=textureLod(frame,st-vec2(0.,delta.y),0.);
		vec3 ink=style==2 ? vec3(.12,.06,.22) : vec3(0.);
		if(style==8) ink=vec3(.667,0.,0.);
		float near_alpha=max(max(a.a,b.a),max(c.a,d.a));
		if(source.a<.5 && near_alpha>=.5) {
			source.a=1.;
			rgb=ink;
		} else {
			source.a=step(.5,source.a);
			// Deepen only the darker side of a material break, never both.
			float contrast=max(max(value(a.rgb),value(b.rgb)),max(value(c.rgb),value(d.rgb)))-value(rgb);
			if(style==8) rgb=mix(rgb,vec3(1.,0.,0.),step(.42,contrast)*.34);
			else {
				float cut=style==2 ? .40 : .34;
				rgb=mix(rgb,ink,step(cut,contrast)*(style==2 ? .56 : .83));
			}
			if(style==1 && value(rgb)<.16) rgb=ink;
		}
	}
	COLOR=vec4(console_color(rgb,cell)*source.a,source.a);
	if(all(greaterThanEqual(SCREEN_UV,untouched.xy)) && all(lessThanEqual(SCREEN_UV,untouched.zw))){
		COLOR=textureLod(frame,SCREEN_UV,0.);
	}
}
