#version 300 es
precision highp float;
precision highp int;
in vec2 uv;
out vec4 color;
uniform highp sampler2D depth_map;
uniform highp sampler2D scene;
uniform bool pixel_copy;
uniform vec2 texel;
uniform int style;
uniform highp ivec3 grid_step;
uniform bool ao,bloom,vignette,fxaa;
uniform float floor_y,blur,ink_width,vibrance;
uniform bool crowd;
const vec3 weights=vec3(.2126,.7152,.0722);
float luma(vec3 x){return dot(x,weights);}
float depth(vec2 p){return texture(depth_map,p).r;}
vec3 sample_rgb(vec2 p){return texture(scene,p).rgb;}
// Chroma gain with RGB gamut headroom, working on straight colours.
// The bound is common to all channels to preserve hue near saturation.
vec3 vivid(vec3 rgb){
    float y=luma(rgb);
    vec3 chroma=rgb-y;
    float hi=max(chroma.r,max(chroma.g,chroma.b));
    float lo=min(chroma.r,min(chroma.g,chroma.b));
    float head=min((1.-y)/max(hi,.0001),y/max(-lo,.0001));
    float strength=mix(.43,.11,smoothstep(.22,.80,hi-lo));
    float skin=smoothstep(.06,.32,rgb.r-rgb.b)*smoothstep(.02,.13,rgb.g-rgb.b);
    return rgb+chroma*(min(strength*(1.-.6*skin),max(head-1.,0.))*vibrance);
}
// The outline lies on the nearer surface. A sharp texture change alone
// (brows, glasses, beard, lettering) never creates an extra contour.
float inkEdge(float z,vec2 stepUV){
    vec2 dx=vec2(stepUV.x,0.),dy=vec2(0.,stepUV.y);
    float x=max(depth(uv+dx),depth(uv-dx));
    float y=max(depth(uv+dy),depth(uv-dy));
    float cut=crowd?.012:.045;
    return smoothstep(cut,cut*2.35,max(x,y)-z);
}
vec3 smoothEdge(vec3 c){
    vec3 top=sample_rgb(uv+vec2(0.,texel.y));
    vec3 right=sample_rgb(uv+vec2(texel.x,0.));
    vec3 bottom=sample_rgb(uv-vec2(0.,texel.y));
    vec3 left=sample_rgb(uv-vec2(texel.x,0.));
    vec2 gradient=vec2(luma(right-left),luma(top-bottom));
    float strength=length(gradient);
    if(strength<.057) return c;
    vec2 tangent=vec2(gradient.y,-gradient.x)*texel/strength;
    vec3 edge=.5*(sample_rgb(uv+tangent*.7)+sample_rgb(uv-tangent*.7));
    return mix(c,edge,.54*smoothstep(.057,.42,strength));
}
// Compare the two sides of a pixel. An inclined plane has opposite depth
// deltas, whereas a recess has a nearer neighbour on at least one side.
float horizon(float z,vec2 offset){
    float a=z-depth(uv+offset);
    float b=z-depth(uv-offset);
    float nearSide=max(a,b), farSide=min(a,b);
    float crease=nearSide+clamp(farSide,-.012,.012);
    return smoothstep(.0012,.012,crease)*(1.-smoothstep(.028,.070,nearSide));
}
vec4 zoomBlur(vec4 center){
    // Radial shutter follows a camera zoom. Keep the centre under the
    // selection readable, including when a zoom is reversed.
    vec2 d=(uv-.5)*(.0125*clamp(blur,0.,1.));
    vec4 sum=center*4.;
    for(int i=1;i<=3;i++){
        vec2 t=float(i)*d;
        sum+=(texture(scene,uv+t)+texture(scene,uv-t))*float(4-i);
    }
    return sum*.0625;
}
#ifndef SATIN_ONLY
// Fixed in native texel space. Resizing the viewport must not move the
// stipple through a sprite or turn edges into a band of new colours.
float ordered(ivec2 cell){
    // Build the 4x4 ranks from the two low bits of each coordinate.
    // Avoid dynamically indexed const arrays throughout this shader.
    // Android 11 SwiftShader can return zero or undefined palette entries.
    int x=cell.x,y=cell.y;
    int v=8*((x^y)&1)+4*(y&1)+2*(((x^y)>>1)&1)+((y>>1)&1);
    return (float(v)-7.5)/16.;
}
vec3 straight(vec4 s){
    return min(s.rgb/max(s.a,1./255.),vec3(1.));
}
vec4 n64(ivec2 cell){
    // avatar.frag already filters materials with the RDP three-point
    // kernel. Sample the resulting native framebuffer without a second blur.
    vec4 s=texelFetch(scene,cell,0);
    // RDP magic square and 16-bit framebuffer colour. Keep the full
    // coverage channel for the Android compositor.
    int x=cell.x,y=cell.y;
    int v=4*((x^y)&1)+2*((x^(y>>1))&1)+(((x^y)>>1)&1);
    float d=(float(v)+.5)*.125;
    return vec4(floor(straight(s)*31.+d)*(s.a/31.),s.a);
}
vec3 nes(vec3 c,ivec2 cell,float d,bool bg){
    // Four 16x16 attribute palettes, sharing the backdrop entry. Estimate
    // the local hue once per region from its centre, keeping avatar colours
    // out of the backdrop at the edge of a moving silhouette.
    const vec3 ink=vec3(0.,0.,0.);
    const vec3 paper=vec3(236.,238.,236.);
    float y=dot(c,vec3(.30,.58,.12))+(bg?.058*d:0.);
    if(bg){
        ivec2 anchor=min((cell/16)*16+8,textureSize(scene,0)-1);
        vec3 h=texelFetch(scene,anchor,0).rgb;
        if(texelFetch(depth_map,anchor,0).r<.99999)h=vec3(.8,.9,1.);
        int row=h.r>h.g+.10&&h.b>=h.g-.03?0:
                h.r>h.b+.06&&h.r>h.g?1:(h.g>h.b+.025?2:3);
        if(y>.902)return paper/255.;
        vec3 dark,mid,light;
        if(row==0){
            dark=vec3(92,0,48); mid=vec3(236,106,100); light=vec3(236,180,176);
        }else if(row==1){
            dark=vec3(60,24,0); mid=vec3(212,136,32); light=vec3(228,196,144);
        }else if(row==2){
            dark=vec3(0,64,0); mid=vec3(56,204,108); light=vec3(180,222,120);
        }else{
            dark=vec3(0,30,116); mid=vec3(76,154,236); light=vec3(168,204,236);
        }
        return (y<.29?dark:(y<.64?mid:light))/255.;
    }
    // OBJ layers. Reserve one for facial ink and glints, leaving three
    // sets of three opaque entries for skin/hair and coloured garments.
    vec3 outc;
    float chroma=max(c.r,max(c.g,c.b))-min(c.r,min(c.g,c.b));
    if(y<.145||chroma<.063||(chroma<.12&&c.b>c.r)){
        outc=y<.21?ink:(y<.71?vec3(84,84,84):paper);
    }else if(c.b>c.r||c.g>c.r){
        outc=c.g>c.b?vec3(40,114,0):(y<.222?vec3(8,76,196):vec3(56,180,204));
    }else if(c.b>c.g+.015||c.r>c.g*3.1){
        outc=y<.34?vec3(152,34,32):vec3(236,106,100);
    }else if(c.g>c.b+.43&&y>.56){
        outc=vec3(204,210,120);
    }else{
        // $17, $27 and $37. Even dark skin keeps a visible step to ink.
        outc=y<.34?vec3(120,60,0):(y<.765?vec3(212,136,32):vec3(228,196,144));
    }
    return outc/255.;
}
vec3 snes(vec3 c,float d,bool bg){
    // Mode 1 inspired 4bpp tile ramps. Use nine stops on sprites and
    // fifteen on scenery, with cool shadows and warm BGR555 highlights.
    float hi=max(c.r,max(c.g,c.b)),lo=min(c.r,min(c.g,c.b));
    int row;
    if(hi-lo<.074||(hi==c.b&&hi-lo<.133))row=0;
    // The violet bounce in pixelLight should stay on the skin ramp.
    else if(abs(c.r-c.b)<.08&&c.r>c.g&&hi-lo<.25&&hi<.7)row=4;
    else if(hi==c.r){
        if(c.b>c.g+.085||c.b>c.r*.92)row=1;
        else if(c.g<.42*c.r)row=2;
        else row=c.g>c.b+.31?3:4;
    }else if(hi==c.g)row=c.b<c.g*.72?5:6;
    else row=c.r>c.g+.055?1:7;
    vec3 mid,top;
    if(row==0){mid=vec3(14,15,18);top=vec3(31,31,31);}
    else if(row==1){mid=vec3(24,7,24);top=vec3(31,27,30);}
    else if(row==2){mid=vec3(29,6,9);top=vec3(31,28,25);}
    else if(row==3){mid=vec3(30,18,3);top=vec3(31,31,21);}
    else if(row==4){mid=vec3(26,14,12);top=vec3(31,30,24);}
    else if(row==5){mid=vec3(7,21,5);top=vec3(28,31,18);}
    else if(row==6){mid=vec3(3,19,17);top=vec3(24,31,28);}
    else{mid=vec3(6,13,28);top=vec3(29,31,31);}
    float y=dot(c,vec3(.27,.63,.10))+(bg?.019*d:0.);
    if(!bg&&row==7)y=mix(y,c.b,.23);
    float pivot=luma(mid)/31.;
    float level=y<pivot?y/pivot:1.+(y-pivot)/(1.-pivot);
    if(!bg)level=floor(level*4.+.5)/4.;
    float t=floor(clamp(level,0.,2.)*7.+.5)/7.;
    vec3 rgb=t<1.?mix(vec3(2,1,4),mid,t):mix(mid,top,t-1.);
    if(row==4&&t<1.)rgb.b+=3.*t*(1.-t);
    return floor(rgb+.5)/31.;
}
vec4 retro(ivec2 cell){
    vec4 s=texelFetch(scene,cell,0);
    float z=texelFetch(depth_map,cell,0).r;
    bool bg=z>=.99999;
    vec2 p=(vec2(cell)+.5)*texel;
    // Place ink on the distant side of the silhouette so single-pixel
    // hands, eyebrows and hair tips survive. Only separate different
    // depths inside the crowd, never trace facial decals.
    bool edge=false;
    vec2 dx=vec2(texel.x,0.),dy=vec2(0.,texel.y);
    if(bg||crowd){
        float nearZ=min(min(depth(p+dx),depth(p-dx)),min(depth(p+dy),depth(p-dy)));
        edge=bg?nearZ<.99999:z-nearZ>.030;
    }
    // Keep the outside contour on cut-outs and thumbnails too.
    if(s.a<=0.){
        if(!edge)return vec4(0.);
        s=vec4(0.,0.,0.,1.);
    }
    float d=ordered(cell);
    vec3 c=straight(s);
    if(style==8)c=edge?vec3(0.):nes(c,cell,d,bg);
    else if(style==9)c=edge?vec3(2,1,4)/31.:snes(c,d,bg);
    else{
        // Stipple transition bands of scenery. Avoid crawling patterns
        // over flat skin tones. Keep dark faces a step above black ink.
        float y=dot(c,vec3(.30,.57,.13))+d*(bg?.062:0.);
        // Lift saturated blue cloth above the middle shade of denim.
        if(!bg)y=max(y,c.b*.55+max(c.b-c.r,0.)*.26);
        int id=bg?(y<.22?0:y<.51?1:y<.80?2:3):
                  (y<.165?0:y<.39?1:y<.865?2:3);
        if(style==10){
            if(edge||id==0)c=vec3(11,37,27);
            else if(id==1)c=vec3(62,99,52);
            else if(id==2)c=vec3(147,174,59);
            else c=vec3(222,240,128);
            c/=255.;
        }else{
            // VB brightness registers. Keep the backdrop dimmer than
            // the lit sprite and reverse the contour on bright ground.
            int level=edge?(y>.52?0:3):(bg?min(id,2):id);
            c=vec3(float(level)/3.,0.,0.);
        }
    }
    return vec4(c*s.a,s.a);
}
#endif
void main(){
#ifndef SATIN_ONLY
    if(style>=7&&style<=11){
        ivec2 size=textureSize(scene,0);
        // Replicate a whole source pixel on both axes. Clip only at the rim.
        ivec2 cell=clamp((ivec2(gl_FragCoord.xy)+grid_step.yz)/max(1,grid_step.x),ivec2(0),size-1);
        if(pixel_copy){color=texelFetch(scene,cell,0);return;}
        color=style==7?n64(cell):retro(cell);
        return;
    }
#endif
    vec4 center=texture(scene,uv);
    bool moving=blur>.015;
    if(moving)center=zoomBlur(center);
    vec3 c=center.rgb;
    if(fxaa&&!moving)c=smoothEdge(c);
    if(style==12&&!crowd&&uv.y<floor_y&&depth(uv)>.99999){
        float dist=floor_y-uv.y;
        vec2 mirror=vec2(uv.x,floor_y+dist);
        vec2 radius=texel+vec2(.23*texel.x/texel.y,.13)*dist;
        vec2 arm=vec2(.32,0.);
        vec3 reflection=vec3(0.);
        // Only pixels occupied by the model are reflected. Broaden with distance.
        for(int i=0;i<9;++i){
            vec2 p=mirror+radius*arm;
            float visible=1.-step(.99999,depth(p));
            reflection+=(sample_rgb(p)-c)*visible;
            arm=mat2(-.813,.745,-.745,-.813)*arm;
        }
        c+=reflection*(.31/9.)*exp(-dist*13.);
    }
    if(ao&&!moving){
        float z=depth(uv);
        if(z<.99999){
            vec2 r=texel*clamp(.013/texel.y,4.,20.);
            float occlusion=horizon(z,r*vec2(.46,.0))+horizon(z,r*vec2(.0,.46))
                          +horizon(z,r*vec2(.71,.71))+horizon(z,r*vec2(-.71,.71));
            if(style==12&&!crowd){
                float fine=horizon(z,r*vec2(.15,.13))+horizon(z,r*vec2(-.13,.15));
                float broad=horizon(z,r*vec2(1.48,0.))+horizon(z,r*vec2(0.,1.48));
                c*=1.-vec3(.95,1.,1.05)*(.05*occlusion+.041*fine+.023*broad);
            }else c*=1.-.046*occlusion;
        }
    }
    if(bloom&&!moving){
        // Eight samples across two radii with a soft knee. Only highlights
        // diffuse, with no bright border on the transparent portrait export.
        vec3 glow=vec3(0.);
        vec2 r=vec2(1.,0.);
        float radius=clamp(.012/texel.y,3.,20.);
        for(int i=0;i<8;i++){
            bool inner=(i%2)==0;
            vec3 tap=sample_rgb(uv+texel*r*(radius*(inner?.38:1.)));
            float energy=.55*luma(tap)+.45*max(tap.r,max(tap.g,tap.b));
            glow+=tap*tap*smoothstep(.77,1.,energy)*(inner?.17:.08);
            r=mat2(.7071,.7071,-.7071,.7071)*r;
        }
        c+=(style==12?.32:.21)*glow*(center.a-c)*smoothstep(.18,.62,luma(c));
    }
    if(vibrance>0. && center.a>.0039)c=vivid(clamp(c/center.a,0.,1.))*center.a;
#ifndef SATIN_ONLY
    if(ink_width>0.&&!moving){
        float z=depth(uv);
        if(z<.99999){
            float radius=clamp((crowd?.0018:.0034)/max(texel.x,texel.y),1.,6.)*ink_width;
            vec2 stepUV=texel*max(radius,1.);
            float line=inkEdge(z,stepUV);
            if(!crowd)line=.62*line+.38*inkEdge(z,stepUV*.73);
            // An inset, pigmented contour rather than a black halo.
            vec3 ink=vec3(.041,.032,.088)*center.a+c*vec3(.19,.13,.23);
            c=mix(c,ink,line*min(1.,radius)*.92);
        }
    }
#endif
    if(vignette){
        vec2 p=uv-.5;
        c*=1.-.087*smoothstep(.12,.57,dot(p,p));
    }
    float coverage=center.a;
    color=vec4(min(c,vec3(coverage)),coverage);
}
