shader_type canvas_item;
render_mode unshaded;
global uniform int console_style;
uniform vec2 extent;
uniform vec4 top_tint : source_color;
uniform vec4 bottom_tint : source_color;
uniform vec4 stroke : source_color;
uniform float curvature;
uniform float line_width;
uniform int backdrop;
uniform bool night;
void fragment() {
	vec2 p=UV*extent;
	vec2 d=abs(p-extent*0.5)-extent*0.5+curvature;
	float edge=curvature-length(max(d,vec2(0)))-min(0.,max(d.x,d.y));
	vec4 body=mix(top_tint,bottom_tint,UV.y);
	if(backdrop==8) {
		vec2 floor_uv=vec2(UV.x-.5,(UV.y-.57)*1.58);
		float ring=length(floor_uv);
		float arc=abs(fract(ring*6.5+.2)-.5);
		body.rgb=mix(vec3(.99,1.,1.),vec3(.69,.86,.86),smoothstep(.2,1.3,ring));
		body.rgb-=vec3(.047,.036,.035)*(1.-smoothstep(.008,.025,arc));
		vec2 uv=(UV-vec2(.5,.4))/max(.40,UV.y+.21);
		float dot_r=length(fract(uv*vec2(23.,31.))-.5);
		body.rgb-=vec3(.082,.043,.039)*(1.-smoothstep(.21,.32,dot_r))*smoothstep(.28,.62,UV.y);
		body.rgb+=.06*smoothstep(.68,.92,UV.y);
		float shade=length(vec2(floor_uv.x,(UV.y-.785)*5.));
		body.rgb-=vec3(.20,.14,.14)*exp(-shade*shade*32.);
	} else if(backdrop==6) {
		vec2 uv=UV-0.5;
		vec2 q=(p-0.5*extent)*(1.+0.62*dot(uv,uv))/max(extent.x/10.5,26.);
		float tile=mod(floor(q.x)+floor(q.y),2.);
		vec2 sparkle=fract(q*0.43)-0.5;
		float glow=max(0.,1.-9.*(abs(sparkle.x)+abs(sparkle.y)));
		body.rgb+=vec3(.11,.055,.048)*tile+glow*0.21+vec3(.07,.04,.05)*(1.-smoothstep(.04,.44,dot(uv,uv)));
	} else if(backdrop==7) {
		body.rgb=mix(body.rgb,vec3(1.,1.,0.78),0.64*exp(-13.*pow(abs(UV.y-0.53),2.)));
	} else if(backdrop==5) {
		body.rgb+=vec3(.02,.028,.028)*cos(3.*(UV.x-.5));
	} else if(curvature>0.) {
		float gleam=1.-smoothstep(.40,.49,UV.y+.13*pow(abs(UV.x-.5),2.));
		body.rgb+=(console_style==7 ? .097 : .067)*gleam;
		body.rgb-=.057*smoothstep(.80,.99,UV.y);
		if(console_style==5) body.rgb-=.072*exp(-abs(edge-2.));
		body.rgb+=.09*exp(-abs(edge-3.0)*.62)*(1.-2.*UV.y);
	}
	if(night && backdrop!=0) body.rgb=body.rgb*vec3(.21,.29,.30)-vec3(.095,.092,.08);
	vec4 tone=mix(stroke,body,smoothstep(line_width-.5,line_width+.5,edge));
	COLOR=vec4(tone.rgb,tone.a*smoothstep(-.25,.55,edge));
}
