shader_type canvas_item;
render_mode blend_add, unshaded;
// Full-screen sun flare: a chain of bokeh ghosts through the middle of the screen, and soft
// out-of-focus spots around the sun. Hidden when something covers the sun. Rays are in sky.gdshader.

#include "sky_common.gdshaderinc"

uniform sampler2D screen_texture : hint_screen_texture, filter_linear, repeat_disable;
uniform float flare_strength : hint_range(0.0, 2.0) = 0.1;

float hash1(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

// How much of the sun's disk is uncovered: the disk is brighter than anything in front of it.
float sun_uncovered() {
	float total = 0.0;
	for (int i = 0; i < 9; i++) {
		float angle = float(i) * TAU / 8.0;
		vec2 offset = i == 8 ? vec2(0.0) : vec2(cos(angle), sin(angle)) * sun_radius * 0.65;
		vec2 uv = sun_position + offset / to_reference_px(vec2(1.0));
		vec3 c = textureLod(screen_texture, clamp(uv, vec2(0.001), vec2(0.999)), 0.0).rgb;
		total += smoothstep(0.7, 0.86, dot(c, vec3(0.299, 0.587, 0.114)));
	}
	return total / 9.0;
}

// Soft-edged hexagon with a brighter rim, like an out-of-focus highlight.
float bokeh(vec2 p, float radius, float softness) {
	vec2 q = abs(p);
	float hex = max(q.x * 0.866 + q.y * 0.5, q.y);
	float d = mix(hex, length(p), 0.45) / radius;
	float fill = 1.0 - smoothstep(1.0 - softness, 1.0, d);
	float rim = smoothstep(0.6, 0.95, d) * fill;
	return fill * 0.55 + rim * 0.6;
}

void fragment() {
	vec3 result = vec3(0.0);
	float power = flare_strength * sun_visibility;
	if (power > 0.001) {
		power *= sun_uncovered();
	}
	if (power > 0.001) {
		vec2 px = to_reference_px(UV);
		vec2 sun = to_reference_px(sun_position);
		vec2 center = to_reference_px(vec2(0.5));
		vec2 axis = center - sun;
		vec3 warm = sun_color.rgb;

		// Ghosts along the line from the sun through the middle of the screen.
		for (int i = 0; i < 7; i++) {
			float n = float(i);
			float along = 0.35 + n * 0.29 + 0.1 * hash1(n + 3.0);
			float radius = mix(22.0, 120.0, hash1(n + 11.0));
			vec3 tone = mix(warm, 0.5 + 0.5 * cos(TAU * (hash1(n + 29.0) + vec3(0.0, 0.33, 0.67))), 0.55);
			result += tone * bokeh(px - (sun + axis * along), radius, 0.18) * mix(0.1, 0.24, hash1(n + 47.0));
		}

		// Faint colored ring around the mirrored sun.
		float ring_d = length(px - (sun + axis * 2.0));
		for (int c = 0; c < 3; c++) {
			float r = 250.0 + float(c) * 9.0;
			result[c] += exp(-pow((ring_d - r) / 9.0, 2.0)) * 0.1;
		}

		// Out-of-focus spots near the sun.
		for (int i = 0; i < 14; i++) {
			float n = float(i) + 60.0;
			float a = hash1(n) * TAU;
			float reach = 110.0 + 420.0 * hash1(n + 20.0);
			vec2 spot = sun + vec2(cos(a), sin(a)) * reach + axis * 0.12 * hash1(n + 70.0);
			float radius = mix(8.0, 38.0, hash1(n + 40.0));
			float twinkle = 0.75 + 0.25 * sin(TIME * (0.3 + hash1(n + 90.0)) + n);
			result += warm * bokeh(px - spot, radius, 0.3) * exp(-reach / 420.0) * twinkle * 0.32;
		}
		// Nothing is drawn over the sun itself.
		result *= power * smoothstep(sun_radius, sun_radius + 6.0, distance(px, sun));
	}
	COLOR = vec4(result, 1.0);
}
