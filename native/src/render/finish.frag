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
    vec3 c=sample_rgb(uv);
    if(fxaa)c=smoothEdge(c);
    float z=depth(uv);
    if(ao&&z<.99999){
        float occlusion=0.;
        vec2 axis=vec2(.86,.50);
        float radius=clamp(.015/texel.y,5.,24.);
        for(int i=0;i<8;i++){
            axis=mat2(-.7374,.6755,-.6755,-.7374)*axis;
            vec2 delta=axis*texel*radius*(.29+float(i)*.089);
            float dz=z-depth(uv+delta);
            occlusion+=smoothstep(.0016,.012,dz)*(1.-smoothstep(.023,.081,dz));
        }
        c*=1.-.023*occlusion;
    }
    if(bloom){
        vec3 glow=vec3(0.);
        vec2 r=texel*min(.007/texel.y,10.);
        for(int i=0;i<6;i++){
            vec3 tap=sample_rgb(uv+r);
            glow+=tap*smoothstep(.82,.99,luma(tap));
            r=mat2(.5,.866,-.866,.5)*r;
        }
        c+=.0105*glow*(1.-c);
    }
    if(vignette){
        vec2 p=uv-.5;
        c*=1.-.087*smoothstep(.12,.57,dot(p,p));
    }
    float coverage=texture(scene,uv).a;
    color=vec4(min(c,vec3(coverage)),coverage);
}
