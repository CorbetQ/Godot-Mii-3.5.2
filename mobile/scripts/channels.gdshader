shader_type canvas_item;
#include "fibre.gdshaderinc"
uniform sampler2D flecks : repeat_enable, filter_linear_mipmap;
uniform vec4 tint : source_color;
uniform vec4 upper : source_color;
uniform int mode;
uniform int quality=2;
uniform bool greyscale=false;
uniform bool shine=false;
uniform bool hide_lipstick=false;
uniform bool painted_eye=false;
uniform vec4 eye_paint : source_color;
uniform sampler2D reflection : repeat_disable;
uniform vec2 glint = vec2(-1.0);
void fragment() {
	vec4 p = texture(TEXTURE, UV);
	// The eyes store sclera in green and iris in blue. Mouths use
	// red for the lower lip, green for the upper lip and blue for teeth.
	vec3 rgb = mode == 1
		? mix(mix((painted_eye ? eye_paint.rgb : vec3(0.,1.,1.)) * p.r, vec3(1.), p.g), tint.rgb, p.b)
		: mix(mix(tint.rgb * p.r, upper.rgb, p.g), vec3(1.), p.b);
	if (mode==1 && painted_eye) {
		// Red is paint, black is the outline. Never punch a hole in the
		// sclera or iris when filtering the boundary between channels.
		p.a *= 1.0 - (1.0-eye_paint.a)*p.r*(1.0-max(p.g,p.b));
	}
	if (mode==1 && shine) {
		vec2 spot=(UV-vec2(0.58,0.44))*4.+0.5;
		float gleam=texture(reflection,spot).r;
		rgb=mix(rgb,vec3(1.),gleam*p.a);
	}
	if (mode == 1 && !shine && glint.x > 0.0) {
		vec2 local = (UV - glint) / TEXTURE_PIXEL_SIZE;
		float sparkle = 1.0 - smoothstep(4.0,7.0,length(local));
		rgb = mix(rgb, vec3(1.,0.975,0.93), p.a*sparkle*0.88);
	}
	if((mode==3 || mode==4) && quality<2) {
		rgb=tint.rgb;
	}else if(mode==3 || mode==4) {
		// Follow the arch on the original half sprite, including flipped brows.
		float arc=UV.y+(mode==3 ? 0.6 : -0.46)*UV.x*(1.0-UV.x);
		vec4 fibre=texture(strands,vec2(arc*0.68,UV.x*(mode==3 ? 0.6 : 1.8)));
		rgb=fibre_tint(tint.rgb,fibre,mode==3 ? 0.53 : 0.79);
		float grain=texture(flecks,UV*0.89).r-0.5;
		rgb+=min(vec3(0.096),0.033+rgb*0.15)*grain;
	}else if(mode==1 && quality>0) {
		rgb*=1.0+(UV.y-0.55)*p.b*0.36;
	}else if(mode==2) {
		if (hide_lipstick) {
			// Remove only the two paint channels. Retain the ink, the
			// opening and the teeth, including their antialiased edges.
			p.a*=1.0-clamp(p.r+p.g,0.0,1.0)*(1.0-p.b);
			rgb=vec3(p.b);
		} else if(quality>0) {
			rgb*=1.0+0.062*(p.r-p.g)*(1.0-p.b);
		}
	}
	COLOR=vec4(rgb,greyscale ? p.r : p.a);
}
