#version 300 es
precision highp float;
precision highp int;
in vec2 uv,atlas_uv;
flat in vec3 detail;
out vec4 color;
uniform int pass_id;
uniform sampler2D atlas;
uniform vec3 ambience;
void main(){
    vec2 p=uv*2.-1.;
    if(pass_id==0){
        float r=length(p);
        vec4 shade=vec4(.19,.10,.19,.32*(1.-smoothstep(.05,.96,r)));
        if(detail.z>.5)shade=mix(shade,vec4(.0,.91,.85,.96),1.-smoothstep(.04,.10,abs(r-.78)));
        color=shade;
    }else if(pass_id==1){
        vec4 c=texture(atlas,atlas_uv);
        if(c.a<.36)discard;
        color=vec4(c.rgb*ambience/max(.73,c.a),1.);
    }else{
        vec2 a=abs(p*vec2(.80,1.))-.33;
        float v=length(max(a,0.))-.41;
        vec3 ink=vec3(.12,.42,.55);
        vec3 c=vec3(1.,.98,.93);
        if(detail.x==1. || detail.x==4.){
            p.y+=.04;
            p.x=abs(p.x)-.24;
            float dot3=min(length(vec2(abs(p.x)-.24,p.y)),length(p));
            c=mix(ink,c,smoothstep(.062,.12,dot3));
        }else if(detail.x==2.){
            vec2 q=vec2(p.x-.09,p.y-.08);
            float note=min(length(q+vec2(.22,.26))-.18,max(abs(q.x+.08)-.058,abs(q.y-.01)-.31));
            note=min(note,max(abs(q.x-.058)-.18,abs(q.y-.30+.33*q.x)-.058));
            c=mix(vec3(.58,.26,.84),c,smoothstep(-.02,.024,note));
        }else{
            vec2 q=vec2(abs(p.x),p.y);
            q.y-=q.x*.64-.135;
            c=mix(vec3(.94,.16,.34),c,smoothstep(.36,.43,length(q)));
        }
        color=vec4(c,1.-smoothstep(-.03,.026,v));
    }
}
