#version 300 es
precision highp float;
precision highp int;
in vec2 uv;
in float vertexLight;
in vec3 world,nrm,local,shadow_coord;
out vec4 color;
uniform sampler2D albedo,normal_map,orm,detail_map;
uniform mat4 model;
uniform int surface_id;
uniform highp sampler2DShadow shadow_map;
uniform ivec3 maps;
uniform int quality,kind,light_id,style;
uniform bool shadows;
uniform vec3 key_dir;
uniform vec4 tint;
uniform vec2 material;
uniform float exposure;
const vec3 V=vec3(0.,0.,1.);

float sat(float v){return clamp(v,0.,1.);}
float sq(float v){return v*v;}
vec3 safe(vec3 v){return v*inversesqrt(max(dot(v,v),1.e-16));}
vec3 unpackColor(vec3 c){return pow(max(c,vec3(0.)),vec3(2.2));}
vec3 display(vec3 c){
    c=max(c*exposure,vec3(0.));
    // Keep the mid-tones intact and give overbright rim lights a soft shoulder.
    c=min(c,vec3(.75))+.25*(1.-exp(-4.*max(c-.75,vec3(0.))));
    return pow(c,vec3(1./2.2));
}
// Cotangent frame from derivatives. Mirrored UV islands keep their handedness.
vec3 mappedNormal(vec3 n){
    vec3 dp1=dFdx(world),dp2=dFdy(world);
    vec2 a=dFdx(uv),b=dFdy(uv);
    vec3 p=cross(dp2,n),q=cross(n,dp1);
    vec3 t=p*a.x+q*b.x,s=p*a.y+q*b.y;
    float w=max(dot(t,t),dot(s,s));
    vec3 nm=texture(normal_map,uv).xyz*2.-1.;
    float amount=kind==1?.18:kind==2?.27:.56;
    return safe(n+amount*(t*nm.x+s*nm.y)*inversesqrt(max(w,1.e-20)));
}
// In the original material tiles RG are slopes, B is pigment, A roughness.
// Triplanar sampling also covers procedural shapes without authored UVs.
void weave(inout vec3 n, inout vec3 base, inout float rough, float packedRoughness){
    bool skin=surface_id==0, wool=surface_id==3;
    vec3 local_n=transpose(mat3(model))*n;
    vec3 weights=local_n*local_n;
    weights*=weights;
    weights/=max(dot(weights,vec3(1.)),.0001);
    vec3 q=local*(skin?2.36:wool?1.50:2.17);
    vec4 x=texture(detail_map,q.zy);
    vec4 y=texture(detail_map,q.xz);
    vec4 z=texture(detail_map,q.xy);
    vec3 slopes=weights.x*vec3(.5,x.gr)+weights.y*vec3(y.r,.5,y.g)+weights.z*vec3(z.rg,.5);
    vec2 fiber=weights.x*x.ba+weights.y*y.ba+weights.z*z.ba;
    vec3 dp=mat3(model)*(slopes*2.-1.);
    n=safe(n+(dp-n*dot(n,dp))*(skin?.075:wool?.27:.16));
    base*=1.+(fiber.x*2.-1.)*(skin?.037:wool?.26:.17);
    rough=clamp(mix(rough,fiber.y*packedRoughness,skin?.38:.66),.26,.98);
}
float shade(vec3 n){
    if(!shadows || any(lessThan(shadow_coord,vec3(.003))) || any(greaterThan(shadow_coord,vec3(.997))))return 1.;
    float depth=shadow_coord.z-.00070-.0022*(1.-sat(dot(n,key_dir)));
    // Separable 1:2:1 shadow tent. Adjacent taps share the hardware's
    // bilinear depth comparison, so the 3x3 footprint takes four fetches.
    vec2 size=vec2(textureSize(shadow_map,0));
    vec2 q=shadow_coord.xy*size;
    vec2 base=floor(q+.5);
    vec2 f=q-base+.5;
    vec2 w0=3.-2.*f, w1=1.+2.*f;
    vec2 a=(base-.5+(2.-f)/w0-1.)/size;
    vec2 b=(base-.5+f/w1+1.)/size;
    float lit=texture(shadow_map,vec3(a,depth))*w0.x*w0.y
             +texture(shadow_map,vec3(b.x,a.y,depth))*w1.x*w0.y
             +texture(shadow_map,vec3(a.x,b.y,depth))*w0.x*w1.y
             +texture(shadow_map,vec3(b,depth))*w1.x*w1.y;
    return mix(kind==1?.61:.36,1.,lit/16.);
}
float fleck(vec3 p){
    vec3 v=fract(floor(p)*vec3(.1031,.1030,.0973));
    v+=dot(v,v.yzx+33.33);
    return fract((v.x+v.y)*v.z)-.5;
}
float grain(vec3 p){
    // Fade the two object-space octaves independently as the head recedes.
    float footprint=length(fwidth(p));
    float fine=1.-smoothstep(.004,.012,footprint);
    return mix(fleck(p*87.),fleck(p*214.),fine)*(1.-smoothstep(.010,.027,footprint));
}
vec3 specular(vec3 n,vec3 l,vec3 f0,float rough){
    vec3 h=safe(V+l);
    float nv=max(n.z,.02),nl=sat(dot(n,l)),nh=sat(dot(n,h));
    float a2=sq(sq(rough));
    float d=a2/(3.14159265*sq(nh*nh*(a2-1.)+1.));
    float k=sq(rough+1.)*.125;
    float g=nl/(4.*mix(nv,1.,k)*mix(nl,1.,k));
    vec3 f=f0+(1.-f0)*pow(1.-sat(h.z),5.);
    return min(d*g*f,vec3(.87));
}
// One broad translucent ribbon along the locks. The tangent is projected
// into the current surface plane, avoiding seams at mirrored UV islands.
float satin(vec3 n,vec3 h,float rough,float nl){
    vec3 down=-model[1].xyz;
    vec3 tangent=safe(down-dot(n,down)*n);
    float a=dot(tangent,h)-.115;
    float width=.070+.145*rough;
    float lobe=exp2(-sq(a/width));
    float arc=lobe*(.84+.49*lobe*lobe*lobe)*sq(sat(dot(n,h)))*smoothstep(-.19,.47,nl);
    float stripe=dot(n,vec3(-.22,.91,.39))-.72;
    float band=exp2(-sq(stripe)*51.)*sat(n.z);
    return mix(arc,band,.32);
}
// Two rectangular luminaires, broken by the mullion of the studio window.
float windows(vec3 r,float rough){
    vec2 d=abs(vec2(abs(r.x+.47)-.155,r.y-.50));
    vec2 w=vec2(.124,.40);
    float s=.017+rough*rough*.115;
    vec2 pane=1.-smoothstep(w-s,w+s,d);
    return pane.x*pane.y*smoothstep(.05,.46,r.z);
}
#ifndef SATIN_ONLY
// Colours are authored in display space for the five low-resolution looks.
// Keep their light ramps separate from the linear HDR material path.
vec3 pixelLight(float k){
    if(style==8)return k<.03?vec3(.63,.53,.56):vec3(1.05,1.,.975);
    if(style==9)return k<-.17?vec3(.49,.43,.70):
        k<.29?vec3(.78,.66,.82):k<.83?vec3(1.,.96,.98):vec3(1.13,1.08,1.04);
    if(style==10)return vec3(k<.08?.54:1.14);
    return vec3(k<-.16?.42:k<.32?.76:1.22);
}
// The RDP interpolates across one triangle of the texel quad, with
// five fractional bits. Approximate a 32x32 tile (2 KiB in RGBA16).
// A composite face packs several small decals. Use a smaller mip for
// distant faces so single-pixel mouths don't disappear between texels.
vec4 rdpTexture(){
    vec2 size=vec2(textureSize(albedo,0));
    float side=kind==7?256.:32.;
    if(kind==7){
        vec2 span=fwidth(uv);
        float footprint=max(span.x,span.y);
        if(footprint>.0105)side=128.;
        if(footprint>.021)side=64.;
    }
    float lod=max(0.,ceil(log2(max(size.x,size.y)/side)));
    size=max(vec2(1.),floor(size*exp2(-lod)));
    vec2 p=uv*size-.5;
    vec2 w=floor(fract(p)*32.)/32.;
    vec2 corner=floor(p)+.5;
    float dir=1.;
    if(w.x+w.y>1.){
        corner+=1.;
        w=1.-w;
        dir=-1.;
    }
    vec4 a=textureLod(albedo,corner/size,lod);
    vec4 b=textureLod(albedo,(corner+vec2(dir,0.))/size,lod);
    vec4 c=textureLod(albedo,(corner+vec2(0.,dir))/size,lod);
    // Model the colour precision of a 16-bit tile before filtering.
    // Keep the face and transparent layers premultiplied and antialiased.
    if(kind!=7 && kind!=8){
        a.rgb=floor(a.rgb*31.+.5)/31.;
        b.rgb=floor(b.rgb*31.+.5)/31.;
        c.rgb=floor(c.rgb*31.+.5)/31.;
    }
    return a+(b-a)*w.x+(c-a)*w.y;
}

