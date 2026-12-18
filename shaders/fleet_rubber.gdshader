shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
global uniform float cinder_surface_film;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float pattern = 0.0;
uniform vec2 dimensions = vec2(.359,.147);
instance uniform vec3 rubber_center = vec3(0.);
varying vec3 point;
varying vec3 axle;
varying vec3 radial;

void vertex() {
	point = VERTEX - rubber_center;
	radial = (MODELVIEW_MATRIX * vec4(0.,point.yz,0.)).xyz;
	axle = normalize((MODELVIEW_MATRIX * vec4(1.,0.,0.,0.)).xyz);
}

void fragment() {
	float range = length(VERTEX);
	float detail = 1.-smoothstep(8.,19.,range);
	float wet = smoothstep(.04,.86,cinder_surface_film);
	float tread = 1.-smoothstep(.37,.74,abs(dot(axle,NORMAL)));
	float height = .5;
	if (detail > .0) {
		float side = sign(point.x);
		float radius = length(point.yz) / dimensions.x;
		float u = atan(point.z,point.y) / TAU;
		float shoulder = clamp((1.-radius)*1.28,.009,.466);
		float across = .75+.236*clamp(point.x/(.8*dimensions.y),-1.,1.);
		// Two continuous mappings prevent a sign discontinuity at the crown.
		vec3 wall = texture(relief,vec2(-u*side,.5*(pattern+shoulder))).rgb;
		vec3 block = texture(relief,vec2(u,.5*(pattern+across))).rgb;
		height += (mix(wall.r,block.r,tread)-.5)*detail;
		// Axis is parallel to a flat sidewall. Reconstruct a tangent from the
		// radial direction even where there is no crown in the imported normal.
		vec3 spin = normalize(cross(axle,radial));
		vec2 slope = mix(vec2(.5-wall.g,wall.b-.5)*side,block.gb-.5,tread);
		NORMAL = normalize(NORMAL+detail*(spin*slope.x+cross(NORMAL,spin)*slope.y)*1.35);
	}
	float ridge = max(0.,height-.51);
	ALBEDO = vec3(.020,.022,.025)*(height*1.92+ridge*2.7)*(1.-.33*wet);
	ROUGHNESS = clamp(.80-.31*wet+.07*tread-ridge*.33,.32,.92);
	SPECULAR = .31+.2*wet;
}
