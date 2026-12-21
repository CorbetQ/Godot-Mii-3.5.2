#version 300 es
precision highp float;
precision highp int;
in vec3 world,nrm,tint,shade;
flat in int surface;
out vec4 color;
uniform vec3 key_dir;
uniform int light_id,quality,weather;
uniform float time,exposure,radius;
uniform bool shadows;
uniform highp sampler2DShadow shadow_map;
float hash(vec2 p){
    vec3 n=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
    n+=dot(n,n.yzx+33.33);
    return fract((n.x+n.y)*n.z);
}
float line(float d,float w,float aa){return 1.-smoothstep(w-aa,w+aa,abs(d));}
vec3 paving(vec2 pos){
    float r=length(pos);
    float aa=max(fwidth(r)*.59,.002);
    vec2 p=pos*vec2(1.43,1.88);
    p.x+=.5*mod(floor(p.y),2.);
    vec2 cell=abs(fract(p)-.5);
    float joint=max(cell.x,cell.y);
    float n=hash(floor(p));
    float luma=.90+.11*n;
    vec3 c=vec3(1.,.817,.617)*luma;
    c+=.040*line(joint-.44,.024,aa*1.5);
    c-=.125*smoothstep(.475-aa*1.5,.480+aa*1.5,joint);
    float ring=min(abs(r-2.85),abs(r-radius-.75));
    c=mix(c,vec3(.97,.56,.39)*luma,.87*line(ring,.17,aa));
    c=mix(c,vec3(1.,.96,.81),line(ring-.19,.041,aa));
    float edge=line(r-radius-.94,.29,aa);
    c=mix(c,vec3(.86,.64,.48)*luma,.8*edge);
    c=mix(c,vec3(1.,.97,.85),line(r-radius-1.25,.04,aa));
    if(ring<.20){
        float segments=(r<3.12?28.:round(radius*10.));
        float dx=abs(fract(atan(pos.y,pos.x)*.15915494*segments)-.5);
        float diamond=ring+dx*.61;
        c=mix(c,vec3(1.,.965,.836),line(diamond,.102,aa));
        c=mix(c,vec3(.13,.72,.68),line(diamond,.054,aa));
    }
    float turf=smoothstep(radius+1.35-aa,radius+1.38+aa,r);
    c=mix(c,vec3(.43,.77,.44)*(.95+.065*hash(floor(pos*6.))),turf);
    if(r>radius+8.){
        float wave=sin(pos.y*2.+time*1.3+sin(pos.x*3.));
        c=mix(c,vec3(.22,.74,.85)+.055*wave,smoothstep(radius+8.,radius+8.18,r));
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
    vec3 c=tint;
    if(surface==1)c=paving(world.xz);
    if(surface==2){
        vec2 p=world.xz+vec2(0.,radius+1.6);
        float wave=sin(length(p)*34.-time*4.5);
        c=mix(c,vec3(.88,1.,1.),.24*smoothstep(.41,.96,wave));
    }
    if(surface==4){
        c*=.93+.07*smoothstep(.03,.22,fract(world.y*5.));
    }
    vec3 ambient=vec3(.81,.825,.89)+n.y*.064;
    vec3 sun=vec3(.257,.231,.188);
    if(light_id==2){
        ambient=vec3(.89,.725,.75)+n.y*.065;
        sun=vec3(.45,.32,.14);
    }
    if(light_id==3){
        ambient=vec3(.40,.47,.68)+n.y*.035;
        sun=vec3(.18,.22,.26);
    }
    if(weather==2){ambient*=vec3(.88,.94,1.);sun*=.68;}
    if(weather==3&&surface!=2)c=mix(c,vec3(.92,.97,1.),smoothstep(.72,.97,n.y)*.45);
    float light=quality==0?.97:clear;
    c*=ambient + sun*light*diffuse;
    if(surface==3)c=mix(c,tint*1.21,.83);
    color=vec4(c*sqrt(exposure),1.);
}
