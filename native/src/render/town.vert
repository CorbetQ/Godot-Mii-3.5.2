#version 300 es
layout(location=0) in vec3 position;
layout(location=1) in vec3 normal;
layout(location=2) in vec2 data;
uniform mat4 vp,lamp;
out vec3 world,nrm,tint,shade;
flat out int surface;
void main(){
    surface=int(data.y)/256;
    tint=vec3(floor(data.x/256.),mod(data.x,256.),mod(data.y,256.))/255.;
    world=position;
    nrm=normal;
    shade=(lamp*vec4(position,1.)).xyz*.5+.5;
    gl_Position=vp*vec4(position,1.);
}
