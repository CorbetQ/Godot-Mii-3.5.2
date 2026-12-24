#version 300 es
precision highp float;
precision highp int;
in vec2 uv;
out vec4 color;
uniform int light_id,detail,style;
uniform vec3 layout_info;
uniform vec3 contacts[5];
uniform sampler2D image_map;
uniform float image_aspect;

float disc(vec2 p,float r,float blur){return 1.-smoothstep(r-blur,r+blur,length(p));}
float hash(vec2 p){return fract(sin(dot(p,vec2(17.37,99.15)))*4245.76);}
float spark(vec2 p){
    vec2 cell=floor(p);
    vec2 q=fract(p)-.5+(vec2(hash(cell),hash(cell.yx))-.5)*.51;
    float h=hash(cell-2.7);
    float star=disc(q,.018+h*.026,.037);
    if(h>.892)star+=.56*disc(sqrt(abs(q)),.35,.028);
    return smoothstep(.47,1.,h)*star;
}
float ellipse(vec2 p,vec2 size){vec2 z=p/size;return exp(-dot(z,z));}
float cloud(vec2 q,float edge){
    float top=max(disc(q,.061,edge),disc(q-vec2(.073,.017),.078,edge));
    top=max(top,disc(q-vec2(.149,-.005),.054,edge));
    top=max(top,disc(q+vec2(.052,.026),.043,edge));
    return top*smoothstep(-.062-edge,-.062+edge,q.y);
}
// A train of distant lights. The gradation is keyed to the aperture size,
// never to frame time, so caching portraits does not freeze animated noise.
vec3 lanterns(vec2 p){
    vec2 cell=floor(p);
    float v=hash(cell);
    vec2 q=fract(p)-.5+vec2(v-.5,hash(cell+9.)-.5)*.51;
    vec3 tint=mix(vec3(.48,.71,1.),vec3(1.,.73,.45),hash(cell-2.));
    float radius=.07+.14*v;
    return tint*smoothstep(.35,.91,v)*(disc(q,radius,.056)+.34*disc(q,radius,.39));
}
// Cel backgrounds use inked layers with a sunward lip. The same profile
// has a diffuse illuminated edge on the higher quality satin backdrop.
vec3 ridge(vec3 sky,vec3 hill,float height,float edge,float strength){
    float d=uv.y-height;
    float crest=1.-smoothstep(edge,3.*edge,abs(d));
    return mix(sky,hill+vec3(.113,.079,.049)*crest,strength*(1.-smoothstep(-edge,edge,d)));
}
// Opaque console backdrops are drawn directly on the native pixel grid.
// The masks below are written bottom to top, one integer per row. No
// texture atlas or animation clock is needed for a cached portrait.
bool glint8(ivec2 p){
    int row=p.y==0?0:p.y==4?127:(p.y==3||p.y==5?28:8);
    return (row & (1<<p.x))!=0;
}
bool cloud16(ivec2 p){
    int row=p.y==0?0x3ffc:p.y==1||p.y==3?0x7ffe:p.y==2?0xffff:
            p.y==4?0x1ffc:p.y==5?0x0ff0:p.y==6?0x07e0:0x03c0;
    return (row & (1<<p.x))!=0;
}
// Values sit inside the quantizer's stable ranges. Keep the 16x16 NES
// attribute blocks consistent by tinting all the sky shades together.
vec3 pixelSky(ivec2 px,ivec2 size){
    bool nes=style==8, snes=style==9, gb=style==10, vb=style==11;
    bool night=light_id==3, dusk=light_id==2, day=light_id==1;
    vec3 sky=night?vec3(.09,.16,.35):dusk?vec3(.863,.414,.415):vec3(.53,.799,.99);
    float h=uv.y;
    if(vb)sky=vec3(0.);
    else if(gb)sky=vec3(night?.36:.94);
    else if(nes){
        if(day || (dusk && px.y<(size.y/32)*16))sky=vec3(.21,.49,.87);
    }else{
        vec3 zenith=night?vec3(.077,.067,.24):dusk?vec3(.52,.25,.58):
                     day?vec3(.086,.467,.878):vec3(.474,.745,.969);
        vec3 horizon=night?vec3(.24,.23,.55):dusk?vec3(.997,.784,.45):
                      day?vec3(.78,.952,.969):vec3(.764,.949,1.);
        sky=mix(horizon,zenith,floor(h*6.)/6.);
    }
    if(detail==0)return sky;
    int x=px.x, y=px.y;
    int side=min(x,size.x-1-x);
    // Narrow portraits leave less than a tile between hair and edge.
    // Keep only small details beside the body in this crop.
    bool narrow=size.x*4<size.y*3;
    if(narrow){
        int dy=y-size.y*(x<size.x/2?2:3)/10;
        if(abs(side-4)+abs(dy)<2)sky=vb?vec3(.36):gb?vec3(.69):vec3(.98);
    }else if(night||light_id==0||vb){
        // Keep the near sparkle whole on any crop. A smaller one sits
        // diagonally opposite, while distant pin lights use staggered tiles.
        bool left=x<size.x/2;
        int inset=clamp(size.x/(layout_info.y<-.1?10:7),6,12);
        ivec2 star=ivec2(side-inset,y-size.y*(left?2:1)/3);
        if(night)star.y+=left?3:-3;
        ivec2 pin=ivec2(x+7*(y/16),y+5*(x/16))&15;
        if(abs(star.x)<=3 && abs(star.y)<=3 && glint8(star+ivec2(3,4)))
            sky=vb?vec3(.36):gb?vec3(night?.94:.69):vec3(.992);
        else if(abs(side-inset-5)+abs(y-size.y*(left?1:3)/4)<2 && !(night&&!left))
            sky=vb?vec3(.36):gb?vec3(.69):vec3(.99);
        else if(side>=4 && side<size.x/4 && pin==ivec2(5,7))
            sky=vb?vec3(.36):gb?vec3(.69):night?vec3(.58,.8,.99):vec3(.971);
    }
    if(day||dusk||night){
        // Keep the sun/moon separate from the cloud strip on small crops.
        int r=max(3,min(size.x,size.y)/(dusk?10:14));
        vec2 q=vec2(px-ivec2(night?size.x-r-4:r+3,size.y-r-4));
        float distance2=dot(q,q);
        if(!narrow && distance2<=float(r*r)){
            bool cut=night && length(q+vec2(float(r)*.53,-1.))<float(r);
            bool line=dusk && q.y<0. && (y&2)==0;
            if(!cut&&!line)sky=vb?vec3(.66):gb?vec3(night?.94:.36):vec3(1.,.992,.822);
        }
        ivec2 cloud=px-ivec2(x<size.x/2?2:size.x-18,size.y*(x<size.x/2?4:6)/10);
        if(!narrow && !night && cloud.x>=0 && cloud.x<16 && cloud.y>=0 && cloud.y<8 && cloud16(cloud)){
            sky=vb?vec3(.36):gb?vec3(.69):cloud.y==0?vec3(.53,.79,.99):vec3(.985);
        }
        // Low scenery stays behind the shoulders, never behind the eyes.
        int peak=abs((x&31)-16);
        int height=size.y/5+min(peak/2,size.y/8);
        if(y<height){
            vec3 hill=night?vec3(.058,.096,.254):dusk?vec3(.68,.32,.49):vec3(.225,.689,.45);
            if(vb)sky=vec3(y==height-1?.36:0.);
            else if(gb)sky=vec3(night?.075:.69);
            else if(nes)sky=night?vec3(.14,.43,.84):vec3(.48,.74,.98);
            else sky=hill;
        }
    }
    if(vb){
        // Black negative space, two depths of luminous wireframe.
        int base=size.y/5;
        int gap=base-y;
        int dx=abs(2*x-size.x);
        if(gap==0||gap==4||gap==11||gap==22)sky=vec3(.36);
        if(gap>0 && (dx*12/(12+gap))%18<2)sky=vec3(.36);
        if(side==2 && (y&15)<9)sky=vec3(.36);
        if(!narrow && side<5 && (y&15)==8)sky=vec3(.66);
    }else if(light_id==0){
        // Each machine has a distinct motif, confined to the edges.
        if(gb && (side==1 || (!narrow && side==3 && (y&3)==0)))sky=vec3(.69);
        if(nes && side<3)sky=side==1?vec3(.14,.46,.88):vec3(.97);
        if(snes && side<(narrow?3:10) && ((x+y)&7)<3)sky+=vec3(.08,.049,.025);
    }
    return sky;
}
vec3 consoleBackdrop(){
    ivec2 size=ivec2(round(1./fwidth(uv)));
    ivec2 cell=ivec2(gl_FragCoord.xy);
    vec3 c=pixelSky(cell,size);
    if(layout_info.y<-.1)return c;
    // Align floor highlights and contact patches to actual shoe positions.
    int level=int(round(layout_info.y*float(size.y)))+max(2,size.y/16);
    int dy=level-cell.y;
    if(dy>=0 && style!=11){
        bool dark=light_id==3;
        bool tile=((cell.x/8+dy/4)&1)==0;
        if(style==10)c=vec3(dy==0?.36:dy==1?.94:.69);
        else if(dark)c=dy==0?vec3(.396,.653,.954):vec3(.095,.106,.192);
        else if(dy==0)c=vec3(.99);
        else if(dy==1)c=vec3(.218,.395,.713);
        else if(style==8)c=vec3(.526,.816,.978);
        else c=tile?vec3(.354,.603,.889):vec3(.465,.725,.95);
    }
    for(int i=0;i<5;i++){
        if(contacts[i].z==0.)break;
        vec2 d=(uv-contacts[i].xy)*vec2(size);
        vec2 axes=max(vec2(2.,1.),float(size.y)*layout_info.z*vec2(.14,.026)*contacts[i].z);
        vec2 q=d/axes;
        if(dot(q,q)<1.)c=style==11?vec3(0.):vec3(.083,.138,.239);
    }
    return c;
}
// A soft lens focused on the face. The two defocused planes are evaluated
// analytically, leaving user photographs and transparent exports untouched.
vec3 studioLens(vec2 p,bool full){
    bool evening=light_id==2, night=light_id==3;
    float y=p.y+.5;
    float vanishing=layout_info.y>-.4 ? layout_info.y+.23 : .28;
    float horizon=y-vanishing;
    vec3 sky=night ? vec3(.026,.043,.118) : evening ? vec3(.42,.28,.49) :
             light_id==1 ? vec3(.07,.53,.88) : vec3(.32,.54,.73);
    vec3 haze=night ? vec3(.266,.287,.468) : evening ? vec3(1.,.699,.451) :
              light_id==1 ? vec3(.96,.961,.826) : vec3(.98,.94,.845);
    vec3 c=mix(haze,sky,smoothstep(-.06,.87,horizon));
    vec2 beam=p-vec2(-.37,.29);
    vec3 sun=night?vec3(.55,.65,1.):vec3(1.,.83,.56);
    c+=sun*ellipse(beam,vec2(.34,.36))*(night?.13:.49);
    if(detail==0)return c;
    if(light_id==0){
        // Splayed mullions and ceiling lights of a glass-roofed portrait studio.
        vec2 q=vec2(p.x-.18*p.y,p.y+.13*p.x);
        vec2 grid=abs(fract(q*vec2(4.1,3.8)+vec2(.13,.41))-.5);
        float frame=min(grid.x,grid.y);
        float pane=smoothstep(.002,.17,frame);
        c=mix(c,vec3(.33,.51,.625),.42*(1.-pane));
        c+=vec3(.16,.145,.12)*pane;
        c+=vec3(.205,.172,.088)*ellipse(beam,vec2(.42,.45));
    }else{
        // Staggered skyline beyond the portrait plane.
        for(int i=0;i<2;++i){
            float k=float(i);
            float x=p.x*(9.+k*3.)+.37*k;
            float roof=0.;
            for(int j=-1;j<2;j++){
                float b=floor(x)+float(j);
                float h=.25*hash(vec2(b,1.+k))-.078*k;
                roof+=(1.-smoothstep(.33,.67,abs(x-b-.5)))*(1.-smoothstep(h-.028,h+.028,horizon));
            }
            vec3 far=night?vec3(.035,.055,.132):evening?vec3(.391,.193,.272):vec3(.121,.469,.443);
            c=mix(c,far,roof*(.43+.19*k));
        }
    }
    if(full){
        for(int i=0; i<3; ++i){
            float layer=float(i);
            vec2 grid=vec2(p.x,horizon)*(14.-layer*3.6)+layer*2.39;
            vec2 id=floor(grid);
            float seed=hash(id+layer*.37);
            vec2 local=fract(grid)-.5-(vec2(seed,hash(id+4.))-.5)*.37;
            float radius=.058+.14*hash(id-1.6);
            float bokeh=disc(local,radius,.045)*.72+.28*disc(local,radius*.98,.155);
            float strip=1.-smoothstep(.09,.28,abs(horizon-.064));
            vec3 hue=mix(vec3(.39,.75,1.),vec3(1.,.631,.263),step(.35,seed));
            if(light_id==0)hue=mix(hue,vec3(1.,.93,.78),.63);
            c+=strip*hue*bokeh*(night?.88:evening?.61:.325)*smoothstep(.31,.76,hash(id.yx-5.));
        }
    }
    if(layout_info.y>-.4){
        vec3 floorTint=night?vec3(.094,.128,.249):evening?vec3(.581,.38,.422):vec3(.657,.769,.817);
        float falloff=smoothstep(-.17,.23,horizon);
        vec3 floorColor=mix(floorTint,haze,.28+.37*falloff);
        floorColor+=sun*ellipse(p-vec2(-.35,vanishing-.68),vec2(.27,.29))*(night?.109:.185);
        c=mix(floorColor,c,smoothstep(-.038,.052,horizon));
    }
    return c;
}

