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
void main(){
    float aspect=layout_info.x;
    vec2 p=(uv-.5)*vec2(aspect,1.);
    bool cel=style==1;
    bool full=detail==2 && style!=2 && style<7;
    bool retro=style>=7;
    float edge=max(fwidth(p.y)*.65,cel||retro?.0016:.005);
    vec3 bg;
    if(image_aspect>0.){
        vec2 cover=min(vec2(1.),vec2(aspect/image_aspect,image_aspect/aspect));
        bg=texture(image_map,(uv-.5)*vec2(1.,-1.)*cover+.5).rgb;
    }else if(light_id==0){
        bg=mix(vec3(.60,.752,.913),vec3(.845,.926,.986),smoothstep(.0,.85,uv.y));
        bg+=vec3(.117,.067,.009)*ellipse(p-vec2(-.21,.21),vec2(.55,.35));
        if(detail>0){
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
        if(image_aspect<=0.){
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
