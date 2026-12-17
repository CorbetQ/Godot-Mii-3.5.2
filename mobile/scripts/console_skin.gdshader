shader_type canvas_item;
render_mode unshaded;
global uniform int console_style;
uniform int role;
uniform bool night;
uniform vec2 extent;
varying vec2 point;

void vertex() { point=VERTEX; }

// The pattern stays in local coordinates during scrolling and transitions.
float pattern(vec2 uv,vec2 p,int id) {
	if(id==1) {
		vec2 q=mod(floor(p/2.),16.);
		return step(14.,q.x)*step(14.,q.y)-.35*step(15.,q.y);
	}
	if(id==2) {
		vec2 q=abs(mod(p,44.)-22.);
		return step(q.x+q.y,5.)+.3*step(mod(p.y+p.x,44.),3.);
	}
	if(id==3) return mod(floor(p.x/2.)+floor(p.y/2.),2.);
	if(id==4) {
		vec2 v=p/vec2(65.,51.);
		v.x+=v.y*.43;
		vec2 q=fract(v);
		return .56*step(q.x,q.y)+.44*mod(floor(v.x)+floor(v.y),2.);
	}
	if(id==5) {
		float r=length((uv-vec2(.5,.53))*vec2(1.,1.32));
		vec2 q=(uv-.5)*vec2(23.,31.)/max(.48,uv.y+.2);
		return .53*cos(r*7.)-.75*(1.-smoothstep(.18,.32,length(fract(q)-.5)));
	}
	if(id==6) {
		vec2 d=uv-.5;
		vec2 q=(p-.5*extent)*(1.+.32*dot(d,d))/36.;
		return mod(floor(q.x)+floor(q.y),2.);
	}
	return .6*cos(uv.y*5.)+.4*smoothstep(.91,1.,cos((p.x+p.y)*.07));
}

