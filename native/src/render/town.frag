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
#ifndef RTX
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
#else
// High-detail variant. All positions are in world units so that the texture
// grain, reflections and light pools remain in place while zooming.
uniform highp sampler2D mirror_map;
uniform highp sampler2DShadow cast_map;
uniform mat4 light_view;
uniform bool has_cast;
uniform bool has_mirror,mirrored;
uniform vec3 eye;
uniform vec2 pixel;
float valueNoise(vec2 p){
    vec2 i=floor(p),f=fract(p);
    f=f*f*(3.-2.*f);
    return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),
               mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}
float visibility(float nl){
    if(!shadows || any(lessThan(shade,vec3(0.))) || any(greaterThan(shade,vec3(1.))))return 1.;
    vec2 px=1./vec2(textureSize(shadow_map,0));
    float bias=surface==1?.76+1.14*(1.-nl):1.32+4.8*(1.-nl);
    vec3 uvz=shade-vec3(0.,0.,bias*px.x);
    if(quality<2 || mirrored)return texture(shadow_map,uvz);
    // Rotated taps over hardware PCF, with a tighter kernel on the architecture.
    vec2 u=(surface==1?1.42:.88)*px*vec2(.91,.42);
    vec2 v=vec2(-u.y,u.x);
    return .25*(texture(shadow_map,uvz+vec3(u,0.))+texture(shadow_map,uvz-vec3(u,0.))
              +texture(shadow_map,uvz+vec3(v,0.))+texture(shadow_map,uvz-vec3(v,0.)));
}
float castVisibility(){
    vec3 p=(light_view*vec4(world,1.)).xyz*.5+.5;
    if(any(lessThan(p,vec3(.004))) || any(greaterThan(p,vec3(.996))))return 1.;
    p.z-=.001;
    vec2 axis=vec2(.34,.94)*.0024;
    float sum=texture(cast_map,p);
    for(int i=0;i<8;i++){
        sum+=texture(cast_map,p+vec3(axis,0.));
        axis=mat2(.707,.707,-.707,.707)*axis;
    }
    return sum/9.;
}
struct Material {
    vec3 albedo;
    vec3 normal;
    float rough;
    float metal;
    float ao;
    float wet;
};
void stone(inout Material m,vec2 p,float r,float px){
    vec2 tile=p*vec2(1.35,1.90);
    tile.x+=.5*mod(floor(tile.y),2.);
    float seed=hash(floor(tile));
    vec2 local=fract(tile)-.5;
    float aa=max(px*.66,.0015);
    float detail=1.-smoothstep(.045,.15,px);
    float fine=1.-smoothstep(.012,.065,px);
    vec2 seam=(.5-abs(local))*vec2(.74,.526);
    float d=min(seam.x,seam.y);
    float joint=(1.-smoothstep(.004-aa,.006+aa,d))*detail;
    vec2 edge=sign(local)*(1.-smoothstep(vec2(.008-aa),vec2(.027+aa),seam))*detail;
    // Warm cut limestone. Two grain scales cut out before the sampling limit.
    float vein=valueNoise(p*vec2(3.12,8.2)+seed*29.)-.5;
    float pits=valueNoise(p*32.)-.5;
    vec2 relief=vec2(vein,pits)*.09*fine+edge*.35;
    m.albedo=mix(vec3(.76,.57,.45),vec3(.98,.865,.69),.55+(seed-.50)*detail);
    float ring=min(abs(r-2.85),abs(r-radius-.75));
    float trim=line(ring-.194,.032,aa);
    float brass=line(ring-.164,.016,aa);
    m.albedo=mix(m.albedo,vec3(.76,.34,.20),line(ring,.17,aa));
    m.albedo=mix(m.albedo,vec3(1.,.945,.794),max(trim,line(r-radius-1.25,.04,aa)));
    if(ring<.2 && detail>0.){
        float segments=r<3.12?28.:round(radius*10.);
        float dx=abs(fract(atan(p.y,p.x)*.15915494*segments)-.5);
        float diamond=ring+dx*.61;
        brass=max(brass,detail*line(diamond-.083,.023,aa));
        m.albedo=mix(m.albedo,vec3(.014,.56,.58),detail*line(diamond,.067,aa));
    }
    m.albedo=mix(m.albedo,vec3(.98,.74,.36),brass);
    m.albedo*=1.+vein*.12*detail+pits*.12*fine;
    m.ao=(1.-.41*joint)*(.54+.46*smoothstep(1.57,2.1,length(p+vec2(0.,radius+1.6))));
    m.wet=weather==2?smoothstep(.04,.77,valueNoise(p*1.4)+vein*.21):0.;
    m.rough=mix(.53+.21*vein-.26*brass,.135,m.wet);
    m.metal=brass*.72;
    if(weather==2){
        vec2 raindrop=p*2.;
        float age=fract(time*1.65+hash(floor(raindrop)));
        vec2 q=fract(raindrop)-.5;
        float ripples=sin((length(q)-age*.45)*47.)*(1.-smoothstep(.035,.13,abs(length(q)-age*.45)));
        relief=relief*(1.-.80*m.wet)+q*(.21*ripples*(1.-age)*fine);
        m.albedo*=.92-.29*m.wet;
    }
    m.normal=normalize(vec3(relief.x,1.,relief.y));
}
void water(inout Material m,vec2 p,float px,bool ocean){
    float r=length(p);
    float w=sin((ocean?p.y*4.+p.x:r*21.)-time*3.1);
    float b=sin(dot(p,vec2(6.7,3.8))+w+time*1.6);
    float c=sin(dot(p,vec2(7.7,-9.6))+w+time*1.4);
    float glint=smoothstep(.79,.98,b*.5+c*.5)*(1.-smoothstep(.04,.18,px));
    if(ocean){
        float rim=r-radius-8.+.096*b;
        m.albedo=mix(vec3(.11,.77,.744),vec3(.042,.49,.69),smoothstep(.18,5.,rim));
        m.albedo=mix(m.albedo,vec3(.85,.99,.96),line(rim,.12,max(.046,px)));
    }else{
        m.ao*=1.-.34*line(r-(world.y<1.?1.33:.76),.042,.05)*max(0.,m.normal.y);
        float jet=sin(world.y*45.+time*9.);
        float caustic=1.-smoothstep(.025,.16,abs(b-c));
        m.albedo=mix(tint,vec3(.88,1.,1.),.20+.14*(w+jet)+.20*caustic);
    }
    m.albedo+=.32*glint+.048*w;
    m.normal=normalize(m.normal+vec3(w+b,0.,b+c)*.16);
    m.rough=.11;
    m.wet=1.;
}
void detailSurface(inout Material m,float px){
    vec2 p=world.xz;
    float nearDetail=1.-smoothstep(.04,.13,px);
    if(surface==1){
        float r=length(p);
        if(r>radius+8.)water(m,p,px,true);
        else if(r>radius+1.35){
            float tuft=valueNoise(p*1.4);
            float blade=(valueNoise(p*vec2(61.,21.))-.5)*(1.-smoothstep(.013,.052,px));
            m.albedo=mix(vec3(.125,.494,.315),vec3(.68,.788,.34),tuft*.64+blade*.41);
            m.ao=.64+.36*smoothstep(1.39,1.74,r-radius);
            m.rough=.96;
        }else stone(m,p,r,px);
        // Ground contact under the benches, lamps and foreground planters.
        if(p.y<0. && abs(r-radius-1.6)<1.9){
            vec2 arc=vec2(abs(p.x),r-radius);
            vec2 bench=(arc-vec2(3.48,1.56))*vec2(.88,1.69);
            float lamp=length(vec2(mod(p.x,4.86)-2.43,arc.y-1.34));
            float pot=min(length(arc-vec2(1.85,1.12)),length(arc-vec2(4.74,1.85)));
            m.ao*=.59+.41*smoothstep(.03,1.,min(min(lamp,pot)*1.51,length(bench)));
        }
    }else if(surface==2){
        water(m,p+vec2(0.,radius+1.6),px,false);
    }else if(surface==4 || surface==11){
        vec2 tile=vec2(world.x+world.z,world.y)*(surface==4?vec2(3.5,5.):vec2(11.,9.));
        tile.x+=floor(tile.y)*.5;
        vec2 f=fract(tile);
        m.albedo*=1.+nearDetail*(.16*(hash(floor(tile))-.5)-.28*max(line(f.x-.5,.03,.046),line(f.y-.08,.063,.071)));
        m.rough=surface==11?.215:.67;
    }else if(surface==5){
        float streak=fract(world.x*.61-world.y*.34);
        float sky=.26*line(streak-.55,.046,.023)+.13*line(streak-.645,.013,.012);
        m.albedo=mix(vec3(.085,.20,.305),vec3(.57,.84,.97),smoothstep(.1,2.3,world.y)) + sky;
        m.rough=.135;
    }else if(surface==6 || surface==10){
        m.rough=surface==6?.236:.36;
        m.metal=surface==6?.91:.50;
    }else if(surface==7 || surface==8){
        vec2 grain=surface==7?vec2(world.x,world.y+world.z):vec2(world.y,world.x+world.z);
        float knot=valueNoise(grain*vec2(4.,12.));
        float vein=sin(grain.y*163.+knot*6.)*(1.-smoothstep(.007,.036,px));
        m.albedo*=.87+.22*knot+.067*vein;
        m.rough=.53;
    }else if(surface==9){
        vec2 leaf=world.xy+world.z*vec2(.6,-.7);
        float canopy=valueNoise(leaf*4.4);
        float bud=valueNoise(leaf*13.)-.5;
        m.albedo=mix(m.albedo,m.albedo*vec3(1.34,1.16,.71),canopy);
        m.ao*=.76+.32*canopy+.27*bud*nearDetail;
        m.normal=normalize(m.normal+vec3(bud,canopy-.5,-bud)*(.40*nearDetail));
        m.rough=.88;
    }else{
        m.albedo*=1.+.105*nearDetail*(valueNoise((world.xy+world.z)*27.)-.5);
    }
}
// Decode display colours into an approximately linear working space.
// A soft shoulder preserves the warm highlights on stone and glass.
vec3 display(vec3 c){
    c=max(c,vec3(0.));
    vec3 highlights=max(c-.69,vec3(0.));
    return sqrt(min(c,.69)+highlights/(1.+highlights*3.23));
}
float ggx(float nh,float rough){
    float a=rough*rough;
    float a2=a*a;
    float t=nh*nh*(a2-1.)+1.;
    return a2/max(.0001,3.14159*t*t);
}
vec3 skyLight(vec3 dir){
    float altitude=smoothstep(-.03,.82,dir.y);
    if(light_id==3)return mix(vec3(.33,.31,.49),vec3(.048,.15,.37),altitude);
    if(light_id==2)return mix(vec3(1.,.51,.25),vec3(.42,.52,.84),altitude);
    return mix(vec3(.99,.961,.92),vec3(.34,.69,1.),altitude);
}
vec3 reflection(vec3 n,float rough){
    vec3 env=skyLight(reflect(-eye,n));
    if(has_mirror){
        vec2 uv=gl_FragCoord.xy*pixel+n.xz*vec2(.044,.075);
        vec2 blur=vec2(.44,1.)*pixel*(1.3+rough*7.);
        vec4 c=.5*texture(mirror_map,uv)+.25*(texture(mirror_map,uv-blur)+texture(mirror_map,uv+blur));
        // Alpha is zero in empty sky and one on reflected geometry.
        env=env*(1.-c.a)+c.rgb*c.rgb;
    }
    return env;
}
void main(){
    float px=max(fwidth(world.x),max(fwidth(world.z),fwidth(world.y)));
    vec3 n=normalize(nrm);
    float vis=visibility(max(0.,dot(n,key_dir)));
    bool night=light_id==3;
    bool sunset=light_id==2;
    vec3 sun=night?vec3(.25,.32,.50):sunset?vec3(1.81,.98,.44):vec3(1.28,1.076,.838);
    vec3 sky=night?vec3(.096,.126,.26):sunset?vec3(.463,.386,.539):vec3(.394,.479,.586);
    vec3 bounce=night?vec3(.13,.105,.15):vec3(.44,.289,.20);
    if(weather==2){sun*=.61;sky*=vec3(.84,.9,1.);}
    if(mirrored){
        vec3 c=tint*tint*(sky+sun*vis*max(dot(n,key_dir),0.));
        if(surface==3)c=vec3(1.8,1.25,.44);
        color=vec4(display(c),1.);
        return;
    }
    if(has_cast && world.y<2.8){
        float penumbra=weather==2 || night?.54:.19;
        vis*=mix(penumbra,1.,castVisibility());
    }
    Material m=Material(tint,n,.69,0.,.59+.41*smoothstep(-.07,.43,world.y),0.);
    if(surface==1)m.ao=1.;
    detailSurface(m,px);
    n=m.normal;
    if(weather==3 && surface!=2 && surface!=3 && m.wet==0.){
        float dust=smoothstep(.57,.91,n.y+.18*valueNoise(world.xz*3.));
        m.albedo=mix(m.albedo,vec3(.977,.99,1.),dust*(surface==1?.69:.96));
        m.rough=mix(m.rough,.82,dust);
    }
    float nl=max(dot(n,key_dir),0.);
    float nv=clamp(dot(n,eye),0.,1.);
    vec3 h=normalize(key_dir+eye);
    float nh=max(dot(n,h),0.);
    vec3 albedo=m.albedo*m.albedo;
    vec3 f0=mix(vec3(.04),albedo,m.metal);
    float k=(m.rough+1.)*(m.rough+1.)*.125;
    float g=1./max(.02,4.*mix(nv,1.,k)*mix(nl,1.,k));
    vec3 spec=min(vec3(3.),f0*ggx(nh,m.rough)*g);
    vec3 hemi=mix(bounce,sky,n.y*.5+.5);
    float ao=m.ao*(.76+.24*vis);
    vec3 c=albedo*(hemi*ao+nl*sun*vis)*(1.-.78*m.metal)+spec*sun*nl*vis;
    float fresnel=pow(1.-nv,5.);
    vec3 env=skyLight(reflect(-eye,n));
    if(surface==1 && m.rough<.75){
        env=reflection(n,m.rough);
        float coat=mix(.024,.225,m.wet)+fresnel*(.13+.45*m.wet);
        c=mix(c,env*ao,coat);
    }else if(surface==2 || surface==5){
        c=mix(c,env,.10+.59*fresnel);
    }
    c+=(f0+.43*fresnel)*env*(1.-m.rough)*ao;
    if(surface==9){
        float back=max(0.,dot(-n,key_dir));
        c+=albedo*vec3(.55,.28,.05)*back*vis*(night?.13:1.);
    }
    if(surface==5 && (night || sunset)){
        // Lamps and furnishings at different depths behind the shopfronts.
        vec2 pane=vec2(mod(world.x+2.,4.)-2.,world.y);
        float centre=abs(pane.x)-1.17;
        float lamp=length(vec2(centre,pane.y-1.59));
        float shelf=line(pane.y-.88,.021,max(.008,px))+.41*(1.-smoothstep(.28,.92,pane.y));
        float glow=.28*exp(-lamp*4.)+.91*(1.-smoothstep(.055,.108,lamp));
        c+=vec3(1.,.51,.153)*(night?1.:.56)*(glow+.245*shelf);
    }
    if(surface==3){
        float bulb=1.-smoothstep(.03,.46,abs(world.y-3.13));
        c=mix(vec3(.93,.39,.09),vec3(3.,1.98,.65),bulb)*(night?1.1:.88);
    }else if(world.z<0. && (night || sunset)){
        // Match the exact poles used by Builder::scenery, including the
        // shortened row of lights on the smaller islands.
        float x=(floor(world.x/4.86)+.5)*4.86;
        if(abs(x)<radius+1.){
            float arc=radius+1.34;
            vec3 toLamp=vec3(x,3.13,-sqrt(arc*arc-x*x))-world;
            float d2=max(dot(toLamp,toLamp),.01);
            vec3 L=toLamp*inversesqrt(d2);
            float pool=(night?2.45:.66)*(1.-smoothstep(8.,23.,d2))/(.96+.38*d2);
            float shine=pow(max(0.,dot(n,normalize(eye+L))),mix(14.,98.,m.wet));
            float diffuse=.14+max(0.,dot(n,L));
            c+=vec3(1.,.48,.134)*pool*(albedo*diffuse*(surface==9?.62:1.)+shine*(.19+1.8*m.wet));
            // Integrate glow around the projected pole. The forward test
            // prevents it bleeding through the foreground and nearby props.
            float depth=dot(toLamp,eye);
            vec3 ray=toLamp-eye*depth;
            float radius2=dot(ray,ray);
            c+=vec3(1.,.55,.18)*(night?.345:.105)*smoothstep(-.1,.12,depth)
                 *exp(-radius2*(weather==2?2.45:4.65));
        }
    }
    // Aerial perspective over the distant façades, behind the residents.
    float mist=smoothstep(.46,7.,-world.z-radius)*(weather==2?.244:.092);
    c=mix(c,sky*1.23,mist);
    color=vec4(display(c*exposure),1.);
}
#endif
