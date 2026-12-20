shader_type spatial;
// Packed by bake_traffic_fleet.gd from the actual trim, seats and optics.
// Keep daylight running lights independent of the enamel and weather film.
instance uniform float impact = 0.0;
instance uniform float panel_origin_y = 0.0;
instance uniform float braking = 0.0;
instance uniform vec3 lamp_state = vec3(0.0, 1.0, 1.0);

void fragment() {
	ALBEDO = COLOR.rgb * (COLOR.rgb * (COLOR.rgb * .305306 + .682171) + .012523);
	METALLIC = UV2.x;
	ROUGHNESS = UV2.y;
	float tail = step(.9, COLOR.a);
	float running = step(.5, COLOR.a) - tail;
	float reverse_lens = step(.25, COLOR.a) - step(.5, COLOR.a);
	float power = running * lamp_state.y * 1.43;
	power += lamp_state.z * (tail * (2.1 + braking * 3.2) + reverse_lens * lamp_state.x * 1.8);
	EMISSION = ALBEDO * power;
}
