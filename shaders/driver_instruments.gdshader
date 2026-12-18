shader_type spatial;
render_mode unshaded, cull_back;

// UV0 carries the display address. The TFT above the steering column occupies
// v = 0..1 and the center stack 1..2. No rendered UI texture or second camera.
uniform sampler2D dials : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D stack : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 accent : source_color;
uniform float scale_kph;
uniform int row;
// km/h, rpm, gear (10 reverse / 11 neutral), minutes since midnight.
instance uniform vec4 data = vec4(0.0);
// ignition, stop lamps, driving lamps, wet roads.
instance uniform vec4 status = vec4(0.0);

vec3 glyph(vec2 p, vec2 center, vec2 size, float index) {
	vec2 q = (p-center)/size+.5;
	if (min(q.x,q.y)<0.0 || max(q.x,q.y)>1.0) {return vec3(0.0);}
	vec2 uv = (vec2(128.*index,1792.)+q*vec2(128.,240.))/2048.;
	return textureLod(dials,uv,1.).rgb;
}

vec3 warning(vec2 p, vec2 center, vec2 size, float offset) {
	vec2 q = (p-center)/size+.5;
	if (min(q.x,q.y)<0. || max(q.x,q.y)>1.) {return vec3(0.);}
	vec2 uv=(vec2(1854.,offset)+(q-.5)*vec2(360.,74.))/2048.;
	return textureLod(dials,uv,1.).rgb;
}

float needle(vec2 p,float t) {
	float angle = (0.75+1.5*clamp(t,0.,1.))*PI;
	vec2 dir = vec2(cos(angle),sin(angle));
	float extension=dot(dir,p);
	float delta=abs(dot(vec2(-dir.y,dir.x),p));
	float edge=clamp(fwidth(delta),.1,4.);
	float width=mix(8.,3.,clamp(extension/166.,0.,1.));
	return (1.-smoothstep(width-edge,width+edge,delta))*step(-24.,extension)*step(extension,165.);
}

vec3 cluster(vec2 uv, vec2 cell) {
	vec2 p=uv*vec2(1024.,448.);
	vec3 col=texture(dials,(cell*vec2(1024.,448.)+p)/2048.).rgb;
	vec2 speed=p-vec2(224.,228.);
	vec2 rpm=p-vec2(800.,228.);
	float fraction=data.y/8000.;
	float pointers=max(needle(speed,data.x/scale_kph),needle(rpm,fraction));
	col=mix(col,vec3(1.,.088,.028),pointers);
	float hub=min(length(speed),length(rpm));
	col=mix(vec3(.074,.104,.121),col,smoothstep(16.,19.,hub));
	col+=.76*accent.rgb*(1.-smoothstep(4.,8.,hub));
	for(int k=0;k<3;k++){
		float v=floor(data.x/(k==0 ? 100. : (k==1 ? 10. : 1.)));
		vec3 digit=glyph(p,vec2(512.+float(k-1)*75.,196.),vec2(77.,145.),mod(v,10.));
		col+=digit*((v==0. && k!=2) ? .10 : 1.);
	}
	col+=accent.rgb*glyph(p,vec2(565.,318.),vec2(52.,99.),data.z);
	col+=warning(p,vec2(511.,398.),vec2(142.,32.),1842.)*status.y;
	col+=warning(p,vec2(227.,389.),vec2(130.,29.),1930.)*vec3(.12,.94,.58)*status.z;
	col+=warning(p,vec2(802.,389.),vec2(122.,26.),2002.)*status.w;
	return col;
}

vec3 headunit(vec2 uv,vec2 cell){
	vec3 col=texture(stack,(cell+uv)*vec2(.5,.25)).rgb;
	vec2 p=uv*vec2(512.,256.);
	float hours=floor(data.w/60.);
	float minutes=mod(data.w,60.);
	for (int i=0;i<5;i++) {
		float value=i<2?hours:minutes;
		float digit=i==2?12.:((i==0||i==3)?floor(value/10.):mod(value,10.));
		col+=glyph(p,vec2(382.+(float(i)-2.)*39.,102.),vec2(41.,79.),digit);
	}
	for (int i=0;i<4;i++){
		float d=mod(floor(data.y/pow(10.,3.-float(i))),10.);
		col+=accent.rgb*glyph(p,vec2(46.+float(i)*43.,102.),vec2(44.,81.),d);
	}
	if(p.y>=186. && p.y<227. && p.x>=20. && p.x<488.) {
		float bar=floor((p.x-20.)/11.7);
		float lit=step(bar+.5,data.y/200.);
		float band=step(abs(mod(p.x-24.+11.7*.5,11.7)-5.85),3.7);
		col+=lit*band*mix(accent.rgb,vec3(1.,.07,.012),step(33.,bar));
	}
	return col;
}

void fragment(){
	vec2 cell=vec2(float(row%2),float(row/2));
	vec3 face=UV.y>1. ? headunit(UV-vec2(0.,1.),cell) : cluster(UV,cell);
	float gain=mix(1.43,.82,status.z);
	ALBEDO=vec3(.003,.006,.009)+face*gain*status.x;
}
