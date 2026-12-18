shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
uniform vec4 deep_water : source_color = vec4(.022,.099,.141,1.);
uniform vec4 shore_water : source_color = vec4(.093,.305,.30,1.);
uniform float quay_edge = 246.;
uniform bool pilot = false;
uniform float elapsed;
uniform vec4 swell;
uniform vec4 crossing;
uniform vec4 chop;
varying vec3 world_at;
varying float whitecap;
varying float shelter;
varying vec3 surface_normal;

float band(vec2 p,vec4 k) { return dot(p,k.xy)-elapsed*k.z; }

// Redistribute the existing north plane, without an overlapping patch.
// The central 224 x 256 cells are 0.55 x 0.56 metres.
float grid(float t,float margin,float lo,float hi,float left,float right) {
	if (t<margin) return mix(left,lo,t/margin);
	if (t>1.-margin) return mix(hi,right,(t-1.+margin)/margin);
	return mix(lo,hi,(t-margin)/(1.-2.*margin));
}

// SlipBasin.lift in metres, using the same clock and spectral components.
vec3 field(vec2 p) {
	float e=smoothstep(266.,286.,-p.y)*(1.-smoothstep(360.,379.,-p.y))
		*smoothstep(51.,68.,p.x)*(1.-smoothstep(128.,146.,p.x));
	float a=band(p,swell)+.62*sin(p.x*.082+elapsed*.22)+.37*sin(p.y*.094-elapsed*.33);
	float group=.86+.21*sin(.071*p.x+.048*p.y-elapsed*.43);
	float primary=swell.w*group*(cos(a)+.23*cos(2.*a));
	float detail=crossing.w*sin(band(p,crossing))+chop.w*sin(band(p,chop));
	float lift=primary*(.027+.973*e)+detail*(.19+.81*e);
	return vec3(lift,e*group*smoothstep(.51,.99,cos(a-.22)),e);
}

void vertex() {
	whitecap=0.;
	shelter=1.;
	surface_normal=vec3(0.,1.,0.);
	if (pilot && MODEL_MATRIX[3].z<0.) {
		vec2 p=vec2(grid(VERTEX.x/1970.+.5,.0625,34.,157.,-1070.,900.),
			grid(VERTEX.z/824.+.5,16./288.,-390.,-246.,-1070.,-246.));
		VERTEX.xz=p-MODEL_MATRIX[3].xz;
		float margin=smoothstep(0.,5.,min(min(p.x-34.,157.-p.x),p.y+390.));
		if (margin>0.) {
			vec3 sample_at=field(p);
			VERTEX.y+=margin*sample_at.x;
			whitecap=sample_at.y;
			shelter=sample_at.z;
			vec2 d=vec2(.12,0.);
			surface_normal.xz=-margin*vec2(field(p+d).x-field(p-d).x,field(p+d.yx).x-field(p-d.yx).x)/.24;
		}
	}
	world_at=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec2 p=world_at.xz;
	float t=pilot ? elapsed : TIME;
	float range_fade=1.-smoothstep(25.,115.,length(VERTEX));
	float a=dot(p,vec2(.67,.39))-.96*t;
	float b=dot(p,vec2(-.84,1.98))-1.36*t+.56*sin(a);
	float c=dot(p,vec2(3.73,-3.88))+2.1*t+.72*sin(b);
	vec2 slope=vec2(.057,.034)*cos(a)+vec2(-.026,.052)*cos(b)+vec2(.034,-.039)*cos(c)*range_fade;
	vec3 n=surface_normal;
	n.xz-=slope*mix(.48,1.,shelter);
	NORMAL=normalize(mat3(VIEW_MATRIX)*n);
	float offshore=max(max(-p.x-quay_edge,-p.y-quay_edge),0.);
	float shallows=1.-smoothstep(1.,24.,offshore);
	float edge=offshore;
	if (pilot && p.x>46.75 && p.x<66.75 && abs(p.y+262.)<3.) {
		float depth=max(0.,world_at.y-.16+.236*(p.x-46.75));
		shallows=max(shallows,1.-smoothstep(.2,3.,depth));
		edge=min(edge,depth*2.);
	}
	if (pilot && p.x>46.75 && p.x<148.25 && p.y< -254. && p.y> -396.) {
		edge=min(edge,min(p.x-46.75,148.25-p.x));
	}
	float grain=.5+.22*sin(b+c*.41)+.16*cos(c+sin(1.7*b))+.12*sin(2.3*c+a);
	float wash=(1.-smoothstep(.05,1.1+.33*sin(a),edge))*.73;
	float foam=smoothstep(.51,.98,max(whitecap,wash)+.63*(grain-.42))*range_fade;
	vec3 body=mix(deep_water.rgb,shore_water.rgb,shallows)*(.94+.13*sin(a)+.23*shelter);
	ALBEDO=mix(body,vec3(.54,.69,.67),foam);
	SPECULAR=.36;
	ROUGHNESS=mix(.115+.105*grain+.035*shallows,.73,foam);
}