void main(){
    if(style>=8&&style<=11 && image_aspect<=0.){
        color=vec4(consoleBackdrop(),1.);
        return;
    }
    float aspect=layout_info.x;
    vec2 p=(uv-.5)*vec2(aspect,1.);
    bool cel=style==1;
    bool full=detail==2 && style!=2 && (style<7||style==12);
    bool retro=style>=7&&style<=11;
    float edge=max(fwidth(p.y)*.65,cel||retro?.0016:.005);
    vec3 bg;
    if(image_aspect>0.){
        vec2 cover=min(vec2(1.),vec2(aspect/image_aspect,image_aspect/aspect));
        bg=texture(image_map,(uv-.5)*vec2(1.,-1.)*cover+.5).rgb;
    }else if(style==12){
        bg=studioLens(p,full);
    }else if(light_id==0){
        bg=mix(vec3(.60,.752,.913),vec3(.845,.926,.986),smoothstep(.0,.85,uv.y));
        bg+=vec3(.117,.067,.009)*ellipse(p-vec2(-.21,.21),vec2(.55,.35));
        if(detail>0 && !retro){
            vec2 tile=vec2(p.x-.54*p.y,p.y+.13*p.x)/(1.+.38*p.y);
            vec2 pane=abs(fract(tile*vec2(3.75,4.35)+.22)-.5);
            float joint=max(pane.x,pane.y);
            float glass=smoothstep(-.24,.32,p.y);
            bg-=vec3(.091,.078,.037)*smoothstep(.36,.485,joint)*glass;
            bg+=vec3(.056,.035,.01)*ellipse(tile-vec2(-.297,0.),vec2(.095,.69));
            float ring=length(p-vec2(0.,.025));
            bg=mix(bg,vec3(.938,.971,1.),.41*(1.-smoothstep(.387,.395,ring)));
            if(full){
                // Sunlit edge of the glass bars and two soft streaks.
                bg+=.095*smoothstep(.461,.492,joint)*glass;
                float gleam=abs(tile.x+.372);
                bg+=vec3(.051,.037,.019)*(1.-smoothstep(.017,.039,gleam))*glass;
                bg+=.117*(1.-smoothstep(.0,edge,abs(ring-.416)));
                float screen=length(fract(p*46.)-.5);
                float fade=1.-smoothstep(-.39,.14,p.y);
                bg+=.112*(1.-smoothstep(.10,.24,screen))*fade*(1.-smoothstep(.26,.51,fwidth(p.y)*46.));
            }
        }
    }else if(light_id==1){
        bg=mix(vec3(.87,.981,.936),vec3(.162,.661,.985),smoothstep(.12,1.08,uv.y));
        if(detail>0){
            vec2 q=p+vec2(min(.39*aspect,.42),-.191);
            vec2 r=(p-vec2(min(.23*aspect,.32),.058))*1.41;
            float left=cloud(q,edge),right=.68*cloud(r,edge);
            float clouds=left+right;
            float shadow=left*(1.-smoothstep(-.058,-.003,q.y))+right*(1.-smoothstep(-.058,-.003,r.y));
            bg=mix(bg,vec3(1.)-vec3(.211,.095,.012)*shadow,.88*min(1.,clouds));
            if(full){
                vec2 sun=p-vec2(-min(aspect*.39,.47),.346);
                bg+=vec3(.48,.25,.036)*ellipse(sun,vec2(.24));
                bg=mix(bg,vec3(1.,.999,.913),disc(sun,.054,edge));
                bg+=.054*disc(sun,.082,.003);
                float crest=.24+.036*sin(p.x*11.+2.)+.026*cos(p.x*13.);
                bg=ridge(bg,vec3(.338,.73,.837),crest,edge,.57);
            }
            float hill=.17+.068*sin(p.x*7.+.29);
            bg=ridge(bg,vec3(.307,.799,.573),hill,edge,.76);
        }
    }else if(light_id==2){
        bg=mix(vec3(1.,.755,.491),vec3(.49,.311,.667),smoothstep(.17,1.01,uv.y));
        bg+=vec3(.147,.061,-.024)*ellipse(p-vec2(-.15,.016),vec2(.56,.31));
        if(detail>0){
            vec2 sun=p-vec2(-min(aspect*.34,.40),.23);
            if(full){
                bg+=vec3(.21,.105,.004)*ellipse(sun,vec2(.30));
                bg+=vec3(.109,.088,.05)*ellipse(sun+vec2(.01,.058),vec2(.46,.018));
                bg+=vec3(.099,.094,.069)*ellipse(sun-vec2(.74,-.12),vec2(.36,.022));
                bg+=vec3(.061,.039,.011)*disc(sun,.111,.004);
                float crest=.31+.040*sin(p.x*9.+2.)+.036*cos(p.x*16.);
                bg=ridge(bg,vec3(.949,.481,.452),crest,edge,.55);
            }
            bg=mix(bg,vec3(1.,.94,.72),.87*disc(sun,.072,.002)+.12*disc(sun,.207,.19));
            float hill=.26+.047*sin(p.x*10.)+.035*cos(p.x*17.);
            bg=ridge(bg,vec3(.634,.294,.512),hill,edge,.68);
            bg=ridge(bg,vec3(.361,.229,.471),.15+.044*sin(p.x*17.+3.),edge,.79);
        }
    }else{
        bg=mix(vec3(.392,.307,.69),vec3(.028,.046,.169),smoothstep(.07,.96,uv.y));
        bg+=vec3(.043,.151,.239)*ellipse(p-vec2(.24,.21),vec2(.32,.33));
        if(detail>0){
            bg+=spark(p*12.)*.59+spark(p*24.)*.25;
            vec2 moon=p-vec2(min(.34*aspect,.36),.294);
            float crescent=disc(moon,.056,.001)-disc(moon-vec2(-.025,.016),.056,.002);
            bg=mix(bg,vec3(.97,.98,.89),clamp(crescent,0.,1.));
            bg+=vec3(.052,.085,.12)*ellipse(moon,vec2(.14));
            if(full){
                bg+=vec3(.024,.037,.042)*disc(moon,.084,.003);
                float hill=.21+.057*sin(p.x*8.+1.);
                bg=ridge(bg,vec3(.08,.123,.305),hill,edge,.81);
                if(uv.y<.37){
                    vec2 q=vec2(p.x,uv.y-hill*.42);
                    bg+=.56*lanterns(q*19.)*(1.-smoothstep(.018,.126,abs(q.y-.05)));
                }
            }
        }
    }
    // A broad penumbra, a compact contact and a reflected highlight on
    // the floor. Anchor to projected feet even when zoom or pitch changes.
    if(layout_info.y>-.4){
        vec2 q=vec2(p.x,uv.y-layout_info.y)/max(layout_info.z,.04);
        if(image_aspect<=0.&&style!=12){
            float fade=1.-smoothstep(.01,.13,q.y);
            bg=mix(bg,light_id==3?vec3(.16,.18,.33):vec3(1.),.14*fade);
            bg+=.08*ellipse(q,vec2(.43,.090));
            if(full){
                // Elliptical frosted floor picks up the colour of the key.
                float floorRadius=length(q*vec2(contacts[1].z>0.?.56:1.,4.6));
                vec3 tint=light_id==3?vec3(.28,.29,.55):light_id==2?vec3(.99,.74,.669):vec3(.95,.98,1.);
                bg=mix(bg,tint,.39*(1.-smoothstep(.52,.56,floorRadius)));
                float rim=1.-smoothstep(.002,cel?.007:.014,abs(floorRadius-.492));
                bg+=tint*rim*.22;
                bg+=tint*.072*ellipse(q+vec2(light_id==3?-.255:.255,.016),vec2(.108,.077));
            }
        }
        for(int i=0;i<5;i++){
            if(contacts[i].z==0.)break;
            vec2 k=(uv-contacts[i].xy)*vec2(aspect,1.)/max(layout_info.z,.04);
            float shadow=ellipse(k,vec2(.182,.031))*.19+ellipse(k,vec2(.088,.012))*.36;
            if(full){
                float direction=light_id==3?-1.:1.;
                vec2 v=vec2(direction*k.x,k.y);
                v.y-=.113*v.x;
                shadow+=ellipse(v-vec2(.125,0.),vec2(.16,.016))*.16;
            }
            bg*=1.-vec3(1.,.94,.78)*shadow*contacts[i].z;
        }
    }
    color=vec4(bg,1.);
}
