#version 300 es
precision highp float;
precision highp int;
in vec2 uv;
out vec4 color;
uniform int light_id,detail;
uniform vec3 layout_info;
uniform vec3 contacts[5];
uniform sampler2D image_map;
uniform float image_aspect;

float square(float x){return x*x;}
float disc(vec2 p,float r,float blur){return 1.-smoothstep(r-blur,r+blur,length(p));}
float hash(vec2 p){return fract(sin(dot(p,vec2(17.37,99.15)))*4245.76);}
float spark(vec2 p){
    vec2 cell=floor(p);
    vec2 q=fract(p)-.5+(vec2(hash(cell),hash(cell.yx))-.5)*.51;
    float h=hash(cell-2.7);
    return smoothstep(.47,1.,h)*disc(q,.018+h*.026,.037);
}
float ellipse(vec2 p,vec2 size){vec2 z=p/size;return exp(-dot(z,z));}
void main(){
    float aspect=layout_info.x;
    vec2 p=(uv-.5)*vec2(aspect,1.);
    vec3 bg;
    if(image_aspect>0.){
        vec2 cover=min(vec2(1.),vec2(aspect/image_aspect,image_aspect/aspect));
        bg=texture(image_map,(uv-.5)*vec2(1.,-1.)*cover+.5).rgb;
    }else if(light_id==0){
        bg=mix(vec3(.76,.85,.96),vec3(.95,.977,1.),smoothstep(.0,.85,uv.y));
        bg+=vec3(.070,.046,.006)*ellipse(p-vec2(-.18,.21),vec2(.55,.35));
        if(detail>0){
            vec2 tile=vec2(p.x-.54*p.y,p.y+.13*p.x);
            vec2 pane=abs(fract(tile*vec2(4.5,3.8)+.22)-.5);
            bg-=vec3(.024,.022,.009)*smoothstep(.37,.49,max(pane.x,pane.y))*smoothstep(-.17,.32,p.y);
            float screen=length(fract(p*51.)-.5);
            bg+=.095*(1.-smoothstep(.12,.22,screen))*(1.-smoothstep(-.39,.14,p.y));
            bg+=.052*disc(p-vec2(0.,.025),.39,.006);
        }
    }else if(light_id==1){
        bg=mix(vec3(.88,.987,.967),vec3(.33,.75,.995),smoothstep(.12,1.12,uv.y));
        if(detail>0){
            vec2 q=p+vec2(.32,-.23);
            float clouds=ellipse(q,vec2(.205,.063))+.87*ellipse(q-vec2(.056,.067),vec2(.113,.066));
            clouds+=ellipse(p-vec2(.31,.079),vec2(.245,.062));
            bg=mix(bg,vec3(1.),.58*smoothstep(.15,.83,clouds));
            float hill=.17+.068*sin(p.x*7.+.29);
            bg=mix(bg,vec3(.54,.87,.79),.68*(1.-smoothstep(hill-.008,hill+.008,uv.y)));
        }
    }else if(light_id==2){
        bg=mix(vec3(1.,.79,.61),vec3(.63,.42,.71),smoothstep(.14,.99,uv.y));
        bg+=vec3(.12,.05,-.015)*ellipse(p-vec2(-.15,.016),vec2(.56,.31));
        if(detail>0){
            vec2 sun=p-vec2(-min(aspect*.34,.40),.23);
            bg=mix(bg,vec3(1.,.94,.72),.87*disc(sun,.072,.002)+.12*disc(sun,.207,.19));
            float hill=.26+.047*sin(p.x*10.)+.035*cos(p.x*17.);
            bg=mix(bg,vec3(.70,.40,.56),.62*(1.-smoothstep(hill-.008,hill+.008,uv.y)));
            bg=mix(bg,vec3(.47,.34,.53),.72*(1.-smoothstep(.15,.157,uv.y-.044*sin(p.x*17.+3.))));
        }
    }else{
        bg=mix(vec3(.37,.35,.64),vec3(.043,.071,.194),smoothstep(.07,.96,uv.y));
        bg+=vec3(.034,.12,.19)*ellipse(p-vec2(.24,.21),vec2(.32,.33));
        if(detail>0){
            bg+=spark(p*12.)*.59+spark(p*24.)*.25;
            vec2 moon=p-vec2(min(.34*aspect,.36),.294);
            float crescent=disc(moon,.056,.001)-disc(moon-vec2(-.025,.016),.056,.002);
            bg=mix(bg,vec3(.97,.98,.89),clamp(crescent,0.,1.));
            bg+=vec3(.052,.085,.12)*ellipse(moon,vec2(.14));
        }
    }
    // A broad penumbra, a compact contact and a reflected highlight on
    // the floor. Anchor to projected feet even when zoom or pitch changes.
    if(layout_info.y>-.4){
        vec2 q=vec2(p.x,uv.y-layout_info.y)/max(layout_info.z,.04);
        if(image_aspect<=0.){
            bg=mix(bg,light_id==3?vec3(.16,.18,.33):vec3(1.),.19*(1.-smoothstep(.01,.13,q.y)));
            bg+=.08*ellipse(q,vec2(.43,.090));
        }
        for(int i=0;i<5;i++){
            if(contacts[i].z==0.)break;
            vec2 k=(uv-contacts[i].xy)*vec2(aspect,1.)/max(layout_info.z,.04);
            float shadow=ellipse(k,vec2(.182,.031))*.17+ellipse(k,vec2(.088,.012))*.28;
            bg*=1.-shadow*contacts[i].z;
        }
    }
    color=vec4(bg,1.);
}
