#version 300 es
precision highp float;
precision highp int;
in vec2 uv;
in vec3 tint;
out vec4 color;
uniform int weather;
void main(){
    float d=weather==5?max(abs(uv.x),abs(uv.y)):length(uv);
    color=vec4(tint,(weather==2?.40:.92)*(1.-smoothstep(.64,.99,d)));
}
