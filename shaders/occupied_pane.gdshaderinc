// Unit glass coordinates, top left origin. The curtain hangs at the sash;
// the back wall and low furniture shift with the eye about a metre behind it.
float room_transmission(vec2 pane, vec2 slope, float unit, float near_detail) {
	float edge = min(min(pane.x,1.-pane.x),min(pane.y,1.-pane.y));
	float jamb = smoothstep(.0,.13,edge);
	float roller = mix(.06,.58,fract(unit*5.37));
	float open = smoothstep(roller-.018,roller+.018,pane.y);
	float light = (.38+.62*jamb)*(.22+.78*open);
	if (near_detail>.0) {
		vec2 back = pane + clamp(slope,vec2(-1.),vec2(1.))*vec2(.42,.27);
		float head = .57+.23*fract(unit*9.43);
		float furniture = smoothstep(head-.02,head+.02,back.y) *
			(1.-smoothstep(.27,.30,abs(back.x-(.31+.41*unit))));
		float hem = abs(pane.x-.5);
		float drape = smoothstep(.21+.16*unit,.27+.16*unit,hem);
		float folds = .42+.22*cos(pane.x*96.);
		float side = smoothstep(.33,.62,abs(back.x-.5));
		light *= mix(1.,(1.-.74*furniture)*(1.-.47*side)*(1.-drape*folds),near_detail);
	}
	return light;
}
