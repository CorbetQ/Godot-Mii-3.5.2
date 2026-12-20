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
    float bias=.00072+.00225*(1.-sat(dot(n,key_dir)));
    vec3 p=shadow_coord-vec3(0.,0.,bias);
    float lit=0.;
    for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){
        lit+=texture(shadow_map,p+vec3(vec2(x,y)*(1.55/1024.),0.));
    }
    return mix(kind==1?.63:.45,1.,lit/9.);
}
float grain(vec3 p){
    // Grain in object space, fading to the average when viewed from afar.
    float fade=1.-smoothstep(.65,2.1,length(fwidth(p)));
    vec3 v=fract(floor(p)*vec3(.1031,.1030,.0973));
    v+=dot(v,v.yzx+33.33);
    return (fract((v.x+v.y)*v.z)-.5)*fade;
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
void main(){
    vec4 paint=maps.x!=0?texture(albedo,uv):vec4(1.);
    float alpha=tint.a*paint.a;
    vec3 n=safe(nrm);
    if(dot(n,n)<.1 || style==7){
        vec3 face=safe(cross(dFdx(world),dFdy(world)));
        n=face.z<0.?-face:face;
    }
    vec3 packedMat=quality==2&&maps.z!=0?texture(orm,uv).rgb:vec3(1.);
    if(quality==2&&maps.y!=0&&style!=7)n=mappedNormal(n);
    vec3 base=paint.rgb*tint.rgb;
    float rough=clamp(material.x*packedMat.g,.26,.98);
    if(surface_id>=0)weave(n,base,rough,packedMat.g);
    if(alpha<.009)discard;
    if(quality==0||style==2){color=vec4(base,alpha);return;}
    float metal=sat(material.y*packedMat.b);
    float occ=mix(.53,1.,packedMat.r);
    float nl=dot(n,key_dir),facing=sat(n.z);
    float edge=sq(1.-facing);
    float lit=shade(n);
    vec3 direct=vec3(1.02,.975,.925);
    vec3 sky=vec3(.875,.945,1.08);
    vec3 bounce=vec3(1.01,.78,.70);
    vec3 rim=vec3(.86,.95,1.);
    if(light_id==1){
        direct=vec3(1.07,1.025,.94); sky=vec3(.72,.93,1.21); bounce=vec3(.89,.97,.85);
    }else if(light_id==2){
        direct=vec3(1.31,.84,.59); sky=vec3(.89,.71,.99); bounce=vec3(1.08,.54,.42); rim=vec3(1.5,.71,.34);
    }else if(light_id==3){
        direct=vec3(.73,.85,1.15); sky=vec3(.52,.63,1.); bounce=vec3(.87,.53,.73); rim=vec3(.50,.84,1.55);
    }
    vec3 baseLin=unpackColor(base);
    // Flat retro palettes still use shape-dependent shading before the
    // pixel-grid pass, so a black eyebrow remains legible over dark skin.
    if(style==1||style>=7){
        float band=style==7?floor(8.*sat(.22+.78*nl))*.125:
            .37*smoothstep(-.19,-.16,nl)+.63*smoothstep(.35,.38,nl);
        vec3 c=base*mix(vec3(.64,.59,.65),vec3(1.06,1.03,.99),band);
        if(style!=7 && kind==2) c+=vec3(.14,.11,.08)*step(.91,dot(n,safe(V+key_dir)));
        color=vec4(c,alpha);
        return;
    }
    if(kind==7){
        // Ink is printed on the face. Avoid white specular lobes on black eyes.
        color=vec4(base*mix(vec3(.87),vec3(1.),sat(nl+.38))*mix(.89,1.,lit),alpha);
        return;
    }
    vec3 fill=mix(bounce,sky,sat(.50+.60*n.y));
    float wrap=kind==1?.47:.28;
    float diffuse=sat((nl+wrap)/(1.+wrap));
    if(style==5) diffuse=mix(diffuse,smoothstep(.14,.21,nl),.27);
    if(style==6) diffuse=mix(diffuse,.8,.25);
    vec3 light=fill*.36+vec3(.08)+direct*(.74*diffuse*lit);
    if(kind==1){
        // Diffuse wrap and warm, thin scattering along the silhouette.
        light+=vec3(.16,.047,.03)*(1.-diffuse);
        light+=vec3(.08,.035,.02)*edge;
    }
    vec3 c=baseLin*light*(1.-metal*.65);
    vec3 refl=vec3(0.);
    if(quality==2){
        vec3 f0=mix(vec3(kind==1?.021:.038),baseLin,metal);
        refl+=direct*lit*specular(n,key_dir,f0,rough);
        refl+=sky*.29*specular(n,safe(vec3(.84,.24,.67)),f0,rough);
        // Long, diffused studio windows reflected on metal and lenses.
        vec3 r=reflect(-V,n);
        float pane=pow(sat(dot(r,safe(vec3(-.69,.67,.49)))),mix(23.,5.,rough));
        refl+=f0*(.4+pane*1.1)*sky*(1.-rough);
    }
    if(kind==2||kind==3){
        float micro=quality==2?grain(local*236.):0.;
        vec3 arc=safe(vec3(-.22,.91,.39));
        float a=dot(n,arc)-.72;
        float band=exp2(-sq(a)*mix(65.,30.,rough))*facing;
        if(style==3) band=exp2(-sq(a)*64.)*facing;
        float highlight=(.68+.54*diffuse)*(1.+micro*.66);
        refl*=.20;
        refl+=(vec3(.077,.059,.046)+.19*baseLin)*band*highlight*lit*(kind==3?.22:1.);
        c*=1.+micro*.052;
    }else if(kind==4){
        refl*=.32;
        c+=baseLin*.09*edge;
    }else if(kind==8){
        refl+=sky*(.16+.42*edge);
    }
    if(style==4) refl*=1.33;
    if(style==3) c+=baseLin*.08*edge;
    float back=sat(dot(n,safe(vec3(-key_dir.x,.56,-.44))));
    c=(c+refl)*occ;
    c+=rim*edge*back*(kind==2?.19:.115);
    color=vec4(display(c),alpha);
}
