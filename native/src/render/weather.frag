#version 300 es
precision highp float;
precision highp int;
in vec2 uv;
in vec3 tint;
out vec4 color;
uniform int weather;
void main(){
    vec2 q=uv;
    vec3 rgb=tint;
    float alpha=.89;
    if(weather==2){
        q.x*=1.24+.37*uv.y;
        alpha=.39-.24*uv.y;
    }else if(weather==3){
        rgb=mix(vec3(.71,.86,1.),tint,smoothstep(-.83,.08,q.y));
    }else if(weather==4){
        q.y+=q.x*q.x*.31;
        rgb=mix(vec3(.95,.366,.49),vec3(1.,.891,.86),smoothstep(-.69,.75,q.y));
    }else if(weather==5){
        rgb+=.174*smoothstep(-.09,.21,q.x-q.y*.63);
    }
    float d=weather==5?max(abs(q.x),abs(q.y)):length(q);
    color=vec4(rgb,alpha*(1.-smoothstep(.62,.99,d)));
}
