shader_type spatial;
#include "occupied_pane.gdshaderinc"
global uniform float cinder_surface_film;
// Closed upper floors only. The two accessible levels have real clear panes.
// The integer U island identifies a single pane in the Blender trim sheet.
uniform float night : hint_range(0.0, 1.0);
varying flat float tenancy;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	tenancy = fract(dot(origin, vec3(0.137, 0.283, 0.031)) + floor(UV.x) * 0.618034);
}

void fragment() {
	vec2 pane = fract(UV);
	float drawn = mix(0.03, 0.69, fract(tenancy * 7.31));
	float shade = 1.0 - smoothstep(drawn - 0.01, drawn + 0.01, pane.y);
	float pocket = smoothstep(0.0, 0.14, min(pane.x, 1.0 - pane.x));
	pocket *= smoothstep(0.0, 0.19, pane.y);
	float room = step(0.69, tenancy) * night;
	vec3 tint = mix(vec3(0.012, 0.029, 0.042), vec3(0.059, 0.084, 0.099), tenancy);
	ALBEDO = mix(tint, vec3(0.15, 0.149, 0.123), shade * 0.66) * (0.58 + 0.42 * pocket);
	ROUGHNESS = 0.165 + 0.079 * tenancy - .044*cinder_surface_film;
	SPECULAR = 0.53;
	float detail = 1.-smoothstep(17.,38.,length(VERTEX));
	vec2 slope = vec2(-dot(VIEW,TANGENT),dot(VIEW,BINORMAL))/max(.32,dot(VIEW,NORMAL));
	float light = room_transmission(pane,slope,tenancy,detail);
	ALBEDO *= mix(1.,.64+.48*light,detail);
	EMISSION = mix(vec3(0.91, 0.51, 0.23), vec3(0.65, 0.82, 0.93), step(0.945, tenancy))
		* room * .56 * light;
}
