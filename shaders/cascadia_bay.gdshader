shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
#include "res://shaders/sea_optics.gdshaderinc"
uniform sampler2D shelf : filter_linear, repeat_disable;
global uniform float cinder_surface_film;
varying vec3 world_at;

void vertex() {
	world_at=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec2 p=world_at.xz;
	// Same two triangles as surface_y. Outside the retained raster
	// leave open water alone instead of repeating the last dry sample.
	vec2 uv=(p+vec2(1440.,4320.))/7.5;
	ivec2 i=ivec2(floor(uv));
	vec2 f=fract(uv);
	float depth=3.;
	if(all(greaterThanEqual(i,ivec2(0))) && all(lessThan(i,textureSize(shelf,0)-ivec2(1)))) {
		float a=texelFetch(shelf,i,0).r;
		float b=texelFetch(shelf,i+ivec2(1,0),0).r;
		float c=texelFetch(shelf,i+ivec2(0,1),0).r;
		float h=texelFetch(shelf,i+ivec2(1),0).r;
		float bed=f.x+f.y<1. ? a*(1.-f.x-f.y)+b*f.x+c*f.y : h*(f.x+f.y-1.)+b*(1.-f.y)+c*(1.-f.x);
		depth=clamp(-1.15-bed,0.,3.);
	}
	float distance_m=length(VERTEX);
	float gust=cinder_surface_film;
	vec3 grains=facets(p,TIME,distance_m);
	float swash=1.-smoothstep(.04,.68,depth);
	float shoal=smoothstep(.03,.58,depth)*(1.-smoothstep(.62,1.65,depth));
	// Bridge-height footprints still resolve the wide wind rows.
	vec3 rows=texture(wind_sea,(p+vec2(-.17,-.64)*TIME)*.0068).rgb-.5;
	vec2 slope=rows.rg*.61+grains.xy*(.91+.76*gust+.46*shoal)*(1.-.5*swash);
	vec3 n=normalize(vec3(-slope.x,1.,-slope.y));
	float lip=.5+.5*cos(depth*9.+1.52*TIME+grains.b*2.);
	float foam=smoothstep(.38,.97,grains.b*(.83*swash+shoal*lip))*(1.-smoothstep(80.,260.,distance_m));
	float mu=max(.31,abs(dot(n,normalize(CAMERA_POSITION_WORLD-world_at))));
	vec3 trans=attenuation(depth/mu,.24+.52*gust);
	vec3 body=mix(vec3(.012,.047,.061),vec3(.146,.156,.114),trans);
	NORMAL=normalize(mat3(VIEW_MATRIX)*n);
	ALBEDO=mix(body*(1.+.42*rows.b),vec3(.63,.66,.61),foam);
	METALLIC=0.;
	ROUGHNESS=mix(sea_roughness(n,distance_m,gust),.69,foam);
	SPECULAR=.357;
}
