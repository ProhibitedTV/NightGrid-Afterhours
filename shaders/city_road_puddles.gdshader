shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

// One opaque finish shared by Morrow Bay, Tideway, the regional decks and
// local depressions. DayNight publishes the same film as the tires and glass.
uniform float surface_film : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D bitumen_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bitumen_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bitumen_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 road_tint : source_color = vec4(.5686, .5843, .6039, 1.0);
instance uniform bool curb_channel = false;

void vertex() {
	// Imported drain runs are mirrored and rotated into place. Their upper
	// course must share the road's world-aligned photo and tangent frame.
	if (curb_channel && NORMAL.y > .9) {
		vec3 point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		UV = point.xz / 3.5;
		UV2 = vec2(1.0, 1.0);
		vec3 axis = transpose(mat3(MODEL_MATRIX)) * vec3(1.0, 0.0, 0.0);
		TANGENT = normalize(axis - NORMAL * dot(axis, NORMAL));
		BINORMAL = cross(TANGENT, NORMAL);
	}
}

void fragment() {
	vec3 photo = texture(bitumen_color, UV).rgb;
	float grit = texture(bitumen_roughness, UV).r;
	vec3 n = texture(bitumen_normal, UV).rgb;
	// Reuse the scan at a rotated, coarser pitch for patches of more open
	// aggregate. Bias to the broad tones, keeping the primary grit at 3.5 m.
	vec2 coarse_uv = mat2(vec2(.24, .18), vec2(-.18, .24)) * UV;
	float tone = texture(bitumen_color, coarse_uv, 3.0).r;
	float low = 1.0 - smoothstep(.026, .067, tone);
	float grain = clamp((grit - .935) * 12.0, -.45, .45);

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
	float dry = clamp(grit - .056 - .086 * track - .043 * gutter + .08 * grain, .60, .98);
	float damp = mix(dry, .33 + .09 * grain, wet) - .127 * sheet;
	ROUGHNESS = mix(damp, .087 + .03 * grit, pool);
	METALLIC = 0.0;
	SPECULAR = .5;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = mix(.75 - .31 * wet - .14 * sheet, .035, pool);
	CLEARCOAT = mix(.18 * wet + .40 * sheet, .80, pool);
	CLEARCOAT_ROUGHNESS = mix(.30 - .15 * sheet, .10, pool);
}
