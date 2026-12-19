shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

// One opaque finish shared by Morrow Bay, Tideway, the regional decks and
// local depressions. DayNight publishes the same film as the tires and glass.
uniform float surface_film : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D bitumen_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bitumen_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bitumen_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 road_tint : source_color = vec4(.455, .471, .498, 1.0);
instance uniform bool curb_channel = false;

void vertex() {
	// Imported drain runs are mirrored and rotated into place. Their upper
	// course must share the road's world-aligned photo and tangent frame.
	if (curb_channel && NORMAL.y > .9) {
		vec3 point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		UV = point.xz / 3.0;
		UV2 = vec2(1.0, 1.0);
		vec3 axis = transpose(mat3(MODEL_MATRIX)) * vec3(1.0, 0.0, 0.0);
		TANGENT = normalize(axis - NORMAL * dot(axis, NORMAL));
		BINORMAL = cross(TANGENT, NORMAL);
	}
}

void fragment() {
	// Break the single long seam in this capture across unrelated patches.
	// Rotate all three channels together. Use the inverse rotation to bring
	// the encoded tangent normal back into the road's original frame.
	mat2 turn = mat2(vec2(.8,.6),vec2(-.6,.8));
	vec2 alt = turn * UV + vec2(.373,.622);
	vec2 field = UV * .46;
	vec2 f = smoothstep(vec2(0.),vec2(1.),fract(field));
	vec2 tile = floor(field);
	vec4 seed = dot(tile,vec2(11.71,37.27)) + vec4(0.,11.71,37.27,48.98);
	vec4 h = fract(sin(seed)*431.37);
	float patch_mix = smoothstep(.32,.68,mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y));
	vec3 photo = mix(texture(bitumen_color, UV).rgb, texture(bitumen_color,alt).rgb, patch_mix);
	float grit = mix(texture(bitumen_roughness, UV).r, texture(bitumen_roughness,alt).r, patch_mix);
	vec3 second = texture(bitumen_normal,alt).rgb;
	second.xy = transpose(turn)*(second.xy-.5)+.5;
	vec3 n = mix(texture(bitumen_normal, UV).rgb,second,patch_mix);
	// Reuse the scan at a rotated, coarser pitch for patches of more open
	// aggregate. Bias to the broad tones, keeping the primary grit at 3 m.
	vec2 coarse_uv = mat2(vec2(.24, .18), vec2(-.18, .24)) * UV;
	float tone = texture(bitumen_color, coarse_uv, 3.0).r;
	float low = 1.0 - smoothstep(.067, .145, tone);
	float grain = clamp((grit - .770) * 3.0, -.45, .45);

	// Signed road width keeps runoff aligned through both bends and grades.
	// Fade the two swept wheel paths out before the intersection opens up.
	float side = abs(UV2.x);
	float section = UV2.y < 0.0 ? 1.0 : smoothstep(.0, 1.0, UV2.y);
	float wheel = abs(abs(side - .464) - .114);
	float track = (1.0 - smoothstep(.012, .084, wheel)) * section;
	float gutter = smoothstep(.715, .985, side + .082 * (low - .5) + .025 * grain) * section;
	float wet = surface_film * mix(.44 + .28 * low + .09 * track, .79 + .21 * low, gutter);
	float sheet = smoothstep(.48, .94, wet - .13 * grain);

	// Only the surveyed depression fans use negative UV2.y. Their radial
	// coordinate runs from 0 to 1. Even at full film the wet edge resolves
	// to precisely the same material as the underlying carriageway.
	float pool = 0.0;
	if (UV2.y < 0.0) {
		float radius = .14 + .77 * surface_film + .10 * (low - .5) - .08 * grain;
		pool = (1.0 - smoothstep(max(radius - .24, .0), radius, -UV2.y - 1.0))
			* smoothstep(.06, .32, surface_film);
	}
	float aggregate = 1.10 - .20 * low - .072 * track - .065 * gutter;
	ALBEDO = photo * road_tint.rgb * aggregate * (1.0 - .50 * wet) * (1.0 - .26 * pool);
	float dry = clamp(grit + .042 - .086 * track - .043 * gutter + .08 * grain, .60, .98);
	float damp = mix(dry, .33 + .09 * grain, wet) - .127 * sheet;
	ROUGHNESS = mix(damp, .087 + .03 * grit, pool);
	METALLIC = 0.0;
	SPECULAR = .5;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = mix(.75 - .31 * wet - .14 * sheet, .035, pool);
	CLEARCOAT = mix(.18 * wet + .40 * sheet, .80, pool);
	CLEARCOAT_ROUGHNESS = mix(.30 - .15 * sheet, .10, pool);
}
