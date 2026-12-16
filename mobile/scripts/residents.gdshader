shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D atlas : source_color, filter_linear, repeat_disable;
uniform vec3 target = vec3(0.0,0.0,-200.0);
uniform vec4 scene_tint : source_color = vec4(1.0);
uniform bool moving = true;
uniform float clock = 0.0;
varying vec2 tile;
varying float phase;
void vertex(){
	vec3 p=MODEL_MATRIX[3].xyz;
	vec3 offset=p-target;
	phase=INSTANCE_CUSTOM.b*6.283185;
	tile=INSTANCE_CUSTOM.xy;
	float lift=moving ? 0.04*(1.0+sin(3.7*clock+phase)) : 0.0;
	float side=moving ? 0.12*sin(1.6*clock+phase) : 0.0;
	p.x+=side;
	float size=(abs(offset.x)<1.02 && offset.z>=-0.1 && offset.z<5.2) ? 0.0 : INSTANCE_CUSTOM.a;
	vec3 foot=(VIEW_MATRIX*vec4(p,1.0)).xyz;
	VERTEX=foot+vec3(VERTEX.x*2.17,(VERTEX.y+0.5)*2.17-0.083+lift,0.0)*size;
	MODELVIEW_MATRIX=mat4(1.0);
}
void fragment(){
	vec4 tex=texture(atlas,tile+clamp(UV,vec2(0.007),vec2(0.993))*vec2(0.125,0.25));
	if(tex.a<0.44) discard;
	ALBEDO=tex.rgb*scene_tint.rgb;
}
