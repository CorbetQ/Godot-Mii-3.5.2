shader_type canvas_item;
render_mode unshaded;
global uniform int console_style;
uniform vec2 extent;
uniform int index;
varying vec2 point;

void vertex() { point=VERTEX; }

void fragment() {
	vec2 uv=point/extent;
	vec2 d=abs(uv-.5);
	vec2 edge=min(point,extent-point);
	float rim=min(edge.x,edge.y);
	if(console_style<=4) {
		// Inset menu plates. Each uses the same palette as its backdrop.
		vec3 base=COLOR.rgb;
		bool dark=base.g<.5;
		vec3 ink=dark ? vec3(.75,.89,1.) : vec3(.05,.085,.2);
		float cut=max(edge.x,edge.y);
		float checker=mod(floor(point.x/2.)+floor(point.y/2.),2.);
		if(console_style==1) {
			if(rim<2. || (rim<6. && cut<6.)) base=ink;
			else if(rim<5.) base=vec3(.36,.67,1.);
			else if(rim<7.) base=ink;
			else if(cut<13. && rim>9.) base=ink;
		} else if(console_style==2) {
			if(rim<2. || (rim<5. && cut<5.)) base=ink;
			else if(rim<6.) base=(point.y>extent.y-6. || point.x>extent.x-6.) ? vec3(.45,.35,.72) : vec3(.92,.86,1.);
			else if(rim<8.) base=vec3(.66,.62,.92);
			else if(uv.y>.66) base-=vec3(.073,.09,.014);
			else if(uv.y<.21 && d.x>.35) base-=vec3(.10,.1,.02)*checker;
		} else if(console_style==3) {
			if(rim<2. || (rim<7. && cut<7.)) base=ink;
			else if(rim<6.) base=mix(ink,base,checker);
			else if(uv.y>.66) base=dark ? vec3(.32) : vec3(.68);
		} else {
			base+=.066*(1.-uv.y);
			if(rim<2.) base=ink;
			else if(rim<6.) base=point.y>extent.y-6. || point.x>extent.x-6. ? vec3(.25,.36,.78) : vec3(.74,.87,1.);
			else if(uv.x+uv.y<.39 || uv.x+uv.y>1.61) base-=vec3(.12,.084,.016);
			if(cut<15. && rim>6.) base=vec3(1.,.75,.10);
		}
		COLOR.rgb=base;
	} else if(console_style==8) {
		// Red corner brackets and a receding second frame.
		float line=step(rim,1.)*.667;
		if(max(edge.x,edge.y)<13. && rim<3.) line=1.;
		if(abs(rim-6.)<.6 && max(edge.x,edge.y)<25.) line=.333;
		if(uv.y>.91 && d.x<.19 && mod(point.x+point.y,6.)<3.) line=.667;
		COLOR.rgb=vec3(line,0.,0.);
	} else {
		// Six cover motifs. Leave the centre quiet around the glyph.
		float m=0.;
		if(index==0) m=step(.62,fract(length(uv-vec2(.12,.05))*5.));
		if(index==1) m=step(.56,fract((uv.x+uv.y)*3.));
		if(index==2) m=step(.61,fract(atan(uv.y-.499,uv.x-.499)*2.5));
		if(index==3) m=step(.45,fract((uv.y+.07*sin(uv.x*9.))*6.));
		if(index==4) m=mod(floor(uv.x*7.)+floor(uv.y*7.),2.);
		if(index==5) m=step(.6,fract((d.x+d.y)*6.));
		vec3 base=COLOR.rgb*(.82+.19*(1.-uv.y));
		COLOR.rgb=mix(base,vec3(1.),.20*smoothstep(.22,.72,length(d))*(m+.45));
	}
}
