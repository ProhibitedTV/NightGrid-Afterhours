shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
#include "res://shaders/slip_field.gdshaderinc"
uniform sampler2D wind_sea : filter_linear_mipmap, repeat_enable;
instance uniform float age;
instance uniform float power;
varying vec2 water_position;

void vertex() {
	water_position=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
	// The rendered water is linear between grid samples. Reconstruct
	// its height there instead of cutting through a coarse Kelvin ridge.
	vec2 cell=vec2(123./224.,136./256.);
	vec2 base=vec2(34.,-390.);
	vec2 st=(water_position-base)/cell;
	vec2 lo=base+floor(st)*cell;
	vec2 f=fract(st);
	float south=mix(field(lo).x,field(lo+vec2(cell.x,0.)).x,f.x);
	float north=mix(field(lo+vec2(0.,cell.y)).x,field(lo+cell).x,f.x);
	VERTEX.y+=mix(south,north,f.y)+.034;
}

void fragment() {
	vec2 p=2.*UV-1.;
	vec2 q=water_position;
	float a=texture(wind_sea,q*.44+age*.07).b;
	float b=texture(wind_sea,q.yx*1.08-age*.039).b;
	float edge=1.-smoothstep(.19,1.,dot(p,p));
	float lace=smoothstep(.24,.78,a*.7+b*.5-.32*age);
	float wash=edge*lace*pow(1.-age,1.24);
	ALBEDO=vec3(.56,.65,.64);
	ROUGHNESS=.69;
	ALPHA=wash*power;
}
