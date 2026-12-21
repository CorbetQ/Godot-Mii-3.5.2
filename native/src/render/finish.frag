#version 300 es
precision highp float;
precision highp int;
in vec2 uv;
out vec4 color;
uniform highp sampler2D depth_map;
uniform sampler2D scene;
uniform vec2 texel;
uniform int style;
uniform bool ao,bloom,vignette,fxaa;
uniform float blur;
const vec3 weights=vec3(.2126,.7152,.0722);
float luma(vec3 x){return dot(x,weights);}
float depth(vec2 p){return texture(depth_map,p).r;}
vec3 sample_rgb(vec2 p){return texture(scene,p).rgb;}
vec3 smoothEdge(vec3 c){
    vec3 top=sample_rgb(uv+vec2(0.,texel.y));
    vec3 right=sample_rgb(uv+vec2(texel.x,0.));
    vec3 bottom=sample_rgb(uv-vec2(0.,texel.y));
    vec3 left=sample_rgb(uv-vec2(texel.x,0.));
    vec2 gradient=vec2(luma(right-left),luma(top-bottom));
    float strength=length(gradient);
    if(strength<.057) return c;
    vec2 tangent=vec2(gradient.y,-gradient.x)*texel/strength;
    vec3 edge=.5*(sample_rgb(uv+tangent*.7)+sample_rgb(uv-tangent*.7));
    return mix(c,edge,.54*smoothstep(.057,.42,strength));
}
// Compare the two sides of a pixel. An inclined plane has opposite depth
// deltas, whereas a recess has a nearer neighbour on at least one side.
float horizon(float z,vec2 offset){
    float a=z-depth(uv+offset);
    float b=z-depth(uv-offset);
    float nearSide=max(a,b), farSide=min(a,b);
    float crease=nearSide+clamp(farSide,-.012,.012);
    return smoothstep(.0012,.012,crease)*(1.-smoothstep(.028,.070,nearSide));
}
vec4 zoomBlur(vec4 center){
    // Radial shutter follows a camera zoom. Keep the centre under the
    // selection readable, including when a zoom is reversed.
    vec2 d=(uv-.5)*(.0125*clamp(blur,0.,1.));
    vec4 sum=center*4.;
    for(int i=1;i<=3;i++){
        vec2 t=float(i)*d;
        sum+=(texture(scene,uv+t)+texture(scene,uv-t))*float(4-i);
    }
    return sum*.0625;
}
vec3 retro(ivec2 cell){
    vec3 c=texelFetch(scene,cell,0).rgb;
    if(style==7)return floor(c*31.+.5)/31.;
    float dither=float(((cell.x^cell.y)&1)*2+(cell.y&1))*.25-.375;
    // Ink the outside of the silhouette on the native pixel grid, before
    // choosing a palette entry. Interior face masks must retain their colour.
    vec2 p=(vec2(cell)+.5)*texel;
    if(depth(p)>.9999 && min(min(depth(p+vec2(texel.x,0.)),depth(p-vec2(texel.x,0.))),
                              min(depth(p+vec2(0.,texel.y)),depth(p-vec2(0.,texel.y))))<.9999){
        c=vec3(.08,.07,.155);
    }
    if(style==10){
        const vec3 ink[4]=vec3[4](vec3(.061,.19,.16),vec3(.19,.38,.215),vec3(.53,.67,.26),vec3(.79,.88,.40));
        int step_id=int(clamp(floor(luma(c)*3.65+.08+.55*dither),0.,3.));
        return ink[step_id];
    }
    if(style==11)return vec3(clamp(floor(luma(c)*3.6+.55*dither),0.,3.)/3.,0.,0.);
    if(style==8){
        const vec3 palette[16]=vec3[16](
            vec3(.050,.065,.16),vec3(.34,.26,.38),vec3(.70,.46,.38),vec3(.99,.98,.90),
            vec3(.68,.13,.087),vec3(.98,.31,.14),vec3(1.,.60,.31),vec3(1.,.83,.56),
            vec3(.145,.21,.65),vec3(.26,.55,.98),vec3(.51,.81,.99),vec3(.30,.64,.20),
            vec3(.57,.84,.30),vec3(.96,.39,.61),vec3(.50,.29,.69),vec3(.40,.20,.09));
        vec3 result=palette[0];
        float best=8.;
        for(int i=0;i<16;i++){
            vec3 delta=(c+dither*.079-palette[i])*vec3(.92,1.14,.86);
            float d=dot(delta,delta);
            if(d<best){best=d;result=palette[i];}
        }
        return result;
    }
    return floor(c*31.+.5+dither*.53)/31.;
}
void main(){
    if(style>=7){
        float coverage=texture(scene,uv).a;
        color=vec4(retro(ivec2(uv/texel))*coverage,coverage);
        return;
    }
    vec4 center=texture(scene,uv);
    bool moving=blur>.015;
    if(moving)center=zoomBlur(center);
    vec3 c=center.rgb;
    if(fxaa&&!moving)c=smoothEdge(c);
    if(ao&&!moving){
        float z=depth(uv);
        if(z<.99999){
            vec2 r=texel*clamp(.013/texel.y,4.,20.);
            float occlusion=horizon(z,r*vec2(.46,.0))+horizon(z,r*vec2(.0,.46))
                          +horizon(z,r*vec2(.71,.71))+horizon(z,r*vec2(-.71,.71));
            c*=1.-.046*occlusion;
        }
    }
    if(bloom&&!moving){
        vec3 glow=vec3(0.);
        vec2 r=texel*min(.007/texel.y,10.);
        for(int i=0;i<6;i++){
            vec3 tap=sample_rgb(uv+r);
            glow+=tap*smoothstep(.82,.99,luma(tap));
            r=mat2(.5,.866,-.866,.5)*r;
        }
        c+=.012*glow*(1.-c)*smoothstep(.14,.66,luma(c));
    }
    if(vignette){
        vec2 p=uv-.5;
        c*=1.-.087*smoothstep(.12,.57,dot(p,p));
    }
    float coverage=center.a;
    color=vec4(min(c,vec3(coverage)),coverage);
}
