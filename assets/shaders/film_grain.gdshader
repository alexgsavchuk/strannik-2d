shader_type canvas_item;
render_mode unshaded;
// Full-screen film grain: fine, flickering noise over everything drawn below it, strongest
// in the midtones (like film), lighter in deep shadow and bright highlights.

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest, repeat_disable;
// How strong the grain is (0 = off).
uniform float strength : hint_range(0.0, 0.3) = 0.06;
// Grain size in screen pixels.
uniform float grain_size : hint_range(1.0, 4.0) = 1.6;
// New grain patterns per second.
uniform float frame_rate : hint_range(1.0, 60.0) = 24.0;
// 0 = colorless grain, 1 = separate noise per color channel.
uniform float color_amount : hint_range(0.0, 1.0) = 0.15;

float hash(vec2 p, float seed) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031 + seed * 0.1453);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec3 color = textureLod(screen_texture, SCREEN_UV, 0.0).rgb;
	vec2 cell = floor(FRAGCOORD.xy / grain_size);
	float seed = floor(TIME * frame_rate);
	float n = hash(cell, seed) - 0.5;
	vec3 noise = vec3(n);
	noise = mix(noise, vec3(n, hash(cell, seed + 17.0) - 0.5, hash(cell, seed + 41.0) - 0.5), color_amount);
	float luma = dot(color, vec3(0.299, 0.587, 0.114));
	float response = 0.35 + 0.65 * (1.0 - abs(luma * 2.0 - 1.0));
	COLOR = vec4(max(color + noise * strength * 2.0 * response, vec3(0.0)), 1.0);
}
