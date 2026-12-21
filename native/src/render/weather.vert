#version 300 es
precision highp float;
out vec2 uv;
out vec3 tint;
uniform float time;
uniform int weather;
uniform vec2 viewport;
float rand(float k){return fract(sin(k*17.119)*3067.292);}
void main(){
    float n=float(gl_InstanceID)+1.;
    uv=vec2(gl_VertexID%2,gl_VertexID/2)*2.-1.;
    float r=rand(n);
    float v=.55+r;
    bool rain=weather==2, snow=weather==3;
    float phase=n*4.+time*(.8+v);
    vec2 c=vec2(rand(n+14.)+time*.018+sin(phase)*(rain?.0:.029),rand(n+78.)-time*v*(rain?.72:.080));
    float size=clamp(viewport.y*.005,1.75,5.25)*v;
    vec2 q=uv*size;
    tint=snow?vec3(1.):vec3(1.,.68,.74);
    if(rain){q*=vec2(.20,3.8);q.x-=q.y*.20;tint=vec3(.76,.92,1.);}
    if(weather>=4){
        q.y*=.50+.41*sin(phase*1.35);
        q=mat2(cos(phase),sin(phase),-sin(phase),cos(phase))*q;
        if(weather==5)tint=.68+.30*cos(vec3(0,2,4)+n*7.);
    }
    gl_Position=vec4((fract(c)*2.-1.)*1.06+q/viewport*2.,0.,1.);
}
