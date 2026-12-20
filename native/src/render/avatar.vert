#version 300 es
layout(location=0) in vec3 position;
layout(location=1) in vec3 normal;
layout(location=2) in vec2 st;
out vec2 uv;
out vec3 world, nrm, local;
out vec3 shadow_coord;
uniform mat4 model,clip,lamp;
void main(){
    vec4 p=model*vec4(position,1.);
    gl_Position=clip*p;
    uv=st;
    world=p.xyz;
    local=position;
    nrm=mat3(model)*normal;
    shadow_coord=(lamp*p).xyz*.5+.5;
}
