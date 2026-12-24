#version 300 es
layout(location=0) in vec3 position;
layout(location=1) in vec3 normal;
layout(location=2) in vec2 st;
layout(location=3) in vec2 weights;
out vec2 uv;
out float vertexLight;
uniform vec3 key_dir;
uniform highp int style,kind;
out vec3 world,nrm,local,shadow_coord;
uniform mat4 model,clip,light_view;
uniform vec4 action; // leg swing, arm swing, left and right arm raise
uniform vec3 joints; // hip height, shoulder height, shoulder width
uniform int limb;
mat2 rotation(float a){
    float c=cos(a), s=sin(a);
    return mat2(c,s,-s,c);
}
void main(){
    vec3 v=position, n=normal;
    // Imported outfits use their authored per-vertex joint weights, while
    // separate procedural limbs can rotate as a rigid unit.
    float leg=limb==3?weights.y:abs(limb)==1?float(limb):0.;
    float arm=limb==3?weights.x:abs(limb)==2?float(limb)*.5:0.;
    if(leg!=0.){
        mat2 r=rotation(leg*action.x);
        v.y-=joints.x;
        v.yz=r*v.yz;
        n.yz=r*n.yz;
        v.y+=joints.x;
    }
    if(arm!=0.){
        mat2 wave=rotation(arm*(arm>0.?action.w:action.z));
        mat2 swing=rotation(-arm*action.y);
        vec2 pivot=vec2(sign(arm)*joints.z,joints.y);
        v.xy-=pivot;
        v.yz=swing*v.yz;
        v.xy=wave*v.xy;
        v.xy+=pivot;
        n.yz=swing*n.yz;
        n.xy=wave*n.xy;
    }
    vec4 p=model*vec4(v,1.);
    // A small camera-space clearance between the reduced hair shell
    // and its fitted forehead. Keep UV seams coincident and the silhouette
    // intact, even on hard edges where vertex normals disagree.
    if(style==7 && kind==2)p.z+=.004;
    gl_Position=clip*p;
    world=p.xyz;
    local=position;
    nrm=mat3(model)*n;
    uv=st;
    vertexLight=0.;
    if(style==4||style==7){
        vec3 unitNormal=nrm*inversesqrt(max(dot(nrm,nrm),1.e-16));
        float diffuse;
        if(style==7){
            // RSP normals use signed bytes. Apply the key at the vertices
            // and let the rasterizer interpolate the 8-bit lighting.
            vec3 normal8=round(unitNormal*127.)/127.;
            diffuse=clamp(dot(normal8,key_dir),0.,1.);
        }else{
            diffuse=clamp(.19+.87*dot(unitNormal,key_dir),0.,1.);
        }
        vertexLight=floor(diffuse*255.+.5)/255.;
    }
    shadow_coord=style==12?(light_view*p).xyz*.5+.5:vec3(0.);
}
