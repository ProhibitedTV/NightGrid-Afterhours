shader_type canvas_item;
render_mode unshaded;

// Draw in the world viewport before the HUD CanvasLayer.
uniform sampler2D scene : hint_screen_texture, filter_linear, repeat_disable;
uniform float spread = 0.0;

void fragment() {
	vec2 d = SCREEN_PIXEL_SIZE * spread;
	vec3 c = texture(scene, SCREEN_UV).rgb * 0.36;
	c += texture(scene, SCREEN_UV + d).rgb * 0.16;
	c += texture(scene, SCREEN_UV - d).rgb * 0.16;
	c += texture(scene, SCREEN_UV + vec2(d.x, -d.y)).rgb * 0.16;
	c += texture(scene, SCREEN_UV + vec2(-d.x, d.y)).rgb * 0.16;
	COLOR = vec4(c, 1.0);
}
