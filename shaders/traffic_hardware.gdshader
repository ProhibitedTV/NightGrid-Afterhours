shader_type spatial;
// Packed by bake_traffic_fleet.gd from the actual trim, seats and optics.
// Keep daylight running lights independent of the enamel and weather film.
instance uniform float impact = 0.0;
instance uniform float panel_origin_y = 0.0;
instance uniform float braking = 0.0;

void fragment() {
	ALBEDO = COLOR.rgb * (COLOR.rgb * (COLOR.rgb * .305306 + .682171) + .012523);
	METALLIC = UV2.x;
	ROUGHNESS = UV2.y;
	float stop = step(.9, COLOR.a);
	EMISSION = ALBEDO * (COLOR.a * 2.1 + stop * braking * 3.2);
}
