#version 300 es
layout(location=0) in vec3 position;
uniform mat4 lamp_mvp;
void main(){ gl_Position=lamp_mvp*vec4(position,1.); }
