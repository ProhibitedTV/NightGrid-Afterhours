shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
instance uniform float age;
void fragment() {
	vec2 p=2.*UV-1.;
	float bubbles=.5+.22*sin(24.*p.x+sin(14.*p.y))+.28*sin(31.*p.y+cos(17.*p.x+age*4.));
	float weight=1.-smoothstep(.08,1.,dot(p,p)+.23*bubbles);
	ALBEDO=vec3(.54,.79,.76);
	ROUGHNESS=.76;
	ALPHA=weight*(.36+.53*bubbles)*(1.-age);
}
