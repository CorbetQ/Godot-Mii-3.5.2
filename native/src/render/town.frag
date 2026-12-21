#version 300 es
precision highp float;
precision highp int;
in vec3 world,nrm,tint,shade;
flat in int surface;
out vec4 color;
uniform vec3 key_dir;
uniform int light_id,quality,weather,style;
uniform float time,exposure,radius;
uniform bool shadows;
uniform highp sampler2DShadow shadow_map;
float hash(vec2 p){
    vec3 n=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
    n+=dot(n,n.yzx+33.33);
    return fract((n.x+n.y)*n.z);
}
float line(float d,float w,float aa){return 1.-smoothstep(w-aa,w+aa,abs(d));}
vec3 paving(vec2 pos,float footprint,bool detail){
    float r=length(pos);
    float aa=max(footprint*.59,.002);
    if(style>=7){
        // A single painted band stays legible at thumbnail resolution.
        // Skip the fine joints, diamonds and animated sea shimmer.
        float ring=min(abs(r-2.85),abs(r-radius-.75));
        if(style==11)return vec3(ring<.12?.35:0.);
        if(r>radius+8.)return vec3(.11,.65,.82);
        if(r>radius+1.35)return vec3(.34,.713,.421);
        if(ring<.18)return style==7?vec3(.91,.557,.439):vec3(.90,.403,.278);
        if(style==10)return vec3(.99);
        return vec3(.942,.753,.57);
    }
    if(r>radius+8.){
        float wave=sin(pos.y*2.+time*1.3+.52*sin(pos.x*1.74+time*.44));
        vec3 sea=mix(vec3(.12,.78,.81),vec3(.08,.57,.79),smoothstep(8.,13.,r-radius));
        sea+=.049*wave;
        if(detail){
            float shore=r-radius-8.1+.08*wave;
            sea=mix(sea,vec3(.82,.99,.96),.78*line(shore,.12,aa));
            float crossWave=sin(pos.x*2.7+pos.y*.91-time*.63);
            sea+=.18*smoothstep(1.47,1.94,wave+crossWave);
        }
        return sea;
    }
    if(r>radius+1.35){
        float blade=detail && footprint<.11?hash(floor(pos*6.)):.5;
        vec3 lawn=mix(vec3(.24,.69,.43),vec3(.52,.81,.35),hash(floor(pos*1.5))*.22+blade*.15+.31);
        lawn*=.86+.14*smoothstep(1.37,1.58,r-radius);
        return lawn;
    }
    vec2 p=pos*vec2(1.43,1.88);
    p.x+=.5*mod(floor(p.y),2.);
    vec2 cell=fract(p)-.5;
    float joint=max(abs(cell.x),abs(cell.y));
    // Suppress subpixel bevels and inlays in the large overview.
    float close=1.-smoothstep(.043,.17,footprint);
    float luma=.937+.104*(hash(floor(p))-.5)*close;
    vec3 c=vec3(1.,.817,.617)*luma;
    if(detail){
        float bevel=max(-cell.x,cell.y);
        c+=.075*close*line(bevel-.437,.023,aa*1.5);
    }
    c-=vec3(.148,.151,.117)*close*smoothstep(.47-aa*1.5,.481+aa*1.5,joint);
    float ring=min(abs(r-2.85),abs(r-radius-.75));
    float edge=line(r-radius-.94,.29,aa);
    c=mix(c,vec3(.86,.61,.45)*luma,.85*edge);
    c=mix(c,vec3(.97,.485,.32)*luma,.87*line(ring,.17,aa));
    c=mix(c,vec3(1.,.96,.81),line(ring-.19,.041,aa));
    c=mix(c,vec3(1.,.97,.85),line(r-radius-1.25,.04,aa));
    if(ring<.20 && close>0.){
        float segments=(r<3.12?28.:round(radius*10.));
        float dx=abs(fract(atan(pos.y,pos.x)*.15915494*segments)-.5);
        float diamond=ring+dx*.61;
        c=mix(c,vec3(1.,.965,.836),close*line(diamond,.102,aa));
        c=mix(c,vec3(.045,.65,.63),close*line(diamond,.054,aa));
    }
    return c;
}
void main(){
    vec3 n=normalize(nrm);
    float diffuse=max(dot(n,key_dir),0.);
    float clear=1.;
    if(shadows && all(greaterThan(shade,vec3(0.))) && all(lessThan(shade,vec3(1.)))){
        clear=texture(shadow_map,shade-vec3(0.,0.,.0028+.0035*(1.-diffuse)));
    }
    bool cel=style==1;
    bool detail=quality>0 && style<7 && style!=2;
    float footprint=max(fwidth(world.x),max(fwidth(world.z),fwidth(world.y)));
    vec3 c=tint;
    if(surface==1)c=paving(world.xz,footprint,detail);
    if(surface==2 && style<8){
        vec2 p=world.xz+vec2(0.,radius+1.6);
        float r=length(p);
        float wave=sin(r*28.-time*4.5);
        c=mix(c,vec3(.88,1.,1.),.24*smoothstep(.41,.96,wave));
        if(detail){
            // A second reflection breaks up the concentric ripples. Keep
            // the two pools distinct from the arching jets above them.
            float stripe=sin(21.*p.y+4.*p.x+wave+time*1.65);
            float glint=smoothstep(.80,.97,stripe+.23*wave);
            float edge=world.y<1.?1.33:.76;
            c*=1.-.26*line(r-edge,.058,.081)*max(n.y,0.);
            c=mix(c,vec3(.93,1.,1.),glint*.56*(1.-smoothstep(.04,.13,footprint)));
        }
    }
    if(surface==4 && detail){
        float row=fract(world.y*5.);
        float tile=fract(world.x*3.+floor(world.y*5.)*.50);
        float groove=max(line(row-.09,.06,.055),line(tile-.5,.032,.04));
        c*=1.-.22*groove*(1.-smoothstep(.018,.073,footprint));
    }
    vec3 ambient=vec3(.689,.735,.839)+n.y*.066;
    vec3 sun=vec3(.435,.365,.261);
    if(light_id==2){
        ambient=vec3(.751,.590,.70)+n.y*.065;
        sun=vec3(.65,.404,.17);
    }
    if(light_id==3){
        ambient=vec3(.325,.399,.624)+n.y*.035;
        sun=vec3(.235,.298,.36);
    }
    if(weather==2){ambient*=vec3(.88,.94,1.);sun*=.68;}
    if(weather==3&&surface!=2)c=mix(c,vec3(.92,.97,1.),smoothstep(.72,.97,n.y)*.45);
    if(cel){
        float width=clamp(fwidth(diffuse),.014,.08);
        diffuse=.52*smoothstep(.22-width,.22+width,diffuse)
               +.41*smoothstep(.73-width,.73+width,diffuse);
        clear=smoothstep(.30,.70,clear);
    }else if(style>=8){
        // Two cel values reinforce silhouettes at native sprite scale.
        diffuse=step(.51,diffuse)*.88;
        clear=step(.5,clear);
    }else if(style==2){
        diffuse=.52;
        clear=1.;
    }
    c*=ambient + sun*clear*diffuse;
    if(surface==3){
        float core=1.-smoothstep(.02,.49,abs(world.y-3.13));
        c=mix(tint*vec3(.98,.81,.64),vec3(1.,.979,.822),core);
    }else if(detail){
        if(light_id>=2 && world.z<0.){
            // Project the lamp spacing along the rear arc, then attenuate
            // against each fragment's height to catch the nearby foliage.
            vec2 offset=vec2(mod(world.x,4.86)-2.43,length(world.xz)-radius-1.34);
            float falloff=max(0.,1.-dot(offset,offset)*.34);
            float gain=.73+.56*smoothstep(.35,2.95,world.y);
            c+=vec3(.27,.148,.037)*falloff*gain*(light_id==3?1.:.42);
        }
        if(surface==1){
            if(world.z<0.){
                vec2 pond=world.xz+vec2(0.,radius+1.6);
                c*=.70+.30*smoothstep(1.56,2.01,length(pond));
            }
        }else{
            c*=.75+.25*smoothstep(.0,.44,world.y);
            // The orthographic plaza always faces the shop fronts.
            if(surface==5){
                float streak=fract(world.x*.61-world.y*.34);
                float shine=line(streak-.55,.05,.024)+.53*line(streak-.645,.012,.013);
                c+=vec3(.11,.18,.19)*(shine+.41*fract(world.y*.5));
            }
            if(surface==6){
                float glint=dot(n,normalize(key_dir+vec3(0.,.39,1.)));
                c+=vec3(.38,.291,.106)*smoothstep(cel?.89:.68,.95,glint)*clear;
            }
        }
    }
    // Reserve bright red for the lamps and inhabitants. Behind a GB
    // sprite favour pale silhouettes so dark hair stays legible.
    if(style==11 && surface!=1 && surface!=3)c*=.39;
    if(style==10 && surface!=1 && light_id!=3)c=mix(c,vec3(.965),.33);
    color=vec4(c*sqrt(exposure),1.);
}
