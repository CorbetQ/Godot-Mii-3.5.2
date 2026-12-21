#version 300 es
precision highp float;
precision highp int;
in vec2 uv;
out vec4 color;
uniform int light_id,detail;
uniform vec3 layout_info;
uniform vec3 contacts[5];
uniform sampler2D image_map;
uniform float image_aspect;

float square(float x){return x*x;}
float disc(vec2 p,float r,float blur){return 1.-smoothstep(r-blur,r+blur,length(p));}
float hash(vec2 p){return fract(sin(dot(p,vec2(17.37,99.15)))*4245.76);}
float spark(vec2 p){
    vec2 cell=floor(p);
    vec2 q=fract(p)-.5+(vec2(hash(cell),hash(cell.yx))-.5)*.51;
    float h=hash(cell-2.7);
    return smoothstep(.47,1.,h)*disc(q,.018+h*.026,.037);
}
float ellipse(vec2 p,vec2 size){vec2 z=p/size;return exp(-dot(z,z));}
float cloud(vec2 q){
    float top=max(disc(q,.061,.012),disc(q-vec2(.073,.017),.078,.014));
    top=max(top,disc(q-vec2(.149,-.005),.054,.010));
    top=max(top,disc(q+vec2(.052,.026),.043,.009));
    return top*smoothstep(-.075,-.033,q.y);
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
void main(){
    float aspect=layout_info.x;
    vec2 p=(uv-.5)*vec2(aspect,1.);
    vec3 bg;
    if(image_aspect>0.){
        vec2 cover=min(vec2(1.),vec2(aspect/image_aspect,image_aspect/aspect));
        bg=texture(image_map,(uv-.5)*vec2(1.,-1.)*cover+.5).rgb;
    }else if(light_id==0){
        bg=mix(vec3(.73,.84,.964),vec3(.936,.974,1.),smoothstep(.0,.85,uv.y));
        bg+=vec3(.095,.060,.002)*ellipse(p-vec2(-.21,.21),vec2(.55,.35));
        if(detail>0){
            vec2 tile=vec2(p.x-.54*p.y,p.y+.13*p.x)/(1.+.38*p.y);
            vec2 pane=abs(fract(tile*vec2(3.75,4.35)+.22)-.5);
            float glass=smoothstep(-.24,.32,p.y);
            bg-=vec3(.054,.043,.016)*smoothstep(.34,.49,max(pane.x,pane.y))*glass;
            bg+=vec3(.058,.034,.007)*ellipse(tile-vec2(-.297,0.),vec2(.095,.69));
            float screen=length(fract(p*51.)-.5);
            bg+=.072*(1.-smoothstep(.12,.22,screen))*(1.-smoothstep(-.39,.14,p.y));
            bg+=.056*disc(p-vec2(0.,.025),.39,.008);
            if(detail==2){
                float ring=length(p-vec2(0.,.025));
                bg+=.058*(1.-smoothstep(.001,.004,abs(ring-.416)));
                bg+=.022*disc(p-vec2(-.36,.18),.08,.009);
            }
        }
    }else if(light_id==1){
        bg=mix(vec3(.88,.987,.967),vec3(.33,.75,.995),smoothstep(.12,1.12,uv.y));
        if(detail>0){
            vec2 q=p+vec2(.42,-.22);
            float clouds=cloud(q)+.68*cloud((p-vec2(.32,.058))*1.41);
            bg=mix(bg,vec3(1.),.81*min(1.,clouds));
            if(detail==2){
                vec2 sun=p-vec2(-min(aspect*.39,.47),.346);
                bg+=vec3(.42,.23,.036)*ellipse(sun,vec2(.24));
                bg=mix(bg,vec3(1.,1.,.93),disc(sun,.054,.005));
                float ridge=.24+.036*sin(p.x*11.+2.)+.026*cos(p.x*13.);
                bg=mix(bg,vec3(.59,.82,.89),.55*(1.-smoothstep(ridge-.011,ridge+.011,uv.y)));
            }
            float hill=.17+.068*sin(p.x*7.+.29);
            bg=mix(bg,vec3(.48,.859,.715),.68*(1.-smoothstep(hill-.008,hill+.008,uv.y)));
        }
    }else if(light_id==2){
        bg=mix(vec3(1.,.79,.61),vec3(.63,.42,.71),smoothstep(.14,.99,uv.y));
        bg+=vec3(.12,.05,-.015)*ellipse(p-vec2(-.15,.016),vec2(.56,.31));
        if(detail>0){
            vec2 sun=p-vec2(-min(aspect*.34,.40),.23);
            if(detail==2){
                bg+=vec3(.19,.109,.016)*ellipse(sun,vec2(.30));
                bg+=vec3(.082,.083,.05)*ellipse(sun+vec2(.01,.058),vec2(.46,.018));
                bg+=vec3(.099,.094,.069)*ellipse(sun-vec2(.74,-.12),vec2(.36,.022));
                float ridge=.31+.040*sin(p.x*9.+2.)+.036*cos(p.x*16.);
                bg=mix(bg,vec3(.95,.575,.49),.42*(1.-smoothstep(ridge-.007,ridge+.007,uv.y)));
            }
            bg=mix(bg,vec3(1.,.94,.72),.87*disc(sun,.072,.002)+.12*disc(sun,.207,.19));
            float hill=.26+.047*sin(p.x*10.)+.035*cos(p.x*17.);
            bg=mix(bg,vec3(.70,.40,.56),.62*(1.-smoothstep(hill-.008,hill+.008,uv.y)));
            bg=mix(bg,vec3(.47,.34,.53),.72*(1.-smoothstep(.15,.157,uv.y-.044*sin(p.x*17.+3.))));
        }
    }else{
        bg=mix(vec3(.37,.35,.64),vec3(.043,.071,.194),smoothstep(.07,.96,uv.y));
        bg+=vec3(.034,.12,.19)*ellipse(p-vec2(.24,.21),vec2(.32,.33));
        if(detail>0){
            bg+=spark(p*12.)*.59+spark(p*24.)*.25;
            vec2 moon=p-vec2(min(.34*aspect,.36),.294);
            float crescent=disc(moon,.056,.001)-disc(moon-vec2(-.025,.016),.056,.002);
            bg=mix(bg,vec3(.97,.98,.89),clamp(crescent,0.,1.));
            bg+=vec3(.052,.085,.12)*ellipse(moon,vec2(.14));
            if(detail==2){
                float hill=.21+.057*sin(p.x*8.+1.);
                bg=mix(bg,vec3(.132,.129,.333),.69*(1.-smoothstep(hill-.011,hill+.011,uv.y)));
                if(uv.y<.37){
                    vec2 q=vec2(p.x,uv.y-hill*.42);
                    bg+=.48*lanterns(q*19.)*(1.-smoothstep(.018,.126,abs(q.y-.05)));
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
            bg=mix(bg,light_id==3?vec3(.16,.18,.33):vec3(1.),.19*fade);
            bg+=.08*ellipse(q,vec2(.43,.090));
            if(detail==2){
                // Elliptical frosted floor picks up the colour of the key.
                float floorRadius=length(q*vec2(contacts[1].z>0.?.56:1.,4.6));
                vec3 tint=light_id==3?vec3(.28,.29,.55):light_id==2?vec3(.99,.74,.669):vec3(.95,.98,1.);
                bg=mix(bg,tint,.45*(1.-smoothstep(.52,.56,floorRadius)));
                bg+=.092*(1.-smoothstep(.002,.014,abs(floorRadius-.492)));
            }
        }
        for(int i=0;i<5;i++){
            if(contacts[i].z==0.)break;
            vec2 k=(uv-contacts[i].xy)*vec2(aspect,1.)/max(layout_info.z,.04);
            float shadow=ellipse(k,vec2(.182,.031))*.17+ellipse(k,vec2(.088,.012))*.28;
            if(detail==2){
                float direction=light_id==3?-1.:1.;
                vec2 v=vec2(direction*k.x,k.y);
                v.y-=.113*v.x;
                shadow+=ellipse(v-vec2(.125,0.),vec2(.16,.016))*.135;
            }
            bg*=1.-shadow*contacts[i].z;
        }
    }
    color=vec4(bg,1.);
}
