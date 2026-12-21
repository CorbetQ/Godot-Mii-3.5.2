#version 300 es
precision highp float;
precision highp int;
in vec2 uv;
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
    if(style==3)return band;
    if(style==4)return .98*pow(sat(dot(n,h)),13.);
    if(style==5)return .47*smoothstep(.12,.79,arc)+.21*band;
    if(style==6)return .64*arc;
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
// Colours are authored in display space for the five low-resolution looks.
// Keep their light ramps separate from the linear HDR material path.
vec3 pixelLight(float k){
    if(style==7){
        float level=floor(12.*sat(.21+.82*k)+.5)/12.;
        return mix(vec3(.43,.48,.64),vec3(1.29,1.22,1.13),level);
    }
    if(style==8)return k<.03?vec3(.63,.53,.56):vec3(1.05,1.,.975);
    if(style==9)return k<-.17?vec3(.49,.43,.70):
        k<.29?vec3(.78,.66,.82):k<.83?vec3(1.,.96,.98):vec3(1.13,1.08,1.04);
    if(style==10)return vec3(k<.08?.54:1.14);
    return vec3(k<-.16?.42:k<.32?.76:1.22);
}
vec3 consoleLight(float k,float facing){
    float rim=(1.-facing)*sq(1.-facing);
    if(style==6)return mix(vec3(.68,.72,.77),vec3(1.09,1.08,1.07),
        smoothstep(-.68,.74,k))+vec3(.12,.15,.17)*rim;
    if(style==4)return mix(vec3(.65,.52,.44),vec3(1.11,1.065,1.02),smoothstep(-.54,.81,k));
    if(style==5)return mix(vec3(.63,.67,.71),vec3(1.065),
        .74*smoothstep(-.31,.64,k)+.26*smoothstep(.03,.13,k));
    return mix(vec3(.56,.47,.53),vec3(1.095,1.04,1.),smoothstep(-.62,.8,k))+vec3(.18,.13,.11)*rim;
}
void main(){
    vec4 paint=maps.x!=0?texture(albedo,uv):vec4(1.);
    // The mask's mip chain was built premultiplied. Recover straight colour
    // for the shared source-alpha blend without dark fringes on light ink.
    if(kind==7&&maps.x!=0)paint.rgb=min(paint.rgb/max(paint.a,.0039),vec3(1.));
    float alpha=tint.a*paint.a;
    vec3 base=paint.rgb*tint.rgb;
    if(quality==0||style==2){
        if(alpha<.009)discard;
        color=vec4(base,alpha);
        return;
    }
    vec3 n=safe(nrm);
    // Evaluate screen derivatives outside non-uniform flow control.
    vec3 face=cross(dFdx(world),dFdy(world));
    if(dot(n,n)<.1 || style==7)n=safe(face.z<0.?-face:face);
    if(style>=7){
        if(alpha<.009)discard;
        float nl=dot(n,key_dir);
        vec3 c=base*pixelLight(nl);
        if(style!=7 && kind==2) c+=vec3(.31,.24,.14)*step(.925,dot(n,safe(V+key_dir)));
        color=vec4(c,alpha);
        return;
    }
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
    if(kind==7){
        // Ink is printed on the face. Avoid white specular lobes on black eyes.
        vec3 ink=base*mix(vec3(.90),vec3(1.),sat(nl+.38))*mix(.89,1.,lit);
        color=vec4(ink*mix(vec3(1.),direct,.16),alpha);
        return;
    }
    vec3 h=safe(key_dir+V);
    if(style==1){
        float band=.42*smoothstep(-.14,-.095,nl)+.58*smoothstep(.40,.445,nl);
        vec3 c=base*mix(vec3(.65,.56,.63),vec3(1.06,1.03,1.),band)*mix(vec3(1.),direct,.47);
        if(kind==2)c+=vec3(.19,.15,.11)*smoothstep(.92,.933,dot(n,h));
        color=vec4(c*mix(.73,1.,lit),alpha);
        return;
    }
    vec3 baseLin=unpackColor(base);
    vec3 fill=mix(bounce,sky,sat(.50+.60*n.y));
    float wrap=kind==1?.34:.16;
    float diffuse=sat((nl+wrap)/(1.+wrap));
    vec3 light=fill*.29+vec3(.042)+direct*(.96*diffuse*lit);
    if(style>=3){
        vec3 classic=consoleLight(nl,facing);
        light=classic*classic*mix(vec3(1.),direct,.59)*mix(.65,1.,lit);
    }
    float back=sat(dot(n,safe(vec3(-key_dir.x,.56,-.44))));
    float kicker=back*(1.-facing);
    if(kind==1){
        // Warm diffusion under grazing light and a soft cool-side fill.
        float scatter=(1.-diffuse*lit)*(.58+.42*facing);
        if(style==0){
            light+=vec3(.25,.098,.061)*scatter;
            light+=vec3(.17,.067,.044)*edge+sky*.062*facing;
        }
        // The two head packs share a face chart. Place the warm bounce just
        // below either eye, independent of the yaw, keeping limbs neutral.
        vec2 q=(vec2(abs(uv.x-.5),uv.y)-vec2(.168,.528))*vec2(11.,16.);
        float cheek=exp2(-dot(q,q))*smoothstep(1.13,1.47,local.y);
        light*=1.+vec3(.12,-.129,-.134)*cheek;
        if(style==3)light+=vec3(.09,.046,.017)*facing;
    }
    vec3 c=baseLin*light*(1.-metal*.65);
    vec3 refl=vec3(0.);
    if(hair){
        // Dyed satin responds to the direction of the comb, not the isotropic
        // GGX lobe used for skin or metal. Attenuate glints on very pale hair.
        float pale=smoothstep(.65,1.,max(base.r,max(base.g,base.b)));
        float band=satin(n,h,rough,nl)*(1.+micro*.73)*lit;
        vec3 tintLight=mix(vec3(.103,.082,.062)+.25*baseLin,vec3(.12,.11,.093),pale);
        refl=direct*band*tintLight*(kind==3?.21:1.);
        c*=1.+micro*(kind==3?.18:.074);
        c+=sky*(.009+.13*baseLin)*sat(n.y);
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
            c+=(baseLin*.34+sky*.034)*edge*rough;
        }else if(kind==6||kind==8||metal>.01||surface_id==4){
            vec3 r=reflect(-V,n);
            float pane=windows(r,rough);
            vec3 env=mix(bounce*.17,sky,smoothstep(-.35,.61,r.y));
            refl+=f0*(.47*env+pane*sky*1.35)*(1.-rough);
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
    if(style==4)refl*=1.24;
    if(style==6)refl*=.56;
    c=(c+refl)*occ;
    c+=rim*kicker*(hair?.24:.21)*(style==4?.4:1.);
    color=vec4(display(c),alpha);
}
