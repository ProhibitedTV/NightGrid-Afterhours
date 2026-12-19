shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
global uniform float cinder_surface_film;
uniform sampler2D meadow_color : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D meadow_n : hint_normal,repeat_enable,filter_linear_mipmap;
uniform sampler2D meadow_arm : repeat_enable,filter_linear_mipmap;
uniform sampler2D shingle_color : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D shingle_n : hint_normal,repeat_enable,filter_linear_mipmap;
uniform sampler2D shingle_arm : repeat_enable,filter_linear_mipmap;
uniform sampler2D scarp_color : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D scarp_n : hint_normal,repeat_enable,filter_linear_mipmap;
uniform sampler2D scarp_arm : repeat_enable,filter_linear_mipmap;
uniform sampler2D duff_color : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D duff_n : hint_normal,repeat_enable,filter_linear_mipmap;
uniform sampler2D duff_arm : repeat_enable,filter_linear_mipmap;
uniform sampler2D sand_color : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D sand_n : hint_normal,repeat_enable,filter_linear_mipmap;
uniform sampler2D sand_arm : repeat_enable,filter_linear_mipmap;
uniform sampler2D silt_color : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D silt_n : hint_normal,repeat_enable,filter_linear_mipmap;
uniform sampler2D silt_arm : repeat_enable,filter_linear_mipmap;
uniform sampler2D ecology : filter_linear,repeat_disable;
uniform bool surveyed=false;
varying vec3 position;
varying vec3 terrain_normal;
varying vec4 habitat;

void vertex(){
	position=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	if(COLOR.g<.5) {
		float offset=(COLOR.r-.5)/3.*smoothstep(150.,380.,length(CAMERA_POSITION_WORLD-position));
		VERTEX.y-=offset;
		position.y-=offset;
	}
	terrain_normal=MODEL_NORMAL_MATRIX*NORMAL;
	habitat=surveyed ? textureLod(ecology,((position.xz+vec2(1440.,4320.))/7.5+.5)/vec2(textureSize(ecology,0)),0.)
		: vec4(0.,smoothstep(900.,2300.,-position.z),0.,0.);
}

