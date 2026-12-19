shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#include "res://shaders/slip_field.gdshaderinc"
#include "res://shaders/sea_optics.gdshaderinc"

uniform bool pilot=false;
uniform vec4 basin_bounds;
uniform float offshore_offset;
uniform float quay_edge=246.;
uniform sampler2D ramp_stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float daylight=1.;
uniform vec3 lanterns[5];
uniform vec3 lamp_color : source_color;
varying vec3 world_at;
varying vec3 surface_normal;
varying float whitecap;
varying float shelter;

// Redistribute the north plane only. No overlapping patch or moving seam.
float grid(float t,float margin,float lo,float hi,float left,float right) {
	if (t<margin) return mix(left,lo,t/margin);
	if (t>1.-margin) return mix(hi,right,(t-1.+margin)/margin);
	return mix(lo,hi,(t-margin)/(1.-2.*margin));
}

void vertex() {
	whitecap=0.;
	shelter=1.;
	surface_normal=vec3(0.,1.,0.);
	if (pilot && MODEL_MATRIX[3].z<0.) {
		vec2 p;
		if (basin_bounds.z>basin_bounds.x) {
			p=VERTEX.xz+MODEL_MATRIX[3].xz;
			vec2 edge=min(p-basin_bounds.xy,basin_bounds.zw-p);
			VERTEX.y+=offshore_offset*(1.-smoothstep(0.,9.,min(edge.x,edge.y)));
		} else {
			p=vec2(grid(VERTEX.x/1970.+.5,.0625,34.,157.,-1070.,900.),
				grid(VERTEX.z/824.+.5,16./288.,-390.,-254.,-1070.,-246.));
		}
		VERTEX.xz=p-MODEL_MATRIX[3].xz;
		float margin=smoothstep(0.,5.,min(min(p.x-34.,157.-p.x),p.y+390.));
		if (basin_bounds.z>basin_bounds.x) {
			margin*=smoothstep(0.,9.,basin_bounds.w-p.y);
		}
		if (margin>0.) {
			vec3 f=field(p);
			VERTEX.y+=margin*f.x;
			whitecap=f.y;
			shelter=mix(.24+.76*f.z,1.,1.-margin);
			vec2 d=vec2(.09,0.);
			surface_normal.xz=-margin*(vec2(field(p+d).x,field(p+d.yx).x)-f.x)/.09;
		}
	}
	world_at=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec2 p=world_at.xz;
	float t=pilot ? elapsed : TIME;
	float range_m=length(VERTEX);
	float near_weight=1.-smoothstep(46.,159.,range_m);
	vec3 grains=facets(p,t,range_m);
	vec3 n=surface_normal;
	n.xz-=grains.xy*(.48+.52*shelter)*(.81+.64*wind);
	n=normalize(n);
	vec3 sight=normalize(CAMERA_POSITION_WORLD-world_at);
	float mu=clamp(abs(dot(n,sight)),.001,1.);
	float fresnel=.02037+.97963*pow(1.-mu,5.);
	float edge=max(max(-p.x-quay_edge,-p.y-quay_edge),0.);
	float dock=1.-smoothstep(1.,5.,edge);
	float ramp=0.;
	float depth=4.;
	vec3 source=vec3(.06,.081,.069);
	if (pilot && p.x>41. && p.x<148.25 && p.y< -246. && p.y> -380.) {
		if (p.y< -254. && p.x>=46.75) {
			edge=min(edge,min(p.x-46.75,148.25-p.x));
		}
		float z=abs(p.y+262.);
		if (p.x>=46.75 && p.x<66.75 && z<3.) {
			ramp=1.-smoothstep(2.78,3.,z);
			depth=max(0.,launch_depth(p)+world_at.y+.56);
			// Refract onto the actual inclined apron. One ray-plane
			// intersection, no colour-buffer copy, SSR stays available.
			vec3 ray=refract(-sight,n,1./1.333);
			float travel=depth/max(.35,-ray.y-.236*ray.x);
			vec2 hit=p+ray.xz*travel;
			source=texture(ramp_stone,hit*.25).rgb*.64;
			ramp*=1.-smoothstep(2.84,3.,abs(hit.y+262.));
			edge=min(edge,depth*3.4);
		}
	}
	float sediment=.17+.68*wind+.11*dock;
	vec3 trans=attenuation(depth/max(.47,mu),sediment)*ramp;
	vec3 scattering=mix(vec3(.009,.038,.049),vec3(.043,.074,.067),sediment);
	vec3 body=mix(scattering,source,trans);
	float wash=(1.-smoothstep(.015,.37+.29*grains.b,edge))*(.56+.41*wind);
	// A continuous crest need not all break at once. Tear the foam into
	// patches at group scale and dissipate it in the lee.
	float streak=texture(wind_sea,(p+vec2(-.16,-.71)*t)*vec2(.012,.026)).b;
	float active_lip=smoothstep(.23,.66,streak+.21*wind);
	float aeration=max(whitecap*mix(.13,.91,active_lip),wash);
	float foam=smoothstep(.35,.94,aeration*(.57+.83*grains.b)+.13*grains.b)*near_weight;
	// Bounded offscreen reflections of the five real dock apertures.
	// Use their actual bearing and inverse-square falloff, no painted stripes.
	if (pilot && FRONT_FACING && p.x>46.75 && p.x<99. && p.y>-360. && daylight<.98) {
		vec3 r=reflect(-sight,n);
		float highlights=0.;
		for (int i=0; i<5; i++) {
			vec3 l=lanterns[i]-world_at;
			float cone=max(0.,dot(normalize(l),r));
			highlights+=pow(cone,145.)*smoothstep(0.,.2,mu)*123./(25.+dot(l,l));
		}
		EMISSION=lamp_color*highlights*(1.-daylight)*(1.-foam);
	}
	if (!FRONT_FACING) {
		// Snell window and darker total-internal-reflection region.
		float window=smoothstep(.635,.713,mu);
		EMISSION=(.06+.94*daylight)*mix(vec3(.014,.049,.044),vec3(.41,.59,.63),window);
		body*=.35;
		n=-n;
	}
	NORMAL=normalize(mat3(VIEW_MATRIX)*n);
	ALBEDO=mix(body*(1.-fresnel),vec3(.55,.61,.59),foam);
	METALLIC=0.;
	SPECULAR=mix(.357,.25,foam);
	ROUGHNESS=mix(sea_roughness(n,range_m,wind),.72,foam);
}
