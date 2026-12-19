shader_type spatial;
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
	ROUGHNESS = 0.155 + 0.069 * tenancy;
	SPECULAR = 0.53;
	EMISSION = mix(vec3(0.91, 0.51, 0.23), vec3(0.65, 0.82, 0.93), step(0.945, tenancy))
		* room * (0.14 + 0.38 * pocket) * (1.0 - shade * 0.73);
}