// Normal and packed surface in the same footprint as the photograph.
// Return a world-space slope, not a tangent normal in a cliff's top plane.
void finish_layer(sampler2D colour,sampler2D relief,sampler2D arm,vec2 uv,
	vec3 u,vec3 v,float weight,float near_weight,inout vec3 c,inout vec3 bump,inout vec2 ar) {
	if (weight<.009) return;
	vec3 base=texture(colour,uv).rgb;
	// Offset, oblique repeat in the lower-frequency albedo only.
	// Preserve the tangent direction of the physical near normal.
	if(weight>.24 && near_weight>.01){
		vec2 rotated=mat2(vec2(.8,.6),vec2(-.6,.8))*uv*.673;
		float blend=.33+.18*sin(uv.x*.93+uv.y*.67);
		base=mix(base,texture(colour,rotated).rgb,near_weight*blend);
	}
	c+=base*weight;
	if (near_weight>.01) {
		vec2 slope=texture(relief,uv).rg*2.-1.;
		bump+=(slope.x*u+slope.y*v)*weight*near_weight;
		ar+=mix(vec2(1.,.86),texture(arm,uv).rg,near_weight)*weight;
	} else {
		ar+=vec2(1.,.86)*weight;
	}
}
void fragment(){
	vec3 n=normalize(terrain_normal);
	vec2 p=position.xz;
	float d=length(VERTEX);
	float close=1.-smoothstep(44.,148.,d);
	vec3 macro=texture(meadow_color,mat2(vec2(.005,.009),vec2(-.009,.005))*p).rgb;
	float rock=smoothstep(.106,.36,1.-n.y+.17*(macro.g-.18));
	float tide=1.-smoothstep(-1.15,.36,position.y+.25*(macro.r-.19));
	float mud=clamp(habitat.r,0.,1.);
	float forest=habitat.g;
	float beach=habitat.b;
	float wash=habitat.a;
	float rain=cinder_surface_film;
	float wet=clamp(tide*.87+rain*.54+wash*.24,0.,1.);
	float riparian=smoothstep(.33,.85,mud+wash*.45)*(1.-UV.y);
	float grit=clamp(beach*(1.-riparian),0.,1.);
	float growth=smoothstep(.06,.59,UV.x+.34*(macro.g-.16))*(1.-UV.y);
	float litter=forest*(.59+.26*growth);
	float fine=1.-rock;
	vec2 q=p+.32*(macro.rb-.18);
	vec3 c=vec3(0.), bump=vec3(0.);
	vec2 ar=vec2(0.);
	vec3 x=vec3(1.,0.,0.),y=vec3(0.,1.,0.),z=vec3(0.,0.,1.);
	float bank=fine*max(0.,1.-riparian-grit);
	finish_layer(silt_color,silt_n,silt_arm,q/1.3,x,-z,fine*riparian,close,c,bump,ar);
	finish_layer(sand_color,sand_n,sand_arm,q/1.5,x,-z,fine*grit,close,c,bump,ar);
	finish_layer(duff_color,duff_n,duff_arm,q/3.15,x,-z,bank*litter,close,c,bump,ar);
	finish_layer(shingle_color,shingle_n,shingle_arm,q*.319,x,-z,bank*(1.-growth)*(1.-litter),close,c,bump,ar);
	finish_layer(meadow_color,meadow_n,meadow_arm,q*.121,x,-z,bank*growth*(1.-litter),close,c,bump,ar);
	if(rock>.009){
		vec3 axis=pow(abs(n),vec3(5.));
		axis*=rock/max(.0001,dot(axis,vec3(1.)));
		vec3 m=position*.144;
		finish_layer(scarp_color,scarp_n,scarp_arm,m.zy,z,-y,axis.x,close,c,bump,ar);
		finish_layer(scarp_color,scarp_n,scarp_arm,m.xz,x,-z,axis.y,close,c,bump,ar);
		finish_layer(scarp_color,scarp_n,scarp_arm,m.xy,x,-y,axis.z,close,c,bump,ar);
		float seam=.5+.5*cos(.79*position.y+dot(p,vec2(.033,-.067))+macro.r*3.);
		c*=mix(vec3(1.),mix(vec3(.84,.77,.65),vec3(.58,.63,.67),seam),rock);
		c=mix(c,c*vec3(.46,.68,.37),forest*rock*max(.0,n.y)*.84);
	}
	vec3 summer=mix(vec3(.68,.82,.67),vec3(.94,.81,.54),smoothstep(3100.,6000.,p.y)*(1.-mud));
	float turn=smoothstep(.09,.24,macro.g);
	vec3 broad=texture(shingle_color,mat2(vec2(.016,-.013),vec2(.013,.016))*p).rgb;
	c*=mix(.72,1.07,turn)*clamp(.84+.53*broad.g,.78,1.17);
	vec3 grass=mix(vec3(.53,.82,.63),summer,smoothstep(2900.,5350.,p.y));
	c*=mix(summer,grass,growth*(1.-rock));
	c*=mix(vec3(1.),vec3(.83,.93,.83),forest);
	c=mix(c,c*vec3(.69,.75,.82),UV.y);
	c*=1.-.16*wash;
	c*=mix(vec3(1.),vec3(.42,.49,.50),wet);
	ALBEDO=c;
	ROUGHNESS=mix(clamp(ar.g,.62,.99),.33+.15*rock,wet);
	SPECULAR=.26+.055*wet;
	AO=clamp(ar.r,.25,1.);
	NORMAL=normalize(mat3(VIEW_MATRIX)*(n+.75*(bump-n*dot(n,bump))));
}
