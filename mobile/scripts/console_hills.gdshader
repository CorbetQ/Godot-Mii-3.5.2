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
	if(gloss<.12*width) return vec3(1.);
	if(style==2 && edge<-2. && side<.22 && mod(p.y-p.x,8.)<2.) return sun*.93;
	return side>.58 || edge>-.7 ? shade : sun;
}

void fragment() {
	vec2 p=floor(UV*grid);
	vec2 uv=p/grid;
	bool lcd=style==3;
	bool smooth3d=style==4;
	vec3 ink=lcd ? vec3(.08) : (style==2 ? vec3(.12,.07,.29) : vec3(0.));
	vec3 sky=vec3(.39,.69,1.);
	if(style==2) sky=mix(vec3(.29,.62,1.),vec3(.82,.99,1.),floor(uv.y*8.)/8.);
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
	col=ridge(col,r,vec2(4.,-22.),15.,mid,low,ink);
	col=ridge(col,r,vec2(55.,-17.),18.,mid,low,ink);
	col=ridge(col,r,vec2(142.,-28.),18.,mid,low,ink);
	col=ridge(col,r,vec2(121.,-8.),11.,mid,low,ink);
	vec3 grass=lcd ? vec3(.66) : vec3(.51,.91,.16);
	vec3 shadow=lcd ? vec3(.34) : vec3(.03,.54,.14);
	vec2 shrub=vec2(mod(r.x+5.,13.)-6.,r.y+mod(floor((r.x+5.)/13.),3.));
	col=ridge(col,shrub,vec2(0.,0.),7.,grass,shadow,ink);
	float floor_y=p.y-floor(grid.y*.93);
	if(floor_y>=0.){
		float tile=mod(p.x,12.);
		col=grass;
		if(smooth3d) {
			float z=floor_y+9.;
			float check=mod(floor((p.x-grid.x*.72)/z)+floor(61./z),2.);
			col=mix(vec3(.26,.65,.07),vec3(.53,.87,.10),check);
		}else if(floor_y==0.) col=ink;
		else if(floor_y==1.) col=lcd ? vec3(1.) : vec3(.87,1.,.45);
		else if(floor_y>2.+mod(floor(tile*.5),2.)){
			col=shadow;
			if(floor_y>4.) {
				float spot=mod(tile+floor_y*3.,6.);
				col=spot<2. ? (lcd ? vec3(.39) : vec3(.64,.27,.11)) :
					(lcd ? vec3(.66) : vec3(1.,.69,.39));
				if(floor_y==5.) col=ink;
			}
		}
	}
	COLOR=vec4(col,1.);
}
