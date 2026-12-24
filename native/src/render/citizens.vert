#version 300 es
layout(location=0) in vec4 pivot;     // xyz and yaw
layout(location=1) in vec4 facing;    // cell, vertical displacement, lean
layout(location=2) in vec4 state;     // stride, gesture, pulse, highlight
layout(location=3) in vec4 region; // projected origin and world size
uniform mat4 vp;
uniform vec4 grid; // inverse columns, inverse rows, unused, pitch
uniform int pass_id;
uniform vec4 projection;
out vec2 uv, atlas_uv;
out vec2 ground;
flat out vec3 detail;
void main(){
    uv=vec2(gl_VertexID%2,gl_VertexID/2);
    vec3 p=pivot.xyz;
    detail=vec3(state.y,state.z,state.w);
    vec3 up=vec3(0.,cos(grid.w),-sin(grid.w));
    if(pass_id==0){
        p.y=.009;
        p.xz+=(uv-.5)*vec2(1.66,1.26);
        p.x+=.13;
    }else if(pass_id==1){
        // Maintain screen-facing portraits as the camera tilts down.
        float lift=facing.z;
        float tilt=sin(pivot.w)*.025+facing.w;
        vec2 pos=region.xy+uv*region.zw;
        p.x+=pos.x*(1.-.077*abs(sin(pivot.w)))+tilt*(pos.y-.39);
        p+=up*(pos.y*mix(1.,cos(grid.w),.63)+lift);
        atlas_uv=(facing.xy+uv)*grid.xy;
    }else if(pass_id>=3){
        vec2 pos=region.xy+uv*region.zw;
        p.x+=pos.x*(1.-.077*abs(sin(pivot.w)))+facing.w*(pos.y-.39);
        p.y=.013;
        vec2 ray=pass_id==3 ? projection.xy : vec2(0.,cos(grid.w)/max(.15,sin(grid.w)));
        p.xz+=ray*(pos.y+facing.z);
        ground=p.xz;
        atlas_uv=(facing.xy+uv)*grid.xy;
    }else{
        p+=up*(2.70+facing.z+state.z*.06+(uv.y-.5)*.51);
        p.x+=(uv.x-.5)*.64+.29;
    }
    gl_Position=vp*vec4(p,1.);
}
