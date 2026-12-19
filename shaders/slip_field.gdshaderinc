// Metres, XZ. SlipBasin is the fixed-step authority. This same function
// displaces both the water vertices and the small wake meshes.
uniform float elapsed;
uniform float wind;
uniform vec4 swell;
uniform vec4 crossing;
uniform vec4 chop;
uniform vec4 transom; // xz, beam, strength
uniform vec2 aft;

float band(vec2 p, vec4 k) {
	return dot(p,k.xy)-elapsed*k.z;
}

float launch_depth(vec2 p) {
	return -.72+.236*(p.x-46.75);
}

float uprush(vec2 p) {
	float edge=abs(p.y+262.);
	if (edge>=3. || p.x<46.75 || p.x>=66.75) return 0.;
	float h=launch_depth(p);
	float wave=(p.x-46.75)*.92+elapsed*1.72+.41*sin(p.y*1.34-elapsed*.43);
	float surge=sin(wave)-.24*cos(2.*wave);
	return (.062+.052*wind)*surge*(1.-smoothstep(.18,3.1,h))*
		(1.-smoothstep(2.35,3.,edge))*smoothstep(-.15,.13,h);
}

float kelvin(vec2 p) {
	if (transom.w<=.001) return 0.;
	vec2 rel=p-transom.xy;
	float along=dot(rel,aft);
	if (along<=0. || along>=26.) return 0.;
	float side=abs(dot(rel,vec2(aft.y,-aft.x)));
	float d=side-.35355*along-.34*transom.z;
	float amp=transom.w*smoothstep(0.,1.5,along)*(1.-smoothstep(2.,26.,along));
	return amp*(.092*cos(d*4.)*exp(-d*d)+.035*cos(2.6*along)*exp(-side*side));
}

vec3 field(vec2 p) {
	float e=smoothstep(266.,286.,-p.y)*(1.-smoothstep(360.,379.,-p.y))
		*smoothstep(51.,68.,p.x)*(1.-smoothstep(128.,146.,p.x));
	float a=band(p,swell)+.62*sin(p.x*.082+elapsed*.22)+.37*sin(p.y*.094-elapsed*.33);
	float group=.86+.21*sin(.071*p.x+.048*p.y-elapsed*.43);
	float primary=swell.w*group*(cos(a)+.23*cos(2.*a)+.045*sin(3.*a));
	float detail=crossing.w*sin(band(p,crossing))+chop.w*sin(band(p,chop));
	float lift=primary*(.027+.973*e)*(1.+.14*wind*e)
		+detail*(.19+.81*e)*(1.+.72*wind*e)+uprush(p)+kelvin(p);
	// Overturn on the leading shoulder, then decay in the trough.
	float crest=smoothstep(.865,1.,cos(a-.19));
	float remnant=.39*smoothstep(.38,1.,cos(a+.56));
	return vec3(lift,e*group*(crest+remnant)*(.74+.22*wind),e);
}
