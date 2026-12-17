shader_type canvas_item;
// HurtBlur: the game blurred for a moment when the player is hit. Reads the screen drawn so
// far (the world, weather and lower overlays; the HUD comes later) and averages taps
// around each pixel, from a blurrier mip, spread by `amount` 0..1, which also fades it in.

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
// Spread (px) and mip level at full amount.
uniform float radius = 7.0;
uniform float max_lod = 2.5;

void fragment() {
	float lod = amount * max_lod;
	vec2 step_uv = SCREEN_PIXEL_SIZE * radius * amount;
	vec3 sum = vec3(0.0);
	float weight = 0.0;
	for (int x = -2; x <= 2; x++) {
		for (int y = -2; y <= 2; y++) {
			vec2 o = vec2(float(x), float(y));
			float w = exp(-dot(o, o) * 0.35);
			sum += textureLod(screen_texture, SCREEN_UV + o * step_uv, lod).rgb * w;
			weight += w;
		}
	}
	COLOR = vec4(sum / weight, smoothstep(0.0, 0.35, amount));
}
