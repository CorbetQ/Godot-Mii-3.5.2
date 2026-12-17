shader_type canvas_item;
render_mode unshaded;
uniform vec2 grid;
uniform int style;

float puff(vec2 p) {
	// Three scallops and a flat base on the same pixel grid as the sprites.
	return max(p.y-2.,min(min(length(p-vec2(-7.,-1.))-4.,
		length(p-vec2(1.,-3.))-6.5),length(p-vec2(7.,0.))-4.5));
}

vec3 ridge(vec3 base,vec2 p,vec2 center,float width,vec3 sun,vec3 shade,vec3 ink) {
	vec2 d=p-center;
	d.x=abs(d.x);
	float edge=length(vec2(d.x,min(d.y,0.)))-width;
	if(edge>1.) return base;
	if(edge>0. && style!=4) return ink;
	float side=(p.x-center.x)/width;
	if(style==4){
		float face=floor(side*3.)/3.;
		return mix(sun,shade,.5+.51*face);
	}
	float gloss=length((p-center+width*vec2(.45,.37))*vec2(1.,.51));
	if(style==2) {
		float pearl=length((p-center+width*vec2(.36,.43))*vec2(1.,.51));
		if(pearl<.18*width) return vec3(.91,.99,1.);
		float check=mod(floor(p.x)+floor(p.y),2.);
		if(side>.31+check*.18) return shade;
		if(side<-.56 && edge<-1.) return mix(sun,vec3(1.),.26);
	}
	if(style==1 && edge< -2. && mod(floor(p.y*.35)+floor(p.x*.62),6.)==0. && mod(p.y,5.)<1.) return shade;
	return side>.58 || edge>-.7 ? shade : sun;
}

// Four LCD values, including halftone transitions aligned to the pixel grid.
vec3 grove(vec3 sky,vec2 p) {
	float n=floor((p.x+12.)/27.);
	vec2 local=vec2(mod(p.x+12.,27.)-13.,p.y+24.+mod(n*7.,13.));
	float edge=length(vec2(local.x,local.y*.76));
	float bit=mod(floor(p.x)+floor(p.y),2.);
	if(edge<14.) {
		float lit=length((local+vec2(4.,8.))*vec2(1.,.76));
		if(lit<3.) return vec3(.94);
		if(edge>12.5 || local.y>9.) return vec3(.085);
		if(local.y+local.x*.63>1.) return vec3(.09+.26*bit);
		return vec3(.64-.32*bit);
	}
	if(local.y>0. && abs(local.x)<4.) return vec3(local.x< -1. ? .62 : .1);
	return sky;
}

float noise_at(vec2 p) {
	vec2 f=fract(floor(p)*vec2(.113,.173));
	return fract((f.x+f.y)*dot(f,f.yx+19.31));
}

vec3 orchard(vec3 sky,vec2 p) {
	float mist=1.-smoothstep(-50.,-20.,p.y);
	float rock=-21.-6.*sin(p.x*.12)-4.*sin(p.x*.31);
	vec3 c=sky;
	if(p.y>rock) {
		c=mix(vec3(.50,.29,.135),vec3(.88,.71,.46),.42+.26*cos(floor(p.x/6.)*4.)+.32*noise_at(p*1.6));
		if(p.y<rock+4.) c=vec3(.46,.79,.19);
		c=mix(c,vec3(.74,.87,1.),.18+.36*mist);
	}
	float n=floor((p.x+4.)/29.);
	vec2 a=vec2(mod(p.x+4.,29.)-14.,p.y+19.+mod(n*5.,9.));
	vec2 v=a*vec2(.099,.062);
	float edge=max(max(abs(v.x),abs(v.y)),dot(abs(v),vec2(.713)));
	if(edge<1.) {
		float lit=clamp(.65-dot(v,vec2(.5,.4)),.0,1.);
		return mix(vec3(.015,.255,.14),vec3(.59,.93,.12),floor(lit*6.)/6.);
	}
	if(a.y>0. && abs(a.x)<2.6) c=a.x<0. ? vec3(.66,.38,.14) : vec3(.40,.21,.08);
	return c;
}