void fragment() {
	vec2 uv=clamp(point/extent,vec2(0.),vec2(1.));
	vec3 c=COLOR.rgb;
	int id=console_style;
	// Glyphs are drawn with an atlas, the background with the white texel.
	if(TEXTURE_PIXEL_SIZE.x>.99 && COLOR.a>.8) {
		float light=dot(c,vec3(.25,.65,.1));
		float bevel=min(min(point.x,point.y),min(extent.x-point.x,extent.y-point.y));
		if(id==8) {
			if(role>=4) {
				// Horizon, rays and depth lines in logical pixels.
				float z=(uv.y-.67)/.33;
				float centre=role==5 ? .725 : .5;
				float x=point.x-extent.x*centre;
				float v=0.;
				if(z>0.) {
					float spacing=11.+z*46.;
					float ray=abs(mod(x+spacing*.5,spacing)-spacing*.5);
					float row=fract(log(1.+z*5.)*4.3);
					if(ray<.74 || row<.18/(1.+z*5.)) v=.333;
					if(role==5 && (abs(abs(x)-spacing*2.)<.98 || abs(z-.45)<.014)) v=.667;
				} else {
					vec2 star=floor(point/26.);
					vec2 seed=fract(sin(vec2(dot(star,vec2(71.,81.)),dot(star,vec2(24.,37.))))*173.7);
					vec2 pixel=abs(mod(point,26.)-seed*26.);
					if(max(pixel.x,pixel.y)<.94) v=.667;
					if(seed.x>.84 && min(pixel.x,pixel.y)<.8 && max(pixel.x,pixel.y)<3.) v=.667;
				}
				if(z<0. && z>-.5) {
					float hill=abs(z+.18+.038*sin(.17*x)+.089*sin(.042*x));
					if(hill<.019 && mod(floor(point.x/2.),3.)!=.0) v=.667;
					else if(z>-.13 && mod(floor(point.x/2.)+floor(point.y/2.),4.)==.0) v=.333;
				}
				if(abs(z)<.012) v=.667;
				if(role==5 && point.x<196. && z<0. && abs(point.y-extent.y*.5)<122.) v=0.;
				c=vec3(v,0.,0.);
			} else if(role==1 || role==3) {
				float gap=role==1 ? extent.y-point.y : point.y;
				if(gap<2. || (gap<6. && gap>4. && uv.x>.1 && uv.x<.9)) c=vec3(.667,0.,0.);
				else c=vec3(0.);
			} else if(role==2 && bevel<1. && light<.22) c=vec3(.667,0.,0.);
		} else if(id==9) {
			if(role==1 || role==3) {
				if((role==1 ? extent.y-point.y : point.y)<1.25 && point.x>16. && point.x<extent.x-16.)
					c=night ? vec3(.79) : vec3(.27);
			}
		} else if(role==0 || role>=4) {
			float v=pattern(uv,point,id);
			float amount=(role==0 ? .054 : .115)*(night ? .62 : 1.);
			if(id==6) amount*=1.33;
			if(id==7) c+=vec3(.04,.015,.07)*smoothstep(.32,.93,uv.y);
			c+=amount*(v-.38);
			if(role==4 && id==4) c+=vec3(.105,.09,.05)*(1.-uv.y);
			if(role==5) {
				float glow=length((uv-vec2(.78,.45))*vec2(1.34,.93));
				vec3 tint=id==6 ? vec3(.16,.96,.93) : vec3(.82,1.,.28);
				c=mix(c,tint,(1.-smoothstep(.07,.55,glow))*(night ? .53 : .83));
				float shadow=length((uv-vec2(.725,.95))*vec2(1.,6.));
				c*=1.-.38*(1.-smoothstep(.02,.21,shadow));
			}
		} else if(role==1) {
			float a=id==2 ? 0.35 : pattern(uv,point,id);
			c+=.07*(a-.35);
			if(id<=4) {
				if(id==1 && abs(point.y-extent.y+7.)<1.6) c=vec3(.38,.7,1.);
				else if(id==2) c+=vec3(.16,.095,.15)*(1.-floor(uv.y*5.)/5.);
				else if(id==3 && point.y>extent.y-10.) c=vec3(.21+.41*a);
				else c+=.045*step(uv.y,.46);
				if(point.y>extent.y-4.) c=id==4 ? vec3(1.,.78,.09) : c*.52;
			} else {
				if(id==5) c+=vec3(.06,.085,.092)*exp(-25.*uv.y);
				if(id==7) c+=vec3(.11,.12,.02)*(1.-uv.y);
				c+=.094*(1.-smoothstep(.39,.5,uv.y))-.038*uv.y;
				if(point.y>extent.y-3.) c=mix(c,vec3(.69,1.,.89),.55);
			}
		} else {
			if(id<=4) {
				float rim=(id==4 ? 5. : 3.);
				if(bevel<=rim && bevel>=1.9) {
					if(point.y>extent.y-rim || point.x>extent.x-rim) c*=.81;
					else c+=.16;
				}
				if(id==1 && bevel>3. && bevel<5. && extent.y>50.) c=mix(c,vec3(.38,.69,1.),.74);
				if(id==2 && role==2) c+=.038*step(uv.y,.39)-.022*floor(uv.y*4.);
				if(id==3 && bevel>3. && bevel<7.) c=mix(c,vec3(.14),.43*pattern(uv,point,id));
				if(id==4) c+=.085*(.5-uv.y)-.052*step(1.33,uv.x+uv.y)+.035*step(uv.x+uv.y,.53);
			} else {
				float glass=(1.-smoothstep(.36,.54,uv.y));
				c+=vec3(.036,.04,.044)*glass;
				if(id==5) c+=.061*glass-.062*smoothstep(.4,.96,uv.y);
				if(id==6 && extent.y>53.) c+=vec3(.03,.053,.036)*(pattern(uv,point,id)-.5);
				if(id==7) c+=vec3(.063,.066,.005)*glass-.032*uv.y;
				c-=vec3(.083,.057,.048)*uv.y*(light>.56 ? 1. : .45);
				c+=.11*(1.-smoothstep(1.,4.,abs(bevel-3.)))*(1.-2.*uv.y);
			}
			if(role==3) {
				c+=.037*pattern(uv,point,id);
				if(point.y<2.) c*=.72;
			}
		}
	}
	COLOR.rgb=clamp(c,0.,1.);
}
