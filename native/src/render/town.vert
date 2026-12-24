#version 300 es
layout(location=0) in vec3 position;
layout(location=1) in vec3 normal;
layout(location=2) in vec2 data;
uniform mat4 vp,lamp;
uniform float time;
out vec3 world,nrm,tint,shade;
flat out int surface;
void main(){
    surface=int(data.y)/256;
    // The packed RGB tags identify the blue glass and brass trim in town.rs.
    if(data.x==float(0x3e79) && data.y==float(0x94))surface=5;
    if(data.x==float(0xf5b8) && data.y==float(0x58))surface=6;
    tint=vec3(floor(data.x/256.),mod(data.x,256.),mod(data.y,256.))/255.;
    world=position;
    if(surface>=12){
        // Ballistic droplets, translated as a whole to preserve the mesh.
        float t=fract(time*1.78+float(surface-12)/3.);
        world.y+=.86*t*(1.-t);
        surface=2;
    }
    nrm=normal;
    shade=(lamp*vec4(world,1.)).xyz*.5+.5;
    gl_Position=vp*vec4(world,1.);
}
