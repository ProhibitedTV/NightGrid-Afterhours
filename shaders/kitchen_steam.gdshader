shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Three soft, independently rising plumes on one small card above the pots.
void fragment() {
	float y = 1.0 - UV.y;
	float haze = 0.0;
	for (int i=0; i<3; i++) {
		float t = TIME * 1.65 + float(i) * 4.2;
		float x = UV.x - (0.2 + float(i) * 0.3) + y * sin(y*6.0-t)*0.049;
		float w = 0.04 + y*0.065 + 0.011*cos(y*11.0 - t);
		haze += (1.0 - smoothstep(0.0,w,abs(x))) * (0.7 + 0.3*sin(y*15.0-t*2.0));
	}
	ALBEDO = vec3(0.87,0.78,0.68);
	ALPHA = 0.23 * haze * smoothstep(0.0,0.1,y) * (1.0 - smoothstep(0.12,0.97,y));
}