// Authored in display space, bypassing modern PBR/cloth normal maps.
// These are approximations of the available stages, not hardware emulation.
vec3 consoleMaterial(vec3 base, vec3 n){
    bool hair=kind==2||kind==3;
    float nl=dot(n,key_dir),facing=sat(n.z);
    float nh=sat(dot(n,safe(V+key_dir)));
    float rim=sq(1.-facing);
    float lit=shade(n);
    vec3 lamp=light_id==2?vec3(1.09,.92,.78):light_id==3?vec3(.75,.82,1.05):
              light_id==1?vec3(1.02,1.02,.98):vec3(1.);
    // The ink is printed over skin. A white gloss here would erase the eyes.
    if(kind==7)return base*mix(.89,1.,lit)*mix(vec3(1.),lamp,.4);
    vec3 diffuse, shine=vec3(0.);
    float pale=smoothstep(.55,1.,max(base.r,max(base.g,base.b)));
    float fiber=(kind==3?.27:1.)*(1.-.6*pale);
    if(style==4){
        // Wii GX: interpolated vertex light and a TEV-like additive gloss.
        diffuse=mix(vec3(.66,.53,.44),vec3(1.15,1.10,1.04),vertexLight);
        float gloss=sq(sq(sq(nh)));
        float weight=hair?.28*fiber:kind==1?.032:kind==4?.096:.18;
        shine=vec3(1.,.88,.75)*weight*gloss*mix(gloss,1.,.18);
    }else if(style==5){
        // PICA200: two compact lighting curves, akin to a diffuse and a
        // Fresnel lookup. Stronger separation on the 400x240 upper display.
        float d=.72*smoothstep(-.4,.74,nl)+.28*smoothstep(-.06,.17,nl);
        diffuse=mix(vec3(.56,.57,.67),vec3(1.10,1.07,1.04),d);
        float glint=smoothstep(.90,.99,nh);
        float edge=smoothstep(.05,.70,rim);
        shine=vec3(.68,.89,1.)*edge*(hair?.16:.11)
             +vec3(1.,.96,.89)*glint*(hair?.17*fiber:kind==1?.013:.072);
    }else if(style==3){
        // Wii U: a warm satin arc across the crown, with stable object-space
        // grain only inside the reflection. The beard has a much dimmer arc.
        diffuse=mix(vec3(.59,.47,.54),vec3(1.10,1.045,1.),smoothstep(-.68,.78,nl));
        if(hair){
            float d=dot(n,safe(vec3(key_dir.x*.49,.94,.40)))-.72;
            float band=exp2(-sq(d)*61.)*facing*smoothstep(-.34,.4,nl);
            float flecks=quality==2?grain(local):0.;
            shine=vec3(1.,.83,.69)*fiber*(band*(.24+.15*flecks)+.07*sq(nh));
        }else if(kind==1){
            diffuse+=vec3(.057,.017,.007)*facing;
            vec2 q=(vec2(abs(uv.x-.5),uv.y)-vec2(.168,.528))*vec2(11.,16.);
            diffuse*=1.+vec3(.09,-.13,-.11)*exp2(-dot(q,q))*smoothstep(1.13,1.47,local.y);
        }else{
            shine=vec3(.17,.14,.12)*sq(sq(sq(sq(nh))))+vec3(.11)*rim;
        }
    }else{
        // Switch: wider wrap and a clean, neutral studio edge, with broad
        // softbox reflections on hard surfaces and a restrained hair sheen.
        diffuse=mix(vec3(.70,.71,.79),vec3(1.074,1.06,1.047),smoothstep(-.81,.73,nl));
        float hard=kind==5||kind==6||kind==8?1.:0.;
        shine=vec3(.77,.90,1.)*rim*(.09+.1*hard)
             +vec3(.98,.96,1.)*sq(sq(sq(nh)))*(hair?.095*fiber:.024+.083*hard);
        if(hard>.5)shine+=vec3(.18,.22,.24)*windows(reflect(-V,n),.34);
    }
    vec3 c=base*diffuse*mix(.72,1.,lit)+shine*lit;
    return c*lamp*sqrt(exposure);
}
// Analytic bands use only the broad geometric normal. Pixel footprint
// antialiasing keeps the edge sharp without printing cloth grain on skin.
float band(float x,float cut){
    float delta=clamp(.65*fwidth(x),.006,.07);
    return smoothstep(cut-delta,cut+delta,x);
}
vec3 illustration(vec3 base, vec3 n){
    bool hair=kind==2||kind==3;
    float facing=sat(n.z),nl=dot(n,key_dir),lit=shade(n);
    vec3 lamp=light_id==2?vec3(1.09,.88,.70):light_id==3?vec3(.68,.77,1.04):
        light_id==1?vec3(1.025,1.02,.985):vec3(1.);
    // The mask already has inked lashes, brows and a nose stroke.
    if(kind==7)return base*mix(vec3(1.),lamp,.45)*mix(.94,1.,lit);
    float key=nl+(kind==1?.13:0.);
    float a=band(key,-.21), b=band(key,.24), c=band(key,.77);
    vec3 low=kind==1?vec3(.74,.53,.58):vec3(.45,.37,.62);
    vec3 mid=kind==1?vec3(.94,.74,.71):vec3(.76,.67,.87);
    vec3 bright=vec3(1.035,1.,.992);
    vec3 tint=mix(mix(low,mid,a),bright,b);
    tint+=vec3(.084,.065,.044)*c;
    // Keep cast shadows separate from the terminator.
    float penumbra=(1.-smoothstep(.65,.94,lit))*smoothstep(.05,.35,nl);
    tint*=mix(vec3(1.),vec3(.87,.75,.80),penumbra);
    vec3 rgb=base*tint*lamp;
    float nh=sat(dot(n,safe(V+key_dir)));
    vec3 warm=vec3(1.,.83,.56)*lamp;
    if(hair){
        // A curved ribbon across the locks with two widths and a centre glint.
        float arc=abs(dot(n,safe(vec3(key_dir.x*.36,.96,.43)))-.75);
        float highlight=(1.-band(arc,.092))*.18+(1.-band(arc,.037))*.088;
        rgb+=warm*(kind==3?.22:1.)*highlight*smoothstep(.57,.84,nh)*facing;
    }else if(kind==6||kind==8||kind==5){
        rgb+=warm*(.16*band(nh,.91)+.26*band(nh,.973));
    }else if(kind==4){
        rgb+=vec3(.052,.058,.096)*band(nh,.94);
    }else if(kind==1){
        vec2 q=(vec2(abs(uv.x-.5),uv.y)-vec2(.168,.528))*vec2(11.,16.);
        float cheek=exp2(-dot(q,q))*smoothstep(1.13,1.47,local.y);
        rgb*=1.+vec3(.06,-.15,-.10)*cheek;
    }
    float back=dot(n,safe(vec3(-key_dir.x,.56,-.44)));
    float rim=band(back,.32)*(1.-band(facing,.40));
    rgb+=rim*(light_id==2?vec3(.29,.145,.05):vec3(.11,.18,.26));
    return rgb*sqrt(exposure);
}
#endif
#ifndef SATIN_ONLY
// Rectangular studio emitters. Intersect the reflected viewing ray with the
// local plane of each softbox, broadening its edges by the roughness cone.
float panel(vec3 ray, vec3 centre, vec2 extent, float spread) {
    vec3 n=safe(centre), u=safe(cross(n,vec3(0.,1.,0.)));
    float plane=dot(n,ray);
    vec3 q=world+ray*(dot(centre-world,n)/max(.001,plane))-centre;
    vec2 p=vec2(dot(q,u),dot(q,cross(u,n)));
    vec2 d=abs(p)-extent;
    float blur=.013+2.6*spread*spread;
    float edge=length(max(d,vec2(0.)))+min(max(d.x,d.y),0.);
    float lit=1.-smoothstep(-blur,blur,edge);
    float mullion=smoothstep(.012,.026+blur*.36,abs(p.x));
    return lit*smoothstep(.02,.24,plane)*mix(mullion,1.,smoothstep(.15,.55,spread));
}
float studioShadow(vec3 n){
    if(!shadows || any(lessThan(shadow_coord,vec3(.012))) || any(greaterThan(shadow_coord,vec3(.988))))return 1.;
    vec2 inverseSize=1./vec2(textureSize(shadow_map,0));
    float bias=(.69+2.25*(1.-sat(dot(n,key_dir))))*inverseSize.x;
    vec3 p=shadow_coord-vec3(0.,0.,bias);
    float vis=texture(shadow_map,p)*2.;
    vec2 axis=vec2(.274,.963);
    for(int j=0;j<12;j++){
        float radius=sqrt((float(j)+.5)/12.)*(kind==1?7.2:4.7);
        vis+=texture(shadow_map,p+vec3(axis*radius*inverseSize,0.));
        axis=mat2(-.73737,.67549,-.67549,-.73737)*axis;
    }
    return vis/14.;
}
// Linear light with a neutral toe and an extended highlight roll-off.
vec3 film(vec3 light){
    vec3 c=max(light*exposure,vec3(0.));
    float peak=max(max(c.r,c.g),c.b);
    float over=max(peak-.67,0.);
    float mapped=min(peak,.67)+.33*(1.-exp(-3.03*over));
    c*=mapped/max(peak,1.e-6);
    c=mix(c,vec3(mapped),.32*(1.-exp(-over*.91)));
    return pow(c,vec3(.454545));
}
vec4 photograph(vec3 base, vec3 n, float rough, float metal, float occ, float alpha,
                vec3 sun, vec3 sky, vec3 floorLight, vec3 edgeLight, float micro){
    vec3 light=safe(key_dir);
    vec3 v=V;
    vec3 second=safe(vec3(-light.x*1.35,.49,-.65));
    float face=sat(n.z), edge=sq(1.-face);
    float nl=dot(n,light), kick=sat(dot(n,second));
    bool skin=kind==1, locks=kind==2||kind==3, cloth=kind==4;
    float transmission=skin?.42:locks?.16:.11;
    float diff=sat((nl+transmission)/(1.+transmission));
    float shadow=quality==2?studioShadow(n):1.;
    float direct=mix(skin?.23:.12,1.,shadow);
    vec3 a=unpackColor(base);
    float pale=smoothstep(.45,.94,max(max(base.r,base.g),base.b));
    float side=sat(n.x*(light.x<0.?1.:-1.));
    // Sky dome, broad fill card and irradiance from the warm floor.
    vec3 indirect=mix(floorLight*.203,sky*.30,sat(n.y*.58+.5));
    indirect+=vec3(.027,.025,.033)+.075*sky*side*face;
    vec3 key=sun*diff*direct*1.14;
    if(light_id==0){
        key*=vec3(1.05,1.,.945);
        edgeLight=vec3(.65,.94,1.39);
    }
    if(kind==7){
        // Ink and brows retain their printed colour; no mirror over the pupil.
        vec3 pigment=a*(indirect+.23+sun*.63*mix(.55,1.,direct)*(.68+.32*diff));
        return vec4(film(pigment),alpha);
    }
    vec3 reflection=reflect(-v,n);
    float silk=cloth&&surface_id!=4?.26:1.;
    vec3 spec=vec3(0.);
    vec3 ambient=indirect;
    if(skin){
        // Wavelength-dependent wrap: red light travels farther below the skin.
        vec3 through=vec3(.45,.15,.082)*sq(sat(.69-.52*nl))*(.6+.4*face);
        through+=vec3(.24,.082,.032)*(1.-shadow)*diff;
        ambient+=through+vec3(.074,.042,.030)*face;
        vec2 cheek=(vec2(abs(uv.x-.5),uv.y)-vec2(.155,.54))*vec2(10.3,14.);
        float blush=exp2(-dot(cheek,cheek))*smoothstep(1.22,1.54,local.y);
        a*=1.+vec3(.13,-.23,-.15)*blush;
        rough=clamp(rough*.86,.43,.70);
    }
    vec3 rgb=a*(ambient+key)*(1.-.77*metal);
    if(locks){
        // Two shifted anisotropic lobes follow the comb. Frequencies are
        // evaluated in object space so a camera turn does not move the grain.
        vec3 axis=safe(model[1].xyz+.23*model[0].xyz*sin(local.x*4.+.55));
        vec3 T=safe(axis-n*dot(axis,n));
        vec3 H=safe(light+v);
        float fibre=local.x*188.+local.y*39.+local.z*52.;
        float line=sin(fibre+.87*sin(fibre*.33)+4.*local.y)*exp2(-.65*sq(fwidth(fibre)));
        float d=dot(T,H)+.074+.014*line+.026*micro;
        float core=exp2(-sq(d/.119)), halo=exp2(-sq((d+.20)/.28));
        float energy=sq(sat(dot(n,H)))*smoothstep(-.21,.39,nl)*direct;
        vec3 dye=mix(vec3(.92,.69,.52),base,.46);
        float amount=(kind==3?.34:1.)*(1.-.66*pale);
        spec+=sun*energy*amount*(core*(.116*dye+.039)+halo*.105*dye)*(1.+.42*micro+.13*line);
        rgb*=1.+.15*micro+.027*line;
        rgb+=.025*a*sky*sat(n.y);
        spec+=edgeLight*.083*sq(kick);
    }else{
        vec3 f0=mix(vec3(skin?.019:.043),a,metal);
        spec=specular(n,light,f0,rough)*sun*direct*silk;
        spec+=specular(n,safe(vec3(.84,.34,.65)),f0,rough)*sky*.28*silk;
        if(cloth){
            float velvet=sq(1.-face)*(.48+.52*diff);
            spec+=velvet*(.105*sky+.34*base)*rough;
        }
        if(quality==2){
            float pane=panel(reflection,light*2.7,vec2(.68,1.07),rough);
            float card=panel(reflection,vec3(2.35,.55,.69),vec2(.33,1.42),rough);
            vec3 env=mix(.26*floorLight,sky,smoothstep(-.36,.63,reflection.y));
            vec3 fresnel=mix(f0,vec3(1.),pow(1.-face,5.));
            float strength=skin?.33:silk;
            spec+=strength*fresnel*(.32*env+(pane*sun*2.85+card*sky*1.75)*direct)*sq(1.-rough);
            if(kind==8){
                // Even a flat spectacle lens has a weak convex outer surface.
                vec3 lensRay=safe(reflection+vec3(1.15*world.xy,0.));
                float glint=panel(lensRay,vec3(-.84,.77,2.54),vec2(.32,1.),.14);
                spec+=sky*(.096+.43*glint+.2*edge);
                alpha=min(1.,alpha+.115*glint);
            }
        }
    }
    vec3 rim=edgeLight*(.14*sq(kick)*base+(.32*edge+.064)*kick);
    if(skin)rim+=vec3(.45,.135,.043)*sq(kick);
    if(light_id==2)rim+=vec3(.48,.15,.046)*edge*sat(-n.x);
    return vec4(film((rgb+spec+rim)*occ),alpha);
}
#endif
void main(){
#ifdef SATIN_ONLY
    vec4 paint=maps.x!=0?texture(albedo,uv):vec4(1.);
#else
    vec4 paint=vec4(1.);
    if(maps.x!=0){
        if(style==7)paint=rdpTexture();
        else if(style>=8&&style<=11&&kind==7){
            // Integrate four sub-pixel samples on the projected surface.
            // A single isotropic mip bleeds thin lips into the cheeks.
            vec2 dx=.25*dFdx(uv),dy=.25*dFdy(uv);
            paint=.25*(texture(albedo,uv+dx+dy,-1.)+texture(albedo,uv-dx+dy,-1.)
                      +texture(albedo,uv+dx-dy,-1.)+texture(albedo,uv-dx-dy,-1.));
        }else paint=texture(albedo,uv);
    }
#endif
    // The mask's mip chain was built premultiplied. Recover straight colour
    // for the shared source-alpha blend without dark fringes on light ink.
    if(kind==7&&maps.x!=0)paint.rgb=min(paint.rgb/max(paint.a,.0039),vec3(1.));
#ifndef SATIN_ONLY
    if(style>=8&&style<=11&&kind==7&&maps.x!=0){
        // Below a pixel, the mask mip stores coverage, not the desired ink
        // intensity. Emphasise dark lines without outlining white highlights.
        float dark=1.-smoothstep(.24,.76,dot(paint.rgb,vec3(.21,.72,.07)));
        float small=smoothstep(.009,.046,max(fwidth(uv.x),fwidth(uv.y)));
        float threshold=mix(.62,.27,small);
        float coverage=smoothstep(.045,threshold,paint.a);
        paint.a=mix(paint.a,coverage,dark);
        paint.rgb*=1.-.24*dark;
    }
#endif
    float alpha=tint.a*paint.a;
    vec3 base=paint.rgb*tint.rgb;
    if((quality==0&&(style<7||style==12))||style==2){
        if(alpha<.009)discard;
        color=vec4(base,alpha);
        return;
    }
    vec3 n=safe(nrm);
    // Evaluate screen derivatives outside non-uniform flow control.
    vec3 face=cross(dFdx(world),dFdy(world));
    if(dot(n,n)<.1)n=safe(face.z<0.?-face:face);
#ifndef SATIN_ONLY
    if(style==7){
        if(alpha<.009)discard;
        // A single directional key plus cool ambient. Use more flat-
        // shaded facets for outfits, Gouraud gradients on rounded skin.
        float flatLight=sat(dot(safe(face.z<0.?-face:face),key_dir));
        float light=mix(vertexLight,flatLight,kind==1?.40:kind==7?0.:.80);
        vec3 ambient=vec3(.53,.53,.66);
        vec3 sun=vec3(.71,.66,.47);
        if(light_id==2){ambient=vec3(.55,.41,.53);sun=vec3(.78,.60,.36);}
        if(light_id==3){ambient=vec3(.39,.42,.59);sun=vec3(.56,.59,.63);}
        vec3 c=base*(ambient+sun*light);
        if(kind==7){
            // Preserve printed black strokes and glasses at a few pixels.
            c=base*mix(.84,1.,light);
            alpha=mix(alpha,smoothstep(.04,.77,alpha),.72);
        }
        if(kind==2)c+=vec3(.12,.10,.08)*light*light;
        color=vec4(c,alpha);
        return;
    }
    if(style>=3 && style<=6){
        vec3 c=consoleMaterial(base,n);
        if(alpha<.009)discard;
        color=vec4(c,alpha);
        return;
    }
    if(style>=8&&style<=11){
        if(alpha<.009)discard;
        float nl=dot(n,key_dir);
        vec3 c=base*pixelLight(nl);
        if(kind==2||kind==3){
            // Reserve the brightest palette entry for the hair ribbon.
            float y=dot(c,vec3(.21,.72,.07));
            float cap=style==9?.75:.65;
            c*=cap/max(cap,y);
            if(kind==2)c+=vec3(.31,.24,.14)*step(.925,dot(n,safe(V+key_dir)));
        }
        if(kind==7)c=base;
        // A seam of shade where the sleeves and legs turn away.
        if(kind==4){
            if(n.z<.75)c*=.60;
            // Keep warm clothes on the red OBJ ramp, away from skin.
            if(style==8 && c.r>c.g*1.65 && c.g>c.b)c.g*=.46;
        }
        color=vec4(c,alpha);
        return;
    }
    if(style==1){
        vec3 rgb=illustration(base,n);
        if(alpha<.009)discard;
        color=vec4(rgb,alpha);
        return;
    }
#endif
    bool hd=quality==2;
    vec3 packedMat=hd&&maps.z!=0?texture(orm,uv).rgb:vec3(1.);
    if(hd&&maps.y!=0)n=mappedNormal(n);
    float rough=clamp(material.x*packedMat.g,.26,.98);
    if(surface_id>=0)weave(n,base,rough,packedMat.g);
    bool hair=kind==2||kind==3;
    float micro=hd&&hair?grain(local):0.;
    if(alpha<.009)discard;
    float metal=sat(material.y*packedMat.b);
    float occ=mix(.53,1.,packedMat.r);
    float nl=dot(n,key_dir),facing=sat(n.z);
    float edge=sq(1.-facing);
    float lit=shade(n);
    vec3 direct=vec3(1.055,.99,.916);
    vec3 sky=vec3(.79,.92,1.12);
    vec3 bounce=vec3(.97,.70,.65);
    vec3 rim=vec3(.77,.92,1.12);
    if(light_id==1){
        direct=vec3(1.13,1.07,.95); sky=vec3(.67,.89,1.24); bounce=vec3(.82,.94,.71);
    }else if(light_id==2){
        direct=vec3(1.45,.78,.42); sky=vec3(.87,.64,1.02); bounce=vec3(1.06,.53,.42); rim=vec3(1.7,.76,.32);
    }else if(light_id==3){
        direct=vec3(.59,.78,1.22); sky=vec3(.32,.44,.89); bounce=vec3(.69,.40,.65); rim=vec3(.41,.78,1.76);
    }
#ifndef SATIN_ONLY
    if(style==12){
        color=photograph(base,n,rough,metal,occ,alpha,direct,sky,bounce,rim,micro);
        return;
    }
#endif
    if(kind==7){
        // Ink is printed on the face. Avoid white specular lobes on black eyes.
        vec3 ink=base*mix(vec3(.90),vec3(1.),sat(nl+.38))*mix(.89,1.,lit);
        color=vec4(ink*mix(vec3(1.),direct,.16),alpha);
        return;
    }
    vec3 h=safe(key_dir+V);
    vec3 baseLin=unpackColor(base);
    vec3 fill=mix(bounce,sky,sat(.50+.60*n.y));
    float wrap=kind==1?.34:.16;
    float diffuse=sat((nl+wrap)/(1.+wrap));
    // Contrast the sky fill with a warm key and reflected floor light.
    vec3 light=fill*.245+vec3(.028,.026,.036)+direct*(1.09*diffuse*lit);
    light+=bounce*.106*sq(sat(-n.y));
    float back=sat(dot(n,safe(vec3(-key_dir.x,.56,-.44))));
    float kicker=back*(1.-facing);
    float line=smoothstep(.22,.85,back)*sq(1.-facing);
    if(kind==1){
        // Warm diffusion under grazing light and a soft cool-side fill.
        float scatter=(1.-diffuse*lit)*(.58+.42*facing);
        light+=vec3(.29,.106,.075)*scatter;
        light+=vec3(.19,.064,.038)*edge+sky*.048*facing;
        // The two head packs share a face chart. Place the warm bounce just
        // below either eye, independent of the yaw, keeping limbs neutral.
        vec2 q=(vec2(abs(uv.x-.5),uv.y)-vec2(.168,.528))*vec2(11.,16.);
        float cheek=exp2(-dot(q,q))*smoothstep(1.13,1.47,local.y);
        light*=1.+vec3(.11,-.155,-.139)*cheek;
    }
    vec3 c=baseLin*light*(1.-metal*.65);
    vec3 refl=vec3(0.);
    if(hair){
        // Dyed satin responds to the direction of the comb, not the isotropic
        // GGX lobe used for skin or metal. Attenuate glints on very pale hair.
        float pale=smoothstep(.65,1.,max(base.r,max(base.g,base.b)));
        float band=satin(n,h,rough,nl)*(1.+micro*.73)*lit;
        vec3 tintLight=mix(vec3(.132,.088,.053)+.32*baseLin,vec3(.12,.11,.093),pale);
        refl=direct*band*tintLight*(kind==3?.21:1.);
        c*=1.+micro*(kind==3?.18:.074);
        c+=sky*(.006+.14*baseLin)*sat(n.y);
        // Coloured second light on the side opposite the main reflection.
        float softbox=sq(sq(sat(dot(n,safe(vec3(.91,.42,.13))))));
        refl+=rim*softbox*(.041+.095*baseLin)*(kind==3?.14:1.);
    }else{
        vec3 f0=mix(vec3(kind==1?.021:.038),baseLin,metal);
        float nh=sat(dot(n,h));
        if(hd){
            refl=direct*lit*specular(n,key_dir,f0,rough);
            refl+=sky*.28*specular(n,safe(vec3(.84,.24,.67)),f0,rough);
        }else{
            float gloss=sq(sq(nh));
            refl=direct*f0*lit*mix(sq(sq(gloss)),gloss,rough)*(.25+.75*(1.-rough));
        }
        if(kind==4){
            // Velvet edge on woven cloth, reduced for glossy leather.
            refl*=surface_id==4?.83:.25;
            c+=(baseLin*.55+sky*.047)*edge*rough;
        }else if(kind==6||kind==8||metal>.01||surface_id==4){
            vec3 r=reflect(-V,n);
            float pane=windows(r,rough);
            vec3 env=mix(bounce*.17,sky,smoothstep(-.35,.61,r.y));
            refl+=f0*(.47*env+pane*sky*1.72)*(1.-rough);
            if(kind==8){
                // A lens often occupies a single flat polygon. Break up the
                // reflection with two soft strips moving across its surface.
                float u=world.x-world.y*.52+.06*n.x;
                float strip=abs(fract(u*2.9+.68)-.5);
                float shine=1.-smoothstep(.007,.081,strip);
                shine+=.56*(1.-smoothstep(.006,.026,abs(strip-.115)));
                shine*=alpha<.2?1.:.23;
                refl+=sky*(.075+.30*edge+.28*pane+.67*shine);
                alpha=min(1.,alpha+.17*shine);
            }
        }
    }
    c=(c+refl)*occ;
    c+=rim*(kicker*(hair?.16:.23)+line*(hair?.27:.32));
    c+=direct*(.023*sq(sq(sat(n.y))))*lit;
    color=vec4(display(c),alpha);
}