void fragment() {
	vec2 p=floor(UV*grid);
	vec2 uv=p/grid;
	bool lcd=style==3;
	bool smooth3d=style==4;
	vec3 ink=lcd ? vec3(.08) : (style==2 ? vec3(.12,.07,.29) : vec3(0.));
	vec3 sky=vec3(.48,.81,1.);
	if(style==2) sky=mix(vec3(.12,.49,.95),vec3(.55,.89,1.),floor(uv.y*8.)/8.);
	if(lcd) sky=vec3(.94);
	if(smooth3d) sky=mix(vec3(.12,.41,1.),vec3(.92,.99,1.),uv.y);
	vec3 col=sky;
	vec2 q=(p-grid*vec2(.12,.29));
	q.x=mod(q.x+32.,72.)-32.;
	q.y-=mod(floor((p.x-grid.x*.12+32.)/72.),2.)*9.;
	float cloud=min(puff(q),puff((q-vec2(33.,-10.))*1.59));
	if(cloud<1.) col=cloud>0. && !smooth3d ? (lcd ? vec3(.44) : (style==2 ? vec3(.32,.54,.88) : ink)) :
		(cloud> -1.35 ? (lcd ? vec3(.63) : vec3(.71,.91,1.)) : vec3(1.));
	// Distant mesas, then a darker, overlapping bank on the near side.
	float unit=grid.x/144.;
	vec2 r=(p-vec2(0.,grid.y*.93))/unit;
	vec3 mid=lcd ? vec3(.63) : (style==1 ? vec3(.36,.9,.19) : vec3(.38,.93,.84));
	vec3 low=lcd ? vec3(.32) : (style==1 ? vec3(0.,.56,.20) : vec3(.15,.55,.72));
	if(lcd) {
		// Lower and lighten the tree line behind the featured character.
		float opening=1.-smoothstep(8.,34.,abs(r.x-104.));
		col=grove(col,r-vec2(0.,32.*opening));
	}
	else if(smooth3d) col=orchard(col,r);
	else {
		if(style==2) {
			mid=vec3(.32,.85,1.);
			low=vec3(.20,.55,.88);
			r.y+=14.;
		}
		col=ridge(col,r,vec2(4.,-22.),15.,mid,low,ink);
		col=ridge(col,r,vec2(55.,-17.),18.,mid,low,ink);
		col=ridge(col,r,vec2(142.,-28.),18.,mid,low,ink);
		col=ridge(col,r,vec2(121.,-8.),11.,mid,low,ink);
		if(style==2) r.y-=14.;
	}
	vec3 grass=lcd ? vec3(.66) : vec3(.51,.91,.16);
	vec3 shadow=lcd ? vec3(.34) : vec3(.03,.54,.14);
	vec2 shrub=vec2(mod(r.x+5.,13.)-6.,r.y+mod(floor((r.x+5.)/13.),3.));
	if(lcd && abs(r.x-104.)<14.) shrub.y-=13.;
	if(!smooth3d) col=ridge(col,shrub,vec2(0.,0.),7.,grass,shadow,ink);
	float floor_y=p.y-floor(grid.y*.93);
	if(floor_y>=0.){
		float tile=mod(p.x,12.);
		col=grass;
		if(smooth3d) {
			float z=floor_y+9.;
			vec2 soil=vec2((p.x-grid.x*.72)*5./z,630./z);
			float grain=noise_at(soil);
			col=mix(vec3(.29,.60,.09),vec3(.56,.82,.16),grain);
			if(abs(soil.x)<12.+.8*grain) col=mix(vec3(.82,.64,.34),vec3(.99,.88,.55),grain);
		}else if(floor_y==0.) col=ink;
		else if(floor_y==1.) col=lcd ? vec3(1.) : vec3(.87,1.,.45);
		else if(floor_y>2.+mod(floor(tile*.5),2.)){
			col=shadow;
			if(floor_y>4.) {
				float spot=mod(tile+floor_y*3.,6.);
				if(style==2) spot=mod(tile*2.+3.*floor_y,11.);
				if(lcd) spot=mod(tile+floor_y,2.)*3.;
				col=spot<2. ? (lcd ? vec3(.39) : vec3(.64,.27,.11)) :
					(lcd ? vec3(.66) : vec3(1.,.69,.39));
				if(floor_y==5.) col=ink;
			}
		}
	}
	COLOR=vec4(col,1.);
}
