shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
void vertex() {
	vec3 p=(MODELVIEW_MATRIX*vec4(0.,0.,0.,1.)).xyz;
	VERTEX=p+VERTEX*length(MODEL_MATRIX[0].xyz);
	POSITION=PROJECTION_MATRIX*vec4(VERTEX,1.);
}
void fragment() {
	vec2 p=UV*2.-1.;
	float mist=1.-smoothstep(.04,1.,dot(p,p));
	NORMAL=VIEW;
	ALBEDO=vec3(.63,.72,.74);
	ROUGHNESS=.78;
	ALPHA=mist*.43;
}
