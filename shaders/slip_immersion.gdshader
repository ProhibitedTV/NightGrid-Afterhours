shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled;
// Only drawn while the active eye intersects the surveyed North Slip volume.
// The depth texture is reverse-Z. No colour readback or feedback loop.
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D particles : filter_linear_mipmap, repeat_enable;
uniform float immersion;
uniform float sunlight;
uniform float elapsed;
uniform float sediment;
void vertex() {
	POSITION=vec4(VERTEX.xy,1.,1.);
}
void fragment() {
	float d=textureLod(scene_depth,SCREEN_UV,0.).r;
	vec4 eye=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,d,1.);
	vec3 ray=eye.xyz/max(.0001,eye.w);
	float distance_m=min(length(ray),28.);
	vec3 hit=(INV_VIEW_MATRIX*vec4(ray,1.)).xyz;
	float haze=1.-exp(-distance_m*(.245+.14*sediment));
	float light=(.08+.92*sunlight)*exp(-.31*immersion);
	vec2 q=hit.xz*.26+hit.y*.08;
	float a=texture(particles,q+elapsed*.028).r;
	float b=texture(particles,q.yx*.74-elapsed*.021).g;
	float focus=pow(max(0.,1.-abs(a+b-1.)*5.),4.)*(1.-smoothstep(1.,5.,distance_m));
	vec3 dir=mat3(INV_VIEW_MATRIX)*normalize(ray);
	vec2 drift=dir.xz+vec2(dir.y,dir.y*.33)+CAMERA_POSITION_WORLD.xz*.23;
	float silt=smoothstep(.91,.992,texture(particles,drift*.38+vec2(.003,.009)*elapsed).b);
	vec3 body=mix(vec3(.019,.091,.103),vec3(.06,.18,.171),max(0.,dir.y));
	ALBEDO=light*(body+vec3(.05,.09,.068)*focus+vec3(.17)*silt);
	ALPHA=smoothstep(.0,.17,immersion)*mix(.13,.98,haze);
}
