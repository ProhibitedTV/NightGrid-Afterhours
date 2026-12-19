// Linear data, two signed slope channels and one bubble-density channel.
// Independent, rotated sample footprints. Mip filtering limits glint shimmer.
uniform sampler2D wind_sea : filter_linear_mipmap_anisotropic, repeat_enable;

vec3 facets(vec2 p, float clock, float distance_m) {
	mat2 turn=mat2(vec2(.6,.8),vec2(-.8,.6));
	float fine=1.-smoothstep(14.,65.,distance_m);
	vec2 q=p+vec2(-.095,-.29)*clock;
	vec3 longwave=texture(wind_sea,q*.043).rgb-.5;
	vec3 capillary=texture(wind_sea,turn*(p+vec2(.11,-.16)*clock)*.193+longwave.rg*.025).rgb-.5;
	vec3 micro=texture(wind_sea,(p.yx+vec2(-.083,.032)*clock)*.83+capillary.rg*.047).rgb-.5;
	vec2 slope=longwave.rg*.38+transpose(turn)*capillary.rg*.24+micro.gr*.16*fine;
	float noise=.5+.66*longwave.b+.93*capillary.b+.72*micro.b*fine;
	return vec3(slope,noise);
}

vec3 attenuation(float metres,float sediment) {
	return exp(-max(metres,0.)*(vec3(.78,.345,.278)+vec3(.1,.17,.23)*sediment));
}

float sea_roughness(vec3 n,float distance_m,float gust) {
	vec3 dx=dFdx(n), dy=dFdy(n);
	float variance=min(.045,.32*(dot(dx,dx)+dot(dy,dy)));
	return sqrt(.011+variance+.018*gust+.036*smoothstep(30.,210.,distance_m));
}
