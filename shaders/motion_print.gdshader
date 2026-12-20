shader_type spatial;

// Opaque front glass. Four plates in one linear-light composite, with a
// 12 texel gutter on each side so adjacent layers stay apart under minification.
uniform sampler2D plates : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform int campaign;
uniform float night;
instance uniform float offset;
instance uniform bool landscape;

vec4 plate(vec2 point, vec2 tile) {
	vec2 inside = clamp(point, vec2(0.0), vec2(1.0));
	vec4 c = texture(plates, (tile + (inside - 0.5) * (744.0 / 768.0) + 0.5) * 0.5);
	c.a *= float(all(equal(inside, point)));
	return c;
}

vec2 turn(vec2 p, float angle) {
	float s = sin(angle);
	float c = cos(angle);
	return mat2(vec2(c, s), vec2(-s, c)) * p;
}

void fragment() {
	// Every period divides the engine's default 3600-second TIME rollover.
	float cycles = campaign == 0 ? 450.0 : (campaign == 1 ? 600.0 :
		(campaign == 2 ? 400.0 : (campaign == 3 ? 300.0 : 240.0)));
	float t = TAU * fract(TIME * (cycles / 3600.0) + offset);
	vec2 sheet = UV * (landscape ? vec2(2.0, 1.0) : vec2(1.0, 2.0));
	vec2 axis = landscape ? vec2(1.0, 0.0) : vec2(0.0, -1.0);
	vec2 art = sheet - (landscape ? vec2(1.46, 0.5) : vec2(0.5, 0.54));
	vec2 type = art + axis * 0.92;
	vec2 fx = art;
	vec2 field = UV;
	float glint = 0.0;
	float key = 1.0;
	if (campaign == 0) {
		// Medusa propels itself by contracting the bell. The wave reaches
		// the trailing filaments later, while the plankton moves upstream.
		float beat = sin(t * 2.0 - 3.0 * art.y);
		art.y += 0.053 * cos(t) + 0.022 * beat;
		art.x += 0.042 * sin(t + art.y * 9.0) * smoothstep(-0.3, 0.26, art.y);
		art.x *= 0.94 + 0.112 * beat;
		fx.y += 0.074 * sin(t);
		fx.x += 0.04 * cos(t + 5.0 * fx.y);
		field.x = field.x * 0.85 + 0.07 + 0.068 * sin(t + UV.y * 4.0);
		key = 1.0 + 0.19 * cos(2.0 * t);
	} else if (campaign == 1) {
		// Lift the chopsticks and stretch only the hanging noodle strands.
		art.y += 0.068 * (0.5 - 0.5 * cos(t)) * (1.0 - smoothstep(-0.22, 0.04, art.y));
		fx.x += 0.019 * sin(t * 2.0 + fx.y * 15.0);
		fx.y += 0.037 * sin(t);
		type.y += 0.006 * cos(t);
	} else if (campaign == 2) {
		// Floating ice-cold can and rising carbonation. Cross-fade the
		// small bubbles at the top and bottom of the local artwork.
		art.y += 0.043 * sin(t*2.0);
		art = turn(art, 0.11 * sin(t));
		fx.y = fract(fx.y + 0.5 + t/TAU) - 0.5;
		fx.x += 0.024 * sin(fx.y * 12.0 + 3.0 * t);
		glint = 0.26 * pow(max(0.0, cos(art.x * 7.0 + art.y * 2.0 + t)), 28.0);
	} else if (campaign == 3) {
		// Pacific print. Only the water under the vessel shimmers.
		art.x += smoothstep(0.13, 0.32, art.y) * 0.018 * sin(art.y * 89.0 - 3.0*t);
		fx.x -= (fx.y < -0.09 ? -0.085 : 0.105) * sin(t);
		fx.y += 0.007 * sin(t*4.0 + fx.x*4.0);
	} else {
		// The Synaxis seal stays upright inside the rotating glass braid.
		art = turn(art, t) * (1.03 + 0.035 * cos(3.0*t));
		fx *= 1.0 + 0.038 * sin(t*3.0);
		glint = 0.18 * pow(max(0.0, cos(art.x * 6.0 + t)), 20.0);
	}
	vec3 poster = plate(field, vec2(0.0)).rgb;
	vec4 hero = plate(art + 0.5, vec2(1.0, 0.0));
	vec4 ink = plate(type + 0.5, vec2(0.0, 1.0));
	vec4 detail = plate(fx + 0.5, vec2(1.0));
	if (campaign == 2) {
		detail.a *= 1.0 - smoothstep(0.35, 0.49, abs(fx.y));
	}
	poster = mix(poster, hero.rgb * key + glint, hero.a);
	poster = mix(poster, detail.rgb, detail.a);
	poster = mix(poster, ink.rgb, ink.a);
	// Fade the LED louvres before they reach subpixel size. Keep the
	// panel's self-light separate from the sunlit steel and its highlights.
	vec2 cells = sheet * 174.0;
	float resolved = 1.0 - smoothstep(0.23, 0.5, fwidth(cells.y));
	float aperture = 1.0 - resolved * 0.16 * smoothstep(0.30,0.49,abs(fract(cells.y)-0.5));
	ALBEDO = vec3(0.011, 0.015, 0.02) + poster * 0.08;
	SPECULAR = 0.18;
	ROUGHNESS = 0.38;
	EMISSION = poster * aperture * mix(1.55, 1.08, night) * (campaign == 4 ? 0.76 : 1.0);
}
