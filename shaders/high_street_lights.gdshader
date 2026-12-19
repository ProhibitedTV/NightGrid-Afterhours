shader_type spatial;
#include "occupied_pane.gdshaderinc"
global uniform float cinder_surface_film;
uniform vec3 lamp : source_color;
uniform float power;
// Width of window group, storey height, sill and glazed height in metres.
instance uniform vec4 bay;
varying vec3 local;
varying flat float address;

void vertex() {
	local = VERTEX;
	address = fract(dot(MODEL_MATRIX[3].xz,vec2(.113,.071)));
}

void fragment() {
	float brightness = 1.;
	// Leave the existing ground-floor ceiling tubes and transoms intact.
	if (bay.x>0. && local.y>=bay.z && local.y<bay.z+bay.y*8.) {
		vec2 coord = vec2(local.x/bay.x,(local.y-bay.z)/bay.y);
		float group = fract(address+floor(coord.x)*.523+floor(coord.y)*.313);
		vec2 pane = vec2(fract(coord.x),1.-fract(coord.y)*bay.y/bay.w);
		vec3 eye = mat3(INV_VIEW_MATRIX)*VIEW;
		vec2 slope = vec2(-dot(eye,MODEL_MATRIX[0].xyz),eye.y)/max(.32,dot(VIEW,NORMAL));
		float focus = 1.-smoothstep(15.,42.,length(VERTEX));
		brightness = room_transmission(clamp(pane,vec2(.0),vec2(1.)),slope,group,focus);
	}
	ALBEDO = vec3(.06,.092,.114)*(.48+.52*brightness);
	EMISSION = lamp*power*brightness;
	ROUGHNESS = .26-.055*cinder_surface_film;
}
