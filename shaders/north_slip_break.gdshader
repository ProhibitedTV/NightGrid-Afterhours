shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
uniform vec2 extent;
uniform float amplitude;
varying float ridge;
varying vec2 coord;
void vertex(){
	coord=VERTEX.xz/extent;
	ridge=(1.0-smoothstep(.42,1.0,abs(coord.x)))*(1.0-smoothstep(0.0,1.0,abs(coord.y)));
	VERTEX.y+=amplitude*ridge;
}
void fragment(){
	float h=abs(coord.y);
	float ds=-sign(coord.y)*6.0*h*(1.0-h)*amplitude/extent.y;
	float spray=smoothstep(.58,.84,ridge*amplitude+.038*sin(137.0*coord.x+TIME*7.0));
	NORMAL=normalize(mat3(VIEW_MATRIX)*vec3(.025*sin(coord.x*32.0+TIME),1.,-ds));
	ALBEDO=mix(vec3(.004,.023,.034)+vec3(.01,.113,.088)*ridge,vec3(.72,.90,.89),spray);
	ROUGHNESS=mix(.18,.58,spray);
}
